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

check "classList holds the class names that className set" do
	let el = <div>
	el.className = 'a b'
	assert.ok el.classList.contains('b')
	el.classList.add('c')
	el.classList.remove('a')
	assert.equal el.className, 'b c'
	assert.equal String(el), '<div class="b c"></div>'

tag cls-field
	def build
		#cls = new Set(['field'])
	<self.box> "ok"

check "a tag can have a field named #cls" do
	let el = <cls-field>
	assert.equal String(el), '<cls-field class="_ssr_ box">ok</cls-field>'
	assert.ok el.#cls isa Set, String(el.#cls)

check "elements without attributes share one empty object until an attribute is set" do
	let a = <div>
	let b = <span>
	assert.equal a.attributes, b.attributes
	a.setAttribute('title','x')
	b.removeAttribute('title')
	assert.notEqual a.attributes, b.attributes
	assert.equal b.getAttribute('title'), undefined
	b.dataset.id = '7'
	assert.equal String(a), '<div title="x"></div>'
	assert.equal String(b), '<span data-id="7"></span>'
	assert.equal String(<p>), '<p></p>'

check "hashString gives the 32-bit FNV-1a hash in base 36" do
	assert.equal hashString(''), (0x811c9dc5).toString(36)
	assert.equal hashString('foobar'), (0xbf9cf968).toString(36)

check "content from innerHTML gets its hash when the page can be adopted" do
	let html = '<b>bold</b> text'
	assert.equal String(<div.md innerHTML=html>), '<div class="md"><b>bold</b> text</div>'
	assert.equal imba.writeHTML(<div.md innerHTML=html>, adoptable: yes).html, "<div class=\"md\" data-ssr-h=\"{hashString(html)}\"><b>bold</b> text</div>"
	assert.equal imba.writeHTML(<div.md innerHTML=''>, adoptable: yes).html, '<div class="md"></div>'

process.exit(1) if failed
