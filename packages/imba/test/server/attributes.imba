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

check "a style property with a JavaScript name renders with its CSS name" do
	let el = <div>
	el.style.backgroundImage = 'url(a.png)'
	el.style.webkitLineClamp = '2'
	el.style.cssFloat = 'left'
	el.style.setProperty('--size','4px')
	assert.equal String(el), '<div style="background-image: url(a.png);-webkit-line-clamp: 2;float: left;--size: 4px"></div>'

check "classList.remove removes the class name" do
	let el = <div.a.b.c>
	el.classList.remove('b')
	assert.equal String(el), '<div class="a c"></div>'

process.exit(1) if failed
