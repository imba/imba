# Checks that the attribute methods of the server DOM (src/imba/dom/core.imba)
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

check "a missing attribute gives null, also for the name of an Object member" do
	let el = <div>
	assert.strictEqual el.getAttribute('title'), null
	assert.strictEqual el.getAttribute('constructor'), null
	assert.strictEqual el.hasAttribute('constructor'), no
	assert.strictEqual el.hasAttribute('toString'), no
	assert.strictEqual el.getAttributeNS(null,'title'), null

check "__proto__ is an attribute name as any other" do
	let el = <div>
	el.setAttribute('__proto__','literal')
	assert.equal el.getAttribute('__proto__'), 'literal'
	assert.equal el.hasAttribute('__proto__'), yes
	assert.equal String(el), '<div __proto__="literal"></div>'
	el.removeAttribute('__proto__')
	assert.equal el.hasAttribute('__proto__'), no
	assert.equal String(el), '<div></div>'

check "an HTML element stores attribute names in lowercase, an SVG element keeps the case" do
	let el = <div>
	el.setAttribute('Title','x')
	el.setAttribute('data-fooBar','1')
	assert.equal el.getAttribute('TITLE'), 'x'
	assert.equal el.hasAttribute('DATA-FOOBAR'), yes
	assert.equal String(el), '<div title="x" data-foobar="1"></div>'
	el.removeAttribute('TITLE')
	assert.equal String(el), '<div data-foobar="1"></div>'
	el.setAttributeNS(null,'Foo','2')
	assert.strictEqual el.getAttribute('Foo'), null
	assert.equal el.getAttributeNS(null,'Foo'), '2'
	let svg = <svg>
	svg.setAttribute('viewBox','0 0 1 1')
	assert.strictEqual svg.getAttribute('viewbox'), null
	assert.equal svg.getAttribute('viewBox'), '0 0 1 1'
	assert.equal svg.hasAttribute('viewBox'), yes
	assert.equal svg.hasAttribute('VIEWBOX'), no
	svg.removeAttribute('viewbox')
	assert.equal svg.getAttribute('viewBox'), '0 0 1 1'
	svg.removeAttribute('viewBox')
	assert.equal svg.hasAttribute('viewBox'), no
	assert.equal el.namespaceURI, 'http://www.w3.org/1999/xhtml'
	assert.equal svg.namespaceURI, 'http://www.w3.org/2000/svg'

check "an HTML element changes only the ASCII letters of an attribute name to lowercase" do
	let el = <div>
	el.setAttribute('data-ÉA','1')
	assert.equal el.getAttribute('DATA-ÉA'), '1'
	assert.strictEqual el.getAttribute('data-éa'), null
	assert.equal String(el), '<div data-Éa="1"></div>'

check "setAttribute throws for a name that would break the HTML, as the browser does" do
	let names = ['','a b','a>b','a/b','a=b','a\u0000b','a\tb','a\nb','a"b',"a'b",'a<b','1a','-a','é','a:b']
	let el = <div>
	let results = names.map do(name) throws(do el.setAttribute(name,'1'))
	let bad = 'InvalidCharacterError'
	assert.deepEqual results, [bad,bad,bad,bad,bad,bad,bad,bad,'ok','ok','ok','ok','ok','ok','ok']
	assert.equal throws(do el.setAttributeNS(null,'a b','1')), bad
	assert.strictEqual el.getAttribute('a b'), null
	assert.equal throws(do el.removeAttribute('a b')), 'ok'

check "class is an attribute of the class names" do
	let el = <div>
	assert.strictEqual el.getAttribute('class'), null
	assert.equal el.hasAttribute('class'), no
	el.setAttribute('class','a b')
	assert.equal el.className, 'a b'
	assert.ok el.classList.contains('b')
	assert.equal String(el), '<div class="a b"></div>'
	el.classList.add('c')
	assert.equal el.getAttribute('class'), 'a b c'
	el.removeAttribute('class')
	assert.equal el.className, ''
	assert.equal el.hasAttribute('class'), no
	assert.equal String(el), '<div></div>'
	el.setAttribute('CLASS','z')
	assert.equal el.className, 'z'

check "style is an attribute, and its text replaces the declarations" do
	let el = <div>
	assert.strictEqual el.getAttribute('style'), null
	el.setAttribute('style','top: 0px;')
	assert.equal el.getAttribute('style'), 'top: 0px;'
	assert.equal el.hasAttribute('style'), yes
	el.removeAttribute('style')
	assert.strictEqual el.getAttribute('style'), null
	assert.equal String(el), '<div></div>'
	el.style.color = 'red'
	assert.equal el.hasAttribute('style'), yes
	el.setAttribute('style','left: 1px;')
	assert.equal String(el), '<div style="left: 1px;"></div>'

check "an empty style attribute is an attribute, also after code reads style" do
	let el = <div>
	el.setAttribute('style','')
	assert.strictEqual el.getAttribute('style'), ''
	assert.equal el.hasAttribute('style'), yes
	assert.equal String(el), '<div style=""></div>'
	let style = el.style
	assert.equal el.style, style
	assert.strictEqual el.getAttribute('style'), ''
	assert.equal String(el), '<div style=""></div>'
	el.removeAttribute('style')
	assert.equal el.hasAttribute('style'), no
	assert.equal String(el), '<div></div>'

check "dataset gives the data attributes with camelCase keys" do
	let el = <div>
	el.dataset.fooBar = 1
	el.dataset.x = null
	assert.equal String(el), '<div data-foo-bar="1" data-x="null"></div>'
	assert.strictEqual el.dataset.fooBar, '1'
	assert.strictEqual el.dataset.missing, undefined
	assert.deepEqual Object.keys(el.dataset), ['fooBar','x']
	assert.equal Reflect.has(el.dataset,'fooBar'), yes
	assert.equal Reflect.has(el.dataset,'foo'), no
	assert.equal throws(do el.dataset['foo-bar'] = 1), 'SyntaxError'
	delete el.dataset.fooBar
	assert.equal String(el), '<div data-x="null"></div>'
	el.setAttribute('data-a-b-c','2')
	el.setAttribute('data-q--r','5')
	el.setAttribute('data-','6')
	assert.deepEqual Object.keys(el.dataset), ['x','aBC','q-R','']
	assert.equal el.dataset.aBC, '2'
	assert.equal el.dataset['q-R'], '5'
	el.dataset.Up = 'u'
	assert.equal el.getAttribute('data--up'), 'u'
	assert.equal JSON.stringify(el.dataset), '{"x":"null","aBC":"2","q-R":"5","":"6","Up":"u"}'

check "delete on dataset removes only the attribute of a key, and the own keys include a symbol" do
	let el = <div>
	el.dataset.pageId = '7'
	delete el.dataset['page-id']
	assert.equal el.getAttribute('data-page-id'), '7'
	let tag = Symbol('tag')
	el.dataset[tag] = 1
	assert.deepEqual Reflect.ownKeys(el.dataset), ['pageId',tag]
	Object.defineProperty(el.dataset,Symbol('fixed'),value: 2)
	assert.deepEqual Object.keys(el.dataset), ['pageId']
	delete el.dataset[tag]
	delete el.dataset.pageId
	assert.strictEqual el.getAttribute('data-page-id'), null
	assert.equal Reflect.ownKeys(el.dataset).length, 1

process.exit(1) if failed
