# A child that is an object but not a node gives its text, as an element
# child does.

tag fragment-child
	prop value

	<self>
		<>
			<i> "x"
			value

tag slot-host
	<self>
		<slot>

tag slot-child
	prop value

	<self>
		<slot-host> value

test "an object child of a fragment gives its text" do
	imba.mount let el = <fragment-child value={toString: do 'one'}>
	eq el.innerHTML, '<i>x</i>one<!--slot-->'
	el.value = {toString: do 'two'}
	el.render!
	eq el.innerHTML, '<i>x</i>two<!--slot-->'
	el.value = ['a','b']
	el.render!
	eq el.innerHTML, '<i>x</i>a,b<!--slot-->'

test "an object in a slot gives its text" do
	imba.mount let el = <slot-child value={toString: do 'obj'}>
	eq el.innerHTML, '<slot-host>obj<!--slot--></slot-host>'
