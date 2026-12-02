# Checks the select and option elements of the server DOM
# (src/imba/dom/core.imba): the list of options, the selectedness of each
# option, and the `selected` attributes in the HTML that the server writes.
# Each expected state is the result of Chromium for the same steps.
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

def ids list
	Array.from(list).map do(el) el.id

# Gives the element with the id `id` in the tree of `el`, or null.
def byId el, id
	for child in el.children
		return child if child.id == id
		let found = byId(child,id)
		return found if found
	return null

# Makes an element in the order of the HTML parser: the element gets its
# attributes before it is inserted. A string child becomes a text node.
def make name, attrs, ...children
	let el = document.createElement(name)
	for own key,value of attrs
		el.setAttribute(key,value)
	for child in children
		el.appendChild(child isa 'string' ? document.createTextNode(child) : child)
	return el

def opt text, attrs = {}
	make('option',attrs,text)

# The selected index, then the selectedness of each option, as in "1 [010]".
def state select
	"{select.selectedIndex} [{select.options.map(do(option) option.selected ? 1 : 0).join('')}]"

# Gives the ids of the options that have the `selected` attribute in the HTML of `el`.
def marked el
	let found = []
	for match in Array.from(String(el).matchAll(/<option([^>]*)>/g))
		let id = match[1].match(/\sid\="([^"]*)"/)
		found.push(id[1]) if id and match[1].includes(' selected=""')
	return found

tag select-binding
	prop pick = 'b'
	prop picks = ['a','c']
	<self>
		<select bind=pick>
			<option#one-a value='a'> 'A'
			<option#one-b value='b'> 'B'
		<select multiple=yes bind=picks>
			<option#many-a value='a'> 'A'
			<option#many-b value='b'> 'B'
			<option#many-c value='c'> 'C'

check "the list of options has the options of the select in tree order" do
	let select = <select>
		<option#a> 'a'
		<optgroup>
			<option#b> 'b'
			<div>
				<option#c> 'c'
			<optgroup>
				<option#in-optgroup> 'x'
		<div>
			<option#d> 'd'
			<span>
				<option#e> 'e'
		<datalist>
			<option#in-datalist> 'x'
		<option#f>
			'f'
			<option#in-option> 'x'
		<select>
			<option#in-select> 'x'
		<button>
			<option#g> 'g'
		<legend>
			<option#h> 'h'
	assert.deepEqual ids(select.options), ['a','b','c','d','e','f','g','h']
	assert.equal select.length, 8
	assert.deepEqual select.options.map(do(option) option.index), [0,1,2,3,4,5,6,7]
	for id in ['in-optgroup','in-datalist','in-option','in-select']
		assert.equal byId(select,id).index, 0
	assert.equal select.type, 'select-one'
	let multiple = <select multiple=yes>
	assert.equal multiple.type, 'select-multiple'

check "the first option that is not disabled is selected when no option has the selected attribute" do
	assert.equal state(make('select',{},opt('a'),opt('b'))), '0 [10]'
	assert.equal state(make('select',{},opt('a',disabled: ''),opt('b'))), '1 [01]'
	assert.equal state(make('select',{},make('optgroup',{disabled: ''},opt('a')),opt('b'))), '1 [01]'
	assert.equal state(make('select',{},opt('a',disabled: ''),opt('b',disabled: ''))), '-1 [00]'
	assert.equal state(make('select',{size: '1'},opt('a'),opt('b'))), '0 [10]'
	assert.equal state(make('select',{size: '0'},opt('a'),opt('b'))), '0 [10]'
	assert.equal state(make('select',{size: '3'},opt('a'),opt('b'))), '-1 [00]'
	assert.equal state(make('select',{multiple: ''},opt('a'),opt('b'))), '-1 [00]'
	assert.equal state(make('select',{multiple: '',size: '1'},opt('a'),opt('b'))), '-1 [00]'

check "an option is disabled when the closest optgroup above it is disabled" do
	# The first option that is not disabled becomes selected.
	let group = make('optgroup',{disabled: ''},make('div',{},make('span',{},opt('a'))))
	assert.equal state(make('select',{},group,opt('b'))), '1 [01]'
	# The search stops at the select.
	let select = make('select',{})
	make('optgroup',{disabled: ''},select)
	select.appendChild(opt('a'))
	select.appendChild(opt('b'))
	assert.equal state(select), '0 [10]'

check "an option that becomes disabled after its insertion stays selected" do
	# Imba inserts an element before it sets the attributes of the element.
	let select = <select>
		<option#pick disabled=yes value=''> 'Pick one'
		<option#a value='a'> 'A'
	assert.equal state(select), '0 [10]'
	assert.deepEqual marked(select), ['pick']

check "the last option with the selected attribute is selected" do
	assert.equal state(make('select',{},opt('a'),opt('b',selected: ''),opt('c',selected: ''))), '2 [001]'
	assert.equal state(make('select',{},opt('a'),opt('b',disabled: '',selected: ''))), '1 [01]'
	assert.equal state(make('select',{multiple: ''},opt('a'),opt('b',selected: ''),opt('c',selected: ''))), '1 [011]'

check "a change of the selected attribute changes the selection until code sets the selectedness" do
	let select = make('select',{},opt('a'),opt('b',selected: ''))
	select.options[1].removeAttribute('selected')
	assert.equal state(select), '0 [10]'
	select = make('select',{},opt('a'),opt('b'),opt('c'))
	select.options[2].setAttribute('selected','')
	select.options[1].setAttribute('selected','')
	assert.equal state(select), '1 [010]'
	select = make('select',{},opt('a'),opt('b'))
	select.options[1].defaultSelected = yes
	assert.equal state(select), '1 [01]'
	assert.ok select.options[1].hasAttribute('selected')
	assert.equal select.options[1].defaultSelected, yes
	select = make('select',{},opt('a'),opt('b'))
	select.options[1].selected = yes
	select.options[0].setAttribute('selected','')
	assert.equal state(select), '0 [10]'
	select = make('select',{},opt('a',selected: ''),opt('b'))
	select.options[1].selected = yes
	select.options[0].setAttribute('selected','')
	assert.equal state(select), '1 [01]'
	select = make('select',{},opt('a'),opt('b'))
	select.options[1].selected = yes
	select.options[1].setAttribute('selected','')
	select.options[1].removeAttribute('selected')
	assert.equal state(select), '1 [01]'
	select = make('select',{multiple: ''},opt('a',selected: ''),opt('b',selected: ''))
	select.options[0].removeAttribute('selected')
	assert.equal state(select), '1 [01]'
	select = make('select',{size: '3'},opt('a'),opt('b',selected: ''))
	select.options[1].removeAttribute('selected')
	assert.equal state(select), '-1 [00]'
	let lone = document.createElement('option')
	lone.selected = no
	lone.setAttribute('selected','')
	select = make('select',{},opt('a'),lone)
	assert.equal state(select), '0 [10]'

check "the selected property selects the option and runs the rules of the select" do
	let select = make('select',{},opt('a'),opt('b',selected: ''),opt('c'))
	select.options[2].selected = yes
	assert.equal state(select), '2 [001]'
	assert.ok select.options[1].hasAttribute('selected')
	select = make('select',{},opt('a'),opt('b'))
	select.selectedIndex = 1
	select.options[1].selected = no
	assert.equal state(select), '0 [10]'
	select = make('select',{},opt('a',disabled: ''),opt('b'))
	select.options[1].selected = no
	assert.equal state(select), '1 [01]'
	select = make('select',{size: '3'},opt('a'),opt('b'))
	select.options[1].selected = yes
	select.options[1].selected = no
	assert.equal state(select), '-1 [00]'
	select = make('select',{multiple: ''},opt('a',selected: ''),opt('b'))
	select.options[1].selected = yes
	assert.equal state(select), '0 [11]'
	let lone = document.createElement('option')
	lone.selected = yes
	assert.equal lone.selected, yes
	assert.equal lone.hasAttribute('selected'), no

check "a change that keeps the selectedness of an option does not select the default option" do
	let select = make('select',{},opt('a'),opt('b',selected: ''),opt('c'))
	select.value = 'nomatch'
	select.options[1].removeAttribute('selected')
	assert.equal state(select), '-1 [000]'
	select = make('select',{},opt('a'),opt('b'))
	select.value = 'nomatch'
	select.options[1].selected = no
	assert.equal state(select), '-1 [00]'

check "value selects the first option with the value, and selectedIndex selects the option at the index" do
	let select = make('select',{},opt('A',value: 'a'),opt('B',value: 'b'),opt('C',value: 'c',selected: ''))
	select.value = 'b'
	assert.equal state(select), '1 [010]'
	assert.equal select.value, 'b'
	select = make('select',{},opt('A',value: 'a'),opt('B',value: 'b'))
	select.value = 'A'
	assert.equal state(select), '-1 [00]'
	assert.equal select.value, ''
	select.appendChild(document.createElement('option'))
	assert.equal state(select), '0 [100]'
	select = make('select',{},opt('1',value: '1'),opt('2',value: '2'))
	select.value = 2
	assert.equal state(select), '1 [01]'
	select = make('select',{},opt('a'),opt(' b '))
	select.value = 'b'
	assert.equal state(select), '1 [01]'
	select = make('select',{},opt('x',value: 'a'),opt('y',value: 'a'),opt('z'))
	select.selectedIndex = 2
	select.value = 'a'
	assert.equal state(select), '0 [100]'
	select = make('select',{},opt('a'),opt('b'),opt('c'))
	select.selectedIndex = '1'
	assert.equal state(select), '1 [010]'
	select.selectedIndex = 2.7
	assert.equal state(select), '2 [001]'
	select.selectedIndex = 7
	assert.equal state(select), '-1 [000]'
	select.selectedIndex = -1
	assert.equal state(select), '-1 [000]'
	select = make('select',{multiple: ''},opt('A',value: 'a',selected: ''),opt('B',value: 'b',selected: ''))
	assert.equal select.value, 'a'
	select.selectedIndex = 1
	assert.equal state(select), '1 [01]'
	select = make('select',{multiple: ''},opt('A',value: 'a',selected: ''),opt('B',value: 'b'))
	select.value = 'b'
	assert.equal state(select), '1 [01]'
	select = make('select',{size: '3'},opt('a'))
	assert.equal select.value, ''
	select = make('select',{},opt('a'),opt('b'))
	select.selectedIndex = 1
	select.options[1].setAttribute('selected','')
	select.options[1].removeAttribute('selected')
	assert.equal state(select), '1 [01]'
	select = make('select',{},opt('a',value: 'a'),opt('b',value: 'b'))
	select.value = 'b'
	select.options[1].setAttribute('selected','')
	select.options[1].removeAttribute('selected')
	assert.equal state(select), '1 [01]'

check "an insertion or a removal of options runs the rules of the select" do
	let first = make('select',{},opt('a'),opt('b',selected: ''))
	let second = make('select',{},opt('x'),opt('y'))
	second.appendChild(first.options[1])
	assert.equal state(first), '0 [1]'
	assert.equal state(second), '2 [001]'
	let select = make('select',{},opt('a'),opt('b',selected: ''))
	let option = document.createElement('option')
	option.selected = yes
	select.insertBefore(option,select.firstChild)
	assert.equal state(select), '0 [100]'
	select = make('select',{},opt('a'),opt('b',selected: ''))
	select.insertBefore(opt('n',selected: ''),select.firstChild)
	assert.equal state(select), '0 [100]'
	select = make('select',{},opt('a',selected: ''))
	select.appendChild(make('optgroup',{},opt('b',selected: '')))
	assert.equal state(select), '1 [01]'
	select = make('select',{},opt('a'),opt('b'))
	select.appendChild(make('div',{},opt('x',selected: ''),opt('y',selected: '')))
	assert.equal state(select), '3 [0001]'
	select = make('select',{},opt('a'),opt('z',selected: ''))
	select.insertBefore(make('div',{},opt('x',selected: '')),select.firstChild)
	assert.equal state(select), '0 [100]'
	select = make('select',{},opt('a'),opt('b',selected: ''),opt('c'))
	select.removeChild(select.options[1])
	assert.equal state(select), '0 [10]'
	select = make('select',{},opt('a'),opt('b',selected: ''))
	select.textContent = ''
	select.appendChild(opt('c'))
	select.appendChild(opt('d'))
	assert.equal state(select), '0 [10]'
	let group = make('optgroup',{},opt('b',selected: ''))
	select = make('select',{},opt('a'),group)
	group.textContent = ''
	assert.equal state(select), '0 [1]'
	select = make('select',{},opt('a'),opt('b',selected: ''))
	select.replaceChild(document.createElement('option'),select.options[1])
	assert.equal state(select), '0 [10]'
	select = make('select',{},opt('a'),opt('b',selected: ''))
	select.replaceChild(document.createTextNode('t'),select.options[1])
	assert.equal state(select), '0 [1]'
	select = make('select',{},opt('a'),opt('b'))
	option = document.createElement('option')
	option.selected = yes
	select.replaceChild(option,select.options[0])
	assert.equal state(select), '0 [10]'
	assert.equal select.options[0], option
	select = make('select',{},opt('a'),opt('b',selected: ''))
	option = document.createElement('option')
	option.selected = yes
	select.replaceChild(option,select.options[0])
	assert.equal state(select), '0 [10]'
	let other = document.createElement('option')
	other.selected = yes
	other.selected = no
	select = make('select',{},opt('a'),other)
	assert.equal state(select), '0 [10]'

check "with no option selected, an insertion or a removal of options selects the default option" do
	let select = make('select',{},opt('a'),opt('b'),opt('c'))
	select.value = 'nomatch'
	select.removeChild(select.options[2])
	assert.equal state(select), '0 [10]'
	select = make('select',{},opt('a'),opt('b'))
	select.value = 'nomatch'
	select.appendChild(make('div',{},opt('x')))
	assert.equal state(select), '0 [100]'
	let group = make('optgroup',{},opt('b'))
	select = make('select',{},opt('a'),group)
	select.value = 'nomatch'
	group.appendChild(document.createElement('option'))
	assert.equal state(select), '0 [100]'
	select = make('select',{},opt('a'),opt('b'))
	select.value = 'nomatch'
	select.replaceChild(document.createElement('option'),select.options[1])
	assert.equal state(select), '0 [10]'
	select = make('select',{},opt('a'),opt('b'))
	select.selectedIndex = -1
	select.removeChild(select.options[1])
	assert.equal state(select), '0 [1]'
	select = make('select',{},opt('a'),opt('b'))
	select.value = 'nomatch'
	select.appendChild(document.createElement('span'))
	select.appendChild(document.createTextNode('t'))
	select.options[0].textContent = 'q'
	select.options[0].appendChild(document.createElement('option'))
	assert.equal state(select), '-1 [00]'
	let list = make('datalist',{})
	select = make('select',{},opt('a'),list)
	select.value = 'nomatch'
	list.appendChild(document.createElement('option'))
	assert.equal state(select), '-1 [0]'

# Each select in the two checks below has no selected option before the change.
def unselected ...children
	let select = make('select',{},opt('a'),opt('b'),...children)
	select.selectedIndex = -1
	return select

check "a change of children that moves no option does not change the selection" do
	let select = unselected!
	select.appendChild(make('div',{},make('span',{})))
	assert.equal state(select), '-1 [00]'
	select = unselected!
	select.insertBefore(make('div',{},make('span',{})),select.firstChild)
	assert.equal state(select), '-1 [00]'
	let box = make('div',{},make('span',{},'s'))
	select = unselected(box)
	select.removeChild(box)
	assert.equal state(select), '-1 [00]'
	box = make('div',{},make('span',{},'s'))
	select = unselected(box)
	select.replaceChild(make('p',{}),box)
	assert.equal state(select), '-1 [00]'
	select = unselected!
	let fragment = document.createDocumentFragment!
	fragment.appendChild(make('div',{},make('b',{})))
	select.appendChild(fragment)
	assert.equal state(select), '-1 [00]'

check "an inserted subtree runs the rules of the select only when it has options" do
	let select = unselected!
	select.appendChild(make('div',{},make('div',{},opt('m'))))
	assert.equal state(select), '0 [100]'
	let outer = make('div',{},make('div',{}))
	outer.firstChild.appendChild(opt('m'))
	select = unselected!
	select.appendChild(outer)
	assert.equal state(select), '0 [100]'
	outer = make('div',{},make('div',{},opt('m')))
	outer.firstChild.removeChild(outer.firstChild.firstChild)
	select = unselected!
	select.appendChild(outer)
	assert.equal state(select), '-1 [00]'
	let empty = [
		do(div) div.removeChild(div.firstChild)
		do(div) div.textContent = ''
		do(div) div.innerHTML = ''
		do(div) div.replaceChild(make('span',{}),div.firstChild)
		do(div) make('p',{}).appendChild(div.firstChild)
	]
	for change in empty
		let div = make('div',{},opt('m'))
		change(div)
		select = unselected!
		select.appendChild(div)
		assert.equal state(select), '-1 [00]'

check "a change of multiple or of the display size runs the rules of the select" do
	let select = make('select',{multiple: ''},opt('a',disabled: ''),opt('b'))
	select.removeAttribute('multiple')
	assert.equal state(select), '1 [01]'
	select = make('select',{multiple: ''},opt('a'),opt('b',selected: ''),opt('c',selected: ''))
	select.removeAttribute('multiple')
	assert.equal state(select), '1 [010]'
	select = make('select',{multiple: ''},opt('a',selected: ''),opt('b',selected: ''))
	select.multiple = no
	assert.equal state(select), '0 [10]'
	select = make('select',{},opt('a'),opt('b',selected: ''))
	select.setAttribute('multiple','')
	assert.equal state(select), '1 [01]'
	select = make('select',{multiple: ''},opt('a',selected: ''),opt('b',selected: ''))
	select.setAttribute('multiple','x')
	assert.equal state(select), '0 [11]'
	select = make('select',{size: '3'},opt('a'),opt('b'))
	select.setAttribute('size','2')
	assert.equal state(select), '-1 [00]'
	select.removeAttribute('size')
	assert.equal state(select), '0 [10]'
	select = make('select',{size: '3'},opt('a'),opt('b'))
	select.setAttribute('size','x')
	assert.equal state(select), '0 [10]'
	select = make('select',{size: '3'},opt('a'),opt('b'))
	select.size = 1
	assert.equal state(select), '0 [10]'
	select = make('select',{},opt('a'),opt('b'))
	select.selectedIndex = 1
	select.setAttribute('size','4')
	assert.equal state(select), '1 [01]'
	select = make('select',{},opt('a'),opt('b'))
	select.value = 'nomatch'
	select.setAttribute('size','')
	assert.equal state(select), '-1 [00]'
	select.setAttribute('size','1')
	assert.equal state(select), '0 [10]'

check "text, value and label of an option" do
	let select = make('select',{},
		opt(' Three \n  x\t'),
		opt(' y ',label: 'L'),
		opt(' z ',value: ''),
		make('option',{},'a',make('script',{},'s'),'b'),
		make('option',{},make('b',{},' bold '),'t'),
		opt(' x  \v y '),
		opt('e',label: ''),
		opt('f',label: ' ')
	)
	assert.deepEqual select.options.map(do(option) [option.text,option.value,option.label]), [
		['Three x','Three x','Three x']
		['y','y','L']
		['z','','z']
		['ab','ab','ab']
		['bold t','bold t','bold t']
		[' x  \v y ',' x  \v y ',' x  \v y ']
		['e','e','']
		['f','f',' ']
	]
	let option = document.createElement('option')
	option.text = ' new '
	assert.equal option.textContent, ' new '
	assert.equal option.text, 'new'
	option.value = 5
	assert.equal option.getAttribute('value'), '5'
	option.label = 'L'
	assert.equal option.getAttribute('label'), 'L'
	let none = null
	assert.equal String(<option label=none> 'x'), '<option>x</option>'
	option = document.createElement('option')
	option.textContent = ' lone '
	assert.deepEqual [option.index,option.selected,option.value,option.text,option.label], [0,no,'lone','lone','lone']
	let list = make('datalist',{},opt('a'),opt('b'))
	assert.deepEqual list.children.map(do(item) [item.index,item.selected]), [[0,no],[0,no]]

check "selectedOptions and selected give the selected options" do
	let select = make('select',{multiple: ''},opt('a',selected: ''),opt('b'),opt('c',selected: ''))
	assert.deepEqual select.selectedOptions.map(do(option) option.text), ['a','c']
	assert.deepEqual make('select',{},opt('a'),opt('b')).selectedOptions.map(do(option) option.text), ['a']
	assert.equal make('select',{size: '3'},opt('a')).selectedOptions.length, 0
	let tree = <div>
		<select>
			<option#x> 'a'
			<option#y> 'b'
		<select>
			<optgroup disabled=yes>
				<option#z> 'c'
	assert.deepEqual ids(tree.children.flatMap(do(item) item.selectedOptions)), ['x']
	assert.equal make('div',{},opt('a',selected: '')).firstChild.selected, yes
	assert.equal make('datalist',{},opt('a',selected: '')).firstChild.selected, yes

check "the HTML has the selected attributes that make the HTML parser select the same options" do
	assert.deepEqual marked(make('select',{},opt('a',id: 'a'),opt('b',id: 'b'))), []
	let select = make('select',{},opt('a',id: 'a'),opt('b',id: 'b'))
	select.selectedIndex = 1
	assert.deepEqual marked(select), ['b']
	select = make('select',{},opt('a',id: 'a',selected: ''),opt('b',id: 'b'),opt('c',id: 'c',selected: ''))
	select.options[1].selected = yes
	assert.deepEqual marked(select), ['a','b']
	assert.ok select.options[2].hasAttribute('selected')
	select = make('select',{},opt('a',id: 'a',selected: ''),opt('b',id: 'b',selected: ''))
	assert.deepEqual marked(select), ['a','b']
	select = make('select',{multiple: ''},opt('a',id: 'a',selected: ''),opt('b',id: 'b'),opt('c',id: 'c'))
	select.options[0].selected = no
	select.options[2].selected = yes
	assert.deepEqual marked(select), ['c']
	select = make('select',{size: '3'},opt('a',id: 'a',selected: ''),opt('b',id: 'b'))
	select.selectedIndex = -1
	assert.deepEqual marked(select), []
	select = make('select',{size: '3'},opt('a',id: 'a'),opt('b',id: 'b'))
	select.selectedIndex = 0
	assert.deepEqual marked(select), ['a']
	let option = opt('x',id: 'x')
	option.selected = yes
	assert.deepEqual marked(make('div',{},option)), ['x']
	assert.equal String(make('select',{},opt('a',id: 'a',selected: ''))), '<select><option id="a" selected="">a</option></select>'

check "a select with bind has the selected attribute on the options of the bound value" do
	let el = <select-binding>
	assert.deepEqual marked(el), ['one-b','many-a','many-c']

process.exit(1) if failed
