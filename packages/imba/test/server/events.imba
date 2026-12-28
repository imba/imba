# Checks the handlers of `@selection`, `@resize`, `@mutate` and `@touch` in
# a server render (src/imba/events/): a handler sets up no listener and no
# observer of the browser, because the server DOM sends no events.
# A server bundle can hold these modules also when the compiler does not add
# them, for example after `import * as imba from 'imba'`.
# Run via `npm run test-server` (also part of CI).
import assert from 'node:assert'
import {use_events_selection,use_events_resize,use_events_mutate,use_events_touch} from 'imba'

use_events_selection!
use_events_resize!
use_events_mutate!
use_events_touch!

let failed = 0

def check name, cb
	try
		cb!
		console.log "ok - {name}"
	catch e
		failed++
		console.error "not ok - {name}"
		console.error "    {e.message}"

tag event-box
	<self>
		<input @selection=(do yes)>
		<div @resize=(do yes)> 'r'
		<div @mutate.subtree=(do yes)> 'm'

tag touch-box
	<self>
		<div @touch=(do yes)> 't'

check "a handler of an event sets up nothing of the browser" do
	let warnings = []
	let warn = console.warn
	console.warn = do(...args) warnings.push(args.join(' '))
	let el
	try
		el = <event-box>
	finally
		console.warn = warn
	assert.equal el.children.map(do $1.localName).join(' '), 'input div div'
	assert.deepEqual warnings, []
	assert.equal global.imbaResizeObserver, undefined

# Node 20 has no navigator.
check "a handler of @touch reads no navigator" do
	let navigator = Object.getOwnPropertyDescriptor(globalThis,'navigator')
	Object.defineProperty(globalThis,'navigator',value: undefined, configurable: yes, writable: yes)
	try
		let el = <touch-box>
		assert.equal el.children.map(do $1.localName).join(' '), 'div'
	finally
		if navigator
			Object.defineProperty(globalThis,'navigator',navigator)
		else
			delete globalThis.navigator

process.exit(1) if failed
