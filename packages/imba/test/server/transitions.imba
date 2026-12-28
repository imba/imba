# Checks an element with `ease` in a server render
# (src/imba/dom/transitions.imba): the element inserts and removes at once,
# with the classes that it has in the browser at the end of its transition.
# The transition hooks do not run, because a server render has no transition.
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

def classes el
	el.className.split(' ').filter(do $1)

tag ease-panel
	def transition-in-init transition
		calls.push('in-init')
	def transition-in transition
		calls.push('in')
	def transition-in-end transition
		calls.push('in-end')
	def transition-out transition
		calls.push('out')
	def transition-out-end transition
		calls.push('out-end')

tag ease-box
	prop show = yes
	<self>
		if show
			<ease-panel.panel ease> 'panel'
		<p> 'end'

check "an element with ease inserts and removes at once" do
	let el = <ease-box>
	let shown = String(el)
	assert.equal el.children.map(do $1.localName).join(' '), 'ease-panel p'
	assert.deepEqual classes(el.children[0]), ['panel','_ease_']
	el.show = no
	el.render!
	assert.equal el.children.map(do $1.localName).join(' '), 'p'
	el.show = yes
	el.render!
	assert.equal String(el), shown
	assert.deepEqual calls, []

process.exit(1) if failed
