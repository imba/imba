# Items of a loop body that are not tags, such as texts and values.

let items = []

tag text-items
	<self>
		for item in items
			"t-{item}"

tag value-items
	<self>
		for item in items
			item

tag branch-items
	<self>
		for item in items
			if item == 'a'
				"A"
			else
				<b> item

tag keyed-items
	<self>
		for item in items
			<b key=item> item
			"after {item}"

def make item
	<i> item

tag call-items
	<self>
		for item in items
			make(item)

tag inner-items
	<self>
		<p> "before"
		for item in items
			"x{item}"
		<p> "after"

test "a text in a loop gives one text node for each item" do
	items = ['a','b']
	imba.mount let el = <text-items>
	eq el.innerHTML, 't-at-b'
	eq el.childNodes.length, 2
	assert el.childNodes[0] isa Text

test "a new render keeps the text node of each item and writes only changed texts" do
	items = ['a','b']
	imba.mount let el = <text-items>
	let first = el.childNodes[0]
	let observer = new MutationObserver(do yes)
	observer.observe(el, subtree: yes, characterData: yes, childList: yes)
	el.render!
	eq observer.takeRecords!.length, 0
	items = ['b','a','c']
	el.render!
	eq el.innerHTML, 't-bt-at-c'
	eq el.childNodes[0], first
	items = ['a']
	el.render!
	eq el.innerHTML, 't-a'
	eq el.childNodes.length, 1
	observer.disconnect!

test "a value in a loop follows the rules of an element child" do
	items = ['a', null, 1, {toString: do 'obj'}]
	imba.mount let el = <value-items>
	eq el.innerHTML, 'a<!---->1obj'
	assert el.childNodes[1] isa Comment
	items = [null, 'x']
	el.render!
	eq el.innerHTML, '<!---->x'

test "a text in a branch of a loop shows for its items" do
	items = ['a','b','a']
	imba.mount let el = <branch-items>
	eq el.innerHTML, 'A<b>b</b>A'
	items = ['b','a']
	el.render!
	eq el.innerHTML, '<b>b</b>A'

test "a text after a keyed tag in a loop follows its tag" do
	items = ['a','b']
	imba.mount let el = <keyed-items>
	eq el.innerHTML, '<b>a</b>after a<b>b</b>after b'
	let b = el.children[1]
	items = ['b','a','c']
	el.render!
	eq el.innerHTML, '<b>b</b>after b<b>a</b>after a<b>c</b>after c'
	eq el.children[0], b

test "a call in a loop keeps the tags that it makes for each item" do
	items = ['a','b']
	imba.mount let el = <call-items>
	eq el.innerHTML, '<i>a</i><i>b</i>'
	let [a, b] = el.children
	assert a != b
	items = ['b','a']
	el.render!
	eq el.innerHTML, '<i>b</i><i>a</i>'
	eq el.children[0], a
	eq el.children[1], b

test "a text loop between elements keeps its place" do
	items = ['a','b']
	imba.mount let el = <inner-items>
	eq el.innerHTML, '<p>before</p>xaxb<!--map--><p>after</p>'
	items = []
	el.render!
	eq el.innerHTML, '<p>before</p><!--map--><p>after</p>'
	items = ['c']
	el.render!
	eq el.innerHTML, '<p>before</p>xc<!--map--><p>after</p>'
