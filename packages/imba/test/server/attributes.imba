# Checks the attributes that the server DOM (src/imba/dom/core.imba) writes.
# Run via `npm run test-server` (also part of CI).
import assert from 'node:assert'
import {hashString,sourceHash} from '../../src/imba/dom/hash'
import {hasExtensionSetter$} from 'imba/runtime'

let failed = 0

def check name, cb
	try
		cb!
		console.log "ok - {name}"
	catch e
		failed++
		console.error "not ok - {name}"
		console.error "    {e.message}"

check "a style attribute and inline styles make one style attribute" do
	let w = 10
	let html = String(<div style="color: red" [w:{w}px]>)
	assert.equal html.split(' style=').length, 2, html
	assert.ok html.indexOf('style="color: red; --') >= 0, html
	assert.ok html.indexOf(': 10px"') >= 0, html

check "a style property with a JavaScript name renders with its CSS name" do
	let el = <div>
	el.style.backgroundImage = 'url(a.png)'
	el.style.webkitLineClamp = '2'
	el.style.cssFloat = 'left'
	el.style.setProperty('--size','4px')
	assert.equal String(el), '<div style="background-image: url(a.png);-webkit-line-clamp: 2;float: left;--size: 4px"></div>'

check "an svg element sets innerHTML with its setter" do
	let html = String(<svg viewBox='0 0 10 10' innerHTML='<path></path>'>)
	assert.equal html, '<svg viewBox="0 0 10 10"><path></path></svg>'

check "an svg element gets its content from the src setter" do
	let icon = {type: 'svg', attributes: {viewBox: '0 0 24 24'}, content: '<path d="M1 1"></path>'}
	assert.equal String(<svg src=icon>), '<svg viewBox="0 0 24 24"><path d="M1 1"></path></svg>'

tag style-box
	<self> 'x'

check "style on a component is a property that writes the style attribute" do
	let rule = 'color: red'
	let html = String(<style-box style=rule>)
	assert.ok html.indexOf(' style="color: red">x</style-box>') > 0, html

check "a name of the attribute table sets its content attribute" do
	assert.equal String(<td colspan=2>), '<td colspan="2"></td>'
	assert.equal String(<input readonly=yes>), '<input readonly="">'
	assert.equal String(<meta property='og:title'>), '<meta property="og:title">'

check "a keyword attribute keeps a string and writes the keyword of a boolean" do
	assert.equal String(<div translate='no'>), '<div translate="no"></div>'
	assert.equal String(<div spellcheck=no>), '<div spellcheck="false"></div>'

check "null removes an attribute of the table" do
	let none = null
	assert.equal String(<a href=none title=none>), '<a></a>'

check "class= adds class names as flags do" do
	let name = 'c'
	assert.equal String(<div.a class="b">), '<div class="a b"></div>'
	assert.equal String(<div.a class=name>), '<div class="a c"></div>'

check "class= splits a literal at ASCII whitespace only" do
	# the space in the literal is U+00A0, which is not ASCII whitespace
	assert.equal String(<div class='one two'>), '<div class="one' + String.fromCharCode(160) + 'two"></div>'

extend tag element
	set badge value
		setAttribute('data-badge',value)

check "a name outside the attribute table sets a property and writes no attribute" do
	let el = <div badge='new' tally=2>
	assert.equal el.tally, 2
	assert.equal String(el), '<div data-badge="new"></div>'

check "a setter of a tag extension runs for a name of the attribute table" do
	extend tag td
		set itemprop value
			setAttribute('data-item',value)
		set abbr value
			setAttribute('data-abbr',value)
		set colSpan value
			setAttribute('data-span',value)
	assert.equal String(<td itemprop='x' abbr='a' colSpan=2>), '<td data-item="x" data-abbr="a" data-span="2"></td>'

check "tabindex, spellCheck and contentEditable call the extension setter of their usual name" do
	extend tag textarea
		set tabIndex value
			setAttribute('data-tab',value)
		set spellcheck value
			setAttribute('data-spell',value)
		set contenteditable value
			setAttribute('data-edit',value)
	let html = String(<textarea tabindex=3 spellCheck=no contentEditable='true'>)
	assert.equal html, '<textarea data-tab="3" data-spell="false" data-edit="true"></textarea>'

mixin Tipped
	set title value
		setAttribute('data-tip',value)

check "a setter that a mixin of a tag extension adds runs for a name of the attribute table" do
	extend tag meter
		isa Tipped
	assert.equal String(<meter title='t'>), '<meter data-tip="t"></meter>'

check "a mixin of a new class adds no setter of a class extension" do
	class TippedItem
		isa Tipped
	assert.equal hasExtensionSetter$(new TippedItem,'title'), no
	assert.equal hasExtensionSetter$(<meter>,'title'), yes

check "a setter that Object.defineProperty adds is not a setter of a tag extension" do
	let el = <meter>
	let calls = []
	let record = do(value) calls.push(value)
	Object.defineProperty(el,'title',{set: record, configurable: yes})
	el.attr$('title','t')
	assert.deepEqual calls, []
	assert.equal el.getAttribute('title'), 't'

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

check "a changed attribute that no tag extension sets is written without a search of the prototypes" do
	let el = <attr-probe>
	let keys = []
	recordSearches(el.$box,keys)
	el.tip = 'b'
	el.shown = no
	el.render!
	assert.deepEqual keys, []
	assert.equal el.$box.getAttribute('title'), 'b'
	assert.equal el.$box.getAttribute('hidden'), ''
	assert.equal el.$box.getAttribute('spellcheck'), 'false'

tag title-setter
	set title value
		setAttribute('data-title',value)

check "a dynamic tag gives a name of the attribute table the rules of its element" do
	let none = null
	let link = 'a'
	assert.equal String(<{link} rel=none target=none href='/x'>), '<a href="/x"></a>'
	assert.equal String(<{'div'} translate='no'>), '<div translate="no"></div>'
	assert.equal String(<{'input'} list='l'>), '<input list="l">'
	# A name that no IDL property reflects is an attribute, as on a static tag.
	assert.equal String(<{'div'} nonce='n' autocorrect='off'>), '<div nonce="n" autocorrect="off"></div>'
	# The tag extension of td above has a setter `colSpan`. The name `colspan` still writes the attribute.
	assert.equal String(<{'td'} colspan=2>), '<td colspan="2"></td>'
	# A div has no IDL property `rel`, so the name stays a property.
	let div = <{'div'} rel='r'>
	assert.equal div.rel, 'r'
	assert.equal String(div), '<div></div>'
	# An element of a tag class gets the property, as on a static tag, so the setter of the class runs.
	let comp = <{'title-setter'} title='t'>
	assert.equal comp.getAttribute('data-title'), 't'
	assert.equal comp.hasAttribute('title'), no

check "an attribute with a prefix writes its qualified name" do
	assert.equal String(<svg> <use xlink:href='#a'>), '<svg><use xlink:href="#a"></use></svg>'
	let el = <svg>
	el.setAttributeNS('http://www.w3.org/1999/xlink','xlink:title','t')
	assert.equal String(el), '<svg xlink:title="t"></svg>'
	assert.equal el.getAttributeNS('http://www.w3.org/1999/xlink','title'), 't'

tag null-comp

check "null removes the attribute that a template writes with set$, setns$ or setAttr$" do
	let none = null
	assert.equal String(<div data-x=none style=none html:foo=none>), '<div></div>'
	assert.equal String(<null-comp data-x=none aria-label=none for=none>), '<null-comp class="_ssr_"></null-comp>'
	assert.equal String(<svg> <circle r=none xlink:href=none>), '<svg><circle></circle></svg>'

check "setAttribute and className store the value as a string, as the browser does" do
	let el = <div>
	el.setAttribute('data-n',5)
	el.setAttribute('title',null)
	assert.equal el.getAttribute('data-n'), '5'
	assert.equal String(el), '<div data-n="5" title="null"></div>'
	let named = <div>
	named.className = null
	assert.equal String(named), '<div class="null"></div>'

check "classList.remove removes the class name" do
	let el = <div.a.b.c>
	el.classList.remove('b')
	assert.equal String(el), '<div class="a c"></div>'

check "classList holds the class names that className set" do
	let el = <div>
	el.className = 'a b'
	assert.ok el.classList.contains('b')
	el.classList.add('c')
	el.classList.remove('a')
	assert.equal el.className, 'b c'
	assert.equal String(el), '<div class="b c"></div>'

tag cls-field
	def build
		#cls = new Set(['field'])
	<self.box> "ok"

check "a tag can have a field named #cls" do
	let el = <cls-field>
	assert.equal String(el), '<cls-field class="_ssr_ box">ok</cls-field>'
	assert.ok el.#cls isa Set, String(el.#cls)

check "elements without attributes share one empty object until an attribute is set" do
	let a = <div>
	let b = <span>
	assert.equal a.attributes, b.attributes
	a.setAttribute('title','x')
	b.removeAttribute('title')
	assert.notEqual a.attributes, b.attributes
	assert.strictEqual b.getAttribute('title'), null
	b.dataset.id = '7'
	assert.equal String(a), '<div title="x"></div>'
	assert.equal String(b), '<span data-id="7"></span>'
	assert.equal String(<p>), '<p></p>'

check "hashString gives the 32-bit FNV-1a hash in base 36" do
	assert.equal hashString(''), (0x811c9dc5).toString(36)
	assert.equal hashString('foobar'), (0xbf9cf968).toString(36)

check "content from innerHTML gets its hash when the page can be adopted" do
	let html = '<b>bold</b> text'
	assert.equal String(<div.md innerHTML=html>), '<div class="md"><b>bold</b> text</div>'
	assert.equal imba.writeHTML(<div.md innerHTML=html>, adoptable: yes).html, "<div class=\"md\" data-ssr-h=\"{hashString(html)}\"><b>bold</b> text</div>"
	assert.equal imba.writeHTML(<div.md innerHTML=''>, adoptable: yes).html, '<div class="md"></div>'

check "nodes after content from innerHTML follow a comment with its hash when the page can be adopted" do
	let html = '<b>bold</b> text'
	let hash = hashString(html)
	let el = <div.md innerHTML=html>
		<i> "x"
	assert.equal String(el), '<div class="md"><b>bold</b> text<i>x</i></div>'
	assert.equal imba.writeHTML(el, adoptable: yes).html, "<div class=\"md\" data-ssr-h=\"{hash}\"><b>bold</b> text<!--/{hash}--><i>x</i></div>"

check "sourceHash gives the hash of the id and the source" do
	assert.equal sourceHash('text','md'), hashString('md\ntext')
	assert.notEqual sourceHash('text','md'), sourceHash('text','md2')

check "content from renderHTML gets the hash of its source when the page can be adopted" do
	let sources = []
	let render = do(source)
		sources.push(source)
		"<p>{source}</p>"
	let el = <div.md>
	assert.equal el.renderHTML('hello',render,'md'), yes
	assert.equal String(el), '<div class="md"><p>hello</p></div>'
	assert.equal imba.writeHTML(el, adoptable: yes).html, "<div class=\"md\" data-ssr-s=\"{sourceHash('hello','md')}\"><p>hello</p></div>"
	el.renderHTML('bye',render)
	assert.equal imba.writeHTML(el, adoptable: yes).html, "<div class=\"md\" data-ssr-s=\"{sourceHash('bye','')}\"><p>bye</p></div>"
	# content from innerHTML gets the hash of the HTML
	el.innerHTML = '<i>new</i>'
	assert.equal imba.writeHTML(el, adoptable: yes).html, "<div class=\"md\" data-ssr-h=\"{hashString('<i>new</i>')}\"><i>new</i></div>"
	assert.deepEqual sources, ['hello','bye']

check "nodes after content from renderHTML follow a comment with the hash of its source" do
	let el = <div.md>
	el.renderHTML('hello',(do "<p>{$1}</p>"),'md')
	el.appendChild(<i> "x")
	let hash = sourceHash('hello','md')
	assert.equal imba.writeHTML(el, adoptable: yes).html, "<div class=\"md\" data-ssr-s=\"{hash}\"><p>hello</p><!--/{hash}--><i>x</i></div>"

process.exit(1) if failed
