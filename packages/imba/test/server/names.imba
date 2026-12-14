# Checks the class names, the tag names and the custom properties that the
# server HTML writer collects for the page CSS (writeHTML and renderStream in
# src/imba/dom/core.imba).
# Run via `npm run test-server` (also part of CI).
import assert from 'node:assert'
import {writeHTML,renderStream} from '../../src/imba/dom/core'

let failed = 0

def check name, cb
	try
		await cb!
		console.log "ok - {name}"
	catch e
		failed++
		console.error "not ok - {name}"
		console.error "    {e.message}"

tag names-icon
	<self.icon> "i"

tag names-card
	<self.card .open=yes>
		<h1.title.big> "Hi"
		<names-icon.small>
		<p.title> "again"

tag names-page
	<self.page>
		for n in [1,2,3]
			<names-card>
		<footer.end> "end"

# HTML as a markdown renderer gives it, with a script and a comment
const MARKUP = '<p class="md-p\tmd-wide"><names-tip class=tip>x</names-tip></p><script>let s = "<b class=\'in-script\'>"</script><!-- <i class="in-comment"> --><em class=\'last\'>y</em>'
const SCRIPT = 'document.body.innerHTML = "<b class=in-script></b>"'
# HTML with a style attribute, and var() in text and in a script
const STYLED = '<p style="color:var(--md-ink)">var(--in-text)</p><script>let s = "<i style=\'color:var(--in-script)\'>"</script>'

const quick = do Promise.resolve!

def sorted list
	list.slice(0).sort!

def main
	await check "writeHTML gives the HTML of String(node), and each class name and each tag name with a dash one time" do
		let page = writeHTML(<names-card>)
		assert.equal page.html, String(<names-card>)
		assert.deepEqual page.names.tags, ['names-card','names-icon']
		# `_ssr_` marks the root of each component that the server renders
		assert.deepEqual sorted(page.names.classes), ['_ssr_','big','card','icon','open','small','title']

	await check "the names include the elements of an innerHTML value, but not the text of its scripts and comments" do
		let page = writeHTML(<div.box innerHTML=MARKUP>)
		assert.deepEqual sorted(page.names.classes), ['box','last','md-p','md-wide','tip']
		assert.deepEqual page.names.tags, ['names-tip']

	await check "the innerHTML value of a script element adds no names" do
		let page = writeHTML(<script innerHTML=SCRIPT>)
		assert.deepEqual page.names, {classes: [], tags: [], vars: []}

	await check "the names include each custom property that a style attribute uses in var(), also from an innerHTML value" do
		let p = <p style="color: var(--ink)"> "var(--in-text)"
		p.style.setProperty('border-color','var(--from-code)')
		let el = <div style="margin: var( --gap , var(--gap-wide)); --set: 1px">
			p
			<section innerHTML=STYLED>
		assert.deepEqual writeHTML(el).names.vars, ['--gap','--gap-wide','--ink','--from-code','--md-ink']

	await check "renderStream gives the names of all its slices" do
		let res = await renderStream((do <names-page>), (do yes), budget: 0, pause: quick)
		assert.ok res.slices > 1, "one slice"
		assert.deepEqual res.names.tags, ['names-page','names-card','names-icon']
		assert.deepEqual sorted(res.names.classes), ['_ssr_','big','card','end','icon','open','page','small','title']

	await check "the names come in the order of their first use, so that equal HTML gives equal names" do
		assert.deepEqual writeHTML(<names-card>).names.classes, ['_ssr_','card','open','title','big','small','icon']
		let res = await renderStream((do <names-page>), (do yes), budget: 0, pause: quick)
		assert.deepEqual res.names, writeHTML(<names-page>).names

	process.exit(1) if failed

main!
