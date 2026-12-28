# Checks the classes of customized built-in tags (`tag x < img`; getSuperTagType
# in src/imba/dom/core.imba) on the server: each tag gets the class of its
# native element, also after a tag that extends an element with the interface
# HTMLElement, the parent interface of HTMLImageElement and HTMLDivElement.
# test/apps/rendering/builtin-tags.imba checks the same tags in Chromium.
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

tag builtin-section < section
	<self> "section"

tag builtin-image < img
	<self src='/u.png' alt='Ada'>

tag builtin-box < div
	<self> "box"

check "a customized built-in tag gets the class of its native element" do
	let section = <builtin-section>
	let img = <builtin-image>
	let box = <builtin-box>
	assert.equal section.nodeName, 'SECTION'
	assert.ok img isa HTMLImageElement
	assert.ok box isa HTMLDivElement
	assert.ok !(section isa HTMLDivElement)

check "the HTML of a customized built-in tag has the attributes of its native element" do
	let img = <builtin-image>
	assert.equal img.getAttribute('src'), '/u.png'
	assert.equal img.getAttribute('alt'), 'Ada'
	assert.equal String(img), "<img is='builtin-image' class=\"_ssr_\" src=\"/u.png\" alt=\"Ada\">"

process.exit(1) if failed
