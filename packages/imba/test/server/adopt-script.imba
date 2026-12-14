# Checks `adoptScript` of the server DOM (src/imba/dom/taps.imba): the code of
# the click recorder that a server writes into a page.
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

# Runs the code `code` with a window and a document that record the listeners
# that the code adds. Returns the window.
def run code, win = {}
	let doc = {listeners: [], addEventListener: do(type) doc.listeners.push(type)}
	win.document = doc
	new Function('window','document',code)(win,doc)
	return win

check "adoptScript gives code that a script element can hold" do
	let code = imba.adoptScript(keep: '</script><!--<a data-x>')
	assert.equal code.indexOf('</'), -1, code
	assert.equal code.indexOf('<!--'), -1, code
	new Function('window','document',code)

check "the code makes the list imba.taps and listens for clicks and keys on the document" do
	let win = run(imba.adoptScript!)
	assert.ok Array.isArray(win.imba.taps)
	assert.equal win.imba.taps.length, 0
	assert.deepEqual win.imba.taps.roots, []
	assert.deepEqual win.document.listeners, ['click','keydown']

check "the code keeps the imba object of the page" do
	let page = {adopt: 1}
	let win = run(imba.adoptScript!,{imba: page})
	assert.equal win.imba, page
	assert.ok Array.isArray(page.taps)

check "a second recorder on the page adds no listeners and keeps the list" do
	let win = run(imba.adoptScript!)
	let list = win.imba.taps
	let doc = win.document
	new Function('window','document',imba.adoptScript!)(win,doc)
	assert.equal win.imba.taps, list
	assert.deepEqual doc.listeners, ['click','keydown']

check "the code gets the selector keep as a string" do
	let code = imba.adoptScript(keep: 'a[data-in-place]')
	assert.ok code.endsWith('(document,"a[data-in-place]")'), code

process.exit(1) if failed
