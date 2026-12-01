# The adoption of components that call `suspend!` in `setup`: a suspended
# component keeps its server nodes until a trigger calls `unsuspend!`, and
# its parent still sets its props. Each run adopts its own copy of the
# server HTML of `<s-page>`. A card is 800 px high, so the viewport shows
# one card.
import {adopt} from 'imba/adopt'
import {startCounting,stopCounting,created,ser,allNodes,frame,wait,watchClasses,trapErrors,adoptAndWait} from './helpers.imba'
$node$ import {writeHTML,renderContext} from 'imba'

# The state of the cards:
#   lazy: a card calls `suspend!` in `setup`
#   trigger: the event that calls `unsuspend!` (none, visible, idle or use)
#   log: the mount, unmount, activation and click of each component
const S = {}

def resetSuspend
	S.lazy = no
	S.trigger = 'none'
	S.log = []
	S.cards = [{id: 1, title: 'One', note: 'a'}, {id: 2, title: 'Two', note: 'b'}, {id: 3, title: 'Three', note: 'c'}]

resetSuspend!

tag s-badge
	prop n
	def mount
		S.log.push("mount badge {n}")
	def render
		<self> <b> "#{n}"

tag s-card
	prop card
	prop note
	clicks = 0

	def setup
		if S.lazy
			suspend!
			arm!

	# Calls `activate` when the event of `S.trigger` happens.
	def arm
		if S.trigger == 'visible'
			#io = new global.IntersectionObserver(seen.bind(self))
			#io.observe(self)
		elif S.trigger == 'idle'
			global.requestIdleCallback(activate.bind(self))
		elif S.trigger == 'use'
			addEventListener('pointerdown',activate.bind(self),{capture: yes, once: yes})

	def seen entries
		return unless entries.some(do(e) e.isIntersecting)
		#io.disconnect!
		activate!

	def activate
		return unless suspended?
		S.log.push("activate {card.id}")
		unsuspend!

	def mount
		S.log.push("mount card {card.id}")

	def unmount
		S.log.push("unmount card {card.id}")

	def bump
		clicks++
		S.log.push("click {card.id}")

	def render
		<self>
			<h3> card.title
			<p.note> note
			<button @click=bump> "Clicks: {clicks}"
			if card.id == 2
				<em> "two"
			<s-badge n=card.id>

tag s-page
	def render
		<self>
			<h1> "Cards"
			for c in S.cards
				<s-card card=c note=c.note>

# The runs that adopt server HTML. Run F is a client render.
const RUNS = ['A','B','C','D','E','G','H']

export def server
	resetSuspend!
	renderContext.context = null
	let html = writeHTML(<s-page>,adoptable: yes).html
	let body = '<style>s-card{display:block;height:800px}</style>'
	for id in RUNS
		body += "<div id=\"suspend-{id}\">{html}</div>"
	return {body: body, attributes: {'data-imba-adopt': ''}}

# ---------------------------------------------------------------------------

def cardsIn el
	Array.from(el.querySelectorAll('s-card'))

def state el
	{rendered: el.rendered?, suspended: el.suspended?, mounted: el.mounted?, cls: el.getAttribute('class')}

# Whether the card of the snapshot `s` has the same nodes in the same order.
def sameNodes s
	let now = allNodes(s.el)
	now.length == s.nodes.length and now.every(do(node,i) node === s.nodes[i])

# Whether the card of the snapshot `s` has the same nodes and the same
# content.
def untouched s
	sameNodes(s) and ser(s.el) === s.ser

# Records the changes in the element `el`. `inside(card)` counts the records
# of the nodes in `card`, without the records of `card` itself.
def watchChanges el
	let records = []
	let observer = new global.MutationObserver(do(list) records.push(...list))
	observer.observe(el,subtree: yes, childList: yes, attributes: yes, characterData: yes)
	return {
		inside: do(card)
			records.push(...observer.takeRecords!)
			records.filter(do $1.target !== card and card.contains($1.target)).length
		stop: do observer.disconnect!
	}

# Whether the card `el` has the content of a client render of a card with
# the same props. Call it while the page does not count the nodes that it
# makes. The log lines of the client render do not stay.
def sameAsClient el, fresh
	let lazy = S.lazy
	let n = S.log.length
	S.lazy = no
	let card = <s-card card=el.card note=el.note>
	imba.mount(card,fresh)
	let same = ser(el) === ser(card)
	card.remove!
	S.log.length = n
	S.lazy = lazy
	return same

# The records of one run, before its adoption: the root in the element `id`,
# the nodes and the content of each card, the changes in the element, the
# class writes and the errors. `fresh` holds the client renders.
def openRun id
	# The test spec asks for a commit at the end of each group of tests. That
	# commit renders the scheduled roots at the next frame. It must come
	# before the adoption, not while a part of the adoption waits.
	await imba.commit!
	let app = global.document.getElementById(id)
	let root = app.querySelector('s-page')
	let snaps = cardsIn(app).map do(el) {el: el, nodes: allNodes(el), ser: ser(el)}
	let fresh = global.document.createElement('div')
	global.document.body.appendChild(fresh)
	return {
		app: app
		root: root
		snaps: snaps
		nodes: new Set(allNodes(root))
		changes: watchChanges(app)
		classes: watchClasses(app)
		errors: trapErrors!
		fresh: fresh
	}

# Ends the run `r`: copies the log to `res` and removes the elements of the
# run. Later commits must not render the page of `r` with the state of
# another run. The wait lets the components that wait for a later task
# render and mount before the copy of the log.
def closeRun r, res
	stopCounting!
	await wait(50)
	res.log = S.log.slice!
	r.changes.stop!
	r.app.remove!
	r.fresh.remove!
	await imba.commit!
	res.errors = r.errors.stop!

# The state of the card `el` with the index `i` during the hold.
def hold r, el, i
	let props = el.card === S.cards[i] and el.note === S.cards[i].note
	Object.assign(state(el),{untouched: untouched(r.snaps[i]), inside: r.changes.inside(el), propsSet: props})

# The classes of the cards in `list` that are suspended and did not render.
def waitingClasses list
	list.filter(do $1.suspended and !$1.rendered).map(do $1.cls)

# Scrolls the window so that the top of `el` is 10 px above the viewport.
# Then the viewport shows `el` and not the card before it.
def scrollToCard el
	global.scrollTo(0,global.scrollY + el.getBoundingClientRect!.top + 10)

def frames n
	for i in [0 ... n]
		await frame!
	return

# A. The adoption holds the cards. A render of the parent changes a prop
# during the hold. Then a direct call of `unsuspend!` activates two cards.
def holdAndUnsuspend
	resetSuspend!
	S.lazy = yes
	let r = await openRun('suspend-A')
	let res = {}
	try
		startCounting!
		let ended = adoptAndWait(adopt,r.root,{dev: yes})
		stopCounting!
		res.created = created!
		res.classWrites = r.classes.end(r.nodes)
		res.doneAtReturn = (await ended).doneAtReturn
		let cards = cardsIn(r.app)
		res.hold = cards.map do(el,i) hold(r,el,i)
		S.cards[2].note = 'changed'
		r.root.render!
		res.parentUpdate = Object.assign(state(cards[2]),{note: cards[2].note, untouched: untouched(r.snaps[2]), inside: r.changes.inside(cards[2])})
		# the props of the first card did not change
		startCounting!
		cards[0].unsuspend!
		stopCounting!
		res.activateSame = Object.assign(state(cards[0]),{created: created!, sameServerNodes: sameNodes(r.snaps[0]), sameAsClient: sameAsClient(cards[0],r.fresh)})
		cards[0].querySelector('button').click!
		await frames(2)
		res.activateSame.button = cards[0].querySelector('button').textContent
		# the note of the third card changed during the hold
		startCounting!
		cards[2].unsuspend!
		stopCounting!
		res.activateChanged = Object.assign(state(cards[2]),{created: created!, note: cards[2].querySelector('.note').textContent, sameAsClient: sameAsClient(cards[2],r.fresh)})
		S.cards = S.cards.slice(0,1)
		r.root.render!
		res.cardsAfterRemove = cardsIn(r.app).length
	finally
		await closeRun(r,res)
	return res

# B. An IntersectionObserver activates the cards that the viewport shows.
def visible
	resetSuspend!
	S.lazy = yes
	S.trigger = 'visible'
	await spec.page.setViewport(width: 800, height: 600)
	let r = await openRun('suspend-B')
	let res = {}
	try
		let cards = cardsIn(r.app)
		scrollToCard(cards[0])
		startCounting!
		await adoptAndWait(adopt,r.root)
		res.classWrites = r.classes.end(r.nodes)
		await frames(4)
		res.first = cards.map do(el,i) Object.assign(state(el),{untouched: untouched(r.snaps[i]), sameServerNodes: sameNodes(r.snaps[i])})
		scrollToCard(cards[2])
		await frames(4)
		stopCounting!
		res.created = created!
		res.third = cards.map do(el,i) Object.assign(state(el),{untouched: untouched(r.snaps[i]), sameServerNodes: sameNodes(r.snaps[i])})
		res.sameAsClient = cards.map do(el)
			return null unless el.rendered?
			sameAsClient(el,r.fresh)
	finally
		await closeRun(r,res)
	return res

# C. `requestIdleCallback` activates each card.
def idle
	resetSuspend!
	S.lazy = yes
	S.trigger = 'idle'
	let r = await openRun('suspend-C')
	let res = {}
	try
		let cards = cardsIn(r.app)
		startCounting!
		let ended = adoptAndWait(adopt,r.root)
		res.renderedAtReturn = cards.map(do $1.rendered?)
		await ended
		res.classWrites = r.classes.end(r.nodes)
		let start = global.performance.now!
		while cards.some(do !$1.rendered?) and global.performance.now! - start < 2000
			await wait(5)
		stopCounting!
		res.created = created!
		res.cards = cards.map do(el,i) Object.assign(state(el),{sameServerNodes: sameNodes(r.snaps[i]), sameAsClient: sameAsClient(el,r.fresh)})
	finally
		await closeRun(r,res)
	return res

# D. A `pointerdown` listener in the capture phase activates a card. The
# click of the same press reaches the handler that the activation render
# adds.
def firstUse
	resetSuspend!
	S.lazy = yes
	S.trigger = 'use'
	let r = await openRun('suspend-D')
	let res = {}
	try
		startCounting!
		await adoptAndWait(adopt,r.root)
		res.classWrites = r.classes.end(r.nodes)
		await spec.click('#suspend-D s-card:nth-of-type(2) button')
		await frames(2)
		stopCounting!
		res.created = created!
		res.cards = cardsIn(r.app).map do(el,i) Object.assign(state(el),{untouched: untouched(r.snaps[i]), sameServerNodes: sameNodes(r.snaps[i]), button: el.querySelector('button').textContent})
	finally
		await closeRun(r,res)
	return res

# E. No card suspends: the claimed cards render and mount at once.
def notLazy
	resetSuspend!
	let r = await openRun('suspend-E')
	let res = {}
	try
		startCounting!
		await adoptAndWait(adopt,r.root)
		stopCounting!
		res.created = created!
		res.classWrites = r.classes.end(r.nodes)
		res.cards = cardsIn(r.app).map do(el,i) Object.assign(state(el),{sameServerNodes: sameNodes(r.snaps[i])})
	finally
		await closeRun(r,res)
	return res

# F. A client render, with no server HTML, of the page with suspended cards.
def clientRender
	await imba.commit!
	resetSuspend!
	S.lazy = yes
	let fresh = global.document.createElement('div')
	global.document.body.appendChild(fresh)
	let errors = trapErrors!
	let res = {}
	try
		imba.mount(<s-page>,fresh)
		let cards = cardsIn(fresh)
		res.before = cards.map do(el) Object.assign(state(el),{children: el.childNodes.length})
		cards[0].unsuspend!
		res.after = Object.assign(state(cards[0]),{children: cards[0].childNodes.length})
		res.log = S.log.slice!
	finally
		fresh.remove!
		await imba.commit!
		res.errors = errors.stop!
	return res

# G. A time budget of 0 ms: the cards suspend in `setup`, so they do not wait
# for a later task.
def budgetZero
	resetSuspend!
	S.lazy = yes
	let r = await openRun('suspend-G')
	let res = {}
	try
		startCounting!
		let result = await adoptAndWait(adopt,r.root,{budget: 0})
		stopCounting!
		res.created = created!
		res.doneAtReturn = result.doneAtReturn
		res.classWrites = r.classes.end(r.nodes)
		let cards = cardsIn(r.app)
		res.hold = cards.map do(el,i) hold(r,el,i)
		startCounting!
		cards[0].unsuspend!
		stopCounting!
		res.activate = Object.assign(state(cards[0]),{created: created!, sameServerNodes: sameNodes(r.snaps[0]), sameAsClient: sameAsClient(cards[0],r.fresh)})
	finally
		await closeRun(r,res)
	return res

# H. A time budget of 0 ms and no lazy card: the app suspends the third card
# while the card waits for its task. That task does not render the card,
# but the card must mount, as in a client render.
def suspendWaiting
	resetSuspend!
	let r = await openRun('suspend-H')
	let res = {}
	try
		let cards = cardsIn(r.app)
		startCounting!
		let ended = adoptAndWait(adopt,r.root,{budget: 0})
		res.renderedAtReturn = cards.map(do $1.rendered?)
		cards[2].suspend!
		let result = await ended
		stopCounting!
		res.created = created!
		res.doneAtReturn = result.doneAtReturn
		res.classWrites = r.classes.end(r.nodes)
		res.cards = cards.map do(el,i) Object.assign(state(el),{untouched: untouched(r.snaps[i])})
		startCounting!
		cards[2].unsuspend!
		stopCounting!
		res.activate = Object.assign(state(cards[2]),{created: created!, sameServerNodes: sameNodes(r.snaps[2]), sameAsClient: sameAsClient(cards[2],r.fresh)})
	finally
		await closeRun(r,res)
	return res

const FLOWS = {A: holdAndUnsuspend, B: visible, C: idle, D: firstUse, E: notLazy, F: clientRender, G: budgetZero, H: suspendWaiting}
const runs = {}
def result id
	runs[id] ||= FLOWS[id]!

# The class of a suspended card in a client render, for each card in `list`.
def clientClasses list
	let cls = (await result('F')).before[0].cls
	list.map(do cls)

const WAITING = {rendered: no, suspended: yes, mounted: yes}
const ACTIVE = {rendered: yes, suspended: no, mounted: yes}

# The fields `rendered`, `suspended` and `mounted` of each card state in
# `list`.
def flags list
	list.map(do {rendered: $1.rendered, suspended: $1.suspended, mounted: $1.mounted})

describe "suspended cards, activated by a call of unsuspend" do
	test "the adoption makes no node, and done runs before adopt returns" do
		let r = await result('A')
		eq r.created, 0
		eq r.doneAtReturn, yes

	test "a suspended card keeps its server nodes, and nothing changes in it" do
		let r = await result('A')
		eq r.hold.map(do $1.untouched), [yes,yes,yes]
		eq r.hold.map(do $1.inside), [0,0,0]

	test "the adoption sets the props of each suspended card" do
		let r = await result('A')
		eq r.hold.map(do $1.propsSet), [yes,yes,yes]

	test "each card stays suspended, does not render, and mounts" do
		let r = await result('A')
		eq flags(r.hold), [WAITING,WAITING,WAITING]

	test "a suspended card has the class of a suspended card in a client render" do
		let r = await result('A')
		let list = waitingClasses(r.hold.concat([r.parentUpdate]))
		eq list, await clientClasses(list)

	test "a render of the parent sets the new prop, and the server nodes of the card stay" do
		let r = await result('A')
		let s = r.parentUpdate
		eq s.note, 'changed'
		eq s.untouched, yes
		eq s.inside, 0
		eq flags([s]), [WAITING]

	test "unsuspend renders a card with the same props with no new node, and its button works" do
		let r = await result('A')
		let s = r.activateSame
		eq flags([s]), [ACTIVE]
		eq s.created, 0
		eq s.sameServerNodes, yes
		eq s.sameAsClient, yes
		eq s.button, 'Clicks: 1'

	test "unsuspend renders a card whose prop changed with no new node, and shows the new prop" do
		let r = await result('A')
		let s = r.activateChanged
		eq flags([s]), [ACTIVE]
		eq s.created, 0
		eq s.note, 'changed'
		eq s.sameAsClient, yes

	test "each card mounts at the end of the adoption, and gets unmount when a render removes it" do
		let r = await result('A')
		eq r.cardsAfterRemove, 1
		eq r.log, ['mount card 1','mount card 2','mount card 3','mount badge 1','click 1','mount badge 3','unmount card 3','unmount card 2']

	test "a kept element gets a class write only when its class names change" do
		let r = await result('A')
		eq r.classWrites.examples, []

	test "the run has no error" do
		let r = await result('A')
		eq r.errors, []

describe "suspended cards, activated when the viewport shows them" do
	test "the card in the viewport activates, and the other cards stay suspended with their server nodes" do
		let r = await result('B')
		eq flags(r.first), [ACTIVE,WAITING,WAITING]
		eq r.first.map(do $1.untouched), [yes,yes,yes]
		eq r.first.map(do $1.sameServerNodes), [yes,yes,yes]

	test "a card that comes into the viewport activates, and a card that did not stays suspended" do
		let r = await result('B')
		eq flags(r.third), [ACTIVE,WAITING,ACTIVE]
		eq r.third[1].untouched, yes
		eq r.third.map(do $1.sameServerNodes), [yes,yes,yes]
		eq r.sameAsClient, [yes,null,yes]

	test "the adoption and the activations make no node" do
		let r = await result('B')
		eq r.created, 0

	test "a suspended card has the class of a suspended card in a client render" do
		let r = await result('B')
		let list = waitingClasses(r.first.concat(r.third))
		eq list, await clientClasses(list)

	test "each card mounts at the end of the adoption" do
		let r = await result('B')
		eq r.log, ['mount card 1','mount card 2','mount card 3','activate 1','mount badge 1','activate 3','mount badge 3']

	test "a kept element gets a class write only when its class names change" do
		let r = await result('B')
		eq r.classWrites.examples, []

	test "the run has no error" do
		let r = await result('B')
		eq r.errors, []

describe "suspended cards, activated when the browser is idle" do
	test "when adopt returns, no card has rendered" do
		let r = await result('C')
		eq r.renderedAtReturn, [no,no,no]

	test "each card activates with its server nodes, and the page makes no node" do
		let r = await result('C')
		eq flags(r.cards), [ACTIVE,ACTIVE,ACTIVE]
		eq r.cards.map(do $1.sameServerNodes), [yes,yes,yes]
		eq r.created, 0

	test "each card equals a client render" do
		let r = await result('C')
		eq r.cards.map(do $1.sameAsClient), [yes,yes,yes]

	test "each card mounts at the end of the adoption, and activates in order" do
		let r = await result('C')
		eq r.log, ['mount card 1','mount card 2','mount card 3','activate 1','mount badge 1','activate 2','mount badge 2','activate 3','mount badge 3']

	test "a kept element gets a class write only when its class names change" do
		let r = await result('C')
		eq r.classWrites.examples, []

	test "the run has no error" do
		let r = await result('C')
		eq r.errors, []

describe "suspended cards, activated at the first use" do
	test "the first press on a card activates it, and the click of that press reaches the new handler" do
		let r = await result('D')
		let s = r.cards[1]
		eq flags([s]), [ACTIVE]
		eq s.button, 'Clicks: 1'
		eq s.sameServerNodes, yes

	test "the other cards stay suspended with their server nodes" do
		let r = await result('D')
		let others = [r.cards[0],r.cards[2]]
		eq flags(others), [WAITING,WAITING]
		eq others.map(do $1.untouched), [yes,yes]
		eq others.map(do $1.button), ['Clicks: 0','Clicks: 0']

	test "the adoption and the activation make no node" do
		let r = await result('D')
		eq r.created, 0

	test "a suspended card has the class of a suspended card in a client render" do
		let r = await result('D')
		let list = waitingClasses(r.cards)
		eq list, await clientClasses(list)

	test "each card mounts at the end of the adoption" do
		let r = await result('D')
		eq r.log, ['mount card 1','mount card 2','mount card 3','activate 2','mount badge 2','click 2']

	test "a kept element gets a class write only when its class names change" do
		let r = await result('D')
		eq r.classWrites.examples, []

	test "the run has no error" do
		let r = await result('D')
		eq r.errors, []

describe "cards that do not suspend" do
	test "each card renders and mounts at once, with its server nodes" do
		let r = await result('E')
		eq flags(r.cards), [ACTIVE,ACTIVE,ACTIVE]
		eq r.cards.map(do $1.sameServerNodes), [yes,yes,yes]

	test "the adoption makes no node" do
		let r = await result('E')
		eq r.created, 0

	test "each card mounts before its badge" do
		let r = await result('E')
		eq r.log, ['mount card 1','mount badge 1','mount card 2','mount badge 2','mount card 3','mount badge 3']

	test "a kept element gets a class write only when its class names change" do
		let r = await result('E')
		eq r.classWrites.examples, []

	test "the run has no error" do
		let r = await result('E')
		eq r.errors, []

describe "suspended cards in a client render" do
	test "a suspended card does not render, and it mounts" do
		let r = await result('F')
		eq flags(r.before), [WAITING,WAITING,WAITING]
		eq r.before.map(do $1.children), [0,0,0]

	test "unsuspend renders the card" do
		let r = await result('F')
		eq flags([r.after]), [ACTIVE]
		eq r.after.children, 5

	test "each card mounts when the page mounts, and the badge mounts at the activation" do
		let r = await result('F')
		eq r.log, ['mount card 1','mount card 2','mount card 3','mount badge 1']

	test "the run has no error" do
		let r = await result('F')
		eq r.errors, []

describe "suspended cards with a time budget of 0 ms" do
	test "the suspended cards do not wait for a later task" do
		let r = await result('G')
		eq r.doneAtReturn, yes
		eq r.created, 0

	test "a suspended card keeps its server nodes and gets its props" do
		let r = await result('G')
		eq flags(r.hold), [WAITING,WAITING,WAITING]
		eq r.hold.map(do $1.untouched), [yes,yes,yes]
		eq r.hold.map(do $1.inside), [0,0,0]
		eq r.hold.map(do $1.propsSet), [yes,yes,yes]

	test "a suspended card has the class of a suspended card in a client render" do
		let r = await result('G')
		let list = waitingClasses(r.hold)
		eq list, await clientClasses(list)

	test "unsuspend renders a card with no new node" do
		let r = await result('G')
		let s = r.activate
		eq flags([s]), [ACTIVE]
		eq s.created, 0
		eq s.sameServerNodes, yes
		eq s.sameAsClient, yes

	test "each card mounts at the end of the adoption" do
		let r = await result('G')
		eq r.log, ['mount card 1','mount card 2','mount card 3','mount badge 1']

	test "a kept element gets a class write only when its class names change" do
		let r = await result('G')
		eq r.classWrites.examples, []

	test "the run has no error" do
		let r = await result('G')
		eq r.errors, []

describe "a card that the app suspends while it waits for a later task" do
	test "when adopt returns, the third card waits for a later task" do
		let r = await result('H')
		eq r.doneAtReturn, no
		eq r.renderedAtReturn[2], no

	test "the later tasks render the other cards, and the suspended card mounts with its server nodes" do
		let r = await result('H')
		eq flags(r.cards), [ACTIVE,ACTIVE,WAITING]
		eq r.cards.map(do $1.untouched), [yes,yes,yes]
		eq r.created, 0

	test "a suspended card has the class of a suspended card in a client render" do
		let r = await result('H')
		let list = waitingClasses(r.cards)
		eq list, await clientClasses(list)

	test "unsuspend renders the card with no new node" do
		let r = await result('H')
		let s = r.activate
		eq flags([s]), [ACTIVE]
		eq s.created, 0
		eq s.sameServerNodes, yes
		eq s.sameAsClient, yes

	test "each card and each badge mounts" do
		let r = await result('H')
		eq r.log.slice!.sort!, ['mount badge 1','mount badge 2','mount badge 3','mount card 1','mount card 2','mount card 3']

	test "a kept element gets a class write only when its class names change" do
		let r = await result('H')
		eq r.classWrites.examples, []

	test "the run has no error" do
		let r = await result('H')
		eq r.errors, []
