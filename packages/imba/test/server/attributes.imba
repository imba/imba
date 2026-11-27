# Checks the attributes that the server DOM (src/imba/dom/core.imba) writes.
# Run via `npm run test-server` (also part of CI).
import assert from 'node:assert'
import {hashString} from '../../src/imba/dom/hash'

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

check "hashString gives the 32-bit FNV-1a hash in base 36" do
	assert.equal hashString(''), (0x811c9dc5).toString(36)
	assert.equal hashString('foobar'), (0xbf9cf968).toString(36)

check "content from innerHTML gets its hash when the page can be adopted" do
	let html = '<b>bold</b> text'
	assert.equal String(<div.md innerHTML=html>), '<div class="md"><b>bold</b> text</div>'
	global.imba.adoptable = yes
	try
		assert.equal String(<div.md innerHTML=html>), "<div class=\"md\" data-ssr-h=\"{hashString(html)}\"><b>bold</b> text</div>"
		assert.equal String(<div.md innerHTML=''>), '<div class="md"></div>'
	finally
		global.imba.adoptable = no

process.exit(1) if failed
