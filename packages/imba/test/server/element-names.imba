# Checks that the nodes of the server DOM (src/imba/dom/core.imba) give the
# names of the browser DOM: nodeName, tagName and localName.
# Run via `npm run test-server` (also part of CI).
import assert from 'node:assert'

let failed = 0

def check name, cb
	try
		cb!
		console.log "ok - {name}"
	catch e
		failed++
		console.error "not ok - {name}"
		console.error "    {e.message}"

def names node
	[node.nodeName, node.tagName, node.localName]

tag names-row
	<self> 'x'

tag names-link < a
	<self> 'y'

check "an HTML element gives its name in uppercase, and its local name in lowercase" do
	assert.deepEqual names(<div>), ['DIV','DIV','div']
	assert.deepEqual names(<input>), ['INPUT','INPUT','input']
	assert.deepEqual names(<names-row>), ['NAMES-ROW','NAMES-ROW','names-row']
	assert.deepEqual names(document.createDocumentFragment!), ['#document-fragment',undefined,undefined]
	assert.strictEqual document.createDocumentFragment!.namespaceURI, undefined
	assert.deepEqual names(document.createTextNode('t')), ['#text',undefined,undefined]

check "a component that extends a native element has the names of that element" do
	let el = <names-link>
	assert.deepEqual names(el), ['A','A','a']
	assert.equal String(el), "<a is='names-link' class=\"_ssr_\">y</a>"

check "an SVG element keeps the case of its name" do
	assert.deepEqual names(<svg>), ['svg','svg','svg']
	let el = document.createElementNS('http://www.w3.org/2000/svg','foreignObject')
	assert.deepEqual names(el), ['foreignObject','foreignObject','foreignObject']
	assert.equal String(el), '<foreignObject></foreignObject>'

check "a child of foreignObject is an HTML element, as in the HTML parser" do
	let html = 'http://www.w3.org/1999/xhtml'
	let svg = 'http://www.w3.org/2000/svg'
	let show = yes
	let el = <svg>
		<foreignObject>
			<div title='t'> <input>
			if show
				<p> 'p'
			<names-row>
			<svg> <circle>
	let [div,p,row,inner] = el.firstChild.children
	assert.deepEqual names(div), ['DIV','DIV','div']
	assert.deepEqual [div.namespaceURI,p.namespaceURI,row.namespaceURI], [html,html,html]
	assert.deepEqual [inner.namespaceURI,inner.firstChild.namespaceURI], [svg,svg]
	assert.equal String(el.firstChild), '<foreignObject><div title="t"><input></div><p>p</p><names-row class="_ssr_">x</names-row><svg><circle></circle></svg></foreignObject>'

check "the HTML has the local names, and the text of script and style stays raw" do
	assert.equal String(<script> 'a<b && c'), '<script>a<b && c</script>'
	assert.equal String(<style> 'a>b{}'), '<style>a>b{}</style>'
	assert.equal String(<p> 'a<b'), '<p>a&lt;b</p>'
	let script = <script> 'a<b'
	assert.equal script.innerHTML, 'a<b'

check "a link with route-to gets its href, as in the browser" do
	assert.equal String(<a route-to='/about'> 'About'), '<a href="/about">About</a>'
	assert.equal String(<names-link route-to='/x'>), "<a is='names-link' class=\"_ssr_\" href=\"/x\">y</a>"

check "a bound field gets its value, and a bound checkbox or radio button its checked state" do
	let state = {name: 'Ada', agree: yes, choice: 'on', size: 'm', tags: ['b']}
	let form = <form>
		<input.name bind=state.name>
		<input.agree type='checkbox' bind=state.agree>
		# a radio button with no value attribute has the value "on"
		<input.choice type='radio' bind=state.choice>
		<input.size type='radio' value='s' bind=state.size>
		<input.tag type='checkbox' value='b' bind=state.tags>
	assert.equal String(form), '<form><input class="name" value="Ada"><input class="agree" type="checkbox" checked=""><input class="choice" type="radio" checked=""><input class="size" type="radio" value="s"><input class="tag" type="checkbox" value="b" checked=""></form>'

process.exit(1) if failed
