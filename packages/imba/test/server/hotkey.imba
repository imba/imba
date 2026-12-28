# Checks `@hotkey` in a server render (src/compiler/nodes.mjs and
# src/imba/events/hotkey.node.imba): the element gets the `data-hotkey`
# attribute that it has in the browser, with the combos of all its hotkey
# handlers. A render that changes a combo changes the attribute.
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

tag hotkey-box
	prop key = 'mod+s'
	<self>
		<button @hotkey(key)=(do yes) @hotkey('esc|mod+k')=(do yes)> 'save'

check "@hotkey writes data-hotkey" do
	let el = <hotkey-box>
	assert.equal el.children[0].getAttribute('data-hotkey'), 'mod+s esc mod+k'
	el.key = 'mod+e'
	el.render!
	assert.equal el.children[0].getAttribute('data-hotkey'), 'mod+e esc mod+k'

process.exit(1) if failed
