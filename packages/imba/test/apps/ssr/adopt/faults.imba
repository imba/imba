# The adoption of server HTML with a fault: the adoption repairs the page, so
# that it equals a client render, and the dev report names each repair.
# The test runner loads `imba/adopt` for a page that imports it.
import 'imba/adopt'
import {caseHTML,runElement,runCase,easeFaults,innerHTMLArticle} from './cases.imba'
import {difference,plural} from './helpers.imba'

# A fault: the case, the name of the fault, the kinds of the dev report
# entries, the change of the server HTML as the arguments of `replace`, and
# options:
#   created: the nodes that the page makes during the adoption
#   removed: the server nodes that the adoption removes
#   only: the dev report has only the given kinds, in that order
#   sourceRenders: the calls of the render function of `renderHTML`
#   writes: the values that the adoption writes with `innerHTML=`
#   ease: the elements with `ease` pass the checks of case `eased`
const FAULTS = [
	['static', 'other-element', ['element'], ['<p class="lead">Static text</p>', '<div class="lead">Static text</div>']]
	['static', 'missing-element', ['element'], ['<hr>', '']]
	['static', 'extra-element', ['extra'], ['</a-static>', '<i>extra</i></a-static>']]
	['static', 'static-class', ['class'], ['<p class="lead">', '<p class="laed">']]
	['static', 'static-class-extra', ['class'], ['<p class="lead">', '<p class="lead x">']]
	['static', 'static-text', ['text'], ['<h1>Title</h1>', '<h1>Titel</h1>']]
	['text', 'other-text', ['text'], ['Hello <!--|-->Ada', 'Hello <!--|-->Eve']]
	['text', 'no-separator', ['text'], ['Ada<!--|-->Lovelace', 'AdaLovelace']]
	['attrs', 'dynamic-class', ['class'], ['class="box  on  tone-red"', 'class="box tone-red"']]
	['attrs', 'attribute', ['attribute'], ['title="Ada"', 'title="Eve"']]
	['branches', 'other-branch', ['element'], ['<b class="yes">on</b>', '<i class="no">off</i>']]
	['branches', 'element-for-null', ['comment'], ['<!---->', '<span class="never">never</span>']]
	['lists', 'fewer-items', ['element','end'], ['<h3>C</h3>', '']]
	['lists', 'more-items', ['extra'], ['<h3>C</h3>', '<h3>C</h3><h3>D</h3>']]
	['lists', 'missing-end', ['end'], ['<!--list-->', '']]
	['lists', 'keyed-fewer', ['element'], ['<li><a-row class="_ssr_ row"><span class="title">C</span><!----></a-row></li>', '']]
	# the class of the style of a-leaf is a hash of the compiler: any class
	['components', 'missing-component', ['element'], [new RegExp('<a-leaf class="_ssr_ [^"]*big"><span>London</span></a-leaf>'), '']]
	['slots', 'no-slot-marker', ['extra'], ['<!--[1-->', '']]
	['slots', 'slot-text', ['text'], ['only text <!--|-->Ada', 'only text <!--|-->Eve']]
	# the server has an empty comment in place of an element that an inline
	# expression returns: the made element takes the place of the comment, and
	# the next element of the server stays for the next call
	['dynamic', 'null-for-element', ['element'], ['<b class="dyn">on</b>', '<!---->'], {created: 2, removed: 1, only: yes}]
	['svg', 'svg-attribute', ['attribute'], ['r="2"', 'r="9"']]
	['components', 'extra-component', ['extra'], ['</a-components>', '<a-field class="_ssr_"><i>field</i></a-field></a-components>']]
	['regions', 'changed-hash', ['html'], [new RegExp('(<article class="md" data-ssr-h=")[^"]+'), '$1x']]
	['regions', 'no-hash', ['html'], [new RegExp('<article class="md" data-ssr-h="[^"]+">'), '<article class="md">']]
	['regions', 'svg-src-hash', ['html'], [new RegExp('(<svg class="mark" data-ssr-h=")[^"]+'), '$1x']]
	['regions', 'svg-src-attribute', ['attribute'], ['fill="none"', 'fill="red"']]
	# the server has another hash of the source, or no hash: the adoption calls
	# the render function and writes its HTML
	['sources', 'changed-source', ['html'], [new RegExp('(<article class="src" data-ssr-s=")[^"]+'), '$1x'], {sourceRenders: 1, writes: 1, created: 0, removed: 8, only: yes}]
	['sources', 'no-source-mark', ['html'], [new RegExp('(<article class="src") data-ssr-s="[^"]+"'), '$1'], {sourceRenders: 1, writes: 1, created: 0, removed: 8, only: yes}]
	# a server that set the same HTML with `innerHTML=`: the adoption calls the
	# render function, and keeps the server nodes of the same HTML
	['sources', 'html-hash', [], [new RegExp('<article class="src" data-ssr-s="[^"]+">(.*?)</article>'), do(m,inner) innerHTMLArticle(inner)], {sourceRenders: 1, writes: 0, created: 0, removed: 0, only: yes}]
	# the server has another element in place of a component with `ease`: the
	# claim makes the component, and it takes the place of that element
	['eased', 'other-card', ['element'], [new RegExp('<a-ease-card [^>]*>.*?</a-ease-card>'), '<div class="x">card</div>'], {removed: 2, only: yes, ease: yes}]
	# the server has another element in place of the element in a branch: the
	# claim makes that element, and it takes the place of the server element
	['eased', 'other-tip', ['element'], [new RegExp('<p class="tip [^"]*">.*?</p>'), '<div class="x">tip</div>'], {removed: 2, only: yes, ease: yes}]
	# the server has a copy of the node that `rendered` appends: the adoption
	# removes the copy, and the node that `rendered` appends stays
	['outside', 'copy-of-rendered-node', ['extra'], ['<b>Ada</b>', '<b>Ada</b><i class="note">note</i>'], {created: 2, removed: 2, only: yes}]
	['refs-early', 'taken-early', ['element'], ['<a-early-nav class="_ssr_ first"><b>nav</b><!----></a-early-nav>', '']]
	['dynname', 'extra-in-dynamic', ['extra'], ['<b>x</b>', '<b>x</b><i>extra</i>']]
	['slotdyn', 'other-slot-dynamic', ['element'], ['<a-sd-leaf class="_ssr_"><i>Ada</i></a-sd-leaf>', '<div class="leaf">Ada</div>']]
	# a server element that no render places, before an element that the render places
	['lists', 'extra-between', ['extra'], ['<h3>B</h3>', '<hr><h3>B</h3>'], {created: 0, removed: 1, only: yes}]
	# the next server element has the tag name but other static classes: it is
	# the element of the next creation call, so the claim makes the element at
	# the cursor
	['text', 'other-tag-before-same-tag', ['element'], ['<p class="one">Hello <!--|-->Ada</p>', '<div class="one">Hello <!--|-->Ada</div>'], {only: yes}]
	['components', 'extra-between', ['extra'], [new RegExp('(<a-leaf class="_ssr_ [^"]*big"><span>London</span></a-leaf>)'), '<hr>$1'], {created: 0, removed: 1, only: yes}]
	# the server has another element in place of the first element of a branch,
	# after a text: the claim makes that element, and it takes the place of the
	# server element
	['mixed', 'other-branch-element', ['element'], ['<span class="m">more</span>', '<em class="m">more</em>'], {created: 1, removed: 2, only: yes}]
	# the server has an empty comment in place of the first element of a
	# branch, and the next element of the branch has the same tag name: the
	# claim makes the first element, and it takes the place of the comment
	['mixed', 'null-for-branch-element', ['element'], ['<span class="m">more</span>', '<!---->'], {created: 1, removed: 1, only: yes}]
	# the server has an element after the place of a tag that no render
	# places: the claim removes both
	['mixed-dropped', 'extra-after-dropped', ['text','element','text','element','extra','extra','extra'], ['<b class="x">real <!--|-->Ada</b></p>', '<b class="x">real <!--|-->Ada</b><i>extra</i></p>'], {created: 6, removed: 10, only: yes}]
	# the server has another text in a list of a branch: the adoption repairs
	# that text and keeps the other server nodes
	['loop-text', 'other-item-text', ['text'], ['<p class="branch">a <!--|-->x ', '<p class="branch">a <!--|-->q '], {created: 10, removed: 0, only: yes}]
	# the server has an empty comment in place of the element of a branch at
	# the end of its parent: the claim makes the element, and it takes the
	# place of the comment
	['branch-end', 'null-at-end', ['element'], ['<b class="dyn">on</b>', '<!---->'], {created: 1, removed: 1, only: yes}]
	# the server has an empty comment in place of the element of a branch
	# before a text: the claim makes the element, it takes the place of the
	# comment, and the server text stays
	['branch-end', 'null-before-text', ['element'], ['<i class="dyn">on</i>', '<!---->'], {created: 1, removed: 1, only: yes}]
]

def runId name, fault
	"fault-{name}-{fault}"

export def server
	let body = ''
	for [name,fault,kinds,change] in FAULTS
		let html = caseHTML(name)
		let changed = html.replace(change[0],change[1])
		body += runElement(runId(name,fault),changed,changed != html)
	return {body: body, attributes: {'data-imba-adopt': ''}}

const runs = {}
def result id, name
	runs[id] ||= runCase(id,name)

for [name,fault,kinds,change,options] in FAULTS
	let id = runId(name,fault)
	let o = options or {}

	describe "fault {name}/{fault}" do
		test "the change of the fault is in the server HTML" do
			eq document.getElementById(id).dataset.changed, 'yes'

		if o.only
			test(kinds.length ? "the dev report has the entries {kinds.join(', ')}" : "the dev report is empty") do
				let r = await result(id,name)
				eq r.kinds, kinds
		else
			test "the dev report has an entry of each kind in {kinds.join(', ')}" do
				let r = await result(id,name)
				eq kinds.filter(do !r.kinds.includes($1)), []

		if o.created !== undefined
			test "the page makes {plural(o.created,'node')}" do
				let r = await result(id,name)
				eq r.created, o.created

		if o.removed !== undefined
			test "the adoption removes {plural(o.removed,'server node')}" do
				let r = await result(id,name)
				eq r.total - r.kept, o.removed

		if o.sourceRenders !== undefined
			test "the adoption calls the render function of the source {plural(o.sourceRenders,'time')}" do
				let r = await result(id,name)
				eq r.sourceRenders, o.sourceRenders

		if o.writes !== undefined
			test "the adoption writes innerHTML {plural(o.writes,'time')}" do
				let r = await result(id,name)
				eq r.count.innerHTML, o.writes

		if o.ease
			test "the elements with ease enter one time with no transition, as at the end of a client render" do
				let r = await result(id,name)
				eq easeFaults(r), []

		test "the page equals a client render" do
			let r = await result(id,name)
			eq difference(r.adopted,r.expected), null

		test "the page equals a client render after an update" do
			let r = await result(id,name)
			eq difference(r.adoptedAfter,r.expectedAfter), null

		test "a kept element gets a class write only when its class names change" do
			let r = await result(id,name)
			eq r.classWrites.examples, []

		test "the run has no error" do
			let r = await result(id,name)
			eq r.errors, []
