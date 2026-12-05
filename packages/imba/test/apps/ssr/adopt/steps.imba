# The later tasks of an adoption with a time budget: a render of the root
# while components wait, the time budget of each task, the time between two
# tasks, and events while parts wait.
import {adopt} from 'imba/adopt'
import {S,setState,newRoot,caseHTML,runElement} from './cases.imba'
import {ser,difference,allNodes,frame,wait,trapErrors,adoptAndWait} from './helpers.imba'

const NAMES = ['defer-mount','wait-40','step-gaps','tap']

export def server
	let body = NAMES.map(do(name) runElement(name,caseHTML(name))).join('')
	return {body: body, attributes: {'data-imba-adopt': ''}}

# A list for `S.times` whose entries also get the number of their task. The
# first entry of a task starts a new number, and a microtask at the end of
# that task ends it.
def taskLog
	let list = []
	let task = 0
	let open = no
	list.push = do(entry)
		unless open
			task++
			open = yes
			global.queueMicrotask(do open = no)
		Array.prototype.push.call(list,[...entry,task])
	return list

def median list
	let sorted = list.slice!.sort(do $1 - $2)
	sorted.length ? sorted[sorted.length >> 1] : null

def renderedCount list
	list.filter(do $1.rendered?).length

def mountedCount list
	list.filter(do $1.mounted?).length

# For each item, where its first render ran: `root1`, `root2` or `step`.
def firstRenders renders
	let first = {}
	for entry in renders
		let [id,where] = entry.split(' ')
		first[id] ||= where
	return first

# The work of the first render of each item, by task: the number of items
# and the milliseconds of their renders. Also the longest first render.
def taskWork times
	let start = {}
	let done = {}
	let tasks = {}
	let longest = 0
	for [kind,id,time,task] in times
		start[id] ??= time if kind == 'render'
		if kind == 'rendered' and !done[id]
			done[id] = yes
			let work = time - start[id]
			longest = Math.max(longest,work)
			let t = tasks[task] ||= {items: 0, work: 0}
			t.items++
			t.work += work
	return {tasks: Object.values(tasks), longest: longest}

# Adopts the case `name` with the time budget `budget`, while each item
# renders in `work` milliseconds. After `pause` milliseconds, `imba.commit`
# renders the root again while items wait. Then it compares the page with a
# client render.
def runWait name, budget, work, pause
	let c = setState(name)
	let app = global.document.getElementById(name)
	let root = app.firstElementChild
	let fresh = global.document.createElement('div')
	global.document.body.appendChild(fresh)
	let errors = trapErrors!
	let res = {}
	try
		await imba.commit!
		let before = allNodes(root)
		S.work = work
		S.times = taskLog!
		let ended = adoptAndWait(adopt,root,{dev: yes, budget: budget})
		let items = Array.from(root.querySelectorAll('a-wait-item'))
		await wait(pause)
		res.waitingBeforeCommit = items.length - renderedCount(items)
		await imba.commit!
		let result = await ended
		await frame!
		S.work = 0
		res.work = taskWork(S.times)
		S.times = null
		res.kinds = result.report.map(do $1.kind)
		res.items = items.length
		res.rendered = renderedCount(items)
		res.mounted = mountedCount(items)
		res.mounts = S.mounts.slice!.sort!
		res.first = Object.values(firstRenders(S.renders))
		res.kept = before.filter(do $1.isConnected and root.contains($1)).length
		res.total = before.length
		setState(name)
		imba.mount(newRoot(c),fresh)
		res.freshMounts = S.mounts.slice!.sort!
		res.difference = difference(ser(app),ser(fresh))
	finally
		app.remove!
		fresh.remove!
		await imba.commit!
		res.errors = errors.stop!
	return res

const runs = {}

# Each item renders in 15 ms and the budget is 10 ms, so the items wait one
# after the other.
def deferMount
	runs.deferMount ||= runWait('defer-mount',10,15,20)

describe "a render of the root after imba.commit while items wait" do
	test "the render of the root renders items that wait" do
		let r = await deferMount!
		assert r.waitingBeforeCommit > 0
		assert r.first.includes('root2')

	test "each item mounts one time, as in a client render" do
		let r = await deferMount!
		eq r.mounted, r.items
		eq r.mounts, r.freshMounts

	test "the adoption keeps each server node" do
		let r = await deferMount!
		eq r.kept, r.total

	test "the dev report is empty" do
		let r = await deferMount!
		eq r.kinds, []

	test "the page equals a client render" do
		let r = await deferMount!
		eq r.difference, null

	test "the run has no error" do
		let r = await deferMount!
		eq r.errors, []

# 40 items of 2 ms and a budget of 4 ms. The render of the root after
# `imba.commit` comes while items wait.
def taskBudget
	runs.taskBudget ||= runWait('wait-40',4,2,10)

describe "one time budget for each task, also for a render of the root" do
	test "the render of the root renders items that wait" do
		let r = await taskBudget!
		assert r.waitingBeforeCommit > 0
		assert r.first.includes('root2')

	test "no task renders items for more time than the budget and one item" do
		let r = await taskBudget!
		let most = Math.max(...r.work.tasks.map(do $1.work))
		# 0.5 ms for the steps of the clock of the browser
		assert most <= 4 + r.work.longest + 0.5

	test "each item renders and mounts, as in a client render" do
		let r = await taskBudget!
		eq r.rendered, r.items
		eq r.mounts, r.freshMounts

	test "the page equals a client render" do
		let r = await taskBudget!
		eq r.difference, null

	test "the run has no error" do
		let r = await taskBudget!
		eq r.errors, []

# 32 items of 1 ms and a budget of 0.5 ms, so each task renders one item. A
# task starts with the render of its item and ends with the mount of that
# item.
def runGaps
	setState('step-gaps')
	let app = global.document.getElementById('step-gaps')
	let root = app.firstElementChild
	let errors = trapErrors!
	let res = {}
	try
		await imba.commit!
		S.work = 1
		S.times = taskLog!
		await adoptAndWait(adopt,root,{budget: 0.5})
		S.work = 0
		let steps = {}
		for [kind,id,time] in S.times
			let step = steps[id] ||= {}
			step[kind] ??= time
		S.times = null
		let list = Object.values(steps).sort(do $1.render - $2.render)
		let gaps = []
		for i in [1 ... list.length]
			gaps.push(list[i].render - list[i - 1].mount)
		res.steps = list.length
		res.median = median(gaps.slice(5))
	finally
		app.remove!
		await imba.commit!
		res.errors = errors.stop!
	return res

def gaps
	runs.gaps ||= runGaps!

describe "the time between two tasks of an adoption" do
	# From the sixth nested call on, `setTimeout(fn, 0)` waits at least 4 ms.
	test "from the sixth task on, the median time between two tasks is less than 2 ms" do
		let r = await gaps!
		eq r.steps, 32
		assert r.median < 2

	test "the run has no error" do
		let r = await gaps!
		eq r.errors, []

# Records the listeners that code adds to `window` for the capture phase and
# removes again. `stop` ends the record and returns the number of listeners
# that code added, and the event types of the listeners that stay.
def watchWindowListeners
	let win = global.window
	let add = win.addEventListener
	let remove = win.removeEventListener
	let counts = {}
	let added = 0
	win.addEventListener = do(type,fn,o)
		if o and o.capture
			added++
			counts[type] = (counts[type] or 0) + 1
		add.call(win,type,fn,o)
	win.removeEventListener = do(type,fn,o)
		counts[type] = (counts[type] or 0) - 1 if o and o.capture
		remove.call(win,type,fn,o)
	return {stop: do
		Reflect.deleteProperty(win,'addEventListener')
		Reflect.deleteProperty(win,'removeEventListener')
		{added: added, left: Object.keys(counts).filter(do counts[$1] != 0)}
	}

# The hits of the case `tap`, and the numbers of the items and of the button
# components that rendered.
def tapState root
	let ids = do(selector)
		let list = Array.from(root.querySelectorAll(selector))
		list.map(do(el,i) el.rendered? ? i + 1 : 0).filter(do $1)
	{hits: S.hits.slice!, items: ids('a-tap-item'), btns: ids('a-tap-btn')}

# The time budget is below 0, so the steps of the adoption render one part
# each. The events come in the task of `adopt`, before the first step: a
# `pointerdown` and a click on the button of item 3, a click on the button of
# item 5, and a click on the link of item 6.
def runTap
	let c = setState('tap')
	let app = global.document.getElementById('tap')
	let root = app.firstElementChild
	let fresh = global.document.createElement('div')
	global.document.body.appendChild(fresh)
	let errors = trapErrors!
	let res = {}
	# the router listens for clicks on `window` before the adoption, as in an app
	let router = global.document.router
	router.go = do(path) S.hits.push("route {path}")
	try
		await imba.commit!
		let before = allNodes(root)
		let listeners = watchWindowListeners!
		let ended = adoptAndWait(adopt,root,{dev: yes, budget: -1})
		res.atAdopt = tapState(root)
		let buttons = root.querySelectorAll('a-tap-btn button')
		buttons[2].dispatchEvent(new global.PointerEvent('pointerdown',bubbles: yes, cancelable: yes))
		buttons[2].click!
		res.afterPointer = tapState(root)
		buttons[4].click!
		res.afterButton = tapState(root)
		root.querySelectorAll('a.next')[5].click!
		res.afterLink = tapState(root)
		let result = await ended
		await frame!
		res.listeners = listeners.stop!
		res.kinds = result.report.map(do $1.kind)
		res.mounts = S.hits.filter(do $1.startsWith('mount'))
		res.kept = before.filter(do $1.isConnected and root.contains($1)).length
		res.total = before.length
		setState('tap')
		imba.mount(newRoot(c),fresh)
		res.difference = difference(ser(app),ser(fresh))
	finally
		Reflect.deleteProperty(router,'go')
		app.remove!
		fresh.remove!
		await imba.commit!
		res.errors = errors.stop!
	return res

def tap
	runs.tap ||= runTap!

# The hits of `state` after the hits of `prev`.
def newHits state, prev
	state.hits.slice(prev.hits.length)

describe "events while parts of the adoption wait" do
	test "after adopt, all items wait" do
		let r = await tap!
		eq r.atAdopt, {hits: [], items: [], btns: []}

	test "a pointerdown on a button renders its item and its button first, and the handlers get the events" do
		let r = await tap!
		eq newHits(r.afterPointer,r.atAdopt), ['mount item 3','mount btn 3','pointerdown 3','click 3']
		eq r.afterPointer.items, [3]

	test "a click on a button renders its item and its button first, and the handler gets the click" do
		let r = await tap!
		eq newHits(r.afterButton,r.afterPointer), ['mount item 5','mount btn 5','click 5']
		eq r.afterButton.items, [3,5]

	test "a click on a link renders its item first, and the handler of the link runs before the router" do
		let r = await tap!
		eq newHits(r.afterLink,r.afterButton), ['mount item 6','link 6','route /next-6']
		eq r.afterLink.items, [3,5,6]
		eq r.afterLink.btns, [3,5]

	test "each item and each button mounts one time" do
		let r = await tap!
		eq r.mounts.length, 12
		eq new Set(r.mounts).size, 12

	test "the listeners of the adoption on window go away when no part waits" do
		let r = await tap!
		assert r.listeners.added > 0
		eq r.listeners.left, []

	test "the adoption keeps each server node" do
		let r = await tap!
		eq r.kept, r.total

	test "the dev report is empty" do
		let r = await tap!
		eq r.kinds, []

	test "the page equals a client render" do
		let r = await tap!
		eq r.difference, null

	test "the run has no error" do
		let r = await tap!
		eq r.errors, []
