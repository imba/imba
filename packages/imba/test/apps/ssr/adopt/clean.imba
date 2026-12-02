# The adoption of the server HTML of each case, with no fault in the HTML:
# the browser keeps the server nodes, and the page equals a client render.
# The test runner loads `imba/adopt` for a page that imports it.
import 'imba/adopt'
import {CASES,caseHTML,runElement,runCase} from './cases.imba'
import {difference} from './helpers.imba'

# The cases with effects on the whole document have their own page.
const OWN_PAGE = ['teleports']

export def server
	let body = ''
	for c in CASES
		continue if OWN_PAGE.includes(c.name)
		body += runElement("case-{c.name}",caseHTML(c.name))
	return {body: body, attributes: {'data-imba-adopt': ''}}

const runs = {}
def result name
	runs[name] ||= runCase("case-{name}",name)

for c in CASES
	continue if OWN_PAGE.includes(c.name)
	let name = c.name

	describe "case {name}" do
		test "the browser upgrades the server root, and the adoption mounts it" do
			let r = await result(name)
			assert r.upgraded
			assert r.mounted

		test "the adoption keeps each server node and makes no node" do
			let r = await result(name)
			eq r.created, 0
			eq r.total - r.kept, 0

		test "the dev report is empty" do
			let r = await result(name)
			eq r.kinds, []

		test "the page equals a client render" do
			let r = await result(name)
			eq difference(r.adopted,r.expected), null

		test "the page equals a client render after an update" do
			let r = await result(name)
			eq difference(r.adoptedAfter,r.expectedAfter), null

		test "the components mount as in a client render" do
			let r = await result(name)
			eq r.mounts.adopted, r.mounts.fresh

		test "the adoption moves no server node" do
			let r = await result(name)
			eq r.movedNodes, []

		test "the run has no error" do
			let r = await result(name)
			eq r.errors, []

		if name == 'events'
			test "the handlers of the page get the clicks and the typed value" do
				let r = await result(name)
				eq r.clicks, 2
				eq r.bound, 'Typed'
