# Edge cases of the adoption: two server roots of the same tag, a global
# hook, an error in a render that waits for a later task, fragments, the
# content of an svg from `src`, an svg attribute with the prefix `xlink`, an
# attribute that the template does not set, a waiting slot receiver that a
# render removes, and the static text of `<self>`. Each run adopts its own
# copy of the server HTML.
import {adopt} from 'imba/adopt'
import {count,startCounting,stopCounting,created,ser,frame,wait,trapErrors,adoptAndWait} from './helpers.imba'
$node$ import {writeHTML,renderContext} from 'imba'

const V = {}

def resetReview
	V.fail = no
	V.show = yes
	V.sub = []
	V.list = [1,2]
	V.icon = {type: 'svg', content: '<path d="M0 0"></path>'}

resetReview!

tag v-box
	def render
		<self> <slot>

tag v-two
	def render
		<self> <v-box> <b> "same"

tag v-global
	def render
		<self>
			<p> "page"
			<global> <b.glob> "hi"

tag v-child
	prop boom = no
	def render
		<self> <b> "hi"
		throw new Error("boom") if boom and V.fail

tag v-throws
	def render
		<self>
			<v-child boom=yes>
			<v-child>

tag v-frags
	def render
		<self>
			for n in V.list
				<>
					<b> n
					for m in (n == 1 ? V.sub : [])
						<i> m

tag v-slotfrags
	def render
		<self>
			<v-box>
				for n in V.list
					<fragment key=n> <b> n

tag v-icon
	def render
		<self> <svg src=V.icon>

tag v-use
	def render
		<self> <svg> <use xlink:href='#shape'>

tag v-button
	def render
		<self> <button> "Go"

tag v-cond
	def render
		<self>
			if V.show
				<v-box> <b> "hi"

tag v-selftext
	def render
		<self> "hello"

# The server HTML of the tag `name`, with the adoption marks.
def serverHTML name
	resetReview!
	renderContext.context = null
	writeHTML(<{name}>,adoptable: yes).html

# The HTML of each run. A run with a change of the server HTML gets
# `data-changed`, which tells whether the change is in the HTML.
def runs
	let button = serverHTML('v-button')
	let disabled = button.replace('<button>','<button disabled="">')
	return [
		['two-roots', serverHTML('v-two') + serverHTML('v-two')]
		['global', serverHTML('v-global')]
		['throw', serverHTML('v-throws')]
		['fragments', serverHTML('v-frags')]
		['slot-fragments', serverHTML('v-slotfrags')]
		['svg-server', serverHTML('v-icon')]
		# server HTML without the hash of the svg content
		['svg-same', '<v-icon class="_ssr_"><svg><path d="M0 0"></path></svg></v-icon>']
		['svg-other', '<v-icon class="_ssr_"><svg><circle r="5"></circle></svg></v-icon>']
		['xlink', serverHTML('v-use')]
		['extra-attribute', disabled, disabled != button]
		['removed-receiver', serverHTML('v-cond')]
		['self-text-same', '<v-selftext class="_ssr_">hello</v-selftext>']
		['self-text-other', '<v-selftext class="_ssr_">wrong</v-selftext>']
	]

export def server
	let body = ''
	for [id,html,changed] in runs!
		let attrs = changed === undefined ? '' : " data-changed=\"{changed ? 'yes' : 'no'}\""
		body += "<div id=\"review-{id}\"{attrs}>{html}</div>"
	return {body: body, attributes: {'data-imba-adopt': ''}}

# ---------------------------------------------------------------------------

def kinds result
	result.report.map(do $1.kind)

# The parent of each `b.glob` in the document, as tag name and id.
def globParents
	Array.from(global.document.querySelectorAll('b.glob')).map do(b)
		let p = b.parentNode
		p.id ? "{p.localName}#{p.id}" : p.localName

# The server wrote the same root two times, in two render calls. The run
# adopts the first root only.
def twoRoots app, fresh, res
	let [a,b] = Array.from(app.children)
	let first = a.querySelector('b')
	let second = b.querySelector('b')
	let before = ser(b)
	startCounting!
	try
		res.kinds = kinds(await adoptAndWait(adopt,a,{dev: yes}))
	catch e
		res.adoptError = e.message
	stopCounting!
	res.created = created!
	res.firstKeepsItsB = a.querySelector('b') === first
	res.secondKeepsItsB = b.querySelector('b') === second
	res.secondUnchanged = ser(b) === before
	res.bInFirst = a.querySelectorAll('b').length
	res.bInSecond = b.querySelectorAll('b').length

# The content of `<global>` goes into the body. A client render of the same
# tag adds its own copy.
def globalHook app, fresh, res
	await adoptAndWait(adopt,app.firstElementChild,{dev: yes})
	await frame!
	res.adopted = globParents!
	imba.mount(<v-global>,fresh)
	await frame!
	res.afterClientRender = globParents!

# With a time budget of 0 ms, the two children wait for a later task. The
# render of the first child throws.
def deferredThrow app, fresh, res
	V.fail = yes
	let root = app.firstElementChild
	try
		await adoptAndWait(adopt,root,{dev: yes, budget: 0})
	catch e
		res.adoptError = e.message
	let children = Array.from(root.querySelectorAll('v-child'))
	res.rendered = children.map(do $1.rendered?)
	res.mounted = children.map(do $1.mounted?)

# Adopts the root of the run, then compares it with a client render after
# the change `update` of the state.
def compareAfter app, fresh, res, name, update = null
	let root = app.firstElementChild
	startCounting!
	res.kinds = kinds(await adoptAndWait(adopt,root,{dev: yes}))
	stopCounting!
	res.created = created!
	if update
		update!
		root.render!
	let el = <{name}>
	imba.mount(el,fresh)
	res.adopted = ser(root)
	res.expected = ser(el)

# Two inline fragments next to each other. Then the first fragment gets a
# child.
def siblingFragments app, fresh, res
	compareAfter(app,fresh,res,'v-frags',do V.sub = ['x'])

# Keyed fragments in a slot.
def slotFragments app, fresh, res
	compareAfter(app,fresh,res,'v-slotfrags')

# The server HTML of `<svg src>` has the hash of its content.
def svgServer app, fresh, res
	let root = app.firstElementChild
	let svg = root.querySelector('svg')
	let first = svg.firstChild
	startCounting!
	res.kinds = kinds(await adoptAndWait(adopt,root,{dev: yes}))
	stopCounting!
	res.created = created!
	res.innerHTMLWrites = count.innerHTML
	root.render!
	res.svg = svg.innerHTML
	res.sameNodes = root.querySelector('svg') === svg and svg.firstChild === first
	res.hashLeft = svg.hasAttribute('data-ssr-h')

# The server HTML of `<svg src>` has no hash of its content.
def svgHandMade app, fresh, res
	let root = app.firstElementChild
	res.kinds = kinds(await adoptAndWait(adopt,root,{dev: yes}))
	root.render!
	res.svg = root.querySelector('svg').innerHTML

# The template sets `xlink:href` with `setAttributeNS`. The adoption writes no
# attribute of the svg when the server value is the same.
def xlinkServer app, fresh, res
	let root = app.firstElementChild
	let svg = root.querySelector('svg')
	let use = svg.firstChild
	let writes = []
	let observer = new global.MutationObserver(do(list) writes.push(...list.map(do $1.attributeName)))
	observer.observe(svg,subtree: yes, attributes: yes)
	res.kinds = kinds(await adoptAndWait(adopt,root,{dev: yes}))
	writes.push(...observer.takeRecords!.map(do $1.attributeName))
	observer.disconnect!
	res.writes = writes
	res.sameUse = svg.firstChild === use
	res.href = use.getAttributeNS('http://www.w3.org/1999/xlink','href')

# The server button has the attribute `disabled`, which the template does
# not set.
def extraAttribute app, fresh, res
	let root = app.firstElementChild
	let button = root.querySelector('button')
	res.kinds = kinds(await adoptAndWait(adopt,root,{dev: yes}))
	res.sameButton = root.querySelector('button') === button
	res.disabled = button.disabled

# With a time budget of 0 ms, the slot receiver `v-box` waits for a later
# task. Before that task, a render removes it.
def removedReceiver app, fresh, res
	let root = app.firstElementChild
	let receiver = root.querySelector('v-box')
	let ended = adoptAndWait(adopt,root,{dev: yes, budget: 0})
	res.receiverRenderedAtReturn = receiver.rendered?
	V.show = no
	root.render!
	let result = await ended
	res.doneAtReturn = result.doneAtReturn
	res.kinds = kinds(result)
	res.dom = ser(root)

# The static text of `<self>`, with the server text of the run.
def selfText app, fresh, res
	let root = app.firstElementChild
	let text = root.firstChild
	startCounting!
	res.kinds = kinds(await adoptAndWait(adopt,root,{dev: yes}))
	stopCounting!
	res.created = created!
	res.textContentWrites = count.textContent
	res.sameTextNode = root.firstChild === text
	res.text = root.textContent

const RUNS = {
	'two-roots': twoRoots
	'global': globalHook
	'throw': deferredThrow
	'fragments': siblingFragments
	'slot-fragments': slotFragments
	'svg-server': svgServer
	'svg-same': svgHandMade
	'svg-other': svgHandMade
	'xlink': xlinkServer
	'extra-attribute': extraAttribute
	'removed-receiver': removedReceiver
	'self-text-same': selfText
	'self-text-other': selfText
}

# Runs the run `id` with its element and a new element for a client render.
# It collects the errors of the page until 50 ms after the run, and then
# removes both elements. Later commits must not render the root of the run
# with the state of another run.
def review id
	# The test spec asks for a commit at the end of each group of tests. That
	# commit renders the scheduled roots at the next frame. It must come
	# before the adoption, not while a part of the adoption waits.
	await imba.commit!
	resetReview!
	let app = global.document.getElementById("review-{id}")
	let fresh = global.document.createElement('div')
	global.document.body.appendChild(fresh)
	let errors = trapErrors!
	let res = {}
	try
		await RUNS[id](app,fresh,res)
	finally
		stopCounting!
		await wait(50)
		app.remove!
		fresh.remove!
		await imba.commit!
		res.errors = errors.stop!
	return res

const results = {}
def result id
	results[id] ||= review(id)

describe "a root that the server wrote two times, when the first is adopted" do
	test "the adoption does not throw, makes no node and has no repair" do
		let r = await result('two-roots')
		eq r.adoptError, undefined
		eq r.created, 0
		eq r.kinds, []

	test "each root keeps its own server nodes" do
		let r = await result('two-roots')
		eq r.firstKeepsItsB, yes
		eq r.secondKeepsItsB, yes
		eq r.secondUnchanged, yes
		eq [r.bInFirst,r.bInSecond], [1,1]

	test "the run has no error" do
		let r = await result('two-roots')
		eq r.errors, []

describe "a global hook" do
	test "after the adoption, the content of the hook is in the body" do
		let r = await result('global')
		eq r.adopted, ['body']

	test "a client render of the same tag adds its own copy to the body" do
		let r = await result('global')
		eq r.afterClientRender, ['body','body']

	test "the run has no error" do
		let r = await result('global')
		eq r.errors, []

describe "an error in a render that waits for a later task" do
	test "the adoption does not throw" do
		let r = await result('throw')
		eq r.adoptError, undefined

	test "the component whose render threw does not render or mount, and the next component renders and mounts" do
		let r = await result('throw')
		eq r.rendered, [no,yes]
		eq r.mounted, [no,yes]

	test "the error goes to the page" do
		let r = await result('throw')
		eq r.errors.length, 1
		assert r.errors[0].includes('boom')

describe "inline fragments next to each other" do
	test "the adoption makes no node and has no repair" do
		let r = await result('fragments')
		eq r.created, 0
		eq r.kinds, []

	test "after a new child in the first fragment, the page equals a client render" do
		let r = await result('fragments')
		eq r.adopted, r.expected

	test "the run has no error" do
		let r = await result('fragments')
		eq r.errors, []

describe "keyed fragments in a slot" do
	test "the adoption makes no node and has no repair" do
		let r = await result('slot-fragments')
		eq r.created, 0
		eq r.kinds, []

	test "the page equals a client render" do
		let r = await result('slot-fragments')
		eq r.adopted, r.expected

	test "the run has no error" do
		let r = await result('slot-fragments')
		eq r.errors, []

describe "the content of an svg from src" do
	test "with the server HTML, the adoption keeps the svg content and has no repair" do
		let r = await result('svg-server')
		eq r.svg, '<path d="M0 0"></path>'
		eq r.sameNodes, yes
		eq r.created, 0
		eq r.innerHTMLWrites, 0
		eq r.hashLeft, no
		eq r.kinds, []

	test "with the same content and no hash, the browser writes its content and reports it" do
		let r = await result('svg-same')
		eq r.svg, '<path d="M0 0"></path>'
		eq r.kinds, ['html']

	test "with other content, the browser writes its content and reports it" do
		let r = await result('svg-other')
		eq r.svg, '<path d="M0 0"></path>'
		eq r.kinds, ['html']

	test "the runs have no error" do
		eq (await result('svg-server')).errors, []
		eq (await result('svg-same')).errors, []
		eq (await result('svg-other')).errors, []

describe "an svg attribute with the prefix xlink" do
	test "the adoption keeps the element and its attribute, with no attribute write and no report" do
		let r = await result('xlink')
		eq r.sameUse, yes
		eq r.href, '#shape'
		eq r.writes, []
		eq r.kinds, []

	test "the run has no error" do
		let r = await result('xlink')
		eq r.errors, []

describe "a server attribute that the template does not set" do
	test "the attribute is in the server HTML" do
		eq document.getElementById('review-extra-attribute').dataset.changed, 'yes'

	test "the adoption keeps the button, and the attribute stays with no report" do
		let r = await result('extra-attribute')
		eq r.sameButton, yes
		eq r.disabled, yes
		eq r.kinds, []

	test "the run has no error" do
		let r = await result('extra-attribute')
		eq r.errors, []

describe "a slot receiver that waits for a later task, and that a render removes" do
	test "when adopt returns, the receiver waits for a later task" do
		let r = await result('removed-receiver')
		eq r.receiverRenderedAtReturn, no
		eq r.doneAtReturn, no

	test "the adoption ends, and the page has an empty comment in the place of the receiver" do
		let r = await result('removed-receiver')
		eq r.dom, '<!---->'
		eq r.kinds, []

	test "the run has no error" do
		let r = await result('removed-receiver')
		eq r.errors, []

describe "the static text of self" do
	test "with the same server text, the adoption keeps the text node, with no write and no report" do
		let r = await result('self-text-same')
		eq r.sameTextNode, yes
		eq r.textContentWrites, 0
		eq r.created, 0
		eq r.kinds, []
		eq r.text, 'hello'

	test "with other server text, the adoption repairs the text and reports it" do
		let r = await result('self-text-other')
		eq r.text, 'hello'
		eq r.created, 0
		eq r.kinds, ['text']

	test "the runs have no error" do
		eq (await result('self-text-same')).errors, []
		eq (await result('self-text-other')).errors, []
