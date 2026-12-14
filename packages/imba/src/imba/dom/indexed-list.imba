# imba$stdlib=1
import {createComment} from './core'
import {Fragment} from './fragment'
import {claim} from './claim-state'

class IndexedTagFragment < Fragment

	def constructor f, parent
		super
		# Without an end comment, the list adds its items at the end of its
		# parent element. In a fragment, such as a slot, other nodes can come
		# after the list, so the list keeps its end comment.
		f &= ~$TAG_LAST_CHILD$ if parent isa Fragment
		#domFlags = f
		##parent = parent

		if claim.depth and (!parent or parent.#claimAhead or parent.#claimHolder)
			# under adoption: #afterVisit takes the end comment after the items.
			# A list without a parent (in an `if` branch) or in a fragment that
			# the code places later is placed later too (`#claimPlaceList`).
			#claimFirst = yes
			#claimAhead = !parent or !!parent.#claimAhead
		elif !(f & $TAG_LAST_CHILD$)
			#end = createComment('list')
			# #end.node = self

		self.$ = childNodes
		self.length = 0

		if parent
			parent.#appendChild(self)

	def hasChildNodes
		return false if length == 0
		return true

	get #claimHolder
		(##parent or ##up)..#claimHolder

	# Places the list at the cursor of `holder` during an adoption render.
	def #claimPlaceList holder
		claim.placeList(self,holder,self.length)

	def #afterVisit len
		if #claimFirst
			#claimFirst = no
			if #claimAhead and #claimHolder
				# the call that places the list places the items (`#claimPlaceList`)
				#end = claim.aheadEnd(self,'list') unless #domFlags & $TAG_LAST_CHILD$
				self.length = len
				return
			#claimAhead = no
			if claim.endList(self,len,'list')
				self.length = len
				return
			#end = createComment('list') unless #domFlags & $TAG_LAST_CHILD$

		let from = self.length
		self.length = len

		return if from == len
		let par = parentNode
		return if !par

		let array = self.childNodes
		let end = #end

		if from > len
			while from > len
				par.#removeChild(array[--from])
		elif len > from
			while len > from
				par.#insertChild(array[from++],end)
		self.length = len
		return

	def #insertInto parent, before
		parentNode = parent

		# if parent isa Node
		# FIXME need to work with non-dom elements as well
		if #end
			#end.#insertInto(parent,before)

		before = #end

		for item,i in childNodes
			break if i == self.length
			# log 'insert child',parent,item,before
			item.#insertInto(parent,before)
			# log 'insert child',parent,item,before,parent.innerHTML
		return self

	def #appendChild item
		# this should be a noop
		# log 'list #appendChild',item
		return

	def #replaceWith rel, parent
		let res = rel.#insertInto(parent,#end)
		#removeFrom(parent)
		return res

	def #removeFrom parent
		# log '#removeFrom',parent
		let i = length
		while i > 0
			let el = childNodes[--i]
			el.#removeFrom(parent)
			# parent.#removeChild(el)
		parent.removeChild(#end) if #end
		parentNode = null
		return

export def createIndexedList bitflags, parent
	return new IndexedTagFragment(bitflags,parent)
