# A visitor can open or close a `details` before the adoption: the render then
# writes the open state of the server. The adoption keeps the state of the
# visitor, and sends `toggle` to the element after the claim, so that a
# handler takes the state. In the case `details` of cases.imba, `.mod` has a
# `toggle` handler that sets a field of its component, and `.other` has none.
import {adopt} from 'imba/adopt'
import {S,setState,caseHTML,runElement} from './cases.imba'
import {frame,wait,trapErrors} from './helpers.imba'

export def server
	return {body: runElement('details',caseHTML('details')), attributes: {'data-imba-adopt': ''}}

# The open state of `.mod` and of `.other` in `root`.
def openState root
	[root.querySelector('details.mod').open, root.querySelector('details.other').open]

# The visitor opens `.mod` and closes `.other` with clicks on their summaries.
# Then the page adopts the HTML.
def run
	setState('details')
	let app = global.document.getElementById('details')
	let root = app.firstElementChild
	let errors = trapErrors!
	let res = {}
	try
		await spec.click('#details details.mod > summary')
		await spec.click('#details details.other > summary')
		# the browser sends `toggle` for the clicks before the adoption, when no
		# handler listens
		await wait(50)
		res.before = openState(root)
		adopt(root)
		res.afterAdopt = openState(root)
		res.toggles = S.toggles.slice!
		await imba.commit!
		await frame!
		res.afterCommit = openState(root)
		res.rows = root.querySelectorAll('details.mod li').length
		res.togglesAfter = S.toggles.slice!
	finally
		res.errors = errors.stop!
	return res

let runs = null
def result
	runs ||= run!

test "the visitor opened .mod and closed .other before the adoption" do
	let r = await result!
	eq r.before, [yes,no]

test "the adoption keeps the open state that the visitor gave each details" do
	let r = await result!
	eq r.afterAdopt, [yes,no]
	eq r.afterCommit, [yes,no]

test "the toggle handler of .mod gets one ToggleEvent with the state open" do
	let r = await result!
	eq r.toggles, ['ToggleEvent open']
	eq r.togglesAfter, ['ToggleEvent open']

test "after the commit, .mod shows its rows" do
	let r = await result!
	eq r.rows, 1

test "the run has no error" do
	let r = await result!
	eq r.errors, []
