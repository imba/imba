# Checks the children that are objects but not nodes in the server DOM
# (src/imba/dom/core.imba): each gives its text, as in the browser.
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

tag element-child
	prop value

	<self>
		<b> value

tag fragment-child
	prop value

	<self>
		<>
			<i> "x"
			value

tag slot-host
	<self>
		<slot>

tag slot-child
	prop value

	<self>
		<slot-host> value

check "an object child of an element gives its text" do
	assert.equal String(<element-child value={toString: do 'obj'}>), '<element-child class="_ssr_"><b>obj</b></element-child>'
	assert.equal String(<element-child value=['a','b']>), '<element-child class="_ssr_"><b>a,b</b></element-child>'

check "a new render with another object changes the text node" do
	let el = <element-child value={toString: do 'one'}>
	let text = el.firstChild.firstChild
	el.value = {toString: do 'two'}
	el.render!
	assert.equal String(el), '<element-child class="_ssr_"><b>two</b></element-child>'
	assert.equal el.firstChild.firstChild, text

check "an object child of a fragment gives its text" do
	assert.equal String(<fragment-child value={toString: do 'obj'}>), '<fragment-child class="_ssr_"><i>x</i>obj<!--slot--></fragment-child>'

check "an object in a slot gives its text" do
	assert.equal String(<slot-child value={toString: do 'obj'}>), '<slot-child class="_ssr_"><slot-host class="_ssr_">obj<!--slot--></slot-host></slot-child>'

process.exit(1) if failed
