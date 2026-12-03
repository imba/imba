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
#   addedInRoot: the nodes in the root after the adoption that were not in
#     the page before
#   texts: the text nodes that the page makes during the adoption
#   kinds: the kinds of the entries of the dev report, in order
const EXPECT = {
	# The claim makes no node, and `rendered` makes the two notes (2 elements).
	# The server does not call `rendered`, so its HTML has no copy of them.
	outside: {claimCreated: 0, created: 2}
	# A method makes a tag that no render places, and that tag takes the
	# server element of the next tag. The claim makes the returned tag (3
	# nodes) again before that server element, and removes that server
	# element (3 nodes). The server <em> stays.
	dropped: {created: 3, removed: 3, kinds: ['element','extra']}
	# The same shape with a plain element: the tag that no render places sets
	# its text in the server <b> (text). The claim makes the returned <b> (3
	# nodes) again and removes that server <b> (4 nodes).
	'dropped-el': {created: 3, removed: 4, kinds: ['text','element','extra']}
	# The claim keeps each server node. A static text in a fragment that the
	# code places later ("f ", "y", and "p " in the 4 items of the 2 lists)
	# and a text that a method returns in a branch ("label Ada") get a new
	# text node first. The call that places such a node puts the server text
	# in its place, so the page gets no new node.
	'mixed-parts': {created: 7, texts: 7, claimCreated: 0, addedInRoot: 0}
	# In each of the two fragments: a new text node for "f " first (as in
	# mixed-parts), and new nodes for the text that `label` returns, the text
	# of S.name and the empty `if` (2 texts and 1 comment). These three take
	# the places of their server nodes.
	'mixed-new': {created: 8, claimCreated: 6, addedInRoot: 6, removed: 6}
	# The creation call of the tag that `maybe` returns takes the first empty
	# comment of the server, which is the place of the `if`. So the `if` gets
	# a new empty comment, and the claim removes the last empty comment of the
	# server.
	'mixed-empty': {created: 1, claimCreated: 1, addedInRoot: 1, removed: 1, kinds: ['comment','extra']}
	# In each paragraph, the tag that a method makes takes the server <b> of
	# the next element and sets its first text (text). The claim makes that
	# <b> again with its 2 texts (element), and removes the server <b> with its
	# 3 children (extra). The <u> after it stays.
	'mixed-dropped': {created: 6, claimCreated: 2, addedInRoot: 6, removed: 8, kinds: ['text','element','text','element','extra','extra']}
	# The claim keeps each server node. Each text or value item of a list
	# that the code places later (in a branch, or in a fragment in a branch)
	# and the static text "f " of that fragment get a new node first (9 texts
	# and 1 comment). The call that places the list puts the server node in
	# its place, so the page gets no new node.
	'loop-text': {created: 10, texts: 9, claimCreated: 0, addedInRoot: 0}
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

		if o.addedInRoot !== undefined
			test "the root gets {plural(o.addedInRoot,'new node')}" do
				let r = await result(name)
				eq r.addedInRoot, o.addedInRoot

		if o.texts !== undefined
			test "the page makes {plural(o.texts,'text node')}" do
				let r = await result(name)
				eq r.count.createTextNode, o.texts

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

		test "a kept element gets a class write only when its class names change" do
			let r = await result(name)
			eq r.classWrites.examples, []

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

		if name == 'root-site'
			test "the root gets the color of the inline style of its call site" do
				let r = await result(name)
				eq r.color, r.colorFresh
				assert r.color != 'rgb(0, 0, 0)'

		if name == 'events'
			test "the handlers of the page get the clicks and the typed value" do
				let r = await result(name)
				eq r.clicks, 2
				eq r.bound, 'Typed'

		if name == 'loop-text'
			test "the update keeps each server node" do
				let r = await result(name)
				eq r.keptAfterUpdate, r.total

		if name == 'hook-class'
			test "the rendered hook sees the classes of a client render" do
				let r = await result(name)
				eq r.seen.adopted.length, 1
				eq r.seen.adopted, r.seen.fresh
