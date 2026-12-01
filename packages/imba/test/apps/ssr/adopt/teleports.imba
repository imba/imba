# The case `teleports` and its fault, on a page of their own: the content of
# `<global>` and `<teleport>` goes into the body and into `#modal`, outside
# the root of the case.
# The test runner loads `imba/adopt` for a page that imports it.
import 'imba/adopt'
import {caseHTML,runElement,runCase} from './cases.imba'
import {difference} from './helpers.imba'

# The fault: the server has content in the element of the teleport.
const FAULT = ['<i-teleport class="_ssr_" style="display:none !important;"></i-teleport>', '<i-teleport class="_ssr_" style="display:none !important;"><a-modal class="_ssr_"><p>modal Ada</p></a-modal></i-teleport>']

export def server
	let html = caseHTML('teleports')
	let changed = html.replace(...FAULT)
	let body = '<div id="modal"></div>' + runElement('case-teleports',html) + runElement('fault-teleports-hook-content',changed,changed != html)
	return {body: body, attributes: {'data-imba-adopt': ''}}

let caseRun = null
def result
	caseRun ||= runCase('case-teleports','teleports')

let faultRun = null
def faultResult
	faultRun ||= runCase('fault-teleports-hook-content','teleports')

# Whether `list` has two equal texts that contain `text`: the copy of the
# adoption and the copy of the client render.
def twoEqual list, text
	list.length == 2 and list[0] == list[1] and list[0].includes(text)

describe "case teleports" do
	test "the browser upgrades the server root, and the adoption mounts it" do
		let r = await result!
		assert r.upgraded
		assert r.mounted

	test "the adoption keeps each server node and makes only the content of the hooks" do
		let r = await result!
		eq r.kept, r.total
		eq r.addedInRoot, 0
		eq r.created, r.addedOutside

	test "the dev report is empty" do
		let r = await result!
		eq r.kinds, []

	test "the page equals a client render" do
		let r = await result!
		eq difference(r.adopted,r.expected), null

	test "the page equals a client render after an update" do
		let r = await result!
		eq difference(r.adoptedAfter,r.expectedAfter), null

	test "the components mount as in a client render" do
		let r = await result!
		eq r.mounts.adopted, r.mounts.fresh

	test "the global hook gets the event of the window" do
		let r = await result!
		eq r.hits, 1

	test "the content of the hooks equals the content of a client render" do
		let r = await result!
		assert twoEqual(r.copies.glob,'Ada')
		assert twoEqual(r.copies.modal,'Ada')

	test "the content of the hooks equals the content of a client render after an update" do
		let r = await result!
		assert twoEqual(r.copiesAfter.glob,'Eve')
		assert twoEqual(r.copiesAfter.modal,'Eve')

	test "the adoption moves no server node" do
		let r = await result!
		eq r.movedNodes, []

	test "a kept element gets a class write only when its class names change" do
		let r = await result!
		eq r.classWrites.examples, []

	test "the run has no error" do
		let r = await result!
		eq r.errors, []

describe "fault teleports/hook-content" do
	test "the change of the fault is in the server HTML" do
		eq document.getElementById('fault-teleports-hook-content').dataset.changed, 'yes'

	test "the dev report has an entry of each kind in extra" do
		let r = await faultResult!
		eq ['extra'].filter(do !r.kinds.includes($1)), []

	test "the page equals a client render" do
		let r = await faultResult!
		eq difference(r.adopted,r.expected), null

	test "the page equals a client render after an update" do
		let r = await faultResult!
		eq difference(r.adoptedAfter,r.expectedAfter), null

	test "a kept element gets a class write only when its class names change" do
		let r = await faultResult!
		eq r.classWrites.examples, []

	test "the run has no error" do
		let r = await faultResult!
		eq r.errors, []
