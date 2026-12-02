# Checks the server render in slices (renderStream in src/imba/dom/core.imba).
# Run via `npm run test-server` (also part of CI).
import assert from 'node:assert'
import {renderStream,writeHTML,document,serverSlice} from '../../src/imba/dom/core'

let failed = 0

def check name, cb
	try
		await cb!
		console.log "ok - {name}"
	catch e
		failed++
		console.error "not ok - {name}"
		console.error "    {e.message}"

tag stream-card
	<self>
		<header> <slot name="head"> "head"
		<div.body> <slot> "body"

tag stream-row
	prop n
	<self>
		<stream-card>
			<b slot="head"> "row {n}"
			"text {n}"
			"more"

tag stream-page
	<self>
		<h1> "Page"
		<stream-card> <p> "first"
		for n in [1,2,3]
			<stream-row n=n>
		"end"

tag stream-inner
	<self> <b> "inner"

tag stream-copy
	<self>
		<div.copy innerHTML=String(<stream-inner>)>

tag stream-inner-copy
	def render
		let inner = <stream-inner>
		<self> <div.copy innerHTML=inner.innerHTML>

# Sets innerHTML to the HTML of a paragraph with two texts.
tag stream-text-copy
	def render
		let value = 'b'
		let text = <p>
			"a"
			value
		<self> <div.copy innerHTML=String(text)>

# A component before the slot: the render in slices stops in the element.
tag stream-box
	<self>
		<p> <stream-inner>
		<slot>

tag stream-error
	def render
		throw new Error('render failed')

# A tag that writes its server HTML in its own #writeHTML method.
tag stream-writer
	message = 'not rendered'
	def render
		message = 'rendered'
		<self> message
	def #writeHTML out, parentName
		out.html += "<p>{message}</p>"

const quick = do Promise.resolve!

# Renders in slices of 0 ms: each component renders in a slice of its own.
def stream create, write = null, adoptable = no
	let chunks = []
	write ||= do(chunk) chunks.push(chunk)
	await renderStream(create, write, budget: 0, pause: quick, adoptable: adoptable)
	chunks

# Resolves after a timer, like a socket that is full for a moment.
def drain state
	new Promise do(resolve)
		global.setTimeout(&,1) do
			state.pending = no
			resolve!

def main
	await check "a render in slices writes the HTML of a render at once, with the adoption numbers in document order" do
		let once = writeHTML(<stream-page>, adoptable: yes).html
		let chunks = await stream((do <stream-page>), null, yes)
		assert.ok chunks.length > 4, "{chunks.length} chunks"
		assert.equal chunks.join(''), once
		let ids = once.match(/data-ssr="\d+"/g).map(do(m) m.slice(10,-1))
		assert.deepEqual ids, ['1','2','3','4']

	await check "the adoption marks of a render in slices stay in its slices" do
		let between = null
		let pause = do
			between ??= String(<stream-page>)
			Promise.resolve!
		let chunks = []
		await renderStream((do <stream-page>), (do(chunk) chunks.push(chunk)), budget: 0, pause: pause, adoptable: yes)
		assert.ok chunks.join('').indexOf(' data-ssr="') > 0
		assert.equal between.indexOf('data-ssr'), -1, between
		let after = String(<stream-page>)
		assert.equal after.indexOf('data-ssr'), -1, after

	await check "a String call in a render or in write of an adoptable render in slices gives no adoption marks" do
		let once = writeHTML(<stream-text-copy>, adoptable: yes).html
		assert.ok once.indexOf('<p>ab</p>') > 0, once
		let chunks = []
		let inWrite = null
		let write = do(chunk)
			inWrite ??= String(<stream-text-copy>)
			chunks.push(chunk)
		await stream((do <stream-text-copy>), write, yes)
		assert.equal chunks.join(''), once
		assert.equal inWrite, String(<stream-text-copy>)

	await check "a String call of the tree between two slices keeps the slot starts of the render in slices" do
		let sample = <stream-box> <b> "slot"
		let once = writeHTML(sample, adoptable: yes).html
		assert.ok once.indexOf('<!--[1--><b>slot</b>') > 0, once
		let root = null
		let chunks = []
		let read = no
		let pause = do
			if chunks.length and !read
				read = yes
				String(root)
			Promise.resolve!
		let create = do root = <stream-box> <b> "slot"
		await renderStream(create, (do(chunk) chunks.push(chunk)), budget: 0, pause: pause, adoptable: yes)
		assert.ok read
		assert.equal chunks.join(''), once

	await check "renderStream and writeHTML give the same HTML for a Text node" do
		let text = document.createTextNode('A & B')
		let chunks = await stream(do text)
		assert.equal chunks.join(''), 'A &amp; B'
		assert.equal writeHTML(text).html, 'A &amp; B'

	await check "a render in slices waits for the promise that write returns" do
		let once = String(<stream-page>)
		let chunks = []
		let state = {pending: no, overlaps: 0}
		let write = do(chunk)
			state.overlaps++ if state.pending
			state.pending = yes
			chunks.push(chunk)
			drain(state)
		await stream((do <stream-page>), write)
		assert.ok chunks.length > 4, "{chunks.length} chunks"
		assert.equal state.overlaps, 0
		assert.equal chunks.join(''), once

	await check "a render in slices lets other work run after a late slice when write returns a fulfilled promise" do
		let ran = no
		global.setImmediate do ran = yes
		let chunks = []
		let write = do(chunk)
			chunks.push(chunk)
			Promise.resolve!
		# the root is not a component, so each slice gives write some HTML
		await renderStream((do <main> <stream-page>), write, budget: 0)
		assert.ok ran
		assert.equal chunks.join(''), String(<main> <stream-page>)

	await check "a String call in a render during a slice writes the rendered component" do
		let once = String(<stream-copy>)
		assert.ok once.indexOf('<b>inner</b>') > 0, once
		let chunks = await stream(do <stream-copy>)
		assert.equal chunks.join(''), once

	await check "the innerHTML of a new component in a render during a slice has the rendered content" do
		let once = String(<stream-inner-copy>)
		assert.ok once.indexOf('<b>inner</b>') > 0, once
		let chunks = await stream(do <stream-inner-copy>)
		assert.equal chunks.join(''), once

	await check "a deferred component with its own #writeHTML writes after its render" do
		let once = String(<div> <stream-writer>)
		assert.equal once, '<div><p>rendered</p></div>'
		let chunks = await stream(do <div> <stream-writer>)
		assert.equal chunks.join(''), once

	await check "a render in slices that starts in create of another one keeps the deferred components of that one" do
		let once = String(<div> <stream-inner>)
		let second = null
		let create = do
			let page = <div> <stream-inner>
			second = renderStream((do <p> "second"), (do(chunk) chunk), budget: 100)
			page
		let chunks = await stream(create)
		await second
		assert.equal chunks.join(''), once

	await check "a render in slices that throws in a deferred render keeps no component as the current one" do
		await assert.rejects(stream(do <div> <stream-error>), /render failed/)
		assert.equal serverSlice.current, null
		assert.equal serverSlice.active, no

	await check "renderStream does not render an html element" do
		await assert.rejects(stream(do <html> <body> "x"), /renderStream does not support an <html> element/)

	process.exit(1) if failed

main!
