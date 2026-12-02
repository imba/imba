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

check "the HTML has the local names, and the text of script and style stays raw" do
	assert.equal String(<script> 'a<b && c'), '<script>a<b && c</script>'
	assert.equal String(<style> 'a>b{}'), '<style>a>b{}</style>'
	assert.equal String(<p> 'a<b'), '<p>a&lt;b</p>'
	let script = <script> 'a<b'
	assert.equal script.innerHTML, 'a<b'

check "a link with route-to gets its href, as in the browser" do
	assert.equal String(<a route-to='/about'> 'About'), '<a href="/about">About</a>'
	assert.equal String(<names-link route-to='/x'>), "<a is='names-link' class=\"_ssr_\" href=\"/x\">y</a>"

process.exit(1) if failed
