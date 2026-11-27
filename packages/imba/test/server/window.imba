# Checks the window of the server DOM (src/imba/dom/core.imba). Code that Imba
# compiles for node reads `window` from it. Run via `npm run test-server` (also part of CI).
import assert from 'node:assert'
import * as dom from '../../src/imba/dom/core'

let failed = 0

def check name, cb
	try
		await cb!
		console.log "ok - {name}"
	catch e
		failed++
		console.error "not ok - {name}"
		console.error "    {e.message}"

# At the top level of a file, `window` is the `window` export of the module
# imba. In a function, it is the `window` field of the object at
# `globalThis[Symbol.for('#imba')]`.
const topWindow = window

def windowInFunction
	window

tag win-page
	<self> <p> window.location.pathname

def main
	await check "window is the window of the server DOM, at the top level and in a function" do
		assert.ok topWindow isa dom.Window
		assert.equal windowInFunction!, topWindow
		assert.equal globalThis[Symbol.for('#imba')], global.imba

	await check "window.document and window.location are those of the current render" do
		let seen = null
		let doc = dom.Document.create(location: 'http://example.com/a/b?c=1') do
			seen = {document: window.document, path: window.location.pathname, html: String(<win-page>)}
		assert.equal seen.document, doc
		assert.equal seen.path, '/a/b'
		assert.equal seen.html, '<win-page class="_ssr_"><p>/a/b</p></win-page>'

	await check "outside a render, window.document is the default document" do
		assert.equal window.document, dom.document
		assert.equal window.location.href, 'http://localhost/'

	process.exit(1) if failed

main!
