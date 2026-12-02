# Checks how a template sets the value of a select (src/compiler/nodes.mjs and
# src/imba/dom/bind.imba): the select selects the option that has the value,
# also when the options come after the value in the template.
# test/apps/bindings/select.imba checks the same templates in Chromium.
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

# The selected index, then the selectedness of each option, as in "1 [010]".
def state select
	"{select.selectedIndex} [{select.options.map(do(option) option.selected ? 1 : 0).join('')}]"

const objects = [{name: 'a'},{name: 'b'},{name: 'c'}]

tag value-select
	prop pick = 'b'
	prop picks = ['a','c']
	prop items = ['a','b','c']
	prop object = objects[1]
	<self>
		<select$loop value=pick>
			for item in items
				<option value=item> item
		<select$fixed value=pick>
			<option value='a'> 'A'
			<option value='b'> 'B'
			<option value='c'> 'C'
		<select$many multiple=yes value=picks>
			for item in items
				<option value=item> item
		<select$rich value=object>
			for item in objects
				<option value=item> item.name

check "the value of a select selects the option that has the value" do
	let el = <value-select>
	assert.equal [el.$loop,el.$fixed,el.$many,el.$rich].map(state).join(' '), '1 [010] 1 [010] 0 [101] 1 [010]'
	assert.equal String(el.$fixed), '<select class="$fixed"><option value="a">A</option><option value="b" selected="">B</option><option value="c">C</option></select>'

check "a render that adds an option and sets the value to it selects the option" do
	let el = <value-select>
	el.items = ['a','b','c','d']
	el.pick = 'd'
	el.render!
	assert.equal state(el.$loop), '3 [0001]'

check "a value that no option has keeps the selection" do
	let el = <value-select pick='z'>
	assert.equal state(el.$fixed), '0 [100]'
	el.pick = 'c'
	el.render!
	assert.equal state(el.$fixed), '2 [001]'
	el.pick = 'y'
	el.render!
	assert.equal state(el.$fixed), '2 [001]'

process.exit(1) if failed
