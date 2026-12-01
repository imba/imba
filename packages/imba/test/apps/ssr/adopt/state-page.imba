# SKIP
# The page of the state tests. Before the adoption, the visitor changes the
# state of the server HTML: typed text, the caret, the focus, a checked box,
# an open `details`, a text selection, the scroll of the window and of a
# list, and a playing audio. The adoption must keep that state.
import {adopt} from 'imba/adopt'
import {frame,wait,trapErrors} from './helpers.imba'
$node$ import {writeHTML,renderContext} from 'imba'

export const P = {rows: [], clicks: 0, agree: no}
for i in [0 ... 40]
	P.rows.push("Row {i}")

# A WAV file of 2 seconds of silence (8 kHz, 8 bit, mono) as a data URL.
def silence
	let n = 16000
	let bytes = []
	let text = do(str)
		for c in Array.from(str)
			bytes.push(c.charCodeAt(0))
	let int = do(value,size)
		for i in [0 ... size]
			bytes.push((value >> (8 * i)) & 255)
	text('RIFF')
	int(36 + n,4)
	text('WAVEfmt ')
	int(16,4)
	int(1,2)
	int(1,2)
	int(8000,4)
	int(8000,4)
	int(1,2)
	int(8,2)
	text('data')
	int(n,4)
	for i in [0 ... n]
		bytes.push(128)
	return 'data:audio/wav;base64,' + global.btoa(String.fromCharCode(...bytes))

const AUDIO = silence!

tag p-state
	def bump
		P.clicks++

	def render
		<self>
			<h1> "State"
			<p#para> "The quick brown fox jumps over the lazy dog."
			<input#q type='text' placeholder='Search'>
			<input#agree type='checkbox' bind=P.agree>
			<button#go @click=bump> "Clicks: {P.clicks}"
			<details#det>
				<summary> "More"
				<p> "Hidden text"
			<div#scroller>
				for row in P.rows
					<div.row> row
			<audio#media loop=yes muted=yes src=AUDIO>
			<div#tall> "end"

# The body of a state page: the styles and the server HTML of `<p-state>`.
export def stateHTML
	renderContext.context = null
	let html = writeHTML(<p-state>,adoptable: yes).html
	return '<style>#scroller{height:200px;overflow:auto} #tall{height:2000px}</style><div id="app">' + html + '</div>'

# The visitor acts on the server HTML in the mode `mode`. Then the page
# adopts the HTML, and the run returns the state of the page:
#   focus: the visitor types "hello world" into the input and moves the
#     caret 2 places to the left
#   select: the visitor checks the box, opens the details and selects the
#     text "quick brown"
# In both modes the window scrolls to 600 px, the list scrolls to 300 px,
# and the audio plays.
export def runState mode
	await spec.page.setViewport(width: 800, height: 600)
	let app = global.document.getElementById('app')
	let root = app.querySelector('p-state')
	let el = do(selector) app.querySelector(selector)
	let input = el('#q')
	let media = el('#media')
	let errors = trapErrors!
	let res = {}
	try
		if mode == 'focus'
			await spec.click('#q')
			await spec.keyboard.type('hello world')
			await spec.keyboard.press('ArrowLeft')
			await spec.keyboard.press('ArrowLeft')
		else
			await spec.click('#agree')
			await spec.click('summary')
		global.scrollTo(0,600)
		el('#scroller').scrollTop = 300
		if mode == 'select'
			let range = global.document.createRange!
			range.setStart(el('#para').firstChild,4)
			range.setEnd(el('#para').firstChild,15)
			global.getSelection!.removeAllRanges!
			global.getSelection!.addRange(range)
		# the page plays no sound
		media.muted = yes
		await media.play!
		let start = global.performance.now!
		while media.currentTime < 0.2 and global.performance.now! - start < 3000
			await wait(20)
		let records = []
		let observer = new global.MutationObserver(do(list) records.push(...list))
		observer.observe(app,subtree: yes, childList: yes)
		adopt(root)
		await frame!
		await frame!
		await wait(300)
		records.push(...observer.takeRecords!)
		observer.disconnect!
		res.nodesAdded = 0
		res.nodesRemoved = 0
		for m in records
			res.nodesAdded += m.addedNodes.length
			res.nodesRemoved += m.removedNodes.length
		let selection = global.getSelection!
		res.rendered = root.rendered?
		res.sameInput = el('#q') === input
		res.focusKept = global.document.activeElement === input
		res.value = input.value
		res.caret = [input.selectionStart,input.selectionEnd]
		res.selection = String(selection)
		res.selectionInPage = selection.rangeCount > 0 and global.document.contains(selection.anchorNode)
		res.windowScroll = Math.round(global.scrollY)
		res.elementScroll = Math.round(el('#scroller').scrollTop)
		res.detailsOpen = el('#det').open
		res.checked = el('#agree').checked
		res.bound = P.agree
		res.sameMedia = el('#media') === media
		res.mediaPlaying = !media.paused
		# the first click after the adoption
		await spec.click('#go')
		await wait(50)
		res.button = el('#go').textContent
	finally
		media.pause!
		res.errors = errors.stop!
	return res
