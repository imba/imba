# Checks how the server DOM (src/imba/dom/core.imba) converts values to text, as
# the browser does (WebIDL). `textContent` and `nodeValue` give an empty text for
# null and undefined. `data`, `innerText` and `innerHTML` give an empty text for
# null and "undefined" for undefined. `createTextNode` and `createComment` give
# the text of each value. Run via `npm run test-server` (also part of CI).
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

check "textContent and nodeValue give an empty text for null and undefined" do
	let text = new Text('x')
	text.textContent = null
	assert.equal text.data, ''
	text = new Text('x')
	text.nodeValue = undefined
	assert.equal text.data, ''
	let comment = document.createComment('x')
	comment.nodeValue = undefined
	assert.equal comment.data, ''
	comment = document.createComment('x')
	comment.textContent = undefined
	assert.equal comment.data, ''
	let el = <div> 'x'
	el.textContent = undefined
	assert.equal String(el), '<div></div>'

check "data, innerText and innerHTML give an empty text for null and 'undefined' for undefined" do
	let text = new Text('x')
	text.data = undefined
	assert.equal text.data, 'undefined'
	text.data = null
	assert.equal text.data, ''
	let comment = document.createComment('x')
	comment.data = undefined
	assert.equal comment.data, 'undefined'
	let el = <div> 'x'
	el.innerText = undefined
	assert.equal String(el), '<div>undefined</div>'
	el.innerText = null
	assert.equal String(el), '<div></div>'
	el.innerHTML = undefined
	assert.equal String(el), '<div>undefined</div>'
	el.innerHTML = null
	assert.equal String(el), '<div></div>'

check "createTextNode, createComment and the constructors give the text of each value" do
	assert.equal document.createTextNode(undefined).data, 'undefined'
	assert.equal document.createTextNode(null).data, 'null'
	assert.equal document.createComment(undefined).data, 'undefined'
	assert.equal document.createComment(null).data, 'null'
	assert.equal new Text().data, ''
	assert.equal new Text(null).data, 'null'
	assert.equal new Comment().data, ''

check "a number gives its text as a string" do
	let text = new Text('x')
	text.textContent = 5
	assert.strictEqual text.textContent, '5'
	let el = <div>
	el.innerHTML = 0
	assert.equal String(el), '<div>0</div>'

process.exit(1) if failed
