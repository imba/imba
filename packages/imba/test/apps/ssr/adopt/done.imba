# The option `done` of `adopt`: the adoption calls the function one time at its
# end, with the counts of the work of this adoption.
import {adopt} from 'imba/adopt'
import {listHTML} from './list.imba'
import {adoptAndWait,trapErrors,wait} from './helpers.imba'
$node$ import {writeHTML} from 'imba'

# Adopts the server root `inner` in its render. So the adoption of `inner`
# starts and ends in the render of the adoption of this tag.
tag done-host
	inner = null
	innerDone = null
	def render
		if inner
			adopt(inner,props: {items: ['a','b']}, done: innerDone)
			inner = null
		<self> <h2> "Host"

# The server HTML of a list of two items, with a wrong text in the second item.
def faulty
	listHTML(['a','b']).replace('<span>b</span>','<span>x</span>')

export def server
	let two = listHTML(['a','b'])
	let changed = faulty! != two ? 'yes' : 'no'
	let body = [
		"<div id=\"clean\">{two}</div>"
		"<div id=\"repair\" data-changed=\"{changed}\">{faulty!}</div>"
		"<div id=\"second\">{faulty!}{two}</div>"
		"<div id=\"throw\">{writeHTML(<done-host>,adoptable: yes).html}{two}</div>"
	]
	{body: body.join(''), attributes: {'data-imba-adopt': ''}}

# The result of the adoption of the list without a fault.
let clean = null

test "done gets the counts of the adoption" do
	let root = document.getElementById('clean').firstElementChild
	let r = clean = await adoptAndWait(adopt,root,{props: {items: ['a','b']}})
	await wait(50)
	eq r.calls, 1
	eq r.doneAtReturn, yes
	assert r.claimed > 0
	eq r.created, 0
	eq r.repaired, 0
	eq r.report, []

test "with dev, the report has one entry for each repair" do
	let app = document.getElementById('repair')
	eq app.dataset.changed, 'yes'
	let r = await adoptAndWait(adopt,app.firstElementChild,{props: {items: ['a','b']}, dev: yes})
	eq r.repaired, 1
	eq r.report.length, 1
	eq r.report[0].kind, 'text'
	eq app.textContent, 'Itemsaabb'

test "a second adoption counts its own work only" do
	let roots = document.getElementById('second').children
	let first = adoptAndWait(adopt,roots[0],{props: {items: ['a','b']}, dev: yes})
	let second = adoptAndWait(adopt,roots[1],{props: {items: ['a','b']}, dev: yes})
	let x = await first
	let y = await second
	eq x.repaired, 1
	eq y.repaired, 0
	eq y.report, []
	eq y.claimed, clean.claimed

test "adopt has no claim field, and imba.adopt is adopt" do
	eq adopt.claim, undefined
	assert global.imba.adopt === adopt

test "a done function that throws does not stop the done functions after it or throw out of adopt" do
	let roots = document.getElementById('throw').children
	let errors = trapErrors!
	let calls = []
	let threw = no
	def failing
		calls.push('inner')
		throw new Error('done failed')
	try
		adopt(roots[0],props: {inner: roots[1], innerDone: failing}, done: do calls.push('host'))
	catch e
		threw = yes
	await wait(50)
	errors.stop!
	eq threw, no
	eq calls, ['inner','host']
	assert errors.some(do $1.includes('done failed'))
