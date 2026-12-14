# Checks the items of a loop body that are not tags, such as texts and
# values, in the server DOM (src/imba/dom/core.imba).
# Run via `npm run test-server` (also part of CI).
import assert from 'node:assert'
import {Text,Comment} from '../../src/imba/dom/core'

let failed = 0

def check name, cb
	try
		cb!
		console.log "ok - {name}"
	catch e
		failed++
		console.error "not ok - {name}"
		console.error "    {e.message}"

let items = []

tag text-items
	<self>
		for item in items
			"t-{item}"

tag static-items
	<self>
		for item in items
			"plain"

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

check "a text in a loop gives one text node for each item" do
	items = ['a','b']
	let el = <text-items>
	assert.equal String(el), '<text-items class="_ssr_">t-at-b</text-items>'
	assert.equal el.childNodes.length, 2
	assert el.childNodes[0] isa Text

check "a new render keeps the text node of each item and changes its text" do
	items = ['a','b']
	let el = <text-items>
	let first = el.childNodes[0]
	items = ['b','a','c']
	el.render!
	assert.equal String(el), '<text-items class="_ssr_">t-bt-at-c</text-items>'
	assert.equal el.childNodes[0], first
	items = ['a']
	el.render!
	assert.equal String(el), '<text-items class="_ssr_">t-a</text-items>'
	assert.equal el.childNodes.length, 1

check "a static text in a loop shows for each item" do
	items = ['a','b','c']
	assert.equal String(<static-items>), '<static-items class="_ssr_">plainplainplain</static-items>'

check "a value in a loop follows the rules of an element child" do
	items = ['a', null, 1, {toString: do 'obj'}]
	let el = <value-items>
	assert.equal String(el), '<value-items class="_ssr_">a<!---->1obj</value-items>'
	assert el.childNodes[1] isa Comment
	items = [null, 'x']
	el.render!
	assert.equal String(el), '<value-items class="_ssr_"><!---->x</value-items>'

check "a text in a branch of a loop shows for its items" do
	items = ['a','b','a']
	let el = <branch-items>
	assert.equal String(el), '<branch-items class="_ssr_">A<b>b</b>A</branch-items>'
	items = ['b','a']
	el.render!
	assert.equal String(el), '<branch-items class="_ssr_"><b>b</b>A</branch-items>'

check "a text after a keyed tag in a loop follows its tag" do
	items = ['a','b']
	let el = <keyed-items>
	assert.equal String(el), '<keyed-items class="_ssr_"><b>a</b>after a<b>b</b>after b</keyed-items>'
	let b = el.children[1]
	items = ['b','a','c']
	el.render!
	assert.equal String(el), '<keyed-items class="_ssr_"><b>b</b>after b<b>a</b>after a<b>c</b>after c</keyed-items>'
	assert.equal el.children[0], b

check "a call in a loop keeps the tags that it makes for each item" do
	items = ['a','b']
	let el = <call-items>
	assert.equal String(el), '<call-items class="_ssr_"><i>a</i><i>b</i></call-items>'
	let [a, b] = el.children
	assert.notEqual a, b
	items = ['b','a']
	el.render!
	assert.equal String(el), '<call-items class="_ssr_"><i>b</i><i>a</i></call-items>'
	assert.equal el.children[0], a
	assert.equal el.children[1], b

process.exit(1) if failed
