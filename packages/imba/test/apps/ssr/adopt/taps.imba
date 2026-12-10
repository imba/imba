# The click recorder of `adoptScript`: before the adoption, it keeps the
# clicks and the Enter keys on the server components and stops their default
# actions. `adopt` sends each kept event again when it takes the target of
# the event. Each test uses its own copy of the server HTML of `<tp-card>`.
import {adopt} from 'imba/adopt'
$node$ import {writeHTML,adoptScript} from 'imba'

# The handler calls of the cards, in order: "<handler> <id of the copy>"
const log = []

tag tp-card
	def tap e
		log.push("tap {parentNode.id}")
	def key e
		log.push("key {parentNode.id} {e.key}")
	def go e
		log.push("go {parentNode.id}")
	<self>
		<button.tap @click=tap> "Tap"
		<span.plain> "Plain"
		<div.key tabIndex=0 @keydown.enter=key> "Key"
		<a.go href="#go" @click.prevent=go> "Go"
		<a.out href="#out"> "Out"
		<label.check> <input type='checkbox'>
		<details> <summary> "More"
		<form action="/send"> <button.send> "Send"
		<form> <button.save @click.prevent=tap> "Save"

const COPIES = ['one','two','three','four','five','six','seven','eight','nine']

export def server
	let card = writeHTML(<tp-card>,adoptable: yes).html
	let body = ["<script>{adoptScript(keep: 'a.go')}</script>"]
	for id in COPIES
		let html = card
		# a server text that the adoption repairs: a <b> where the card has a <span>
		html = html.replace('<span class="plain">Plain</span>','<b class="plain">Plain</b>') if id == 'five'
		body.push("<div id=\"{id}\">{html}</div>")
	{body: body.join(''), attributes: {'data-imba-adopt': ''}}

def cardOf id
	document.querySelector("#{id} tp-card")

def taps
	global.imba.taps

# Clicks the element `el` and tells whether the default action of the click
# is stopped after the listeners of the document. A listener of the window
# then stops the default action, so that no click of a test opens a link or
# sends a form.
def stopped el, o = {}
	let res = null
	let check = do(e)
		res = e.defaultPrevented
		e.preventDefault!
	global.window.addEventListener('click',check,{once: yes})
	el.dispatchEvent(new global.MouseEvent('click',Object.assign({bubbles: yes, cancelable: yes},o)))
	return res

test "a click before the adoption reaches its handler when adopt takes the component" do
	log.length = 0
	let card = cardOf('one')
	card.querySelector('.tap').click!
	eq log, []
	eq taps!.length, 1
	adopt(card)
	eq log, ['tap one']
	eq taps!.length, 0
	card.querySelector('.tap').click!
	eq log, ['tap one','tap one']
	eq taps!.length, 0

test "a real click and an Enter key before the adoption reach their handlers in order" do
	log.length = 0
	let card = cardOf('two')
	await spec.click('#two .tap')
	card.querySelector('.key').focus!
	await spec.keyboard.press('Enter')
	eq log, []
	eq taps!.length, 2
	adopt(card)
	eq log, ['tap two','key two Enter']
	eq taps!.length, 0

test "the recorder keeps no click on which the browser acts" do
	let card = cardOf('three')
	eq stopped(card.querySelector('.tap')), yes
	eq stopped(card.querySelector('.plain')), yes
	eq stopped(card.querySelector('.go')), yes
	eq stopped(card.querySelector('.go'),metaKey: yes), no
	eq stopped(card.querySelector('.out')), no
	eq stopped(card.querySelector('.check')), no
	eq stopped(card.querySelector('.check input')), no
	eq stopped(card.querySelector('summary')), no
	eq stopped(card.querySelector('.send')), no
	eq stopped(card.querySelector('.save')), yes
	eq taps!.length, 4

test "adopt sends the kept clicks of the selector `keep` and of a form without an action" do
	log.length = 0
	adopt(cardOf('three'))
	eq log, ['tap three','go three','tap three']
	eq taps!.length, 0
	eq global.location.hash, ''

test "the recorder keeps no event that a listener before it stopped" do
	let stop = do(e) e.preventDefault!
	global.document.addEventListener('click',stop,{capture: yes})
	cardOf('four').querySelector('.tap').click!
	global.document.removeEventListener('click',stop,{capture: yes})
	eq taps!.length, 0

test "adopt drops a kept event whose target the adoption removes" do
	log.length = 0
	let card = cardOf('five')
	let b = card.querySelector('b.plain')
	b.click!
	eq taps!.length, 1
	adopt(card)
	eq b.isConnected, no
	eq taps!.length, 0
	eq log, []

test "a second click on the same element replaces the kept click" do
	log.length = 0
	let card = cardOf('eight')
	card.querySelector('.tap').click!
	card.querySelector('.tap').click!
	card.querySelector('.go').click!
	card.querySelector('.tap').click!
	eq taps!.length, 3
	adopt(card)
	eq log, ['tap eight','go eight','tap eight']

test "a kept click stays until an adoption takes its target" do
	log.length = 0
	cardOf('six').querySelector('.tap').click!
	cardOf('seven').querySelector('.tap').click!
	eq taps!.length, 2
	adopt(cardOf('six'))
	eq log, ['tap six']
	eq taps!.length, 1
	adopt(cardOf('seven'))
	eq log, ['tap six','tap seven']
	eq taps!.length, 0

# A page whose script cannot start removes the attribute, so that the browser
# acts on the clicks as on a page with no script
test "the recorder keeps no click while the <html> element has no data-imba-adopt" do
	let html = global.document.documentElement
	let card = cardOf('nine')
	html.removeAttribute('data-imba-adopt')
	let res = [stopped(card.querySelector('.tap')), stopped(card.querySelector('.go'))]
	html.setAttribute('data-imba-adopt','')
	eq res, [no,no]
	eq taps!.length, 0
