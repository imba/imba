# imba$stdlib=1
import {hashString,sourceHash} from './hash'
import {classNames} from './flags'
import {claim,claimDOM} from './claim-state'
import {renderContext} from './context'
import {commit} from '../scheduler'
import {later} from '../turn.mjs'

# The claim functions of `adopt`, which `import 'imba/adopt'` loads: the first
# browser render of an adopted component takes the server nodes instead of
# making new nodes. The DOM functions call them through `claim` (end of file).
#
# A node under adoption has `##claimAt`: the next server child that a
# creation call under it takes, or `null` after the last child. A node that
# is not under adoption has no `##claimAt` (`undefined`).
# An element under adoption has `##claimLast`: its last server child. The
# `##claimLast` of a slot under adoption is the last server child of the
# element that holds the slot. The claim takes and removes only the nodes up
# to that child, so a node that code appends during the adoption (for
# example in `rendered`) stays.
# A node that a creation call made at the cursor because the server node did
# not fit has `##claimRef`: the server node that was at the cursor. The new
# node replaces that server node when it is inserted.
#
# The code of an `if` branch makes the elements and the lists of the branch
# first, and then places the texts, the empty comments and the nodes of the
# branch in their order. A creation call for a node that a later call places
# is an ahead call: a node of a branch, a tag that a method returns, an item
# of a list in a branch. An ahead call takes a server node after the cursor
# (past the texts and the empty comments that the later calls take), and the
# cursor stays. Such a server node has `##claimReserved` until the call that
# places it moves the cursor after it (`claimTake`). A node that an ahead call
# made new has `##claimNew`: the call that places it puts it at the cursor
# (`claimPutNew`).
#
# A fragment or a list without a parent is placed later too (`#claimAhead`),
# and so is a fragment or a list in it. A slot is not, and a fragment whose
# place is not placed later is not (fallback content of a slot, or an item of
# a keyed list in order). The creation calls of the children of a fragment or
# a list that is placed later are ahead calls. A text or an empty place in
# such a fragment gets a new node. If the call site does not keep that node,
# the call that places it takes the server node in its place (`##claimSwap`).
# If the call site keeps the node, the new node replaces the server node.

def describeNode node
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

# Records a repair. `kind` is one of: element, text, comment, class, end,
# extra, html, unit.
def claimNote kind, holder, want, got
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
def claimParentOf holder
	holder.nodeType ? holder : holder.#claimParent

# The cursor of `holder`.
def claimCursor holder
	holder.##claimAt

# The server node after `node` at the cursor of `holder`, or null after the
# last server child (`##claimLast` of the holder).
def claimAfter holder, node
	node == holder.##claimLast ? null : node.nextSibling

# Starts the cursor of the element `el` at its first server child.
def openCursor el
	el.##claimAt = el.firstChild
	el.##claimLast = el.lastChild
	return

# Ends the cursor of `holder`.
def closeCursor holder
	holder.##claimAt = undefined
	holder.##claimLast = undefined
	holder.##claimAheadAt = holder.##claimAheadFrom = undefined
	return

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
# A fragment whose creation was an ahead call takes the end comment after the
# server nodes that the ahead calls took.
def claimSettle holder, node
	let pending = holder.##claimEnds
	while pending.length
		let frag = pending[pending.length - 1]
		break if claimContains(frag,node)
		pending.pop!
		frag.#end = frag.#claimAhead ? claimAheadEnd(holder,'slot') : claimEndComment(holder,'slot')
		frag.#claimEndPending = no
	return

# Whether the class strings `a` and `b` have the same class names, in any
# order and number. `_ssr_` counts only with `ssr`.
def sameClasses a, b, ssr = no
	let x = classNames(a)
	let y = classNames(b)
	for name in x
		return no if y.indexOf(name) == -1 and (ssr or name != '_ssr_')
	for name in y
		return no if x.indexOf(name) == -1 and (ssr or name != '_ssr_')
	return yes

# Holds the class of the server element `el` while the adoption takes it. The
# class functions of Imba then write `cls` and the later classes of `el` into
# `##claimClass`, and `el` keeps its server class. `claimEndClasses` ends the
# hold at the end of the render of the component that writes the class of
# `el`, or at the end of the task.
def claimHoldClass el, cls
	if el.##claimClass === undefined
		el.##ssrClass = el.getAttribute('class')
		claim.classes.push(el)
	el.##claimClass = cls
	return

# Ends the class holds from index `mark` of `claim.classes`, and the hold of
# `el`. With `write`, each element gets its held class. Else it keeps its
# server class, as the server nodes of a render that failed stay. An element
# whose first render waits for a later task (`##claimWait`) keeps its hold
# until that render.
def claimEndClasses mark, el, write
	let list = claim.classes
	let i = mark
	let n = mark
	while i < list.length
		let held = list[i++]
		# the hold ended at the end of an inner render
		continue if held.##claimClass === undefined
		if held.##claimWait
			list[n++] = held
		elif write
			claimWriteClass(held)
		else
			held.##claimClass = held.##ssrClass = undefined
	list.length = n
	if el and el.##claimClass !== undefined
		write ? claimWriteClass(el) : (el.##claimClass = el.##ssrClass = undefined)
	return

# Calls `fn` while the adoption holds the class of each element of `nodes`.
# The class functions of Imba in `fn` write into the held classes, and then
# each element gets its held class, when its class names changed.
def claimHoldClasses nodes, fn
	let mark = claim.classes.length
	for el in nodes
		claimHoldClass(el,el.getAttribute('class') or '') if el.##claimClass === undefined
	try
		fn!
	finally
		claimEndClasses(mark,null,yes)
	return

# Ends the class hold of `el`. Writes the held class only when its class names
# are not the class names of `el`: the browser styles an element again at each
# change of its class. A class change that other code made on `el` during the
# hold stays.
def claimWriteClass el
	let cls = el.##claimClass
	let ssr = el.##ssrClass
	el.##claimClass = el.##ssrClass = undefined
	let cur = el.getAttribute('class')
	cls = withClassChanges(cls,ssr,cur) if cur !== ssr
	return if cur === cls or sameClasses(cur,cls,yes)
	if !cls.trim!
		el.removeAttribute('class')
	elif el isa global.SVGElement
		el.setAttribute('class',cls)
	else
		el.className = cls
	return

# The class `cls` with the changes from the class `from` to the class `to`:
# the class names that `to` adds, and without the names that `to` removes.
def withClassChanges cls, from, to
	let before = classNames(from)
	let after = classNames(to)
	let names = classNames(cls).filter(do before.indexOf($1) == -1 or after.indexOf($1) != -1)
	for name in after
		names.push(name) if before.indexOf(name) == -1 and names.indexOf(name) == -1
	return names.join(' ')

# The node with the cursor for a node made under `node` (an element, a
# fragment or a list), or null when `node` is not under adoption. During the
# run of a unit that waited, the first node made under the place of its call
# site is the view root: it gets the cursor at the server node of the unit.
def claimHolderFor node
	if claim.unitAt and node == claim.unitPlace
		let at = claim.unitAt
		claim.unitAt = null
		return at
	let holder = node..#claimHolder
	if holder and holder.##claimEnds and holder.##claimEnds.length
		claimSettle(holder,node)
	return holder

# Whether the element `el` has all class names of the class string `flags`.
def hasClasses el, flags
	return yes unless flags
	let have = String(el.getAttribute('class') or '').split(/\s+/)
	for name in String(flags).split(/\s+/)
		return no if name and have.indexOf(name) == -1
	return yes

# Takes the element at the cursor of `holder` when its tag name is `name`
# (and its `is` attribute is `isName`). When the element at the cursor has
# another tag name, the claim can take the next server node (see
# `claimPastExtra`). `flags`: the static classes of the creation call. With
# `ahead`, the creation call is an ahead call (see `claimAheadElement`).
def claimElementAt holder, name, isName, flags, ahead
	return claimAheadElement(holder,name,isName,flags) if ahead
	let at = claimCursor(holder)
	if at and at.nodeType == 1 and at.localName == name
		return null unless claimFree(holder,at,isName)
	else
		at = claimPastExtra(holder,at,name,isName,flags)
		return null unless at
	holder.##claimAt = claimAfter(holder,at)
	claim.claimed++
	keepIfChanged(at)
	return at

# Whether a creation call under `holder` can take the server element `el`
# that has its tag name, with the `is` attribute `isName`.
def claimFree holder, el, isName
	return no if el.##claimReserved
	# only its getter takes the server element of a reference that the
	# render reads before its place (see claimReferencePlace)
	return no if claim.early and el.##claimEarly and el.##claimEarly != holder
	return !isName or el.getAttribute('is') == isName

# When the server element `at` has another tag name than `name`, and the next
# server node has the tag name `name` and the static classes `flags`, no
# render places `at` at the cursor: removes `at` and returns the next node. A
# node that an ahead call took stays for the call that places it (see
# `claimRemoveRange`). Else null.
def claimPastExtra holder, at, name, isName, flags
	return null unless at and at.nodeType == 1 and !(claim.early and at.##claimEarly)
	let next = claimAfter(holder,at)
	return null unless next and next.nodeType == 1 and next.localName == name
	return null unless hasClasses(next,flags) and claimFree(holder,next,isName)
	claimRemoveRange(holder,at,next)
	return next

# Starts the adoption of the children of a claimed element.
def claimChildren el
	openCursor(el)
	claim.holders.push(el)
	if claim.dev
		let attrs = {}
		for attr in el.attributes
			attrs[attr.name] = attr.value
		claim.snapshots.push([el,attrs])
	return el

# Marks `node` as made at the cursor of `holder`, because the server node
# there did not fit. The server node at the cursor is the node at the same
# place: `node` replaces it when it is inserted. A server node that an ahead
# call took stays for the call that places it.
def claimMissed holder, node, want
	let at = claimCursor(holder)
	if at and at.##claimReserved
		node.##claimRef = null
	else
		node.##claimRef = at
		holder.##claimAt = claimAfter(holder,at) if at
	claim.created++
	claimNote('element',holder,want,at)
	return node

# Whether a creation call under `parent`, or without a parent for a later
# place under `place`, is an ahead call (see the start of this file).
# `holder` is the node with the cursor for the call.
def claimAheadFor holder, parent, place
	return no if holder isa ElementAt
	return !!parent.#claimAhead if parent
	return place..#claimAhead ?? yes

# The server node where the look-ahead of the next ahead call under `holder`
# starts: the node after the last server node that an ahead call took, or the
# cursor when the cursor moved after that take.
def claimAheadStart holder
	let at = claimCursor(holder)
	holder.##claimAheadFrom === at ? holder.##claimAheadAt : at

# Marks the server node `node` as taken by an ahead call under `holder`. The
# next look-ahead starts after it.
def claimReserve holder, node
	node.##claimReserved = yes
	node.##claimBy = holder
	holder.##claimAheadFrom = claimCursor(holder)
	holder.##claimAheadAt = claimAfter(holder,node)
	return node

# Whether the look-ahead of an ahead call goes past the server node `n`: a
# node that an ahead call took, or a text, a separator or an empty comment,
# which the placement calls of the slots before the call take.
def claimSkips n
	n.##claimReserved or n.nodeType == 3 or (n.nodeType == 8 and (n.data == '' or n.data == '|'))

# Takes for an ahead call under `holder` the server element with the tag name
# `name` (and the `is` attribute `isName`). The look-ahead starts at
# `claimAheadStart` and goes past the nodes of `claimSkips`. Past such a node,
# the element must also have the static classes `flags`. When the element
# there has another tag name, the next element can fit (see `claimPastExtra`).
# A server element that a miss reserved (`claimAheadMissed`) goes to the
# first ahead call that it fits. Returns null when no server element fits.
def claimAheadElement holder, name, isName, flags
	let at = claimAheadStart(holder)
	let n = at
	while n and claimSkips(n) and !claimMissFits(n,name,isName,flags,n == at)
		n = claimAfter(holder,n)
	if n and n.##claimFor
		n.##claimFor.##claimRef = null
		n.##claimFor = undefined
	elif !(n and n.nodeType == 1 and n.localName == name and (n == at or hasClasses(n,flags)) and claimFree(holder,n,isName))
		n = claimPastExtra(holder,n,name,isName,flags)
		return null unless n
	claimReserve(holder,n)
	claim.claimed++
	keepIfChanged(n)
	return n

# Whether the server element `n`, which a miss reserved, fits an ahead call
# for the tag name `name` (see `claimAheadElement`). `first`: the look-ahead
# starts at `n`.
def claimMissFits n, name, isName, flags, first
	return no unless n.##claimFor and n.localName == name
	(first or hasClasses(n,flags)) and (!isName or n.getAttribute('is') == isName)

# Marks `node` as made new by an ahead call under `holder`, because no server
# element fit. When the look-ahead (past the nodes of `claimSkips`) comes to a
# server element, the call reserves that element for `node` (`##claimRef`,
# `##claimFor`), so that no call in order takes it. The next look-ahead starts
# at that element, and an ahead call that it fits takes it. The call that
# places `node` gives it the server node at its place (`claimPutNew`).
def claimAheadMissed holder, node
	let at = claimAheadStart(holder)
	while at and claimSkips(at)
		at = claimAfter(holder,at)
	node.##claimNew = yes
	node.##claimBy = holder
	node.##claimRef = null
	claim.created++
	if at and at.nodeType == 1 and !at.##claimReserved and !(claim.early and at.##claimEarly)
		node.##claimRef = at
		at.##claimFor = node
		claimReserve(holder,at)
		claimPend(holder,at)
		holder.##claimAheadAt = at
	return node

# Moves the cursor of `holder` after the server node `node`, which an ahead
# call took, for the call that places `node`. The server nodes from the cursor
# up to `node` are removed. When `node` is before the cursor, it moves to the
# cursor.
def claimTake holder, node
	node.##claimReserved = no
	node.##claimBy = undefined
	let par = claimParentOf(holder)
	let at = claimCursor(holder)
	let n = at
	while n and n != node
		n = claimAfter(holder,n)
	if n
		claimRemoveRange(holder,at,node) if at != node
		holder.##claimAt = claimAfter(holder,node)
	elif par
		let before = at and at.parentNode == par ? at : null
		unless node.parentNode == par and node.nextSibling == before
			claimNote('element',holder,describeNode(node),at)
			par.insertBefore(node,before)
	return node

# Puts `node`, which an ahead call made new, at the cursor of `holder`, for the
# call that places `node`. The calls for the places before `node` came, so the
# server node at the cursor is at the place of `node`. An element takes the
# place of that server node, unless an ahead call took it: then the element
# goes before it. The server element that the miss reserved for the element
# (`##claimRef`) stays for a later call, or the claim removes it when the
# cursor went past it. A text or an empty comment takes the place of the same
# kind of server node at the cursor.
def claimPutNew holder, node
	node.##claimNew = no
	node.##claimBy = undefined
	let par = claimParentOf(holder)
	let at = claimCursor(holder)
	let ref = node.##claimRef
	if ref !== undefined
		node.##claimRef = undefined
		claimNote('element',holder,describeNode(node),at)
		if ref
			ref.##claimFor = undefined
			ref.##claimReserved = no
			ref.##claimUnplaced = no
			let n = at
			while n and n != ref
				n = claimAfter(holder,n)
			if !n and ref.parentNode == par
				# the cursor went past the server element
				claimNote('extra',holder,'nothing',ref)
				par.removeChild(ref)
		if par and at and at.parentNode == par and !at.##claimReserved
			holder.##claimAt = claimAfter(holder,at)
			holder.##claimLast = node if holder.##claimLast == at
			par.replaceChild(node,at)
			return node
		par.insertBefore(node,at and at.parentNode == par ? at : null) if par
		return node
	let old = null
	if node.nodeType == 3
		if at and at.nodeType == 8 and at.data == '|'
			# a separator, or the place of an empty text on the server
			if node.data === ''
				old = at
			else
				at = holder.##claimAt = claimAfter(holder,at)
		old ||= at if at and at.nodeType == 3
		claimNote('text',holder,node.data,at) unless old and (old.nodeType == 8 or old.data === node.data)
	elif node.nodeType == 8 and node.data == ''
		old = at if at and at.nodeType == 8 and at.data == '' and !at.##claimReserved
		claimNote('comment',holder,'<!---->',at) unless old
	if old and par
		holder.##claimAt = claimAfter(holder,old)
		holder.##claimLast = node if holder.##claimLast == old
		par.replaceChild(node,old)
		return node
	par.insertBefore(node,at and at.parentNode == par ? at : null) if par
	return node

# Marks the server node `el`, which a creation call without a parent or an
# ahead call took under `holder`. A render places such a node later, for
# example a tag that a method returns.
def claimPend holder, el
	el.##claimUnplaced = yes
	(holder.##claimPending ||= []).push(el)
	return

# Removes the server nodes that creation calls without a parent or ahead calls
# took under `holder` and that no render placed. A client render does not put
# such a node in the page.
def claimDropPending holder
	for el in holder.##claimPending
		continue unless el.##claimUnplaced
		el.##claimUnplaced = no
		el.##claimReserved = no
		el.##claimBy = undefined
		continue unless el.parentNode
		claimNote('extra',holder,'nothing',el)
		el.parentNode.removeChild(el)
	holder.##claimPending = undefined
	return

# Inserts `node` into `parent` during an adoption render, and returns yes
# when that is done: a server node is already in place, and a node from
# `claimMissed` replaces its server node. A node of an ahead call goes to the
# cursor of the node that the call was under (`claimTake`, `claimPutNew`).
# In a fragment that the code places later, the call that places the fragment
# places the node. A fragment (`parent`) keeps its children: the caller adds
# the node to it.
def claimInsert node, parent
	node.##claimUnplaced = no if node.##claimUnplaced
	if node.##claimReserved or node.##claimNew
		if parent.#claimAhead
			claimOpen(parent)
			return no
		let holder = node.##claimBy
		let frag = !parent.nodeType
		if holder and (frag ? parent.#claimHolder == holder : claimParentOf(holder) == parent)
			node.##claimReserved ? claimTake(holder,node) : claimPutNew(holder,node)
			return !frag
		# a node that goes to another parent: no server node of that parent
		let missed = node.##claimRef
		if missed !== undefined
			claimNote('element',holder,describeNode(node),missed)
			missed.##claimFor = undefined if missed
		node.##claimReserved = node.##claimNew = no
		node.##claimBy = node.##claimRef = undefined
	return yes if node.parentNode == parent
	let ref = node.##claimRef
	if ref !== undefined
		node.##claimRef = undefined
		if ref and ref.parentNode == parent
			parent.replaceChild(node,ref)
			return yes
	return no

# Moves the cursor of the fragment `frag` past `node`, when the code appends
# `node` to `frag` and an ahead call under that cursor made `node`. The node
# stays unplaced until the code places `frag` (see `claimPend`).
def claimAppend frag, node
	return unless node.##claimReserved or node.##claimNew
	let holder = node.##claimBy
	return unless holder and frag.#claimHolder == holder
	node.##claimReserved ? claimTake(holder,node) : claimPutNew(holder,node)
	return

# The node to insert a new child before, when it goes into `parent` during
# an adoption render: the cursor of `parent`.
def claimBefore parent
	let at = parent.##claimAt
	return at if at and at.parentNode == parent
	return null

# Removes the server nodes from `from` up to `to` (not included). The nodes
# that ahead calls took stay for the calls that place them.
def claimRemoveRange holder, from, to
	let n = from
	while n and n != to
		let next = n.nextSibling
		unless n.##claimReserved
			claimNote('extra',holder,'nothing',n)
			n.parentNode.removeChild(n)
		n = next
	return

# The comment at the cursor of `holder` with the text `data`. When the server
# has other nodes first, they are removed (the browser data has fewer nodes).
def claimEndComment holder, data
	let at = claimCursor(holder)
	let n = at
	while n and !(n.nodeType == 8 and n.data == data and !n.##claimReserved)
		n = claimAfter(holder,n)
	if n
		claimRemoveRange(holder,at,n) if at != n
		holder.##claimAt = claimAfter(holder,n)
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
def claimPlace holder, item
	let type = typeof item
	let at = claimCursor(holder)
	let par = claimParentOf(holder)

	if type === 'undefined' or item === null
		if at and at.nodeType == 8 and at.data == '' and !at.##claimReserved
			holder.##claimAt = claimAfter(holder,at)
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
				holder.##claimAt = claimAfter(holder,at)
				claim.claimed++
				return at
			sep = yes
			at = holder.##claimAt = claimAfter(holder,at)
		if at and at.nodeType == 3
			holder.##claimAt = claimAfter(holder,at)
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

	item.##claimUnplaced = no if item.##claimUnplaced
	if item.##claimReserved
		return claimPlaced(claimTake(holder,item),par)

	if item.##claimNew
		if item.##claimSwap
			# a text or an empty place of an ahead call: the server node at the
			# cursor takes its place, also in the render context of a text
			# that a method returns and in the cache of a list item
			item.##claimNew = no
			let node = claimPlace(holder,item.nodeType == 3 ? item.data : null)
			item.##claimCtx.text = node if item.##claimCtx
			item.##claimCache.set(item.##claimIndex,node) if item.##claimCache
			return node
		return claimPlaced(claimPutNew(holder,item),par)

	if item.parentNode and item.parentNode == par
		# claimed: already in place
		return claimPlaced(item,par)

	if item.#claimPlaceIn
		return item.#claimPlaceIn(holder)

	if item.#claimPlaceList
		return item.#claimPlaceList(holder)

	# A node from `claimMissed`: it replaces its server node (the repair is
	# noted already)
	return claimPlaced(item,par) if par and claimInsert(item,par)

	# A node from elsewhere: it takes the place of the server node at the cursor
	claimReplace(holder,item,at,'element')
	return claimPlaced(item,par)

# Returns `node`, which claimPlace has put in `par`. In a client render,
# `#placeChild` calls `#insertInto` of each element that it places, and an
# element can replace that method (`ease` does). claimPlace calls it too.
def claimPlaced node, par
	node.#insertInto(par) if par and node isa global.Element
	return node

# Puts `node` at the cursor of `holder`, in place of the server node `old`. A
# server node that an ahead call took stays for the call that places it.
def claimReplace holder, node, old, kind
	let par = claimParentOf(holder)
	let at = claimCursor(holder)
	claimNote(kind,holder,describeNode(node),old or at)
	if old and par and old.parentNode == par and !old.##claimReserved
		holder.##claimAt = claimAfter(holder,old) if old == at
		par.replaceChild(node,old)
		return node
	par.insertBefore(node,at and at.parentNode == par ? at : null) if par
	return node

# Finds the slot start marker `<!--[N-->` or `<!--[N.name-->` inside the
# component `receiver`. The numbers restart in each server render, so a page
# with two server renders has the same text twice (null in the map): then,
# and for a marker that the map does not have, the search is inside
# `receiver` only.
def claimMarker key, receiver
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

# Removes the server nodes that no creation call took or that no render
# placed, and ends the cursors.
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
			let last = h.##claimLast
			claimRemoveRange(h,at,last and last.parentNode == par ? last.nextSibling : null)
		# the cursor can be at a server node that an ahead call took and no
		# render placed: claimRemoveRange keeps that node for this call
		claimDropPending(h) if h.##claimPending
		closeCursor(h)
	return

# Ends the cursors of the nodes from index `mark` of the holders, when the
# render that started there failed: its server nodes stay as they are.
def claimAbandon mark
	let i = mark
	while i < claim.holders.length
		let h = claim.holders[i++]
		closeCursor(h)
		h.##claimEnds = undefined
		for el in (h.##claimPending or [])
			el.##claimUnplaced = el.##claimReserved = no
			el.##claimBy = undefined
		h.##claimPending = undefined
	claim.holders.length = mark
	return

# Ends the claim of a waiting component that is not in the page any more.
def claimRelease comp
	closeCursor(comp)
	claim.holders = claim.holders.filter do(h)
		return yes unless h.##up == comp
		closeCursor(h)
		return no
	return

# The attributes that the server writes for the adoption only.
const ADOPT_ATTRS = new Set(['data-ssr','data-ssr-h','data-ssr-s'])

def devCheck
	let list = claim.snapshots
	claim.snapshots = []
	for [el,attrs] in list
		continue unless el.isConnected
		let seen = {}
		for attr in el.attributes
			let name = attr.name
			seen[name] = yes
			continue if ADOPT_ATTRS.has(name)
			let before = attrs[name]
			continue if name == 'class' and sameClasses(before,attr.value)
			if before !== attr.value
				claim.repaired++
				claim.report.push(kind: (name == 'class' ? 'class' : 'attribute'), want: "{name}={attr.value}", got: before === undefined ? 'nothing' : "{name}={before}", path: pathOf(el))
		for own name,value of attrs
			continue if seen[name] or ADOPT_ATTRS.has(name)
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

# Ends the adoption render that started last: sweeps, writes the classes,
# checks, mounts, and plans the components that wait.
def claimFinish
	sweep!
	claimEndClasses(0,null,yes)
	devCheck! if claim.dev
	for el in claim.islands
		delete el.setup
	claim.islands = []
	try
		claimMount!
	finally
		# also when a `mount` throws: the replay removes the marks
		claimReplayInputs! if claim.inputs.length
	if claim.deferred.length
		unless claim.scheduled
			claim.scheduled = yes
			later(claimDeferred)
	else
		claim.markers = null
		claim.early = 0
	return

# Starts the time budget of the current task. The budget is for all claim
# work of the task, also in the renders of other code. A later task has a
# new budget: `claimTaskEnd` runs in a later task.
def claimBudget
	claim.slice = global.performance.now!
	claim.ended = no
	later(claimTaskEnd) if claim.budget < Infinity
	return

def claimTaskEnd
	claim.ended = yes
	return

# Whether the current task has used its time budget. The first check in a
# later task starts the budget of that task.
def claimOverBudget
	return no if claim.budget == Infinity
	claimBudget! if claim.ended
	(global.performance.now! - claim.slice) > claim.budget

# Renders the parts that wait (components and render units), in tree order. A
# task renders at least one of them, and ends when it has used its time budget.
# The setters stay replaced for the whole task, not for each part.
def claimDeferred
	claimBudget!
	claim.running = yes
	claimPatch!
	try
		while claim.deferred.length
			let c = claim.deferred.shift!
			if c isa UnitWait
				claimUnitTask(c)
			else
				claimRenderWaiting(c)
			if claim.deferred.length and claimOverBudget!
				claimEndClasses(0,null,yes)
				claimMount! if claim.mounts.length
				later(claimDeferred)
				return
		# a component whose commit did not render mounts now
		claimEndClasses(0,null,yes)
		claimMount! if claim.mounts.length
		# nothing waits: the slots of components that did not render end here
		for h in claim.holders
			closeCursor(h)
		claim.holders = []
		claim.markers = null
		claim.early = 0
		claim.scheduled = no
	finally
		claim.running = no
		# the task of the step ends here: the render of a frame can run before
		# the message of `claimTaskEnd`, and has a new budget
		claim.ended = yes
		claimUnpatch!
	claimDone!
	return

# Renders the waiting component `c` the first time, in a step or for an event
# (`claimAround`). Its class shows at the end of its render, or at the end of
# the step when its commit does not render.
def claimRenderWaiting c
	if c.##claimWait
		c.##claimWait = no
		claim.waiting--
	return if c.##claimAt === undefined or (c.__F & $EL_RENDERED$)
	unless c.isConnected
		claimRelease(c)
		return
	claim.mounts.push(c)
	try
		c.commit!
	catch e
		# the server nodes of `c` stay; the next parts go on
		global.reportError ? global.reportError(e) : global.setTimeout(do throw e)
	return

# The events whose target makes the waiting parts around it render at once.
const TARGET_EVENTS = ['pointerdown','mousedown','touchstart','click','auxclick','dblclick','contextmenu','keydown','beforeinput','focus','focusin','dragstart','submit']

# Adds or removes the listeners for `TARGET_EVENTS` on `window`. They listen
# in the capture phase, so they run before the listeners of the page nodes.
def claimListen on
	return if claim.listening == on
	claim.listening = on
	for type in TARGET_EVENTS
		if on
			global.window.addEventListener(type,claimAround,{capture: yes, passive: yes})
		else
			global.window.removeEventListener(type,claimAround,{capture: yes})
	return

# Renders at once the waiting parts that contain the target of the event `e`,
# outer part first, so that the handlers of their render get the event. The
# parts mount before the event goes on.
def claimAround e
	let part
	while part = claimOuterWait(e.target)
		let wait = part.##claimWait
		wait isa UnitWait ? claimUnitTask(wait) : claimRenderWaiting(part)
	return

# The outermost waiting part that contains `node`: a component, or the server
# element of a unit.
def claimOuterWait node
	let part = null
	while node
		part = node if node.##claimWait
		node = node.parentNode
	return part

# Ends the adoption when no part waits and the claim does not replace the
# setters any more: removes the listeners of `claimListen`, and calls the
# functions of the option `done` of `adopt`.
def claimDone
	return if claim.depth or claim.running or claim.deferred.length
	claimListen(no)
	return unless claim.done.length
	let list = claim.done
	claim.done = []
	for fn in list
		try
			fn!
		catch e
			# the next `done` functions of the list still run
			global.reportError ? global.reportError(e) : global.setTimeout(do throw e)
	return

# The result that `done` gets: the counts since `start`, the counts when the
# adoption started.
def claimResult start
	return {
		claimed: claim.claimed - start.claimed
		created: claim.created - start.created
		repaired: claim.repaired - start.repaired
		report: claim.report.slice(start.report)
	}

# Renders the component `comp` the first time, in claim mode.
def claimCommit comp
	let outer = claim.depth == 0
	claimPatch! if outer
	let mark = claim.holders.length
	let classMark = claim.classes.length
	let done = no
	# A component that waits for a later task renders here when another render
	# reaches it first, for example a render of its parent after `imba.commit`.
	# It mounts at the end of this render.
	if comp.##claimWait
		comp.##claimWait = no
		claim.waiting--
		claim.mounts.push(comp)
	claim.depth++
	claim.holders.push(comp)
	comp.__F |= $EL_RENDERING$
	try
		comp.render && comp.render!
		# the `rendered` hook sees the classes of the render, as in a client render
		claimEndClasses(classMark,comp,yes)
		comp.rendered!
		comp.__F = (comp.__F | $EL_RENDERED$) & ~$EL_RENDERING$ & ~$EL_UNRENDERED$
		done = yes
	finally
		claim.depth--
		unless done
			comp.__F &= ~$EL_RENDERING$
			claimAbandon(mark)
			claimEndClasses(classMark,comp,no)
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
# Form control values: the claim keeps what the visitor typed or chose. A
# `bind` on a select writes `selectedIndex`, or `selected` of each option.
const INPUTS = [
	['HTMLInputElement','value'], ['HTMLInputElement','checked'], ['HTMLTextAreaElement','value']
	['HTMLSelectElement','value'], ['HTMLSelectElement','selectedIndex'], ['HTMLOptionElement','selected']
]
# The tag names of the form controls whose state the visitor can change
const CONTROLS = new Set(['input','textarea','select'])
let patches = null

# The index of the option that the select `el` selects before the visitor
# changes it, when `el` shows one option: the last option with `selected`,
# else the first option that is not disabled.
def initialIndex el
	let first = -1
	let last = -1
	for o,i in el.options
		last = i if o.defaultSelected
		first = i if first == -1 and !o.matches(':disabled')
	last == -1 ? first : last

# The value of the input `el` before the visitor changes it. The browser
# cleans the value of the HTML: for example, a range input with no `value`
# attribute has the middle of its range.
def initialValue el
	let probe = global.document.createElement('input')
	for name in ['type','min','max','step','multiple','value']
		probe.setAttribute(name,el.getAttribute(name)) if el.hasAttribute(name)
	probe.value

# Whether the visitor changed the form control `el` after the page loaded.
def isDirty el
	let t = el.type
	return el.checked !== el.defaultChecked if t == 'checkbox' or t == 'radio'
	if el.localName == 'select'
		return el.selectedIndex !== initialIndex(el) unless el.multiple or el.size > 1
		for o in el.options
			return yes if o.selected !== o.defaultSelected
		return no
	return no if el.value === el.defaultValue
	el.localName != 'input' or el.value !== initialValue(el)

def keepAttribute name, set
	return do(value)
		return if this.##claimAt !== undefined and this.getAttribute(name) === String(value)
		set.call(this,value)

# Keeps the change that the visitor made in the claimed element `el` until
# `claimReplayInputs` sends its events. The mark also applies after the cursor
# of `el` ends, so a write in `mount` keeps the change too.
def keepChange el
	el.##claimKept = yes
	claim.inputs.push(el) if claim.inputs.indexOf(el) == -1
	return

# Marks the form control `el` that the claim takes, when the visitor changed
# it (see `keepChange`). The claim checks `el` before the render writes it, so
# a write of the render is not a change of the visitor.
def keepIfChanged el
	keepChange(el) if CONTROLS.has(el.localName) and isDirty(el)
	return

# A write to a form control that `keepChange` marked, or to an option of a
# marked select, has no effect.
def keepInput set
	return do(value)
		let el = this isa global.HTMLOptionElement ? this.closest('select') : this
		set.call(this,value) unless el..##claimKept

# The node after the comment `<!--/{hash}-->` in `el`, or null. The server
# writes this comment after the content of `innerHTML` when nodes follow it.
def nodeAfterHTML el, hash
	let data = '/' + hash
	let n = el.lastChild
	while n
		return n.nextSibling if n.nodeType == 8 and n.data == data
		n = n.previousSibling
	return null

# Whether the claim keeps the open state of the `details` element `el` when
# the render writes the state `open`. The render writes the server state, so a
# claimed `details` with another state got it from the visitor: a click on its
# summary, or a match of find in page.
def keptOpen el, open
	return no unless (el.##claimAt !== undefined or el.##claimKept) and el.open !== open
	keepChange(el)
	return yes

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
				if hash == hashString(str)
					# the claim takes the nodes after the content
					this.##claimAt = nodeAfterHTML(this,hash)
					return
			elif str == '' and !this.firstChild
				return
			claimNote('html',this,"innerHTML={JSON.stringify(str.slice(0,24))}",this.firstChild)
		set.call(this,value)

# Whether the claimed element `el` keeps its server nodes for the content that
# `renderHTML` sets from `source` with the render function that `id` names.
# The server writes the hash of the source in `data-ssr-s`.
def claimSource el, source, id
	let hash = el.getAttribute('data-ssr-s')
	return no if hash === null
	el.removeAttribute('data-ssr-s')
	return no if hash != sourceHash(source,id)
	# the claim takes the nodes after the content
	el.##claimAt = nodeAfterHTML(el,hash)
	return yes

# Replaces the setters of KEEP, INPUTS, `setAttribute`, `setAttributeNS`,
# `removeAttribute` and `innerHTML` while a claim runs.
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
	let removeAttribute = proto.removeAttribute
	patches.push([proto,'setAttribute',Object.getOwnPropertyDescriptor(proto,'setAttribute')])
	patches.push([proto,'removeAttribute',Object.getOwnPropertyDescriptor(proto,'removeAttribute')])
	# `<details open=state>` sets and removes the attribute
	proto.setAttribute = do(name,value)
		return if name == 'open' and this isa global.HTMLDetailsElement and keptOpen(this,yes)
		return if this.##claimAt !== undefined and this.getAttribute(name) === String(value)
		setAttribute.call(this,name,value)
	let setAttributeNS = proto.setAttributeNS
	patches.push([proto,'setAttributeNS',Object.getOwnPropertyDescriptor(proto,'setAttributeNS')])
	proto.setAttributeNS = do(ns,name,value)
		# `name` can have a prefix, such as `xlink:href`
		let local = name.slice(name.indexOf(':') + 1)
		return if this.##claimAt !== undefined and this.getAttributeNS(ns,local) === String(value)
		setAttributeNS.call(this,ns,name,value)
	proto.removeAttribute = do(name)
		return if name == 'open' and this isa global.HTMLDetailsElement and keptOpen(this,no)
		removeAttribute.call(this,name)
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

# Sends the events of the changes that the visitor made before the claim:
# `input` (and `change` for checkboxes, radio buttons and selects) for a form
# control, so that a `bind` takes its value, and `toggle` for a `details`.
# Removes the marks of `keepChange`.
def claimReplayInputs
	let list = claim.inputs
	claim.inputs = []
	for el in list
		el.##claimKept = no
		continue unless el.isConnected
		if el isa global.HTMLDetailsElement
			el.dispatchEvent(toggleEvent(el.open))
			continue
		# as in the browser, only the radio button that the visitor checked gets
		# the events, and the other radio buttons of its group get none
		continue if el.type == 'radio' and !el.checked
		el.dispatchEvent(new global.Event('input',bubbles: yes))
		if el.type == 'checkbox' or el.type == 'radio' or el.localName == 'select'
			el.dispatchEvent(new global.Event('change',bubbles: yes))
	return

# The `toggle` event that the browser sends after a `details` opens or closes.
def toggleEvent open
	let states = {oldState: (open ? 'closed' : 'open'), newState: (open ? 'open' : 'closed')}
	global.ToggleEvent ? new global.ToggleEvent('toggle',states) : new global.Event('toggle')

# The static text `text` of a claimed element `el`: kept when equal.
def claimText el, text
	let t = el.firstChild
	let str = String(text)
	unless (t and t.nodeType == 3 and !t.nextSibling and t.data == str) or (str == '' and !t)
		claimNote('text',el,str,t)
		el.textContent = str
	el.##claimAt = null
	return

# Gives an adopted element the class of a new element: its static classes
# `flags`. The render and other code then add their classes as they do in a
# client render, into the class that the adoption holds (`claimHoldClass`).
# A static class that the server HTML does not have is a repair. With `keep`
# (the view root of a unit that waited), the classes in the `flags` of `el`,
# which its call site wrote before the run, stay.
def claimClasses el, flags, keep
	claimNote('class',el,flags.trim!,el) if flags and !hasClasses(el,flags)
	if keep and el.$flags
		el.flags$ext = flags or ''
		el.flagSync$!
	else
		claimHoldClass(el,flags or '')
	return

# The element `name` for a creation call under `parent` or `place`: the server
# element at the cursor, or a new element. `svg`: an SVG element.
def claimElement name, parent, flags, text, place, svg
	let make = svg ? claimDOM.svg : claimDOM.element
	let holder = claimHolderFor(parent or place)
	return make(name,parent,flags,text) unless holder
	let ahead = claimAheadFor(holder,parent,place)
	let el = claimElementAt(holder,name,null,flags,ahead)
	if el
		claimChildren(el)
		claimClasses(el,flags,holder.#claimKeep)
		claimText(el,text) if text !== null and text !== undefined and (!svg or text)
		claimPend(holder,el) if ahead or !parent
	else
		el = make(name,null,flags,text)
		ahead ? claimAheadMissed(holder,el) : claimMissed(holder,el,"<{name}>")
	if parent and parent.#appendChild
		parent.#appendChild(el)
	return el

# Takes the server element of the component `name` at the cursor of `holder`.
# With `ahead`, the creation call is an ahead call (see `claimAheadElement`).
def claimComponentAt holder, name, parent, flags, text, ahead
	let dom = claimDOM
	if typeof name != 'string'
		if name and name.nodeName
			name = name.nodeName

	let cmpname = dom.names[name] or name
	let cls = dom.constructors[name]
	let typ = cls and cls.prototype.#htmlNodeName
	let el
	if typ
		# without customized built-in elements (Safari) the component is made new
		return null unless dom.builtins
		el = claimElementAt(holder,typ,cmpname,flags,ahead)
		# a new element of such a component has no `is` attribute
		el.removeAttribute('is') if el
	else
		el = claimElementAt(holder,cmpname,null,flags,ahead)
	return null unless el

	if claim.dev
		let attrs = {}
		for attr in el.attributes
			attrs[attr.name] = attr.value
		claim.snapshots.push([el,attrs])

	el.##parent = parent
	unless el.__F & $EL_INITED$
		openCursor(el)
		# a component goes in the holders when its first render starts
		# (`claimCommit`); an element with a plain tag name (`<{'div'}>`)
		# does not render
		claim.holders.push(el) unless dom.types[name]
		el.#__init__!
		el.##inited!
	if el.__F & $EL_RENDERED$ and el.setup
		# An island that `adopt` set up before: the render of the parent calls
		# setup only when the component has one, so hide it until the end.
		Object.defineProperty(el,'setup',value: null, configurable: yes, writable: yes)
		claim.islands.push(el)
	if holder isa ReferenceAt
		# a reference that the render reads before its place mounts at its place
		holder.mount = yes
	else
		claim.mounts.push(el)

	if text !== null
		el.#getSlot('__').text$(text)

	# the class of a new component: its static classes, without `_ssr_`
	claimHoldClass(el,'')
	el.flag$(flags or '') if flags or el.flags$ns
	return el

# The component `name` for a creation call under `parent` or `place`: the
# server element at the cursor, or a new component.
def claimComponent name, parent, flags, text, place
	let make = claimDOM.component
	let holder = claimHolderFor(parent or place)
	return make(name,parent,flags,text) unless holder
	let ahead = claimAheadFor(holder,parent,place)
	let el = claimComponentAt(holder,name,parent,flags,text,ahead)
	if el
		claimPend(holder,el) if ahead or !parent
		return el
	el = make(name,parent,flags,text)
	ahead ? claimAheadMissed(holder,el) : claimMissed(holder,el,"<{name.nodeName or name}>")
	return el

# Returns the reference element `name` (`<div$name>`) of `owner`. Its getter
# takes the server element under `place`. When the render read the reference
# before this place, the getter took its server element then: here the
# cursor moves after that element, and a component goes in the mount list.
def claimReference owner, name, place
	let before = owner.hasOwnProperty(name)
	let el
	claim.refPlace = place
	try
		el = owner[name]
	finally
		claim.refPlace = null
	if before
		let node = el.##claimRef or el
		claimSkipTo(claimHolderFor(place),node)
		let at = node.##claimEarly
		if at
			node.##claimEarly = null
			claim.early--
			claim.mounts.push(el) if at.mount
	return el

# A cursor at the server element `el`, outside the cursor of its parent: a
# creation call under it takes `el`, and no node after it. `keep`: see
# `claimClasses`.
class ElementAt
	def constructor el, keep = no
		##claimAt = el
		##claimLast = el
		#claimParent = el.parentNode
		#claimKeep = keep

	get #claimHolder
		self

# The cursor of the server element of a reference that the render reads
# before its place.
class ReferenceAt < ElementAt
	# yes when the component of the reference took the element
	mount = no

# The place for the creation call in the getter of the reference `name` of
# `owner`: the place that `claimReference` gives, or, when the render reads
# the reference before its place, the server element of the reference. The
# server marks that element with the `data-ssr` number of `owner` in
# `data-ssr-ref`.
def claimReferencePlace owner, name
	let place = claim.refPlace
	if place
		claim.refPlace = null
		return place
	return null if owner.##claimAt === undefined
	let id = owner.getAttribute('data-ssr')
	return null unless id
	for el in owner.querySelectorAll("[data-ssr-ref=\"{id}\"]")
		if el.classList.contains(name)
			el.removeAttribute('data-ssr-ref')
			let at = new ReferenceAt(el)
			el.##claimEarly = at
			claim.early++
			return at
	return null

# Moves the cursor of `holder` after the server node `node`, which a creation
# call took before the render came to its place. The server nodes from the
# cursor up to `node` are removed. When `node` is not at or after the cursor,
# the cursor stays.
def claimSkipTo holder, node
	return unless holder and node
	let par = claimParentOf(holder)
	return unless par and node.parentNode == par
	let at = claimCursor(holder)
	let n = at
	while n and n != node
		n = claimAfter(holder,n)
	return unless n
	claimRemoveRange(holder,at,node) if at != node
	holder.##claimAt = claimAfter(holder,node)
	return

# Places `item` as the next child of `node`. Returns null when `node` is not
# under adoption.
def claimPlaceUnder node, item
	let holder = claimHolderFor(node)
	holder ? claimPlace(holder,item) : null

# The fragment `frag`, made under `parent` or placed under it later. Its
# children follow, so it takes its end comment when the next node outside it
# is made.
def claimFragment frag, parent
	let holder = claimHolderFor(parent)
	return unless holder
	(holder.##claimEnds ||= []).push(frag)
	frag.#claimOwner = parent
	frag.#claimEndPending = yes
	return

# Places the fragment `frag` at the cursor of `holder`: takes its end comment,
# and moves the cursor of `holder` after it.
def claimPlaceFragment frag, holder
	let par = claimParentOf(holder)
	if frag.#claimAhead
		# a fragment whose creation was an ahead call: its children go to the
		# cursor now
		frag.#claimAhead = no
		let items = frag.childNodes
		let i = 0
		while i < items.length
			let item = items[i]
			let node = claimPlace(holder,item)
			if node != item
				items[i] = node
				frag.#textNode = node if frag.#textNode == item
			i++
		if frag.#end
			claimPlace(holder,frag.#end)
		else
			if frag.#claimEndPending
				frag.#claimEndPending = no
				let ends = holder.##claimEnds
				let k = ends ? ends.indexOf(frag) : -1
				ends.splice(k,1) if k >= 0
			frag.#end = claimEndComment(holder,'slot')
		frag.parentNode = par unless holder.#isSlot
		return frag
	if frag.#end or frag.#claimEndPending
		yes
	elif frag.#isSlot and frag.##claimAt !== undefined
		frag.#end = claimEndComment(frag,'slot')
		frag.##claimAt = null
		let start = frag.#claimStart
		if start and start.parentNode == par
			let at = claimCursor(holder)
			if at != start and at and at.parentNode == par
				claimRemoveRange(holder,at,start)
			holder.##claimAt = claimAfter(holder,frag.#end)
	elif !frag.#isSlot and frag.#claimHolder
		frag.#end = claimEndComment(claimHolderFor(frag),'slot')
	else
		# not adopted: its nodes go before the cursor
		frag.#end = global.document.createComment('slot')
		let at = claimCursor(holder)
		par.insertBefore(frag.#end,at and at.parentNode == par ? at : null)
	unless holder.#isSlot
		frag.parentNode = par
		for item in frag.childNodes
			item.#insertInto(par,frag.#end)
	return frag

# The named slot `slot` of the adopted component `el`: its content starts
# after the slot start marker of the server.
def claimSlot el, slot, name
	let id = el.getAttribute('data-ssr')
	let marker = id and claimMarker((name == '__' ? id : "{id}.{name}"),el)
	if marker
		# the element of the marker is the component, or an element of its
		# template that the claim did not reach yet
		let par = marker.parentNode
		slot.##claimLast = par.##claimLast !== undefined ? par.##claimLast : par.lastChild
		slot.#claimStart = marker
		slot.##claimAt = claimAfter(slot,marker)
		claim.holders.push(slot)
	return

# Ends the first render of the list `list` with `count` items: inserts the
# items that the claim made, and takes the end comment `<!--{name}-->`.
# Returns no when the list is not under adoption.
def claimListEnd list, count, name
	# ends the inline fragments of the items first
	let holder = claimHolderFor(list)
	return no unless holder
	# items made because the server items did not fit go in now
	let par = claimParentOf(holder)
	let i = 0
	while i < count
		list.childNodes[i++].#insertInto(par,null)
	list.#end = claimEndComment(holder,name) unless list.#domFlags & $TAG_LAST_CHILD$
	return yes

# The end comment `<!--{name}-->` of a list or a fragment whose creation was an
# ahead call under `holder`: the first such server comment after the start of
# the look-ahead that no ahead call took, or a new comment.
def claimAheadEnd holder, name
	let at = claimAheadStart(holder)
	let n = at
	while n and !(n.nodeType == 8 and n.data == name and !n.##claimReserved)
		n = claimAfter(holder,n)
	if n
		claimReserve(holder,n)
		claimPend(holder,n)
		claim.claimed++
		return n
	let c = global.document.createComment(name)
	c.##claimNew = yes
	c.##claimBy = holder
	claim.created++
	claimNote('end',holder,"<!--{name}-->",at)
	return c

# The end comment of the list `list`, whose creation was an ahead call, after
# its items (see `claimAheadEnd`).
def claimAheadListEnd list, name
	claimAheadEnd(claimHolderFor(list),name)

# Places the list `list`, whose creation was an ahead call, at the cursor of
# `holder`: its first `count` items, then its end comment.
def claimPlaceList list, holder, count
	list.#claimAhead = no
	let items = list.childNodes
	let i = 0
	while i < count
		let item = items[i]
		let node = claimPlace(holder,item)
		# a text of an ahead call gives its place to the server text
		items[i] = node if node != item
		i++
	claimPlace(holder,list.#end) if list.#end
	list.parentNode = claimParentOf(holder)
	return list

# Notes the fragment `frag`, whose creation was an ahead call, when it gets
# its first child: the next node made outside it ends it (see `claimSettle`).
def claimOpen frag
	return if frag.#claimEndPending or frag.#end
	let holder = claimHolderFor(frag)
	return unless holder
	(holder.##claimEnds ||= []).push(frag)
	frag.#claimEndPending = yes
	return

# The node for the value `item` of an ahead call: a node stays as it is, and a
# text or an empty place gets a new node. With `swap`, the call that places
# the node puts the server node at the cursor in its place (see `claimPlace`);
# else the new node replaces the server node.
def claimAheadNode item, swap
	return item if item !== null and typeof item == 'object'
	let doc = global.document
	let node = (item === null or item === undefined) ? doc.createComment('') : doc.createTextNode(String(item))
	node.##claimNew = yes
	if swap
		node.##claimSwap = yes
	else
		claim.created++
	return node

# The child `item` that the fragment `frag`, whose creation was an ahead call,
# places before the call that places `frag` (see `claimPlaceFragment`).
def claimAheadChild frag, item, swap
	claimOpen(frag)
	claimAheadNode(item,swap)

# The node of the item `index` of a list whose creation was an ahead call, for
# the value `item` of the loop body. The call that places the list puts the
# server node at the cursor in place of a new node, also in `cache`.
def claimAheadItem item, cache, index
	let node = claimAheadNode(item,yes)
	if node !== item
		node.##claimCache = cache
		node.##claimIndex = index
	return node

# The empty place (`<!---->`) of a dynamic tag without a value, made under
# `parent` or for a later place under `place`. Returns null when the node is
# not under adoption.
def claimEmpty parent, place
	let holder = claimHolderFor(parent or place)
	return null unless holder
	return claimPlace(holder,null) unless claimAheadFor(holder,parent,place)
	let n = claimAheadStart(holder)
	while n and (n.##claimReserved or n.nodeType == 3 or (n.nodeType == 8 and n.data == '|'))
		n = claimAfter(holder,n)
	if n and n.nodeType == 8 and n.data == ''
		claimReserve(holder,n)
		claimPend(holder,n)
		claim.claimed++
		return n
	let c = global.document.createComment('')
	c.##claimNew = yes
	c.##claimBy = holder
	claim.created++
	return c

# The text `text` that a method returns for a dynamic tag, for the render
# context `ctx` of the tag, when the code places the tag later. With `swap`
# (in an `if` branch), the call that places the tag takes the server text at
# the cursor (see `claimPlace`). Without `swap`, the new text takes the place
# of the server text then: the call site keeps the node that it gets. Returns
# null when the node is not under adoption.
def claimAheadText ctx, text, swap
	let holder = claimHolderFor(ctx._)
	return null unless holder
	return claimPlace(holder,text) if holder isa ElementAt
	let t = global.document.createTextNode(text)
	t.##claimNew = yes
	t.##claimBy = holder
	if swap
		t.##claimSwap = yes
		t.##claimCtx = ctx
	else
		claim.created++
	return t

# Whether the first render of the adopted component `comp` waits for a later
# task, because the current task has used its time budget. Its server nodes
# and its server class stay as they are until that task. A component that
# waits already keeps its place in the list.
def claimDefer comp
	return no unless claimOverBudget!
	unless comp.##claimWait
		comp.##claimWait = yes
		claim.waiting++
		claim.deferred.push(comp)
	return yes

# A render unit (`imba.unit`) whose `fn` waits for a later task. `ctx` is the
# render context of its call site, `node` the server element of its view root.
class UnitWait
	def constructor fn, ctx, node
		self.fn = fn
		self.ctx = ctx
		self.node = node
		self.done = no

# Calls the unit `fn` and returns its view root. Past the time budget of an
# adoption render, when the server node of the view root is an element that is
# not a component, it returns that element and `fn` runs in a later task.
def claimUnit fn
	let ctx = renderContext.context
	let wait = ctx and ctx.#unitWait
	# the call site renders again before the unit ran: past the time budget of
	# the task, the unit keeps waiting
	if wait
		return claimOverBudget! ? wait.node : claimRunUnit(wait,fn)
	# in the run of a unit, a unit at the same place (a view that returns
	# another view) runs at once
	return fn! if claim.depth == 0 or !ctx or claim.unitAt or !claimOverBudget!
	let holder = claimHolderFor(ctx._)
	let node = holder and claimCursor(holder)
	unless node isa global.HTMLElement and node.localName.indexOf('-') == -1 and !node.hasAttribute('is') and !node.##claimEarly
		return fn!
	holder.##claimAt = claimAfter(holder,node)
	wait = ctx.#unitWait = new UnitWait(fn,ctx,node)
	claim.deferred.push(wait)
	claim.waiting++
	# `node` keeps its server class until the unit ran. The classes that its
	# call site and other code write go into the held class, as for a new element.
	claimHoldClass(node,'')
	# `claimAround` finds the waiting unit from its element
	node.##claimWait = wait
	return node

# Calls `fn` for the waiting unit `wait` in claim mode: the view root takes
# the server element of the unit. Returns the view root. When the view root is
# another node (the view changed its root tag), the call site places it in the
# next render of its parent.
def claimRunUnit wait, fn
	claimUnitDone(wait)
	let node = wait.node
	let outer = claim.depth == 0
	# a run that starts outside `claimDeferred` (its call site renders again)
	# replaces the setters itself
	claimPatch! if outer
	let mark = claim.holders.length
	let classMark = claim.classes.length
	let done = no
	let res
	claim.unitAt = new ElementAt(node,yes)
	claim.unitPlace = wait.ctx._
	claim.depth++
	renderContext.context = wait.ctx
	try
		res = fn!
		done = yes
	finally
		claim.depth--
		claim.unitAt = claim.unitPlace = null
		# a view that made no tag did not take the context: in a task run, no
		# call site clears it
		renderContext.context = null if renderContext.context == wait.ctx
		unless done
			claimAbandon(mark)
			claimEndClasses(classMark,node,no)
		if outer
			try
				claimFinish!
			finally
				claimUnpatch! unless claim.running
	claimNote('unit',node,describeNode(res),node) if res != node
	return res

# Marks the waiting unit `wait` as done: its call site renders as usual, and
# its server element gets its class at the end of the task.
def claimUnitDone wait
	wait.done = yes
	wait.ctx.#unitWait = null
	wait.node.##claimWait = no
	claim.waiting--
	return

# Runs the waiting unit `wait` in its task. A unit whose server element is not
# in the page any more does not run.
def claimUnitTask wait
	return if wait.done
	unless wait.node.isConnected
		claimUnitDone(wait)
		return
	try
		# the parent renders again to place the other view root
		commit! if claimRunUnit(wait,wait.fn) != wait.node
	catch e
		# the server nodes of the unit stay; the next entries go on
		global.reportError ? global.reportError(e) : global.setTimeout(do throw e)
	return

###
Adopts the server element `el` of a component: its first render takes the
server nodes instead of making new nodes. Later renders work as usual.
The server HTML must come from `writeHTML(node, adoptable: yes)`.
Experimental: the options and the result can change in a later version.
Options:
- `props`: values to set before the render.
- `budget`: milliseconds per task. Children that do not fit wait for a later task.
  Each later task renders at least one of them.
- `dev`: describe each repair in the `report` of the result.
- `schedule`: default yes, as `imba.mount`.
- `done`: a function that the adoption calls one time when no part waits. It
  gets the counts since this call: {claimed, created, repaired, report}. These
  are the server nodes that the render took, the nodes that it made new, the
  repairs, and with `dev`, a description of each repair. When no part waits
  after the first render, `done` runs before `adopt` returns. When two
  adoptions run at the same time, the counts of each have the work of both.
###
export def adopt el, o = {}
	claim.dev = !!o.dev
	claim.budget = o.budget ?? Infinity
	claimBudget!
	let start = {claimed: claim.claimed, created: claim.created, repaired: claim.repaired, report: claim.report.length}
	# while parts wait, an event renders the parts around its target at once
	claimListen(yes) if claim.budget < Infinity

	unless el.__F & $EL_INITED$
		openCursor(el)
		el.#__init__!
		el.##inited!
	# The root gets the class of a new root: the style classes of its tag and
	# the classes that its call site gave it on the server (`data-ssr-c`). Its
	# render then adds its classes, as in a client render, into the class that
	# the adoption holds.
	let site = el.getAttribute('data-ssr-c')
	el.removeAttribute('data-ssr-c') if site !== null
	claimHoldClass(el,'')
	el.flag$(site or '')
	Object.assign(el,o.props) if o.props
	el.__F |= $EL_SCHEDULE$ unless o.schedule === no
	claim.mounts.push(el)
	el.setup(0,null) if el.setup and !(el.__F & $EL_RENDERED$)
	el.commit!
	if claim.depth == 0 and claim.mounts.length
		claimFinish!
	# after the first render: when it throws, `done` does not run
	if o.done
		let done = o.done
		claim.done.push(do done(claimResult(start)))
	claimDone!
	return el

# The fields of the adoption state and the claim functions that the DOM
# functions call. Each field has an assignment of its own: in V8,
# `Object.assign` of many fields changes an object to slow property reads,
# and the DOM functions read `claim.depth` for each node that they make.

# nodes with a cursor, swept and reset when the adoption ends
claim.holders = []
# components to mount when the adoption ends, in claim order
claim.mounts = []
# adopted components whose first render waits for a later task, and units
# that wait (`UnitWait`), in claim order
claim.deferred = []
# the time budget of one task in milliseconds (Infinity: no deferral), the
# start of the budget of the current task, and whether that task ended
claim.budget = Infinity
claim.slice = 0
claim.ended = no
claim.scheduled = no
claim.running = no
# whether the listeners of `claimListen` are on `window`
claim.listening = no
# with dev, each repair adds an entry to report
claim.dev = no
claim.report = []
claim.snapshots = []
# the `done` functions of the adoptions that did not end
claim.done = []
# server elements whose class the adoption holds (see `claimHoldClass`)
claim.classes = []
# components that an earlier `adopt` set up, claimed again by the render of
# their parent
claim.islands = []
# counts of all adoptions on the page
claim.claimed = 0
claim.created = 0
claim.repaired = 0
# slot start markers by their text (null for a text that is on the page more
# than once), made on the first slot claim
claim.markers = null
# form controls and `details` elements that the visitor changed before the claim
claim.inputs = []
# the place that `claimReference` gives to the getter of a reference element
# (see `claimReferencePlace`)
claim.refPlace = null
# the number of server elements that a getter took before the place of the
# reference
claim.early = 0
# during the run of a unit that waited: the cursor for its view root, and the
# place of its call site (see `claimHolderFor`)
claim.unitAt = null
claim.unitPlace = null

claim.insert = claimInsert
claim.before = claimBefore
claim.place = claimPlaceUnder
claim.text = claimText
claim.source = claimSource
claim.element = claimElement
claim.component = claimComponent
claim.reference = claimReference
claim.referencePlace = claimReferencePlace
claim.fragment = claimFragment
claim.placeFragment = claimPlaceFragment
claim.slot = claimSlot
claim.endList = claimListEnd
claim.aheadEnd = claimAheadListEnd
claim.placeList = claimPlaceList
claim.open = claimOpen
claim.append = claimAppend
claim.aheadChild = claimAheadChild
claim.aheadItem = claimAheadItem
claim.aheadText = claimAheadText
claim.empty = claimEmpty
claim.commit = claimCommit
claim.defer = claimDefer
claim.holdClasses = claimHoldClasses
claim.unit = claimUnit
claim.around = claimAround

let instance = global.imba ||= {}
instance.adopt = adopt
