# The first render writes each attribute and property. Some writes have an
# effect also with the same value: an iframe or a video starts a new load,
# an image fires `load` again, and a value write replaces the text that the
# visitor typed. The adoption must not have these effects. (A static `src`
# of an image compiles to an asset import, so the image source is a value.)
import {adopt} from 'imba/adopt'
import {wait,trapErrors} from './helpers.imba'
$node$ import {writeHTML,renderContext} from 'imba'

const R = {name: 'Ada', url: 'data:text/html,<p>two</p>', gif: 'data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7'}

tag r-media
	def render
		<self>
			<iframe.one src="data:text/html,<p>one</p>">
			<iframe.two src=R.url>
			<img src=R.gif>
			<video muted preload="none" src="data:video/mp4;base64,AAAA">
			<input type="text" value=R.name>

export def server
	renderContext.context = null
	let html = writeHTML(<r-media>,adoptable: yes).html
	return {body: "<div id=\"rewrite\">{html}</div>", attributes: {'data-imba-adopt': ''}}

# The visitor types " typed" at the end of the input. Then the page adopts
# the HTML. The run records the load events of the iframes, the image and
# the video from the start of the adoption.
def rewrite
	let app = global.document.getElementById('rewrite')
	let root = app.firstElementChild
	let errors = trapErrors!
	let res = {}
	try
		# the first loads of the page end before the run
		await wait(300)
		await spec.click('#rewrite input')
		await spec.keyboard.press('End')
		await spec.keyboard.type(' typed')
		let frame = app.querySelector('iframe.one')
		let input = app.querySelector('input')
		res.valueBefore = input.value
		res.events = []
		for el in Array.from(app.querySelectorAll('iframe, img, video'))
			let name = el.className ? "{el.localName}.{el.className}" : el.localName
			for type in ['load','loadstart','emptied']
				el.addEventListener(type,do res.events.push("{name} {type}"))
		adopt(root)
		await wait(500)
		res.sameFrame = app.querySelector('iframe.one') === frame
		res.sameInput = app.querySelector('input') === input
		res.value = input.value
	finally
		res.errors = errors.stop!
	return res

let run = null
def result
	run ||= rewrite!

test "the visitor typed into the input before the adoption" do
	let r = await result!
	eq r.valueBefore, 'Ada typed'

test "the adoption keeps the iframe and the input" do
	let r = await result!
	eq r.sameFrame, yes
	eq r.sameInput, yes

test "the adoption starts no new load of an iframe, the image or the video" do
	let r = await result!
	eq r.events, []

test "the input keeps the text that the visitor typed" do
	let r = await result!
	eq r.value, 'Ada typed'

test "the run has no error" do
	let r = await result!
	eq r.errors, []
