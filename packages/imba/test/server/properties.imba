# Checks the IDL properties of the server DOM (src/imba/dom/core.imba).
# Each property sets its content attribute as in the browser (src/imba/dom/schema.mjs).
# Run via `npm run test-server` (also part of CI).
import assert from 'node:assert'
import {document,SVGElement,SVGGraphicsElement} from 'imba'

let failed = 0

def check name, cb
	try
		cb!
		console.log "ok - {name}"
	catch e
		failed++
		console.error "not ok - {name}"
		console.error "    {e.message}"

def make name
	document.createElement(name)

check "a boolean property adds or removes its attribute" do
	let node = make('button')
	node.disabled = yes
	node.hidden = yes
	assert.equal String(node), '<button disabled="" hidden=""></button>'
	node.disabled = no
	node.hidden = no
	assert.equal String(node), '<button></button>'

check "hidden keeps the keyword until-found" do
	let node = make('div')
	node.hidden = 'until-found'
	assert.equal String(node), '<div hidden="until-found"></div>'
	assert.equal node.hidden, 'until-found'

check "a nullable string property removes its attribute for null" do
	let node = make('div')
	node.role = 'tab'
	node.ariaLabel = 'Close'
	assert.equal String(node), '<div role="tab" aria-label="Close"></div>'
	node.role = null
	node.ariaLabel = null
	assert.equal String(node), '<div></div>'

check "an integer property writes an integer" do
	let node = make('td')
	node.colSpan = 2.7
	assert.equal String(node), '<td colspan="2"></td>'
	assert.equal node.colSpan, 2
	assert.equal make('td').colSpan, 1

check "a floating point property writes the number and reads its default" do
	let node = make('progress')
	node.value = 0.5
	assert.equal String(node), '<progress value="0.5"></progress>'
	assert.equal make('progress').max, 1

check "an enumerated property reads the lowercase keyword" do
	let node = make('input')
	node.type = 'CHECKBOX'
	assert.equal String(node), '<input type="CHECKBOX">'
	assert.equal node.type, 'checkbox'
	assert.equal make('input').type, 'text'

check "a keyword boolean property writes its keyword" do
	let node = make('div')
	node.translate = no
	node.draggable = yes
	assert.equal String(node), '<div translate="no" draggable="true"></div>'
	assert.equal node.translate, no

check "set$ makes the strings true and false booleans for a boolean property" do
	let node = make('div')
	node.set$('hidden','false')
	node.set$('spellcheck','false')
	assert.equal String(node), '<div spellcheck="false"></div>'

check "a token list property sets and reads its attribute" do
	let node = make('a')
	node.relList = 'noopener'
	node.relList.add('noreferrer')
	assert.equal String(node), '<a rel="noopener noreferrer"></a>'
	assert.ok node.relList.contains('noopener')

check "a token list splits its attribute at ASCII whitespace only" do
	let node = make('a')
	let nbsp = String.fromCharCode(160)
	node.setAttribute('rel','one' + nbsp + 'two')
	assert.equal node.relList.length, 1
	assert.equal node.relList.contains('one' + nbsp + 'two'), yes

check "the checked state writes the checked attribute" do
	let node = make('input')
	node.checked = yes
	assert.equal String(node), '<input checked="">'
	assert.equal node.checked, yes
	node.checked = no
	assert.equal String(node), '<input>'
	assert.equal node.checked, no

check "an empty or missing input value writes no value attribute" do
	let node = make('input')
	node.value = 'x'
	assert.equal String(node), '<input value="x">'
	node.value = null
	assert.equal String(node), '<input>'
	assert.equal node.value, ''

check "the value of a checkbox, a radio button or a hidden input is its value attribute" do
	let box = make('input')
	box.setAttribute('type','checkbox')
	assert.equal box.value, 'on'
	box.value = ''
	assert.equal String(box), '<input type="checkbox" value="">'
	assert.equal box.value, ''
	let hidden = make('input')
	hidden.setAttribute('type','hidden')
	assert.equal hidden.value, ''
	hidden.value = null
	assert.equal String(hidden), '<input type="hidden" value="">'
	assert.equal String(<input type='radio' name='pick' value=''>), '<input type="radio" name="pick" value="">'

check "the value of a textarea is its text" do
	let node = make('textarea')
	node.value = 'a < b'
	assert.equal String(node), '<textarea>a &lt; b</textarea>'
	assert.equal node.value, 'a < b'

check "a text property sets the text of the element" do
	let node = make('option')
	node.text = 'One'
	assert.equal String(node), '<option>One</option>'

check "a state that no attribute shows has the value of a new browser element" do
	assert.strictEqual make('input').indeterminate, no
	assert.strictEqual make('dialog').returnValue, ''
	assert.strictEqual make('audio').preservesPitch, yes
	assert.strictEqual make('style').disabled, no
	assert.strictEqual make('div').nonce, ''
	let svg = document.createElementNS('http://www.w3.org/2000/svg','svg')
	assert.strictEqual svg.currentScale, 1
	assert.strictEqual svg.zoomAndPan, 2

check "a state that no attribute shows converts a value to its type" do
	let input = make('input')
	input.indeterminate = 1
	assert.strictEqual input.indeterminate, yes
	let dialog = make('dialog')
	dialog.returnValue = null
	assert.strictEqual dialog.returnValue, 'null'
	let audio = make('audio')
	audio.preservesPitch = 0
	assert.strictEqual audio.preservesPitch, no
	assert.equal String(audio), '<audio></audio>'
	let svg = document.createElementNS('http://www.w3.org/2000/svg','svg')
	svg.zoomAndPan = '1'
	assert.strictEqual svg.zoomAndPan, 1

check "nonce gives the nonce attribute until code sets the nonce, as in the browser" do
	let el = make('div')
	el.setAttribute('nonce','abc')
	assert.equal el.nonce, 'abc'
	el.nonce = 'idl'
	assert.deepEqual [el.nonce,el.getAttribute('nonce'),el.cloneNode!.nonce], ['idl','abc','idl']
	el.setAttribute('nonce','')
	assert.equal el.nonce, 'idl'
	el.setAttribute('nonce','later')
	assert.equal el.nonce, 'later'
	el.nonce = 'idl'
	el.removeAttribute('nonce')
	assert.equal el.nonce, ''
	el.nonce = 'idl'
	el.removeAttribute('nonce')
	assert.equal el.nonce, 'idl'
	let kept = make('div')
	kept.setAttribute('nonce','abc')
	kept.setAttribute('nonce','')
	assert.deepEqual [kept.nonce,kept.cloneNode!.nonce], ['abc','abc']
	let script = make('script')
	script.nonce = 5
	assert.strictEqual script.nonce, '5'
	assert.deepEqual [script.cloneNode!.nonce,String(script)], ['','<script></script>']
	# A template writes nonce as an attribute, so the HTML keeps it.
	let value = 'abc'
	let written = <script nonce=value> "1"
	assert.deepEqual [String(written),written.nonce], ['<script nonce="abc">1</script>','abc']
	let svg = document.createElementNS('http://www.w3.org/2000/svg','svg')
	svg.setAttribute('nonce','q')
	assert.deepEqual [svg.nonce,svg.cloneNode!.nonce], ['q','q']
	let input = make('input')
	input.nonce = 'n'
	input.value = 'v'
	assert.deepEqual [input.cloneNode!.nonce,input.cloneNode!.value], ['','v']
	input.setAttribute('nonce','a')
	input.nonce = 'n'
	assert.deepEqual [input.cloneNode!.nonce,input.cloneNode!.value], ['n','v']
	let area = make('textarea')
	area.setAttribute('nonce','a')
	area.nonce = 'b'
	area.value = 'w'
	assert.deepEqual [area.cloneNode!.nonce,area.cloneNode!.value], ['b','w']

check "an element has the class of its DOM interface" do
	let ns = 'http://www.w3.org/2000/svg'
	assert.ok document.createElementNS(ns,'svg') isa SVGGraphicsElement
	assert.ok document.createElementNS(ns,'unknown') isa SVGElement

process.exit(1) if failed
