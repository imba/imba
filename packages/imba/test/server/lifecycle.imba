# Checks which lifecycle hooks of a component run in a server render.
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

let calls = []

tag hook-probe
	prop label = ''

	def setup
		calls.push('setup')

	def mount
		calls.push('mount')

	def rendered
		calls.push('rendered')

	def render
		calls.push('render')
		<self> label

check "a server render calls render, and not rendered or mount" do
	calls = []
	let html = String(<div> <hook-probe label='a'>)
	assert.equal html, '<div><hook-probe class="_ssr_">a</hook-probe></div>'
	assert.deepEqual calls, ['setup','render']

check "a second render on the server does not call rendered" do
	let el = <hook-probe label='a'>
	calls = []
	el.label = 'b'
	el.commit!
	assert.equal String(el), '<hook-probe class="_ssr_">b</hook-probe>'
	assert.deepEqual calls, ['render']

process.exit(1) if failed
