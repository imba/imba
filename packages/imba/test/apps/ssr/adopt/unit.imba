# Render units (`imba.unit`): during an adoption past its time budget, a unit
# whose server node at the place of its view root is a plain element returns
# that element, and calls its view in a later task of the adoption.
import {adopt} from 'imba/adopt'
import {startCounting,stopCounting,created,ser,difference,allNodes,frame,trapErrors,adoptAndWait} from './helpers.imba'
$node$ import {writeHTML} from 'imba'

const S = {}

class Item
	def constructor id, title
		self.id = id
		self.title = title

	def hit
		S.viewHits++

	# The view `kind`. This method has no tags, so the view method takes the
	# render context of the call site. It also counts the tasks that call a
	# view: the first call of a task adds one, and a microtask at the end of
	# that task ends it.
	def view kind
		S.calls++
		unless S.inTask
			S.inTask = yes
			S.tasks++
			global.queueMicrotask(do S.inTask = no)
		self[kind]!

	def page
		<div.page .active=S.active @click=hit>
			<h1> title
			<p> "body {id}"

	def row
		<li.row .active=S.active> title

def reset
	Object.assign(S,{hits: 0, viewHits: 0, calls: 0, tasks: 0, inTask: no, on: yes, active: yes})
	S.items = [new Item(1,'One'), new Item(2,'Two'), new Item(3,'Three')]
	S.item = new Item(9,'Nine')
	return S

# Calls the view `kind` of `target` through a unit, then adds the class
# `o<kind>` to the view root, as an app can do after a view call.
def viewOf target, kind
	let el = imba.unit do target.view(kind)
	el.flags.add("o{kind}") if el and el.flags
	return el

# A unit in an element. The call site has a static class, a dynamic class, an
# attribute and a handler. The tag has a style scope, so the call site also
# adds its scope class to the view root.
tag u-basic
	css .a d:block
	def hit
		S.hits++
	def render
		<self>
			<div.a>
				<viewOf(S.item,'page') .outline .on=S.on title='x' @click=hit>
			<span.after> "after"

# Units in a list without keys and in a list with keys.
tag u-list
	css .l d:block
	def render
		<self>
			<ul.l> for item in S.items
				<viewOf(item,'row') .r>
			<ul.k> for item in S.items
				<viewOf(item,'row') .kr key=item.id>

# The runs: the id of the element of the run, the root tag, the time budget of
# the adoption (null: no budget), and the number of units of the page.
const RUNS = [
	['basic-wait', 'u-basic', -1, 1]
	['basic', 'u-basic', null, 1]
	['list-wait', 'u-list', -1, 6]
	['list', 'u-list', null, 6]
]

export def server
	let body = ''
	for [id,name] in RUNS
		reset!
		body += "<div id=\"{id}\" data-root=\"app\">{writeHTML(<{name}>,adoptable: yes).html}</div>"
	return {body: body, attributes: {'data-imba-adopt': ''}}

# Adopts the server HTML in the element `id`. Then it compares the page with
# a client render, before and after an update.
def runUnits id, name, budget
	reset!
	let app = global.document.getElementById(id)
	let root = app.firstElementChild
	let fresh = global.document.createElement('div')
	global.document.body.appendChild(fresh)
	let errors = trapErrors!
	let res = {}
	try
		let before = allNodes(root)
		let serverText = ser(app)
		startCounting!
		let o = {dev: yes}
		o.budget = budget if budget !== null
		let ended = adoptAndWait(adopt,root,o)
		res.callsAtAdopt = S.calls
		# while the units wait, the page shows the server nodes
		res.serverShown = ser(app) == serverText and before.every(do $1.isConnected and root.contains($1))
		let result = await ended
		# the view calls of the adoption (a later commit can render the root again)
		res.calls = S.calls
		res.tasks = S.tasks
		await frame!
		stopCounting!
		res.kinds = result.report.map(do $1.kind)
		res.created = created!
		res.total = before.length
		res.kept = before.filter(do $1.isConnected and root.contains($1)).length
		res.mounted = root.mounted?
		if name == 'u-basic'
			root.querySelector('.a > .page').click!
			res.hits = [S.hits,S.viewHits]
		imba.mount(<{name}>,fresh)
		res.difference = difference(ser(app),ser(fresh))
		# a later update: both roots render the new state
		S.on = no
		S.active = no
		S.item.title = 'Nine!'
		S.items[0].title = 'One!'
		S.items.reverse!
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
def result id, name, budget
	runs[id] ||= runUnits(id,name,budget)

for [id,name,budget,units] in RUNS
	describe "{name} with {budget === null ? 'no time budget' : "a time budget of {budget} ms"}" do
		if budget === null
			test "the adoption calls each view" do
				let r = await result(id,name,budget)
				eq r.callsAtAdopt, units
		else
			test "the units wait, and the page shows the server nodes" do
				let r = await result(id,name,budget)
				eq r.callsAtAdopt, 0
				eq r.serverShown, yes

			test "the later tasks of the adoption call each view one time" do
				let r = await result(id,name,budget)
				eq r.calls, units

			test "each later task of the adoption runs one unit" do
				let r = await result(id,name,budget)
				eq r.tasks, units

		test "the adoption keeps each server node and makes no node" do
			let r = await result(id,name,budget)
			eq r.created, 0
			eq r.kept, r.total

		test "the dev report is empty" do
			let r = await result(id,name,budget)
			eq r.kinds, []

		test "the root mounts" do
			let r = await result(id,name,budget)
			assert r.mounted

		if name == 'u-basic'
			test "the handlers of the call site and of the view get a click" do
				let r = await result(id,name,budget)
				eq r.hits, [1,1]

		test "the page equals a client render" do
			let r = await result(id,name,budget)
			eq r.difference, null

		test "the page equals a client render after an update" do
			let r = await result(id,name,budget)
			eq r.differenceAfter, null

		test "the run has no error" do
			let r = await result(id,name,budget)
			eq r.errors, []
