test 'attributes without value' do
	let el = <button disabled>
	ok el.hasAttribute('disabled')

tag A
	attr someattr
	attr preattr = 'hello'

test 'attr declaration' do
	let el = <A someattr=1>
	ok el.hasAttribute('someattr')

test 'attr default' do
	let el = <A>
	eq el.getAttribute('preattr'), 'hello'

test 'attr default override' do
	let el = <A preattr='world'>
	eq el.getAttribute('preattr'), 'world'

test 'dataset' do
	let el = <div data-one='a'>
	eq el.dataset.one, 'a'

test 'dataset 2' do
	let el = <div data-one-more='a'>
	eq el.dataset.oneMore, 'a'

test 'contenteditable' do
	let el = <div contenteditable="true">
	eq el.contentEditable, 'true'
	eq el.getAttribute('contenteditable'), 'true'

	let el2 = <div contentEditable="true">
	eq el2.contentEditable, 'true'

	let el3 = <div contenteditable="plaintext-only">
	eq el3.contentEditable, 'plaintext-only'

	let el4 = <div contenteditable=true>
	eq el4.contentEditable, 'true'

	let el5 = <div contenteditable=false>
	eq el5.contentEditable, 'false'

test 'spellcheck' do
	let el = <div spellcheck=false>
	eq el.spellcheck, false
	eq el.getAttribute('spellcheck'), 'false'

	let el2 = <div spellcheck="false">
	eq el2.spellcheck, false

	let el3 = <div spellCheck=false>
	eq el3.spellcheck, false

	let el4 = <div spellcheck=true>
	eq el4.spellcheck, true

	let el5 = <div spellcheck="true">
	eq el5.spellcheck, true

test 'a name of the attribute table sets its content attribute' do
	let cell = <td colspan=2>
	eq cell.getAttribute('colspan'), '2'
	let input = <input readonly=yes>
	assert input.hasAttribute('readonly')
	let meta = <meta property='og:title'>
	eq meta.getAttribute('property'), 'og:title'

test 'async=no stops the async state that a new script has with no attribute' do
	let el = <script async=no>
	eq el.async, no
	let on = <script async>
	eq on.getAttribute('async'), ''

test 'a keyword attribute keeps a string' do
	let el = <div translate='no'>
	eq el.translate, false

test 'null removes an attribute of the table' do
	let none = null
	let el = <a href=none title=none>
	eq el.hasAttribute('href'), no
	eq el.hasAttribute('title'), no

test 'class= adds class names as flags do' do
	let name = 'c'
	let el = <div.a class="b">
	eq el.className, 'a b'
	let el2 = <div.a class=name>
	assert el2.classList.contains('a')
	assert el2.classList.contains('c')

test 'class= splits a literal at ASCII whitespace only' do
	# the space in the literal is U+00A0, which is not ASCII whitespace
	let el = <div class='one two'>
	eq el.classList.length, 1
	eq el.className, 'one' + String.fromCharCode(160) + 'two'

extend tag element
	set badge value
		setAttribute('data-badge',value)

test 'a name outside the attribute table sets a property and writes no attribute' do
	let el = <div badge='new' tally=2>
	eq el.tally, 2
	eq el.hasAttribute('tally'), no
	eq el.getAttribute('data-badge'), 'new'

test 'a setter of a tag extension runs for a name of the attribute table' do
	extend tag td
		set abbr value
			setAttribute('data-abbr',value)
		set colSpan value
			setAttribute('data-span',value)
	let el = <td abbr='a' colSpan=2>
	eq el.getAttribute('data-abbr'), 'a'
	eq el.getAttribute('data-span'), '2'

test 'tabindex, spellCheck and contentEditable call the extension setter of their usual name' do
	extend tag textarea
		set tabIndex value
			setAttribute('data-tab',value)
		set spellcheck value
			setAttribute('data-spell',value)
		set contenteditable value
			setAttribute('data-edit',value)
	let el = <textarea tabindex=3 spellCheck=no contentEditable='true'>
	eq el.getAttribute('data-tab'), '3'
	eq el.getAttribute('data-spell'), 'false'
	eq el.getAttribute('data-edit'), 'true'

mixin Tipped
	set title value
		setAttribute('data-tip',value)

test 'a setter that a mixin of a tag extension adds runs for a name of the attribute table' do
	extend tag meter
		isa Tipped
	let el = <meter title='t'>
	eq el.getAttribute('data-tip'), 't'
	eq el.hasAttribute('title'), no

tag attr-probe
	tip = 'a'
	shown = yes

	<self>
		<div$box title=tip hidden=!shown spellcheck=shown>

# Puts a proxy in the prototype chain of `el` that adds to `keys` each key that a search of the prototypes reads.
def recordSearches el, keys
	let read = do(target,key)
		keys.push(key)
		Reflect.getOwnPropertyDescriptor(target,key)
	Object.setPrototypeOf(el,new Proxy(Object.getPrototypeOf(el),{getOwnPropertyDescriptor: read}))

test 'a changed attribute that no tag extension sets is written without a search of the prototypes' do
	let el = imba.mount <attr-probe>
	let keys = []
	recordSearches(el.$box,keys)
	el.tip = 'b'
	el.shown = no
	el.render!
	eq keys.join(','), ''
	eq el.$box.getAttribute('title'), 'b'
	eq el.$box.getAttribute('hidden'), ''
	eq el.$box.getAttribute('spellcheck'), 'false'

test 'xlink:href on an svg element is in the XLink namespace' do
	let svg = <svg> <use xlink:href='#a'>
	let use = svg.firstElementChild
	eq use.getAttributeNS('http://www.w3.org/1999/xlink','href'), '#a'
	eq use.outerHTML, '<use xlink:href="#a"></use>'
	let el = <div xlink:href='#b'>
	eq el.getAttribute('xlink:href'), '#b'

tag null-comp

tag null-paths
	value = 'v'

	<self>
		<div$div data-x=value style=value html:foo=value>
		<null-comp$comp data-x=value aria-label=value for=value>
		<svg> <circle$circle r=value xlink:href=value>

def nullPathsHave el, has
	for name in ['data-x','style','foo']
		eq el.$div.hasAttribute(name), has
	for name in ['data-x','aria-label','for']
		eq el.$comp.hasAttribute(name), has
	eq el.$circle.hasAttribute('r'), has
	eq el.$circle.hasAttributeNS('http://www.w3.org/1999/xlink','href'), has

test 'null and undefined remove the attribute that a template writes with set$, setns$ or setAttr$' do
	let el = imba.mount <null-paths>
	nullPathsHave(el,yes)
	el.value = null
	el.render!
	nullPathsHave(el,no)
	el.value = 'w'
	el.render!
	nullPathsHave(el,yes)
	el.value = undefined
	el.render!
	nullPathsHave(el,no)

tag title-setter
	set title value
		setAttribute('data-title',value)

tag dynamic-attrs
	link = 'a'
	rel = 'nofollow'
	target = '_blank'

	<self>
		<{link}.link rel=rel target=target>
		<{'td'}.cell colspan=2>
		<{'input'}.input list='l'>
		<{'div'}.plain translate='no' rel=rel>
		<{'title-setter'}.comp title=rel>

test 'a dynamic tag gives a name of the attribute table the rules of its element' do
	let el = imba.mount <dynamic-attrs>
	let link = el.querySelector('.link')
	eq link.getAttribute('rel'), 'nofollow'
	eq link.getAttribute('target'), '_blank'
	# The tag extension of td above has a setter `colSpan`. The name `colspan` still writes the attribute.
	eq el.querySelector('.cell').getAttribute('colspan'), '2'
	eq el.querySelector('.input').getAttribute('list'), 'l'
	# A div has no IDL property `rel`, so the name stays a property.
	let plain = el.querySelector('.plain')
	eq plain.getAttribute('translate'), 'no'
	eq plain.rel, 'nofollow'
	eq plain.hasAttribute('rel'), no
	# An element of a tag class gets the property, as on a static tag, so the setter of the class runs.
	let comp = el.querySelector('.comp')
	eq comp.getAttribute('data-title'), 'nofollow'
	eq comp.hasAttribute('title'), no
	el.rel = null
	el.target = undefined
	el.render!
	eq link.hasAttribute('rel'), no
	eq link.hasAttribute('target'), no

let optionalSetterCalls = []

extend tag element
	set optional-tip val,prev
		optionalSetterCalls.push(val)

test 'dynamic custom setters ignore initial undefined' do
	optionalSetterCalls = []
	let item = {}
	let el = <div optional-tip=item.tip>
	eq optionalSetterCalls.length, 0

	optionalSetterCalls = []
	let tipped = {tip: 'hello'}
	let el2 = <div optional-tip=tipped.tip>
	eq optionalSetterCalls.length, 1
	eq optionalSetterCalls[0], 'hello'
