# imba$stdlib=1

$node$ import {Node,HTMLElement,CUSTOM_TYPES} from './core'

import {createLiveFragment,createSlot} from './fragment'
import {scheduler} from '../scheduler'

import {renderer} from './context'
import {emit} from '../utils'
import {claim,claimCommit,claimHold,claimOverBudget,claimFinish,claimInsert,claimBefore} from './claim'

# A page whose root element has `data-imba-adopt` keeps its server components
# as they are until `adopt` takes them.
let adoptPage = null
def isAdoptPage
	if adoptPage === null
		adoptPage = !!global.document..documentElement..hasAttribute('data-imba-adopt')
	adoptPage

export const hydrator = new class
	items = []
	current = null
	lastQueued = null
	tests = 0

	def flush
		let item = null

		while item = items.shift!
			continue if !item.isConnected or item.hydrated?
			# Mark as inited to stop connectedCallback from early exit
			let prev = current
			current = item
			item.__F |= $EL_SSR$
			try
				item.connectedCallback!
			catch e
				console.error(e)
			current = prev
		return

	def queue item
		return if isAdoptPage! and item.classList.contains('_ssr_')
		# let len = items.push(item)
		let len = items.length
		let idx = 0
		let prev = lastQueued
		lastQueued = item

		let BEFORE = Node.DOCUMENT_POSITION_PRECEDING
		let AFTER = Node.DOCUMENT_POSITION_FOLLOWING

		if len
			let prevIndex = items.indexOf(prev)
			let index = prevIndex

			let compare = do(a,b)
				tests++
				a.compareDocumentPosition(b)

			if prevIndex == -1 or prev.nodeName != item.nodeName
				index = prevIndex = 0

			let curr = items[index]

			while curr and compare(curr,item) & AFTER
				curr = items[++index]

			if index != prevIndex
				curr ? items.splice(index,0,item) : items.push(item)
			else
				while curr and compare(curr,item) & BEFORE
					curr = items[--index]
				if index != prevIndex
					curr ? items.splice(index + 1,0,item) : items.unshift(item)
		else
			items.push(item)
			global.queueMicrotask(flush.bind(self)) if !current

		return

export def hydrate
	hydrator.flush!

export class Component < HTMLElement

	declare data\any?

	def constructor
		super()
		if flags$ns
			# explain?
			flag$ = flagExt$

		setup$()
		build()

	def setup$
		__slots = {}
		__F = 0

	def #__init__
		__F |= ($EL_INITED$ | $EL_HYDRATED$)
		self

	def ##inited
		#__hooks__.inited(self) if #__hooks__

	def flag$ str

		self.className = flags$ext = str
		return

	###
	@summary called immediately after construction
	@lifecycle
	@abstract
	###
	def build\any
		self

	###
	Called the first time component is added to the dom tree, after properties are set
	@lifecycle
	@abstract
	###
	declare def setup\any
		self


	###
	called before the first mount
	@lifecycle
	@abstract
	###
	def awaken\any
		self

	# called when element is attached to document
	def mount\any
		self

	# called when element is moved in the document
	def remount\any
		mount!
		self

	# called when element is detached from document
	def unmount\any
		self

	# called after render
	def rendered\any
		self

	# called before element is stringified on server (SSR)
	def dehydrate\any
		self

	# called before awaken if element was not initially created via imba - on the client
	def hydrate\any
		# should only autoschedule if we are not awakening inside a parent context that
		autoschedule = yes
		self

	def tick\any dt\number?, scheduler\any?
		commit()

	# called when component is (re-)rendered from its parent
	def visit\any
		commit()

	# Wrapper for rendering. Default implementation
	def commit\any
		unless render?
			__F |= $EL_UNRENDERED$
			return self
		if ##claimAt !== undefined and !(__F & $EL_RENDERED$)
			# first render of an adopted component
			return claimCommit(self)
		__F |= $EL_RENDERING$
		render && render()
		rendered()
		__F = (__F | $EL_RENDERED$) & ~$EL_RENDERING$ & ~$EL_UNRENDERED$

	get autoschedule
		(__F & $EL_SCHEDULE$) != 0

	set autoschedule value
		value ? (__F |= $EL_SCHEDULE$) : (__F &= ~$EL_SCHEDULE$)

	###
	Naming and accepted values will likely change - experimental

	yes = render on events / imba.commit
	no = force manual render
	null / undefined = render via parent
	(n)s = render every n s
	(n)ms = render every n ms
	(n)fps = render n times per second

	@summary Specify how / when the component should re-render
  @idl
	###
	set autorender value\(boolean | number | null | `${number}ms` | `${number}s` | `${number}fps`)
		let o = #autorender ||= {}
		o.value = value
		scheduler.schedule(self,o) if mounted?
		return

	get render?
		return !suspended?

	get mounting?
		return (__F & $EL_MOUNTING$) != 0

	get mounted?
		return (__F & $EL_MOUNTED$) != 0

	get awakened?
		return (__F & $EL_AWAKENED$) != 0

	get rendered?
		return (__F & $EL_RENDERED$) != 0

	get suspended?
		return (__F & $EL_SUSPENDED$) != 0

	get rendering?
		return (__F & $EL_RENDERING$) != 0

	get scheduled?
		return (__F & $EL_SCHEDULED$) != 0

	get hydrated?
		return (__F & $EL_HYDRATED$) != 0

	get ssr?
		return (__F & $EL_SSR$) != 0

	get scheduler
		scheduler

	def schedule
		scheduler.on('commit',self)
		__F |= $EL_SCHEDULED$
		return self

	def unschedule
		scheduler.un('commit',self)
		__F &= ~$EL_SCHEDULED$
		return self

	def suspend cb = null
		let val = flags.incr('@suspended')
		__F |= $EL_SUSPENDED$
		if cb isa Function
			await cb()
			unsuspend!
		self

	# Ends one `suspend`. After the last one, the component renders if it did not
	# render a commit while it was suspended.
	def unsuspend
		let val = flags.decr('@suspended')
		if val == 0
			__F &= ~$EL_SUSPENDED$
			commit! if __F & $EL_UNRENDERED$

		self

	def #afterVisit
		if claim.depth and ##claimAt !== undefined and !(__F & ($EL_RENDERED$ | $EL_SUSPENDED$)) and claimOverBudget!
			# the task has used its budget: the server nodes stay as they are until a later task.
			# A suspended component renders at `unsuspend`, so it does not wait for a task.
			claimHold(self)
			claim.deferred.push(self)
			return
		visit()
		##visitContext = null if ##visitContext

	# can override if the element itself wants ot deal with this
	def #insertInto parent, before = null
		if claim.depth
			return self if claimInsert(self,parent)
			before ||= claimBefore(parent)
		if mounted? and parent.moveBefore and true
			parent.moveBefore(self,before)
		else
			let moving = ((__F & $EL_MOUNTED$) != 0) and parent == parentNode
			
			renderer.moving.add(self) if moving
			before ? parent.insertBefore(self,before) : parent.appendChild(self)
			renderer.moving.delete(self) if moving
		return self

	def #insertIntoDeopt parent, before
		# log '#insertIntoDeopt',parent,before
		if claim.depth
			return self if claimInsert(#domNode or self,parent)
			before ||= claimBefore(parent)
		if mounted? and parent.moveBefore and true
			parent.moveBefore(#domNode or self,before)
		else
			let node = #domNode or self
			let moving = ((__F & $EL_MOUNTED$) != 0) and parent == parentNode

			renderer.moving.add(self) if moving
			before ? parent.insertBefore(node,before) : parent.appendChild(node)
			renderer.moving.delete(self) if moving
		return self

	def #beforeReconcile
		if __F & $EL_SSR$
			__F = __F & ~$EL_SSR$
			# remove flag
			# not if ssr?!
			classList.remove('_ssr_')
			if flags$ext and flags$ext.indexOf('_ssr_') == 0
				flags$ext = flags$ext.slice(5)
			# TODO document this behaviour
			innerHTML = '' unless __F & $EL_RENDERED$

		if global.DEBUG_IMBA
			renderer.push(self)
		##visitContext = null if ##visitContext
		self

	def #afterReconcile
		if global.DEBUG_IMBA
			renderer.pop(self)
		self
	
	def connectedMoveCallback
		remount()
		return

	def connectedCallback
		let flags = __F
		let inited = flags & $EL_INITED$
		let awakened = flags & $EL_AWAKENED$

		if claim.depth and inited and !(flags & ($EL_MOUNTING$ | $EL_MOUNTED$ | $EL_MOVING$))
			# inserted during an adoption render: mounts when the adoption ends
			claim.mounts.push(self)
			return

		if flags & $EL_MOVING$
			__F = flags & (~$EL_MOVING$)
			remount()
			return

		if !inited and !(flags & $EL_SSR$)
			hydrator.queue(self)
			return

		# return if we are already in the process of mounting - or have mounted
		if flags & ($EL_MOUNTING$ | $EL_MOUNTED$)
			return

		__F |= $EL_MOUNTING$

		unless inited
			#__init__!

		unless flags & $EL_HYDRATED$
			# clearly seems wrong?
			flags$ext = className
			__F |= $EL_HYDRATED$
			self.hydrate()
			commit()

		unless awakened
			awaken()
			__F |= $EL_AWAKENED$

		emit(self,'mount',[self])
		let res = mount()
		if res && res.then isa Function
			res.then(scheduler.commit)

		flags = __F = (__F | $EL_MOUNTED$) & ~$EL_MOUNTING$

		if flags & $EL_SCHEDULE$
			schedule()

		scheduler.schedule(self,#autorender) if #autorender
		return this

	def disconnectedCallback
		if __F & $EL_MOVING$
			return

		# A component that did not mount does not unmount, for example a server
		# element that an adoption removes before its init.
		return unless __F & ($EL_MOUNTED$ | $EL_MOUNTING$)

		# expensive-ish?
		if renderer.moving.size
			for el of renderer.moving
				if el..contains(self)
					__F |= $EL_MOVING$
					return


		__F = __F & (~$EL_MOUNTED$ & ~$EL_MOUNTING$)
		if __F & $EL_SCHEDULED$
			# trigger potential unschedule listeners
			unschedule()
		emit(self,'unmount',[self])
		unmount()
		scheduler.unschedule(self,#autorender) if #autorender

	def dataForTagName\any name
		return

# Backwards compatibility
export const ImbaElement = Component

###
Adopts the server element `el` of a component: its first render takes the
server nodes instead of making new nodes. Later renders work as usual.
Options: `props` (values to set before the render), `budget` (milliseconds
per task; children that do not fit wait for a later task), `dev` (report
each repair in `adopt.report`), `schedule` (default yes, as `imba.mount`).
###
export def adopt el, o = {}
	claim.dev = !!o.dev
	claim.budget = o.budget ?? Infinity
	claim.slice = global.performance.now!

	unless el.__F & $EL_INITED$
		el.##claimAt = el.firstChild
		el.#__init__!
		el.##inited!
	el.classList.remove('_ssr_')
	el.flags$ext = el.className
	Object.assign(el,o.props) if o.props
	el.__F |= $EL_SCHEDULE$ unless o.schedule === no
	claim.mounts.push(el)
	el.setup(0,null) if el.setup and !(el.__F & $EL_RENDERED$)
	el.commit!
	if claim.depth == 0 and claim.mounts.length
		claimFinish!
	return el

adopt.claim = claim

let instance = global.imba ||= {}
instance.adopt = adopt