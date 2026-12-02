# Before the adoption, the visitor types into an input and moves the caret.
# The adoption keeps the input, its text, the caret and the focus, the
# scroll positions and the playing audio.
# The test runner loads `imba/adopt` for a page that imports it.
import 'imba/adopt'
import {stateHTML,runState} from './state-page.imba'

export def server
	{body: stateHTML!, attributes: {'data-imba-adopt': ''}}

let run = null
def result
	run ||= runState('focus')

test "the adoption renders the root and adds or removes no node" do
	let r = await result!
	eq r.rendered, yes
	eq r.nodesAdded, 0
	eq r.nodesRemoved, 0

test "the input keeps the typed text, the caret and the focus" do
	let r = await result!
	eq r.sameInput, yes
	eq r.value, 'hello world'
	eq r.caret, [9,9]
	eq r.focusKept, yes

test "the window and the list keep their scroll positions" do
	let r = await result!
	eq r.windowScroll, 600
	eq r.elementScroll, 300

test "the audio element stays and plays" do
	let r = await result!
	eq r.sameMedia, yes
	eq r.mediaPlaying, yes

test "the button gets the first click after the adoption" do
	let r = await result!
	eq r.button, 'Clicks: 1'

test "the run has no error" do
	let r = await result!
	eq r.errors, []
