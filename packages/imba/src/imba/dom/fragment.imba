# imba$stdlib=1
import {Text,createComment,createTextNode,createSlotStart,Comment,Node} from './core'
import {claim} from './claim-state'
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

	def #getDynamicContext sym,key
		#getRenderContext(sym).#getRenderContext(key)

# like a list
class VirtualFragment < Fragment
	# `place`: for a fragment without `parent`, the node that it is placed
	# under later (for the fallback content of a slot, the node of the slot;
	# for an item of a keyed list, the list). `slot`: the fragment is a slot
	# of a component.
	def constructor flags, parent, place, slot
		super
		##up = parent
		parentNode = null
		#domFlags = flags
		#isSlot = yes if slot
		childNodes = []
		# under adoption the end comment is taken from the server
		#end = claim.depth ? null : createComment('slot')

		if parent
			if claim.depth
				# in a fragment that the code places later, this fragment is
				# placed later too
				parent.#claimAhead ? (#claimAhead = yes) : claim.fragment(self,parent)
			parent.#appendChild(self)
		elif claim.depth and !slot
			if place and !place.#claimAhead
				claim.fragment(self,place)
			else
				# a fragment that the code places after it made the children (in
				# an `if` branch, from a method, or in a list that is placed later)
				#claimAhead = yes
				#claimOwner = place if place

	get #parent
		##parent or parentNode or ##up

	# A slot under adoption has its own cursor (from its start marker). Other
	# fragments take their children from the cursor of the node they are in,
	# or of the node that they are placed under later (`#claimOwner`).
	get #claimHolder
		if #isSlot
			return ##claimAt === undefined ? null : self
		(##up or ##parent or #claimOwner)..#claimHolder

	get #claimParent
		#claimStart..parentNode

	# Places this fragment at the cursor of `holder` during an adoption render.
	def #claimPlaceIn holder
		claim.placeFragment(self,holder)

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
		if claim.depth
			# the code appends the children in order, unless the code places
			# this fragment later
			#claimAhead ? claim.open(self) : claim.append(self,child)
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
		if claim.depth and parent.##claimAt !== undefined
			return #claimPlaceIn(parent) if #claimAhead
			unless #end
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
		# An object that is not a node gives its text, as in an element
		if item and typeof item == 'object' and !item.#insertInto
			item = String(item)

		if claim.depth and prev === undefined and #claimHolder
			# a call without `f` places a static child and does not keep the node
			let node = #claimAhead ? claim.aheadChild(self,item,f === undefined) : claim.place(self,item)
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

export def createLiveFragment bitflags, par, place
	const el = new VirtualFragment(bitflags, par, place)
	return el

export def createSlot bitflags, par
	const el = new VirtualFragment(bitflags, null, null, yes)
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
		claim.slot(self,slot,name) if claim.depth and ##claimAt !== undefined
		return slot
