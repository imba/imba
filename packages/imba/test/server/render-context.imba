# Checks that a server render leaves no current render context behind.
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

tag ctx-page
	prop items = []

	def render
		<self> <ul> for item in items
			if item
				<li> item

def page items
	<ctx-page items=items>

check "a page with a branch in a loop renders completely each time" do
	assert.equal String(page(['a','b'])), '<ctx-page class="_ssr_"><ul><li>a</li><li>b</li></ul></ctx-page>'
	assert.equal String(page(['c'])), '<ctx-page class="_ssr_"><ul><li>c</li></ul></ctx-page>'
	assert.equal String(page(['d'])), '<ctx-page class="_ssr_"><ul><li>d</li></ul></ctx-page>'

process.exit(1) if failed
