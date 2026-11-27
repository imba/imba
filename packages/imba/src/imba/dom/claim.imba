# imba$stdlib=1
import {hashString} from './hash'

# State and helpers for `adopt`: the first browser render of an adopted
# component takes the server nodes instead of making new nodes.
#
# A node under adoption has `##claimAt`: the next server child that a
# creation call under it takes, or `null` after the last child. A node that
# is not under adoption has no `##claimAt` (`undefined`).
# A node that a creation call made because the server node did not fit has
# `##claimRef`: the server node that was at the cursor. The new node replaces
# that server node when it is inserted.

export const claim = {
	# more than 0 while an adoption render runs
	depth: 0
	# nodes with a cursor, swept and reset when the adoption ends
	holders: []
	# components to mount when the adoption ends, in claim order
	mounts: []
	# adopted components whose first render waits for a later task
	deferred: []
	# time budget of one task, in milliseconds (Infinity: no deferral)
	budget: Infinity
	slice: 0
	scheduled: no
	running: no
	# with dev, each repair adds an entry to report
	dev: no
	report: []
	snapshots: []
	# components that an earlier `adopt` set up, claimed again by the render
	# of their parent
	islands: []
	# counts since the last reset
	claimed: 0
	created: 0
	repaired: 0
	# slot start markers by their text (null for a text that is on the page
	# more than once), made on the first slot claim
	markers: null
	# form controls that the visitor changed before the claim
	inputs: []
	# the place of the reference element that the next creation call makes
	# (see `getReference`)
	refPlace: null
}

export def resetClaimStats
	claim.claimed = claim.created = claim.repaired = 0
	claim.report = []
	return

export def describeNode node
	return 'nothing' unless node
	return "<{node.localName}>" if node.nodeType == 1
	return "text {JSON.stringify(String(node.data).slice(0,24))}" if node.nodeType == 3
	return "<!--{node.data}-->" if node.nodeType == 8
	return String(node)

def pathOf node
	let parts = []
	let el = node
	while el and el.nodeType and el.nodeType != 9
		if el.nodeType == 1
			let i = 0
			let s = el
			while s = s.previousElementSibling
				i++
			parts.unshift("{el.localName}[{i}]")
			break if el.localName.indexOf('-') > 0 and parts.length > 1
		el = el.parentNode
	return parts.join(' > ')

# Records a repair. `kind` is one of: element, text, comment, class, end, extra.
export def claimNote kind, holder, want, got
	claim.repaired++
	if claim.dev
		claim.report.push({
			kind: kind
			want: want
			got: describeNode(got)
			path: pathOf(got and got.parentNode ? got : (holder.nodeType ? holder : holder.#claimParent))
		})
	return

# The DOM node that holds the server children of `holder`.
export def claimParentOf holder
	holder.nodeType ? holder : holder.#claimParent

# The cursor of `holder`.
export def claimCursor holder
	holder.##claimAt

# Whether `node` is the fragment `frag` or is inside it (through the fragments
# and lists that own `node`, up to the first element).
def claimContains frag, node
	let n = node
	while n and !n.nodeType
		return yes if n == frag
		n = n.#claimOwner or n.##parent or n.##up
	return no

# Ends the inline fragments of `holder` that do not contain `node`: a node
# made under `node` comes after them, so their end comments are at the cursor.
def claimSettle holder, node
	let pending = holder.##claimEnds
	while pending.length
		let frag = pending[pending.length - 1]
		break if claimContains(frag,node)
		pending.pop!
		frag.#end = claimEndComment(holder,'slot')
		frag.#claimEndPending = no
	return

# The place that `getReference` gives to the getter of a reference element,
# for a creation call without a parent or a place. Only one call takes it.
export def claimRefPlace
	let place = claim.refPlace
	claim.refPlace = null
	return place

# Whether the class strings `a` and `b` have the same class names, in any
# order and number. `_ssr_` does not count.
export def sameClasses a, b
	let x = String(a or '').split(/\s+/).filter(do $1 and $1 != '_ssr_')
	let y = String(b or '').split(/\s+/).filter(do $1 and $1 != '_ssr_')
	for name in x
		return no if y.indexOf(name) == -1
	for name in y
		return no if x.indexOf(name) == -1
	return yes

# The node with the cursor for a node made under `node` (an element, a
# fragment or a list), or null when `node` is not under adoption.
export def claimHolderFor node
	let holder = node..#claimHolder
	if holder and holder.##claimEnds and holder.##claimEnds.length
		claimSettle(holder,node)
	return holder

# Takes the element at the cursor of `holder` when its tag name is `name`
# (and its `is` attribute is `isName`).
export def claimElementAt holder, name, isName
	let at = claimCursor(holder)
	if at and at.nodeType == 1 and at.localName == name
		if !isName or at.getAttribute('is') == isName
			holder.##claimAt = at.nextSibling
			claim.claimed++
			return at
	return null

# Starts the adoption of the children of a claimed element.
export def claimChildren el
	el.##claimAt = el.firstChild
	claim.holders.push(el)
	if claim.dev
		let attrs = {}
		for attr in el.attributes
			attrs[attr.name] = attr.value
		claim.snapshots.push([el,attrs])
	return el

# Marks `node` as made at the cursor of `holder`, because the server node
# there did not fit. The server node at the cursor is the node at the same
# place: `node` replaces it when it is inserted.
export def claimMissed holder, node, want
	let at = claimCursor(holder)
	node.##claimRef = at
	holder.##claimAt = at.nextSibling if at
	claim.created++
	claimNote('element',holder,want,at)
	return node

# Inserts `node` into `parent` during an adoption render, and returns yes
# when that is done: a server node is already in place, and a node from
# `claimMissed` replaces its server node.
export def claimInsert node, parent
	return yes if node.parentNode == parent
	let ref = node.##claimRef
	if ref !== undefined
		node.##claimRef = undefined
		if ref and ref.parentNode == parent
			parent.replaceChild(node,ref)
			return yes
	return no

# The node to insert a new child before, when it goes into `parent` during
# an adoption render: the cursor of `parent`.
export def claimBefore parent
	let at = parent.##claimAt
	return at if at and at.parentNode == parent
	return null

# Removes the server nodes from `from` up to `to` (not included).
export def claimRemoveRange holder, from, to
	let n = from
	while n and n != to
		let next = n.nextSibling
		claimNote('extra',holder,'nothing',n)
		n.parentNode.removeChild(n)
		n = next
	return

# The comment at the cursor of `holder` with the text `data`. When the server
# has other nodes first, they are removed (the browser data has fewer nodes).
export def claimEndComment holder, data
	let at = claimCursor(holder)
	let n = at
	while n and !(n.nodeType == 8 and n.data == data)
		n = n.nextSibling
	if n
		claimRemoveRange(holder,at,n) if at != n
		holder.##claimAt = n.nextSibling
		claim.claimed++
		return n
	let c = global.document.createComment(data)
	claim.created++
	claimNote('end',holder,"<!--{data}-->",at)
	let par = claimParentOf(holder)
	par.insertBefore(c,at and at.parentNode == par ? at : null) if par
	return c

# Places `item` as the next child of `holder` during an adoption render, in
# place of `#placeChild` for the first render. `parent` is the node that
# keeps the child in the tree (an element or a fragment).
export def claimPlace holder, item
	let type = typeof item
	let at = claimCursor(holder)
	let par = claimParentOf(holder)

	if type === 'undefined' or item === null
		if at and at.nodeType == 8 and at.data == ''
			holder.##claimAt = at.nextSibling
			claim.claimed++
			return at
		let c = global.document.createComment('')
		claim.created++
		claimReplace(holder,c,at,'comment')
		return c

	if type !== 'object'
		let txt = String(item)
		let sep = no
		if at and at.nodeType == 8 and at.data == '|'
			# A separator or an empty text on the server
			if txt === ''
				holder.##claimAt = at.nextSibling
				claim.claimed++
				return at
			sep = yes
			at = holder.##claimAt = at.nextSibling
		if at and at.nodeType == 3
			holder.##claimAt = at.nextSibling
			claim.claimed++
			if at.data !== txt
				claimNote('text',holder,txt,at)
				at.data = txt
			return at
		let t = global.document.createTextNode(txt)
		claim.created++
		if sep or txt === ''
			# The server text here was empty: there is no node to replace
			claimNote('text',holder,txt,at)
			par.insertBefore(t,at and at.parentNode == par ? at : null) if par
		else
			claimReplace(holder,t,at,'text')
		return t

	if item.parentNode and item.parentNode == par
		# claimed: already in place
		return item

	if item.#claimPlaceIn
		return item.#claimPlaceIn(holder)

	# A node from `claimMissed`: it replaces its server node (the repair is
	# noted already)
	return item if par and claimInsert(item,par)

	# A node from elsewhere: it takes the place of the server node at the cursor
	claimReplace(holder,item,at,'element')
	return item

# Puts `node` at the cursor of `holder`, in place of the server node `old`.
export def claimReplace holder, node, old, kind
	let par = claimParentOf(holder)
	let at = claimCursor(holder)
	claimNote(kind,holder,describeNode(node),old or at)
	if old and par and old.parentNode == par
		holder.##claimAt = old.nextSibling if old == at
		par.replaceChild(node,old)
		return node
	par.insertBefore(node,at and at.parentNode == par ? at : null) if par
	return node

# Finds the slot start marker `<!--[N-->` or `<!--[N.name-->` inside the
# component `receiver`. The numbers restart in each server render, so a page
# with two server renders has the same text twice (null in the map): then,
# and for a marker that the map does not have, the search is inside
# `receiver` only.
export def claimMarker key, receiver
	let map = claim.markers
	unless map
		map = claim.markers = new Map
		let w = global.document.createTreeWalker(global.document,128)
		let n
		while n = w.nextNode!
			let d = n.data
			continue unless d.charCodeAt(0) == 91
			let k = d.slice(1)
			map.set(k,map.has(k) ? null : n)
	let m = map.get(key)
	return m if m and receiver.contains(m)
	let w = global.document.createTreeWalker(receiver,128)
	let n
	while n = w.nextNode!
		return n if n.data.charCodeAt(0) == 91 and n.data.slice(1) == key
	return null

# Removes the server nodes that no creation call took, and ends the cursors.
def sweep
	let holders = claim.holders
	claim.holders = []
	for h in holders
		let up = h.##up
		if h.#isSlot and h.##claimAt !== undefined and up and !(up.__F & $EL_RENDERED$) and up.isConnected
			# the component that places this slot waits for a later task
			claim.holders.push(h)
			continue
		if h.##claimEnds
			# inline fragments that end with their holder
			claimSettle(h,h) if h.##claimEnds.length
			h.##claimEnds = undefined
		let at = claimCursor(h)
		let par = claimParentOf(h)
		# a slot ends at its end comment; the node that holds it sweeps the rest
		if at and par and at.parentNode == par and !h.#isSlot
			claimRemoveRange(h,at,null)
		h.##claimAt = undefined
	return

# Ends the cursors of the nodes from index `mark` of the holders, when the
# render that started there failed: its server nodes stay as they are.
def claimAbandon mark
	let i = mark
	while i < claim.holders.length
		let h = claim.holders[i++]
		h.##claimAt = undefined
		h.##claimEnds = undefined
	claim.holders.length = mark
	return

# Ends the claim of a waiting component that is not in the page any more.
def claimRelease comp
	comp.##claimAt = undefined
	claim.holders = claim.holders.filter do(h)
		return yes unless h.##up == comp
		h.##claimAt = undefined
		return no
	return

def devCheck
	let list = claim.snapshots
	claim.snapshots = []
	for [el,attrs] in list
		continue unless el.isConnected
		let seen = {}
		for attr in el.attributes
			let name = attr.name
			seen[name] = yes
			continue if name == 'data-ssr' or name == 'data-ssr-h'
			let before = attrs[name]
			continue if name == 'class' and sameClasses(before,attr.value)
			if before !== attr.value
				claim.repaired++
				claim.report.push(kind: (name == 'class' ? 'class' : 'attribute'), want: "{name}={attr.value}", got: before === undefined ? 'nothing' : "{name}={before}", path: pathOf(el))
		for own name,value of attrs
			continue if seen[name] or name == 'data-ssr' or name == 'data-ssr-h'
			continue if name == 'class' and sameClasses(value,'')
			claim.repaired++
			claim.report.push(kind: 'attribute', want: 'nothing', got: "{name}={value}", path: pathOf(el))
	return

# Mounts the components of `claim.mounts` whose first render ended, as a client
# render mounts them when it inserts them. A component whose first render waits
# for a later task mounts after that render. A component whose render threw
# does not mount. A commit that does not render (`render?` is no, or the
# component is suspended) sets $EL_UNRENDERED$: such a component mounts before
# its first render, as in a client render.
def claimMount
	let mounts = claim.mounts
	claim.mounts = []
	for c in mounts
		let f = c.__F
		continue if !c.isConnected or (f & ($EL_MOUNTED$ | $EL_MOUNTING$))
		if f & ($EL_RENDERED$ | $EL_UNRENDERED$ | $EL_SUSPENDED$)
			c.connectedCallback!
	return

# Shows the server class of `comp` again while its first render waits for a
# later task, so that the page does not change before that render.
export def claimHold comp
	let cls = comp.##ssrClass
	return if cls === undefined
	cls = (cls or '').split(' ').filter(do $1 and $1 != '_ssr_').join(' ')
	return if sameClasses(cls,comp.getAttribute('class'))
	comp.##held = yes
	cls ? comp.setAttribute('class',cls) : comp.removeAttribute('class')
	return

# Writes the class that the client render gave `comp` before `claimHold`.
def claimUnhold comp
	comp.##held = no
	comp.flag$(comp.flags$ext or '')
	comp.removeAttribute('class') unless (comp.getAttribute('class') or '').trim!
	return

# Ends the adoption render that started last: sweeps, checks, mounts, and
# plans the components that wait.
export def claimFinish
	sweep!
	devCheck! if claim.dev
	for el in claim.islands
		delete el.setup
	claim.islands = []
	claimMount!
	claimReplayInputs! if claim.inputs.length
	if claim.deferred.length
		unless claim.scheduled
			claim.scheduled = yes
			global.setTimeout(claimDeferred,0)
	else
		claim.markers = null
	return

# Whether the current task has used its time budget.
export def claimOverBudget
	claim.budget < Infinity and (global.performance.now! - claim.slice) > claim.budget

# Renders the components that wait, in tree order, one task per budget.
# The setters stay replaced for the whole task, not for each component.
export def claimDeferred
	claim.slice = global.performance.now!
	claim.running = yes
	claimPatch!
	try
		while claim.deferred.length
			if claimOverBudget!
				claimMount! if claim.mounts.length
				global.setTimeout(claimDeferred,0)
				return
			let c = claim.deferred.shift!
			if c.##claimAt === undefined or (c.__F & $EL_RENDERED$)
				continue
			unless c.isConnected
				claimRelease(c)
				continue
			claim.mounts.push(c)
			try
				c.commit!
			catch e
				# the server nodes of `c` stay; the next components go on
				global.reportError ? global.reportError(e) : global.setTimeout(do throw e)
		# a component whose commit did not render mounts now
		claimMount! if claim.mounts.length
		# nothing waits: the slots of components that did not render end here
		for h in claim.holders
			h.##claimAt = undefined
		claim.holders = []
		claim.markers = null
		claim.scheduled = no
	finally
		claim.running = no
		claimUnpatch!
	return

# Renders the component `comp` the first time, in claim mode.
export def claimCommit comp
	let outer = claim.depth == 0
	# a render that starts outside `claimDeferred` has a new time budget
	claim.slice = global.performance.now! if outer and !claim.running
	claimPatch! if outer
	let mark = claim.holders.length
	let done = no
	claimUnhold(comp) if comp.##held
	comp.##ssrClass = undefined
	claim.depth++
	claim.holders.push(comp)
	comp.__F |= $EL_RENDERING$
	try
		comp.render && comp.render!
		comp.rendered!
		comp.__F = (comp.__F | $EL_RENDERED$) & ~$EL_RENDERING$ & ~$EL_UNRENDERED$
		done = yes
	finally
		claim.depth--
		unless done
			comp.__F &= ~$EL_RENDERING$
			claimAbandon(mark)
		if outer
			try
				claimFinish!
			finally
				claimUnpatch! unless claim.running
	return comp

# Writes with an effect also when the value does not change. While a claim
# runs, a claimed element keeps the value that the server wrote: an iframe or
# a video does not load again, and an image does not fire `load` again.
const KEEP = [
	['HTMLIFrameElement','src'], ['HTMLIFrameElement','srcdoc'], ['HTMLMediaElement','src']
	['HTMLImageElement','src'], ['HTMLImageElement','srcset'], ['HTMLSourceElement','src']
	['HTMLSourceElement','srcset'], ['HTMLEmbedElement','src'], ['HTMLObjectElement','data']
	['HTMLLinkElement','href']
]
# Form control values: the claim keeps what the visitor typed or chose
const INPUTS = [['HTMLInputElement','value'], ['HTMLInputElement','checked'], ['HTMLTextAreaElement','value'], ['HTMLSelectElement','value']]
let patches = null

# Whether the visitor changed the form control `el` after the page loaded.
def isDirty el
	let t = el.type
	return el.checked !== el.defaultChecked if t == 'checkbox' or t == 'radio'
	if el.localName == 'select'
		for o in el.options
			return yes if o.selected !== o.defaultSelected
		return no
	el.value !== el.defaultValue

def keepAttribute name, set
	return do(value)
		return if this.##claimAt !== undefined and this.getAttribute(name) === String(value)
		set.call(this,value)

def keepInput set
	return do(value)
		if this.##claimAt !== undefined and isDirty(this)
			claim.inputs.push(this) if claim.inputs.indexOf(this) == -1
			return
		set.call(this,value)

# Content that a claimed element gets from `innerHTML`. The server nodes stay
# when the server wrote the hash of the same value in `data-ssr-h`.
def keepHTML set
	return do(value)
		if this.##claimAt !== undefined
			# the claim takes no nodes in this content
			this.##claimAt = null
			let str = value === null ? '' : String(value)
			let hash = this.getAttribute('data-ssr-h')
			if hash !== null
				this.removeAttribute('data-ssr-h')
				return if hash == hashString(str)
			elif str == '' and !this.firstChild
				return
			claimNote('html',this,"innerHTML={JSON.stringify(str.slice(0,24))}",this.firstChild)
		set.call(this,value)

# Replaces the setters of KEEP, INPUTS, `setAttribute` and `innerHTML` while a
# claim runs.
def claimPatch
	return if patches or !global.Element
	patches = []
	for [cls,prop] in KEEP.concat(INPUTS)
		let proto = global[cls]..prototype
		let desc = proto and Object.getOwnPropertyDescriptor(proto,prop)
		continue unless desc and desc.set
		patches.push([proto,prop,desc])
		let set = INPUTS.find(do $1[0] == cls and $1[1] == prop) ? keepInput(desc.set) : keepAttribute(prop,desc.set)
		Object.defineProperty(proto,prop,Object.assign({},desc,{set: set}))
	let proto = global.Element.prototype
	let setAttribute = proto.setAttribute
	patches.push([proto,'setAttribute',Object.getOwnPropertyDescriptor(proto,'setAttribute')])
	proto.setAttribute = do(name,value)
		return if this.##claimAt !== undefined and this.getAttribute(name) === String(value)
		setAttribute.call(this,name,value)
	let html = Object.getOwnPropertyDescriptor(proto,'innerHTML')
	if html and html.set
		patches.push([proto,'innerHTML',html])
		Object.defineProperty(proto,'innerHTML',Object.assign({},html,{set: keepHTML(html.set)}))
	return

def claimUnpatch
	return unless patches
	for [proto,prop,desc] in patches
		Object.defineProperty(proto,prop,desc)
	patches = null
	return

# Sends `input` (and `change` for checkboxes, radio buttons and selects) for
# the controls that the visitor changed before the claim: a `bind` then takes
# the value of the control.
def claimReplayInputs
	let list = claim.inputs
	claim.inputs = []
	for el in list
		continue unless el.isConnected
		el.dispatchEvent(new global.Event('input',bubbles: yes))
		if el.type == 'checkbox' or el.type == 'radio' or el.localName == 'select'
			el.dispatchEvent(new global.Event('change',bubbles: yes))
	return

# The static text `text` of a claimed element `el`: kept when equal.
export def claimText el, text
	let t = el.firstChild
	let str = String(text)
	unless (t and t.nodeType == 3 and !t.nextSibling and t.data == str) or (str == '' and !t)
		claimNote('text',el,str,t)
		el.textContent = str
	el.##claimAt = null
	return
