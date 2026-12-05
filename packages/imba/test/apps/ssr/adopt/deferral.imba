# The adoption of a large page with a time budget: the components that do not
# fit in the first task render in later tasks. Each run has its own copy of
# the server HTML of the case `course-big`.
import {adopt} from 'imba/adopt'
import {setState,newRoot,caseHTML,runElement} from './cases.imba'
import {startCounting,stopCounting,created,ser,difference,allNodes,frame,watchClasses,trapErrors,adoptAndWait} from './helpers.imba'

# The runs: the id of the element of the run, the budget in milliseconds, and
# whether the root renders again before the later tasks. That render renders
# the lessons that wait at once.
const RUNS = [
	['budget-2', 2, no]
	['budget-0', 0, no]
	['budget-0-render', 0, yes]
]

export def server
	let html = caseHTML('course-big')
	let body = RUNS.map(do(run) runElement(run[0],html)).join('')
	body += runElement('budget-0-clock',caseHTML('course'))
	return {body: body, attributes: {'data-imba-adopt': ''}}

def rendered list
	list.filter(do $1.rendered?).length

def mounted list
	list.filter(do $1.mounted?).length

# Adopts the server HTML in the element `id` with the time budget `budget`,
# and compares the page with a client render, before and after an update.
def deferral id, budget, render
	let c = setState('course-big')
	let app = global.document.getElementById(id)
	let root = app.firstElementChild
	let fresh = global.document.createElement('div')
	global.document.body.appendChild(fresh)
	let errors = trapErrors!
	let res = {}
	try
		# A commit of the page that waits for the next frame renders the root.
		# Such a render must not come during the later tasks of the adoption,
		# except the render of the run with `render`.
		await imba.commit!
		let before = allNodes(root)
		let classes = watchClasses(global.document.body)
		startCounting!
		let ended = adoptAndWait(adopt,root,{dev: yes, budget: budget})
		let lessons = Array.from(root.querySelectorAll('a-lesson'))
		res.renderedAfterFirst = rendered(lessons)
		if render
			root.render!
			res.ssrAfterRender = Array.from(root.querySelectorAll('._ssr_')).filter(do $1.rendered?).length
		let result = await ended
		stopCounting!
		res.doneAtReturn = result.doneAtReturn
		res.kinds = result.report.map(do $1.kind)
		res.lessons = lessons.length
		res.renderedAtEnd = rendered(lessons)
		res.mountedAtEnd = mounted(lessons)
		let sections = Array.from(root.querySelectorAll('a-section'))
		res.sections = sections.length
		res.sectionsMounted = mounted(sections)
		res.created = created!
		res.total = before.length
		res.kept = before.filter(do $1.isConnected and root.contains($1)).length
		res.classWrites = classes.end(new Set(before))
		setState('course-big')
		imba.mount(newRoot(c),fresh)
		res.difference = difference(ser(app),ser(fresh))
		c.update!
		await imba.commit!
		await frame!
		res.differenceAfter = difference(ser(app),ser(fresh))
	finally
		stopCounting!
		app.remove!
		fresh.remove!
		await imba.commit!
		res.errors = errors.stop!
	return res

const runs = {}
def result id, budget, render
	runs[id] ||= deferral(id,budget,render)

for [id,budget,render] in RUNS
	let title = render ? "a time budget of {budget} ms and a render of the root before the later tasks" : "a time budget of {budget} ms"

	describe(title) do
		test "the first task leaves lessons for later tasks" do
			let r = await result(id,budget,render)
			eq r.doneAtReturn, no
			assert r.renderedAfterFirst < r.lessons

		test "the adoption keeps each server node and makes no node" do
			let r = await result(id,budget,render)
			eq r.created, 0
			eq r.kept, r.total

		test "the dev report is empty" do
			let r = await result(id,budget,render)
			eq r.kinds, []

		test "at the end, each lesson rendered and mounted" do
			let r = await result(id,budget,render)
			eq r.renderedAtEnd, r.lessons
			eq r.mountedAtEnd, r.lessons

		test "at the end, each section mounted" do
			let r = await result(id,budget,render)
			eq r.sectionsMounted, r.sections

		if render
			test "a component that rendered has no _ssr_ class" do
				let r = await result(id,budget,render)
				eq r.ssrAfterRender, 0

		test "the page equals a client render" do
			let r = await result(id,budget,render)
			eq r.difference, null

		test "the page equals a client render after an update" do
			let r = await result(id,budget,render)
			eq r.differenceAfter, null

		test "a kept element gets a class write only when its class names change" do
			let r = await result(id,budget,render)
			eq r.classWrites.examples, []

		test "the run has no error" do
			let r = await result(id,budget,render)
			eq r.errors, []

# Makes `performance.now` advance 1 ms at each read, and returns a function
# that restores the clock. With this clock, a task uses all of a budget of
# 0 ms before it renders a component.
def advancingClock
	let perf = global.performance
	let time = perf.now!
	perf.now = do time += 1
	return do Reflect.deleteProperty(perf,'now')

# Adopts the case `course` with a time budget of 0 ms while the clock
# advances at each read.
def clockRun
	setState('course')
	let app = global.document.getElementById('budget-0-clock')
	let root = app.firstElementChild
	let errors = trapErrors!
	let res = {}
	try
		await imba.commit!
		let restore = advancingClock!
		try
			await adoptAndWait(adopt,root,{budget: 0},5000)
			res.ended = yes
		catch e
			res.ended = no
		finally
			restore!
		let lessons = Array.from(root.querySelectorAll('a-lesson'))
		res.lessons = lessons.length
		res.renderedAtEnd = rendered(lessons)
	finally
		app.remove!
		await imba.commit!
		res.errors = errors.stop!
	return res

let clock = null
def clockResult
	clock ||= clockRun!

describe "a time budget of 0 ms and a clock that advances 1 ms at each read" do
	test "each later task renders a component that waits, and the adoption ends" do
		let r = await clockResult!
		eq r.ended, yes
		eq r.renderedAtEnd, r.lessons

	test "the run has no error" do
		let r = await clockResult!
		eq r.errors, []
