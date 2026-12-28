# Checks that the tree members of the server DOM (src/imba/dom/core.imba)
# give the results of the browser DOM.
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

def throws cb
	try
		cb!
		return 'ok'
	catch e
		return e.name

def three
	<div>
		<b> "one"
		" two "
		<i> <u> "three"

check "each node has the node type and the node name of the DOM standard" do
	let el = three!
	let text = el.childNodes[1]
	assert.equal el.nodeType, 1
	assert.equal text.nodeType, 3
	assert.equal text.nodeName, '#text'
	let comment = document.createComment('c')
	assert.equal comment.nodeType, 8
	assert.equal comment.nodeName, '#comment'
	let frag = document.createDocumentFragment!
	assert.equal frag.nodeType, 11
	assert.equal frag.nodeName, '#document-fragment'
	assert.equal document.nodeType, 9
	assert.equal Node.ELEMENT_NODE, 1
	assert.equal el.TEXT_NODE, 3
	assert.equal Node.DOCUMENT_FRAGMENT_NODE, 11

check "siblings, first and last children and the parent element come from the child nodes" do
	let el = three!
	let [b,text,i] = el.childNodes
	assert.equal b.nextSibling, text
	assert.equal text.previousSibling, b
	assert.strictEqual b.previousSibling, null
	assert.strictEqual i.nextSibling, null
	assert.equal b.nextElementSibling, i
	assert.equal i.previousElementSibling, b
	assert.equal text.nextElementSibling, i
	assert.equal el.firstChild, b
	assert.equal el.lastChild, i
	assert.strictEqual text.firstChild, null
	assert.equal b.parentElement, el
	assert.strictEqual el.parentElement, null
	assert.ok el.hasChildNodes!
	assert.ok !text.hasChildNodes!

check "contains is yes for the node and its descendants" do
	let el = three!
	let u = el.lastChild.firstChild
	assert.ok el.contains(el)
	assert.ok el.contains(u.firstChild)
	assert.ok !u.contains(el)
	assert.ok !el.contains(null)
	assert.equal u.getRootNode!, el

check "a node that is in no parent gives a parentNode of null" do
	assert.strictEqual three!.parentNode, null
	assert.strictEqual document.createTextNode('x').parentNode, null
	assert.strictEqual document.createComment('c').parentNode, null
	assert.strictEqual document.createDocumentFragment!.parentNode, null
	assert.strictEqual (<svg>).parentNode, null

check "a node whose root is not a document is not connected" do
	let el = three!
	let frag = document.createDocumentFragment!
	frag.appendChild(el)
	assert.strictEqual el.isConnected, no
	assert.strictEqual el.lastChild.firstChild.firstChild.isConnected, no
	assert.strictEqual frag.isConnected, no
	assert.strictEqual document.createTextNode('x').isConnected, no

check "children and childElementCount give the child elements only" do
	let el = three!
	assert.deepEqual el.children, [el.childNodes[0],el.childNodes[2]]
	assert.equal el.childElementCount, 2
	assert.equal el.childNodes[1].nextElementSibling.children.length, 1

check "append, prepend, before, after, replaceWith, remove and replaceChildren change the children" do
	let el = <p>
	el.append('b',<i> "c")
	assert.equal String(el), '<p>b<i>c</i></p>'
	el.prepend('a')
	assert.equal String(el), '<p>ab<i>c</i></p>'
	let i = el.lastChild
	i.before(<b> "x")
	i.after('d','e')
	assert.equal String(el), '<p>ab<b>x</b><i>c</i>de</p>'
	i.replaceWith(<u> "u")
	assert.strictEqual i.parentNode, null
	el.firstChild.remove!
	assert.equal String(el), '<p>b<b>x</b><u>u</u>de</p>'
	el.replaceChildren('z')
	assert.equal String(el), '<p>z</p>'
	assert.equal el.childNodes.length, 1

check "a node cannot go into itself or into its descendants, and the tree does not change" do
	let parent = <div>
	let child = <p>
	let old = <b>
	parent.appendChild(child)
	child.appendChild(old)
	assert.equal throws(do child.replaceChildren(parent)), 'HierarchyRequestError'
	assert.equal throws(do child.appendChild(parent)), 'HierarchyRequestError'
	assert.equal throws(do child.prepend(parent)), 'HierarchyRequestError'
	assert.equal throws(do old.before(parent)), 'HierarchyRequestError'
	assert.equal throws(do old.replaceWith(parent)), 'HierarchyRequestError'
	assert.equal throws(do parent.append(parent)), 'HierarchyRequestError'
	assert.strictEqual parent.parentElement, null
	assert.equal child.firstChild, old
	assert.equal old.getRootNode!, parent

check "replaceChild throws when the old node is not a child, and the tree does not change" do
	let target = <div>
	let frag = document.createDocumentFragment!
	frag.appendChild(<b>)
	assert.equal throws(do target.replaceChild(frag,<p>)), 'NotFoundError'
	assert.equal frag.childNodes.length, 1
	let other = <div>
	let moving = <i>
	other.appendChild(moving)
	assert.equal throws(do target.replaceChild(moving,<p>)), 'NotFoundError'
	assert.equal moving.parentNode, other
	assert.equal String(target), '<div></div>'

check "a fragment inserts its children and becomes empty" do
	let frag = document.createDocumentFragment!
	let one = <b> "1"
	let two = <i> "2"
	frag.append(one,two)
	let el = <div>
	el.appendChild(frag)
	assert.equal frag.childNodes.length, 0
	assert.equal el.childNodes.length, 2
	assert.equal el.firstChild.parentNode, el
	frag.append(<s> "0")
	el.insertBefore(frag,el.firstChild)
	frag.append(<u> "3")
	el.replaceChild(frag,el.lastChild)
	assert.equal String(el), '<div><s>0</s><b>1</b><u>3</u></div>'
	assert.equal el.childNodes.length, 3

tag clone-box
	def render
		<self> <i> "box"

tag clone-pic < img

check "cloneNode copies the node, and with deep also its descendants" do
	let el = <div#main.b title="t" data-k="v"> <span.s> "hi"
	el.appendChild(document.createComment('c'))
	let copy = el.cloneNode(yes)
	assert.equal String(copy), '<div id="main" class="b" title="t" data-k="v"><span class="s">hi</span><!--c--></div>'
	assert.notEqual copy.firstChild, el.firstChild
	assert.equal copy.firstChild.parentNode, copy
	assert.equal copy.firstChild.firstChild.data, 'hi'
	assert.strictEqual el.firstChild.cloneNode!.parentNode, null
	assert.equal el.cloneNode!.childNodes.length, 0
	copy.firstChild.textContent = 'changed'
	copy.setAttribute('title','u')
	copy.classList.add('c')
	assert.equal String(el), '<div id="main" class="b" title="t" data-k="v"><span class="s">hi</span><!--c--></div>'
	let text = document.createTextNode('t')
	assert.notEqual text.cloneNode!, text
	assert.equal text.cloneNode!.data, 't'
	let frag = document.createDocumentFragment!
	frag.append('a',<i> "b")
	assert.equal frag.cloneNode(yes).childNodes.length, 2
	assert.equal frag.cloneNode!.nodeType, 11

check "a copy keeps the attribute order, the style and the HTML of innerHTML" do
	let el = <div>
	el.setAttribute('title','t')
	el.className = 'c'
	el.setAttribute('lang','en')
	el.style.color = 'red'
	let copy = el.cloneNode!
	assert.deepEqual copy.getAttributeNames!, ['title','class','lang','style']
	assert.equal copy.style.color, 'red'
	el.style.color = 'blue'
	assert.equal copy.style.color, 'red'
	let p = <p>
	p.innerHTML = '<b>x</b>y'
	assert.equal p.cloneNode(yes).innerHTML, '<b>x</b>y'
	assert.equal p.cloneNode!.innerHTML, ''
	let svg = <svg viewBox="0 0 1 1"> <circle r=1>
	let svgCopy = svg.cloneNode(yes)
	assert.equal svgCopy.getAttribute('viewBox'), '0 0 1 1'
	assert.equal svgCopy.firstChild.namespaceURI, 'http://www.w3.org/2000/svg'
	assert.equal svgCopy.firstChild.nodeName, 'circle'

check "a copy keeps the states that the browser copies: those of an input and a textarea" do
	let input = <input type='checkbox'>
	input.checked = yes
	input.indeterminate = yes
	input.value = 'typed'
	let copy = input.cloneNode!
	assert.deepEqual [copy.checked,copy.indeterminate,copy.value], [yes,yes,'typed']
	copy.value = 'other'
	assert.equal input.value, 'typed'
	let area = <textarea>
	area.textContent = 'text'
	area.value = 'typed'
	assert.equal area.cloneNode!.value, 'typed'
	let option = <option>
	option.selected = yes
	assert.equal option.cloneNode!.selected, no
	option.setAttribute('selected','')
	option.selected = no
	assert.equal option.cloneNode!.selected, yes
	let select = <select>
		<option> 'a'
		<option> 'b'
	select.selectedIndex = 1
	assert.equal select.cloneNode(yes).selectedIndex, 0
	let dialog = <dialog>
	dialog.returnValue = 'x'
	assert.strictEqual dialog.cloneNode!.returnValue, ''
	let audio = <audio>
	audio.preservesPitch = no
	assert.strictEqual audio.cloneNode!.preservesPitch, yes

check "a copy of a component or a customized built-in element has its class" do
	let box = <clone-box>
	let copy = box.cloneNode(yes)
	assert.equal copy.constructor, box.constructor
	assert.equal copy.localName, 'clone-box'
	let pic = <clone-pic src='/a.png' alt='A'>
	let picCopy = pic.cloneNode!
	assert.equal picCopy.constructor, pic.constructor
	assert.equal picCopy.localName, 'img'
	assert.equal picCopy.alt, 'A'

check "textContent gives the text of the descendants and replaces the children" do
	let el = three!
	el.appendChild(document.createComment('not text'))
	assert.equal el.textContent, 'one two three'
	el.textContent = 'new'
	assert.equal el.childNodes.length, 1
	assert.equal el.firstChild.nodeType, 3
	assert.equal el.firstChild.data, 'new'
	assert.equal String(el), '<div>new</div>'
	el.textContent = null
	assert.equal el.childNodes.length, 0
	assert.equal String(el), '<div></div>'
	let comment = document.createComment('a')
	comment.textContent = 'b'
	assert.equal comment.data, 'b'
	assert.equal String(comment), '<!--b-->'

check "innerText sets the text with a br element for each line break" do
	let desc = 'Learn <b> & more'
	assert.equal String(<div innerText=desc>), '<div>Learn &lt;b&gt; &amp; more</div>'
	let el = <div>
	el.innerText = 'one\ntwo\r\nthree\n'
	assert.equal String(el), '<div>one<br>two<br>three<br></div>'
	assert.equal el.innerText, 'onetwothree'

class NoString
	def toString
		throw new Error('no string')

check "a value that cannot become a string throws before a node moves or a child is removed" do
	let el = <p> <b> "kept"
	let b = el.firstChild
	assert.equal throws(do el.textContent = new NoString), 'Error'
	assert.equal throws(do el.innerText = new NoString), 'Error'
	assert.equal throws(do el.replaceChildren('x',new NoString)), 'Error'
	assert.equal el.firstChild, b
	let list = <ul>
	let item = <li>
	list.appendChild(item)
	assert.equal throws(do el.append(item,new NoString)), 'Error'
	assert.equal item.parentNode, list
	assert.equal String(el), '<p><b>kept</b></p>'

check "innerHTML replaces the children, and nodes added later follow its HTML" do
	let el = <div> <b> "old"
	let old = el.firstChild
	el.innerHTML = '<i>new</i>'
	assert.strictEqual old.parentNode, null
	el.appendChild(<u> "after")
	assert.equal String(el), '<div><i>new</i><u>after</u></div>'
	assert.equal el.innerHTML, '<i>new</i><u>after</u>'
	el.textContent = 'text'
	assert.equal String(el), '<div>text</div>'

process.exit(1) if failed
