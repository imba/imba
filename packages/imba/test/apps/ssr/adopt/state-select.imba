# Before the adoption, the visitor checks a box, opens a `details` element
# and selects a text. The adoption keeps the checked box, the open details,
# the selection, the scroll positions and the playing audio.
# The test runner loads `imba/adopt` for a page that imports it.
import 'imba/adopt'
import {stateHTML,runState} from './state-page.imba'

export def server
	{body: stateHTML!, attributes: {'data-imba-adopt': ''}}

let run = null
def result
	run ||= runState('select')

test "the adoption renders the root and adds or removes no node" do
	let r = await result!
	eq r.rendered, yes
	eq r.nodesAdded, 0
	eq r.nodesRemoved, 0

test "the box stays checked, and its bind gets the value" do
	let r = await result!
	eq r.checked, yes
	eq r.bound, yes

test "the details element stays open" do
	let r = await result!
	eq r.detailsOpen, yes

test "the selected text stays selected" do
	let r = await result!
	eq r.selection, 'quick brown'
	eq r.selectionInPage, yes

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
