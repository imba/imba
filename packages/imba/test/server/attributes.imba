# Checks the attributes that the server DOM (src/imba/dom/core.imba) writes.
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

check "a style attribute and inline styles make one style attribute" do
	let w = 10
	let html = String(<div style="color: red" [w:{w}px]>)
	assert.equal html.split(' style=').length, 2, html
	assert.ok html.indexOf('style="color: red; --') >= 0, html
	assert.ok html.indexOf(': 10px"') >= 0, html

check "classList.remove removes the class name" do
	let el = <div.a.b.c>
	el.classList.remove('b')
	assert.equal String(el), '<div class="a c"></div>'

process.exit(1) if failed
