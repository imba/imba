# imba$stdlib=1
import {Text,createComment,createTextNode,createSlotStart,Comment,Node} from './core'
import {claim,claimCursor,claimEndComment,claimHolderFor,claimPlace,claimParentOf,claimRemoveRange,claimMarker as claimMarkerFor} from './claim'
import {RenderContext,createRenderContext} from './context'
import {Flags} from './flags'

export def use_slots
	yes

export class Fragment

	def constructor
		childNodes = []

	def log ...params
		return

	def hasChildNodes
		false

	set #parent value
		##parent = value

	get #parent
		##parent or ##up

	get #closestNode\ParentNode
		#parent.#closestNode

	get #isRichElement
		yes

	get flags
		##flags ||= new Flags(self)

	def flagSync$
		self

	def #afterVisit
		self

	def #getRenderContext sym
		createRenderContext(self,sym)

# like a list
class VirtualFragment < Fragment
	def constructor flags, parent
		super
		##up = parent
		parentNode = null
		#domFlags = flags
		childNodes = []
		# under adoption the end comment is taken from the server
		#end = claim.depth ? null : createComment('slot')

		if parent
			let holder = claim.depth and claimHolderFor(parent)
			if holder
				# its children follow: the end comment is taken when the next
				# node outside this fragment is made
				(holder.##claimEnds ||= []).push(self)
				#claimOwner = parent
				#claimEndPending = yes
			parent.#appendChild(self)

	get #parent
		##parent or parentNode or ##up

	# A slot under adoption has its own cursor (from its start marker). Other
	# fragments take their children from the cursor of the node they are in.
	get #claimHolder
		if #isSlot
			return ##claimAt === undefined ? null : self
		(##up or ##parent)..#claimHolder

	get #claimParent
		#claimStart..parentNode

	# Places this fragment at the cursor of `holder` during an adoption render:
	# takes its end comment, and moves the cursor of `holder` after it.
	def #claimPlaceIn holder
		let par = claimParentOf(holder)
		if #end or #claimEndPending
			yes
		elif #isSlot and ##claimAt !== undefined
			#end = claimEndComment(self,'slot')
			##claimAt = null
			let start = #claimStart
			if start and start.parentNode == par
				let at = claimCursor(holder)
				if at != start and at and at.parentNode == par
					claimRemoveRange(holder,at,start)
				holder.##claimAt = #end.nextSibling
		elif !#isSlot and #claimHolder
			#end = claimEndComment(claimHolderFor(self),'slot')
		else
			# not adopted: its nodes go before the cursor
			#end = createComment('slot')
			let at = claimCursor(holder)
			par.insertBefore(#end,at and at.parentNode == par ? at : null)
		unless holder.#isSlot
			parentNode = par
			for item in childNodes
				item.#insertInto(par,#end)
		return self

	set textContent text
		#textContent = text

	get textContent
		#textContent

	def hasChildNodes
		for item in childNodes
			if item isa Fragment
				return true if item.hasChildNodes!
			if item isa Comment
				yes
			elif item isa Node
				return true

			# unless item isa Comment
			#	return false
		return false
		# #children.length == 0

	def text$ item
		unless #textNode
			#textNode = #placeChild(item)
		else
			#textNode.textContent = item
		return #textNode

	def appendChild child
		if parentNode
			child.#insertInto(parentNode,#end)
		childNodes.push(child)

	def #appendChild child
		if parentNode
			child.#insertInto(parentNode,#end)
		else
			child.##up ??= (##up or self)
		childNodes.push(child)

	def insertBefore node,refnode
		# check if this should really happen?
		if parentNode
			parentNode.#insertChild(node,refnode)
		let idx = childNodes.indexOf(refnode)
		if idx >= 0
			childNodes.splice(idx,0,node)
		return node

	def #removeChild node
		if parentNode
			parentNode.#removeChild(node)
		let idx = childNodes.indexOf(node)
		if idx >= 0
			childNodes.splice(idx,1)
		return

	def #replaceChild newnode, oldnode
		if parentNode
			parentNode.#replaceChild(newnode,oldnode)
		let idx = childNodes.indexOf(oldnode) # what if text?
		childNodes[idx] = newnode
		# let res = #insertChild(newnode,oldnode)
		# #removeChild(oldnode)
		return newnode

	def #insertInto parent, before
		if claim.depth and !#end and parent.##claimAt !== undefined
			if #claimEndPending
				parentNode = parent
				return self
			return #claimPlaceIn(parent)

		#end ||= createComment('slot')
		let prev = parentNode

		if parentNode =? parent
			# log '#insertInto',parent,prev,before,#end
			# what if before is a fragment etc?
			if #end
				before = #end.#insertInto(parent,before)
			if $node$ and #slotName
				(#claimStart ||= createSlotStart(self))..#insertInto(parent,before)
			# before = #end
			for item in childNodes
				item.#insertInto(parent,before)
		return self

	def #replaceWith node, parent
		# log '#replaceWith',node,parent
		# what if this
		# log 'replaced with',node,parent
		let res = node.#insertInto(parent,#end)
		#removeFrom(parent)
		res

	def #insertChild node,refnode
		if parentNode
			insertBefore(node,refnode or #end)

		if refnode
			let idx = childNodes.indexOf(refnode)
			if idx >= 0
				childNodes.splice(idx,0,node)
		else
			childNodes.push(node)
		return node

		# for item in #children
		# 	item.#removeFrom(parent)

	def #removeFrom parent
		for item in childNodes
			# log '#removeFrom',item,parent
			item.#removeFrom(parent)
		#claimStart.#removeFrom(parent) if $node$ and #claimStart and #claimStart.parentNode
		#end.#removeFrom(parent) if #end
		parentNode = null
		self

	def #placeChild item, f, prev
		if claim.depth and prev === undefined and #claimHolder
			let node = claimPlace(claimHolderFor(self),item)
			childNodes.push(node)
			return node

		let par = parentNode
		let type = typeof item

		if type === 'undefined' or item === null
			if prev and prev isa Comment # check perf
				return prev

			let el = createComment('')

			if prev
				let idx = childNodes.indexOf(prev)
				childNodes.splice(idx,1,el)
				if par
					prev.#replaceWith(el,par)
				# parentNode.#insert(item,f,prev or #end)
				return el

			childNodes.push(el)
			el.#insertInto(par,#end) if par
			return el
			# return prev ? prev.#replaceWith(el,self) : el.#insertInto(this,null)

		if item === prev
			return item

		if type !== 'object'
			let res
			let txt = item

			if prev
				if prev isa Text # check perf
					prev.textContent = txt
					return prev
				else
					res = createTextNode(txt)
					let idx = childNodes.indexOf(prev)
					childNodes.splice(idx,1,res)
					prev.#replaceWith(res,par) if par
					return res
			else
				childNodes.push(res = createTextNode(txt))
				# self.appendChild$(res = createTextNode(txt))
				res.#insertInto(par,#end) if par
				return res

		elif prev
			let idx = childNodes.indexOf(prev)
			childNodes.splice(idx,1,item)
			prev.#replaceWith(item,par) if par
			return item
		else
			childNodes.push(item)
			item.#insertInto(par,#end) if par
			return item

export def createLiveFragment bitflags, par
	const el = new VirtualFragment(bitflags, par)
	return el

export def createSlot bitflags, par
	const el = new VirtualFragment(bitflags, null)
	el.#isSlot = yes
	el.##up = par
	# el.setup$(bitflags, options)
	# el.##up = par if par
	return el

extend class Node
	def #registerFunctionalSlot name, fallback
		let map = #functionalSlots ||= {}
		let slot = map[name] ||= createSlot(0,self)
		# a slot with fallback content notes that the template rendered it in
		# this pass, for #functionalSlotPending
		slot.#slotRendered = yes if fallback
		return slot

	def #getFunctionalSlot name, context
		let map = #functionalSlots
		return map and map[name] or #getSlot(name,context)

	# whether the children added to a functional slot after the template
	# function ran disagree with what it rendered: fallback content in place
	# of a slot that now has children, or a placed slot that is now empty.
	# Only slots with fallback content that the template rendered in this pass
	# can disagree - a slot behind a false condition stays unplaced either way.
	def #functionalSlotPending
		return no unless #functionalSlots
		let pending = no
		for own name,slot of #functionalSlots
			continue unless slot.#slotRendered
			slot.#slotRendered = no
			if slot.parentNode
				pending = yes unless slot.hasChildNodes!
			elif slot.hasChildNodes!
				pending = yes
		return pending

	def #getSlot name, context
		if (name == '__' and !self.render) or !__slots
			return self
		return __slots[name] ||= #createNamedSlot(name)

	def #createNamedSlot name
		let slot = createSlot(0,self)
		slot.#slotName = name
		if claim.depth and ##claimAt !== undefined
			# adoption: the content starts after the marker of this slot
			let id = getAttribute('data-ssr')
			let marker = id and claimMarkerFor((name == '__' ? id : "{id}.{name}"),self)
			if marker
				slot.##claimAt = marker.nextSibling
				slot.#claimStart = marker
				claim.holders.push(slot)
		return slot
