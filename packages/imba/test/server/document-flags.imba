# Checks the flags of the server document (src/imba/dom/core.imba): they are
# the flags of an html element, as in the browser.
# Run via `npm run test-server` (also part of CI).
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

def main
	await check "add, toggle and remove change the flags of the document" do
		let flags = dom.document.flags
		flags.add('debug-x')
		flags.toggle('debug-y')
		assert.equal flags.contains('debug-x'), yes
		assert.equal flags.contains('debug-y'), yes
		flags.remove('debug-x')
		flags.toggle('debug-y')
		assert.equal flags.contains('debug-x'), no
		assert.equal flags.contains('debug-y'), no

	await check "incr and decr keep a flag until the last decr" do
		let flags = dom.document.flags
		flags.incr('busy')
		flags.incr('busy')
		flags.decr('busy')
		assert.equal flags.contains('busy'), yes
		flags.decr('busy')
		assert.equal flags.contains('busy'), no

	await check "sync writes the flags again" do
		let flags = dom.document.flags
		flags.add('synced')
		flags.sync!
		assert.equal flags.contains('synced'), yes
		flags.remove('synced')

	await check "the document of each render has its own flags" do
		let seen = null
		dom.Document.create(location: 'http://example.com/') do
			window.document.flags.add('in-render')
			seen = window.document.flags.contains('in-render')
		assert.equal seen, yes
		assert.equal dom.document.flags.contains('in-render'), no

	process.exit(1) if failed

main!
