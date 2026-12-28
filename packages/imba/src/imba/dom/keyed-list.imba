# imba$stdlib=1
import {createComment,createTextNode,Comment,Text} from './core'
import {Fragment} from './fragment'
import {claim} from './claim-state'
import {RenderContext} from './context'

class KeyedTagFragment < Fragment

	def constructor f, parent
		super
		# Without an end comment, the list adds its items at the end of its
		# parent element. In a fragment, such as a slot, other nodes can come
		# after the list, so the list keeps its end comment.
		f &= ~$TAG_LAST_CHILD$ if parent isa Fragment
		#domFlags = f
		##parent = parent
		changes = new Map
		dirty = no
		array = childNodes
		self.$ = new RenderContext(self,Symbol!)

		if claim.depth and (!parent or parent.#claimAhead or parent.#claimHolder)
			# under adoption: #afterVisit takes the end comment after the items.
			# A list without a parent (in an `if` branch) or in a fragment that
			# the code places later is placed later too (`#claimPlaceList`).
			#claimFirst = yes
			#claimAhead = !parent or !!parent.#claimAhead
		elif !(f & $TAG_LAST_CHILD$)
			#end = createComment('map')

		if parent
			parent.#appendChild(self)

	def #appendChild item
		if parentNode
			parentNode.#insertChild(item,#end)

	def hasChildNodes
		return false if childNodes.length == 0
		return true

	def push item, idx
		# on first iteration we can merely run through
		unless #domFlags & $TAG_INITED$

			self.array.push(item)
			# under adoption, the list places a fragment item whose creation was
			# an ahead call (a fragment that a method returns) now, unless the
			# code places the list later (see `#claimPlaceList`)
			if #claimFirst and !#claimAhead and item.#claimAhead
				claim.place(self,item)
			self.#appendChild(item)
			return

		let toReplace = self.array[idx]

		if toReplace === item
			yes
		else
			self.dirty = yes
			# if this is a new item
			let prevIndex = self.array.indexOf(item)
			let changed = self.changes.get(item)

			if prevIndex === -1
				# should we mark the one currently in slot as removed?
				self.array.splice(idx,0,item)
				self.insertChild(item,idx,prevIndex)

			elif prevIndex === idx + 1
				if toReplace
					self.changes.set(toReplace,-1)
				self.array.splice(idx,1)

			else
				self.array.splice(prevIndex,1) if prevIndex >= 0
				self.array.splice(idx,0,item)
				self.moveChild(item,idx,prevIndex)

			if changed == -1
				self.changes.delete(item)
		return

	# Places `item`, a value of the loop body that is not a tag, as the item
	# `index` of the list, with the rules of `#placeChild`: `null` and
	# `undefined` give an empty comment, a node stays as it is, and another
	# value gives a text node. `cache` keeps the node of each index for one
	# place in the loop body.
	def #placeItem item, cache, index
		let prev = cache.get(index)
		let node = prev
		if item != null and typeof item == 'object' and !item.#insertInto
			item = String(item)

		if claim.depth and prev === undefined and #claimHolder
			# a list that the code places later takes its server nodes then
			# (see `claimPlaceList`)
			node = #claimAhead ? claim.aheadItem(item,cache,index) : claim.place(self,item)
		elif item == null
			node = createComment('') unless prev isa Comment
		elif typeof item != 'object'
			let text = String(item)
			if prev isa Text
				prev.textContent = text unless prev.textContent === text
			else
				node = createTextNode(text)
		else
			node = item

		cache.set(index,node) unless node === prev
		push(node,index)
		return node

	def insertChild item, index, prevIndex
		let par = parentNode
		return unless par
		# log 'insertBefore',index,item,parentNode
		if index > 0
			let other = self.array[index - 1]
			# will fail with text nodes
			par.#insertChild(item,other.nextSibling)
		else
			par.#insertChild(item,childNodes[index + 1] or #end)
		return

	def moveChild item, index, prevIndex
		insertChild(item,index, prevIndex)

	def removeChild item, index
		# self.map.delete(item)
		# what if this is a fragment or virtual node?
		if item.parentNode
			# log 'removeChild',item,item.parentNode
			item.#removeFrom(item.parentNode)
		return

	def #insertChild node,relnode
		return

	# def #appendChild
	#	return

	def #replaceWith rel, parent
		let res = rel.#insertInto(parent,#end)
		#removeFrom(parent)
		return res

	def #insertInto parent, before
		# log 'insertInto',parent,before
		##parent = parent
		let prev = parentNode
		if parent != prev
			parentNode = parent
			# #start.#insertInto(parent,before) if #start
			for item,i in self.array
				item.#insertInto(parent,before)

			if #end
				#end.#insertInto(parent,before)
			# attachNodes!
		self

	def #removeFrom parent
		# log '#removeFrom!',parent

		for item in self.array
			parent.#removeChild(item)
		parent.#removeChild(#end) if #end
		# parent.#removeChild(#start) if #start
		parentNode = null

	get #claimHolder
		(##parent or ##up)..#claimHolder

	# Places the list at the cursor of `holder` during an adoption render.
	def #claimPlaceList holder
		claim.placeList(self,holder,self.array.length)
		##parent = parentNode
		return self

	def #afterVisit index
		unless #domFlags & $TAG_INITED$
			#domFlags |= $TAG_INITED$
			if #claimFirst
				#claimFirst = no
				if #claimAhead and #claimHolder
					# the call that places the list places the items (`#claimPlaceList`)
					#end = claim.aheadEnd(self,'map') unless #domFlags & $TAG_LAST_CHILD$
					return
				#claimAhead = no
				if !claim.endList(self,self.array.length,'map') and !(#domFlags & $TAG_LAST_CHILD$)
					#end = createComment('map')
			# what if parent was not even set yet?
			return

		if self.dirty

			self.changes.forEach do(pos,item)
				if pos == -1
					self.removeChild(item)
			self.changes.clear()
			self.dirty = no

		# there are some items we should remove now
		if self.array.length > index

			# remove the children below
			while self.array.length > index
				let item = self.array.pop()
				self.removeChild(item)
		return

export def createKeyedList bitflags, parent
	return new KeyedTagFragment(bitflags,parent)
