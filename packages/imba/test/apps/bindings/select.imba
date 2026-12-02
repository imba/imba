# The value of a select selects the option that has the value, also when the
# options come after the value in the template.
# test/server/select-value.imba checks the same templates in the server DOM.

const objects = [{name: 'a'},{name: 'b'},{name: 'c'}]

# The selected index, then the selectedness of each option, as in "1 [010]".
def state select
	"{select.selectedIndex} [{Array.from(select.options).map(do(option) option.selected ? 1 : 0).join('')}]"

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

let el = imba.mount(<value-select>)
let missing = imba.mount(<value-select pick='z'>)

test 'the value of a select selects the option that has the value' do
	eq [el.$loop,el.$fixed,el.$many,el.$rich].map(state).join(' '), '1 [010] 1 [010] 0 [101] 1 [010]'

test 'a render that adds an option and sets the value to it selects the option' do
	el.items = ['a','b','c','d']
	el.pick = 'd'
	el.render!
	eq state(el.$loop), '3 [0001]'

test 'a value that no option has keeps the selection' do
	eq state(missing.$fixed), '0 [100]'
	missing.pick = 'c'
	missing.render!
	eq state(missing.$fixed), '2 [001]'
	missing.pick = 'y'
	missing.render!
	eq state(missing.$fixed), '2 [001]'
