# Checks the class names of the server DOM (src/imba/dom/core.imba): the class
# attribute keeps the text that code sets, and `classList` and the other token
# lists, such as `relList`, follow the rules of the browser. The expected
# values are the results of Chromium 148 for the same steps, except for the
# HTML, which does not get the spaces at the start and end of a class text.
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

def div cls
	let el = <div>
	el.className = cls
	el

tag zone-plain
	css d:block
	def setup
		flags.add('drop-zone')
	<self> <b> 'plain'

tag zone-list
	<self>
		<zone-plain.item>
		<{'zone-plain'}.item>

check "the class attribute keeps the text that code sets" do
	let el = div(' a  a b ')
	assert.equal el.className, ' a  a b '
	assert.equal el.getAttribute('class'), ' a  a b '
	# The HTML does not get the spaces at the start and end.
	assert.equal String(el), '<div class="a  a b"></div>'

check "classList gives each class name one time, in its order" do
	let el = div('a  a b ')
	let list = el.classList
	assert.strictEqual list, el.classList
	assert.equal list.length, 2
	assert.equal list.value, 'a  a b '
	assert.equal String(list), 'a  a b '
	assert.deepEqual [list.item(0),list.item(1),list.item(2)], ['a','b',null]
	assert.deepEqual [list.item(1.5),list.item(-1)], ['b',null]
	assert.deepEqual Array.from(list), ['a','b']
	assert.deepEqual Array.from(list.entries!), [[0,'a'],[1,'b']]
	let seen = []
	list.forEach do(token,index) seen.push("{index}:{token}")
	assert.deepEqual seen, ['0:a','1:b']
	assert.deepEqual Array.from(div('a\tb\nc').classList), ['a','b','c']
	el.setAttribute('class','c  c d e')
	assert.equal list.length, 3
	el.removeAttribute('class')
	assert.equal list.length, 0
	assert.equal list.value, ''

check "a change of classList writes the class names with one space between them" do
	let el = div('a  a b ')
	el.classList.add('a')
	assert.equal el.className, 'a b'
	el = div('a  b')
	el.classList.remove('x')
	assert.equal el.className, 'a b'
	el = div('a  b')
	assert.equal el.classList.toggle('a'), no
	assert.equal el.className, 'b'
	el = div('a  b')
	assert.equal el.classList.toggle('x'), yes
	assert.equal el.className, 'a b x'
	el = div('a  b')
	assert.equal el.classList.toggle('a',0), no
	assert.equal el.className, 'b'
	el = div('a b c')
	assert.equal el.classList.replace('a','c'), yes
	assert.equal el.className, 'c b'
	el = div('a b c')
	assert.equal el.classList.replace('b','a'), yes
	assert.equal el.className, 'a c'
	el = div('a  b')
	assert.equal el.classList.replace('a','a'), yes
	assert.equal el.className, 'a b'
	el = div('a')
	el.classList.add(1)
	assert.equal el.className, 'a 1'
	assert.equal div('null').classList.contains(null), yes

check "a step of classList that changes no class name writes nothing" do
	let el = div('a  b')
	assert.equal el.classList.toggle('a',yes), yes
	assert.equal el.className, 'a  b'
	assert.equal el.classList.toggle('x',no), no
	assert.equal el.classList.toggle('x',0), no
	assert.equal el.className, 'a  b'
	assert.equal el.classList.replace('x','y'), no
	assert.equal el.className, 'a  b'
	el = <div>
	el.classList.remove('x')
	el.classList.toggle('x',no)
	assert.equal el.hasAttribute('class'), no
	el.classList.add('x')
	assert.equal el.className, 'x'

check "an empty token or a token with ASCII whitespace throws" do
	let el = div('a')
	assert.equal throws(do el.classList.add('')), 'SyntaxError'
	assert.equal throws(do el.classList.add('b c')), 'InvalidCharacterError'
	assert.equal throws(do el.classList.add('ok','')), 'SyntaxError'
	assert.equal throws(do el.classList.add('b\tc')), 'InvalidCharacterError'
	assert.equal throws(do el.classList.remove('')), 'SyntaxError'
	assert.equal throws(do el.classList.toggle('')), 'SyntaxError'
	assert.equal throws(do el.classList.replace('a b','')), 'SyntaxError'
	assert.equal throws(do el.classList.replace('x','b c')), 'InvalidCharacterError'
	assert.equal throws(do el.classList.supports('a')), 'TypeError'
	assert.equal el.className, 'a'
	# A no-break space (U+00A0) is not ASCII whitespace, so a token can contain it.
	el.classList.add('b\u00a0c')
	assert.equal el.className, 'a b\u00a0c'

check "a component that adds a flag gets each class name one time" do
	let el = <zone-list>
	let ns = el.children[0].flags$ns
	assert.equal el.children[0].className, "{ns}item drop-zone"
	assert.equal el.children[1].className, "{ns}item drop-zone"
	assert.equal String(el.children[1]), "<zone-plain class=\"_ssr_ {ns}item drop-zone\"><b>plain</b></zone-plain>"

check "relList and the other token lists follow the same rules" do
	let a = <a>
	assert.strictEqual a.relList, a.relList
	a.relList.remove('x')
	a.relList.toggle('x',no)
	assert.equal a.hasAttribute('rel'), no
	a.relList.add('noopener','noopener')
	assert.equal a.getAttribute('rel'), 'noopener'
	a.relList = 'x  y'
	assert.equal a.getAttribute('rel'), 'x  y'
	assert.equal a.relList.length, 2
	a.relList.remove('x')
	assert.equal a.getAttribute('rel'), 'y'
	assert.equal throws(do a.relList.supports('noopener')), 'Error'

process.exit(1) if failed
