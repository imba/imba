# The adoption of the server HTML of each case, with no fault in the HTML:
# the browser keeps the server nodes, and the page equals a client render.
# The test runner loads `imba/adopt` for a page that imports it.
import 'imba/adopt'
import {CASES,caseHTML,runElement,runCase,easeFaults} from './cases.imba'
import {difference,plural} from './helpers.imba'

# The cases with effects on the whole document have their own page.
const OWN_PAGE = ['teleports']

# What the adoption of a case does when it differs from the default: no new
# node, no removed server node and an empty dev report.
#   created: the nodes that the page makes during the adoption
#   claimCreated: the nodes that the claim makes (`created` of the result)
#   removed: the server nodes that the adoption removes
#   kinds: the kinds of the entries of the dev report, in order
const EXPECT = {
	# The claim makes no node, and `rendered` makes the two notes (2 elements).
	# The server does not call `rendered`, so its HTML has no copy of them.
	outside: {claimCreated: 0, created: 2}
	# A method makes a tag that no render places, and that tag takes the
	# server element of the next tag. The claim makes the returned tag again
	# before that server element, and removes that server element. The claim
	# also makes the next <em> again.
	dropped: {created: 4, removed: 5, kinds: ['element','element','extra']}
	# The same shape with a plain element: the tag that no render places sets
	# its text in the server <b> (text).
	'dropped-el': {created: 4, removed: 6, kinds: ['text','element','element','extra']}
}

export def server
	let body = ''
	for c in CASES
		continue if OWN_PAGE.includes(c.name)
		body += runElement("case-{c.name}",caseHTML(c.name))
	return {body: body, attributes: {'data-imba-adopt': ''}}

const runs = {}
def result name
	runs[name] ||= runCase("case-{name}",name)

def nodesText o
	return "the adoption keeps each server node and makes no node" if o.created == 0 and o.removed == 0
	"the adoption makes {plural(o.created,'node')} and removes {plural(o.removed,'server node')}"

for c in CASES
	continue if OWN_PAGE.includes(c.name)
	let name = c.name
	let o = Object.assign({created: 0, removed: 0, kinds: []},EXPECT[name])

	describe "case {name}" do
		test "the browser upgrades the server root, and the adoption mounts it" do
			let r = await result(name)
			assert r.upgraded
			assert r.mounted

		test(nodesText(o)) do
			let r = await result(name)
			eq r.created, o.created
			eq r.total - r.kept, o.removed

		if o.claimCreated !== undefined
			test "the claim makes {plural(o.claimCreated,'node')}" do
				let r = await result(name)
				eq r.stats.created, o.claimCreated

		test(o.kinds.length ? "the dev report has the entries {o.kinds.join(', ')}" : "the dev report is empty") do
			let r = await result(name)
			eq r.kinds, o.kinds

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

		if name == 'sources'
			test "the adoption keeps the HTML of the source and does not call the render function" do
				let r = await result(name)
				eq r.sourceRenders, 0
				eq r.count.innerHTML, 0

		if name == 'eased'
			test "the elements with ease enter one time with no transition, as at the end of a client render" do
				let r = await result(name)
				eq easeFaults(r), []

		if name == 'events'
			test "the handlers of the page get the clicks and the typed value" do
				let r = await result(name)
				eq r.clicks, 2
				eq r.bound, 'Typed'
