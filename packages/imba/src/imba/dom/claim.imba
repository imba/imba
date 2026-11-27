# imba$stdlib=1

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
	# elements with more server classes than static classes, as
	# [element, static classes, svg] in a flat list
	classChecks: []
	# components that an earlier `adopt` set up, claimed again by the render
	# of their parent
	islands: []
	# counts since the last reset
	claimed: 0
	created: 0
	repaired: 0
	# slot start markers by their text, made on the first slot claim
	markers: null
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

# The cursor of `holder`, after the end comments of inline fragments that
# wait for their end.
export def claimCursor holder
	let at = holder.##claimAt
	let pending = holder.##claimEnds
	while pending and pending.length and at and at.nodeType == 8 and at.data == 'slot'
		let frag = pending.pop!
		frag.#end = at
		frag.#claimEndPending = no
		at = holder.##claimAt = at.nextSibling
	return at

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

# Finds the slot start marker `<!--[N-->` or `<!--[N.name-->`.
export def claimMarker key
	let map = claim.markers
	unless map
		map = claim.markers = new Map
		let w = global.document.createTreeWalker(global.document,128)
		let n
		while n = w.nextNode!
			let d = n.data
			map.set(d.slice(1),n) if d.charCodeAt(0) == 91
	let m = map.get(key)
	return m and m.isConnected ? m : null

# Removes the server nodes that no creation call took, and ends the cursors.
def sweep
	let holders = claim.holders
	claim.holders = []
	for h in holders
		if h.#isSlot and h.##claimAt !== undefined and h.##up and !(h.##up.__F & $EL_RENDERED$)
			# the component that places this slot waits for a later task
			claim.holders.push(h)
			continue
		let at = claimCursor(h)
		let par = claimParentOf(h)
		if h.##claimEnds
			for frag in h.##claimEnds
				# no end comment on the server: make one after its children
				frag.#end = global.document.createComment('slot')
				frag.#claimEndPending = no
				claim.created++
				par.insertBefore(frag.#end,at and at.parentNode == par ? at : null) if par
			h.##claimEnds = undefined
		# a slot ends at its end comment; the node that holds it sweeps the rest
		if at and par and at.parentNode == par and !h.#isSlot
			claimRemoveRange(h,at,null)
		h.##claimAt = undefined
	return

# Writes the static classes of the elements whose server classes have more
# classes, when the first render did not write their dynamic flags.
def checkClasses
	let list = claim.classChecks
	claim.classChecks = []
	let i = 0
	while i < list.length
		let el = list[i]
		let flags = list[i + 1]
		let svg = list[i + 2]
		i += 3
		# flag$ sets flags$ext: then the class is what the render wants
		continue if el.flags$ext !== undefined or !el.isConnected
		claimNote('class',el,flags ? flags.trim! : '',el)
		if flags
			svg ? el.setAttribute('class',flags) : (el.className = flags)
		else
			el.removeAttribute('class')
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
			continue if name == 'data-ssr'
			let before = attrs[name]
			if name == 'class'
				before = (before or '').replace(/(^|\s)_ssr_(\s|$)/,' ')
				continue if before.split(/\s+/).filter(do $1).sort!.join(' ') == attr.value.split(/\s+/).filter(do $1).sort!.join(' ')
			if before !== attr.value
				claim.repaired++
				claim.report.push(kind: (name == 'class' ? 'class' : 'attribute'), want: "{name}={attr.value}", got: before === undefined ? 'nothing' : "{name}={before}", path: pathOf(el))
		for own name,value of attrs
			continue if seen[name] or name == 'data-ssr'
			continue if name == 'class' and value.trim! == '_ssr_'
			claim.repaired++
			claim.report.push(kind: 'attribute', want: 'nothing', got: "{name}={value}", path: pathOf(el))
	return

# Ends the adoption render that started last: sweeps, checks, mounts, and
# plans the components that wait.
export def claimFinish
	sweep!
	checkClasses! if claim.classChecks.length
	devCheck! if claim.dev
	claim.markers = null
	for el in claim.islands
		delete el.setup
	claim.islands = []
	let mounts = claim.mounts
	claim.mounts = []
	for c in mounts
		let f = c.__F
		if c.isConnected and (f & $EL_RENDERED$) and !(f & ($EL_MOUNTED$ | $EL_MOUNTING$))
			c.connectedCallback!
	if claim.deferred.length and !claim.scheduled
		claim.scheduled = yes
		global.setTimeout(claimDeferred,0)
	return

# Whether the current task has used its time budget.
export def claimOverBudget
	claim.budget < Infinity and (global.performance.now! - claim.slice) > claim.budget

# Renders the components that wait, in tree order, one task per budget.
export def claimDeferred
	claim.slice = global.performance.now!
	claim.running = yes
	try
		while claim.deferred.length
			if claimOverBudget!
				global.setTimeout(claimDeferred,0)
				return
			let c = claim.deferred.shift!
			continue unless c.##claimAt !== undefined and !(c.__F & $EL_RENDERED$) and c.isConnected
			claim.mounts.push(c)
			c.commit!
		claim.scheduled = no
	finally
		claim.running = no
	return

# Renders the component `comp` the first time, in claim mode.
export def claimCommit comp
	let outer = claim.depth == 0
	# a render that starts outside `claimDeferred` has a new time budget
	claim.slice = global.performance.now! if outer and !claim.running
	claim.depth++
	claim.holders.push(comp)
	comp.__F |= $EL_RENDERING$
	try
		comp.render && comp.render!
		comp.rendered!
		comp.__F = (comp.__F | $EL_RENDERED$) & ~$EL_RENDERING$ & ~$EL_UNRENDERED$
	finally
		claim.depth--
	claimFinish! if outer
	return comp
