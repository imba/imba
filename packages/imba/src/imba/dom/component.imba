# imba$stdlib=1

$node$ import {Node,HTMLElement,CUSTOM_TYPES,serverSlice} from './core'

import {createLiveFragment,createSlot} from './fragment'
import {scheduler} from '../scheduler'

import {renderer} from './context'
import {emit} from '../utils'
import {claim} from './claim-state'

# A page whose root element has `data-imba-adopt` keeps its server components
# as they are until `adopt` takes them.
let adoptPage = null
def isAdoptPage
	if adoptPage === null
		adoptPage = !!global.document..documentElement..hasAttribute('data-imba-adopt')
	adoptPage

# The events whose target a development build checks: the handlers of a
# server component do not run before an `adopt` call takes the component.
const SERVER_EVENTS = ['click','keydown','input']
let serverWatch = no
let gateWarned = no

# Development builds only: checks the target of each event in `SERVER_EVENTS`
# with `checkServerEvent`, while the page has server components.
def watchServerEvents
	return if serverWatch
	serverWatch = yes
	for type in SERVER_EVENTS
		global.window.addEventListener(type,checkServerEvent,{capture: yes, passive: yes})
	return

# Warns one time when the target of the event `e` is in a server component
# that no `adopt` call took, and no adoption waits.
def checkServerEvent e
	let t = e.target
	let el = t and t.closest ? t.closest('._ssr_') : null
	return if !el or claim.deferred..length
	for type in SERVER_EVENTS
		global.window.removeEventListener(type,checkServerEvent,{capture: yes})
	console.warn("Imba: a {e.type} event reached the server component <{el.localName}>, which no adopt call took. Its event handlers do not run before adopt of imba/adopt takes it.",el)
	return

# Development builds only: warns one time when the hydrator renders the server
# component `item` again on a page that loads `imba/adopt`.
def warnNoGate item
	return if gateWarned or !claim.commit or !item.classList.contains('_ssr_')
	gateWarned = yes
	console.warn("Imba: the server component <{item.localName}> renders again and loses its server content, because the <html> element has no data-imba-adopt attribute. Add the attribute to the server HTML, so that adopt of imba/adopt takes the server components.",item)
	return

export const hydrator = new class
	items = []
	current = null
	lastQueued = null
	tests = 0

	def flush
		let item = null

		while item = items.shift!
			continue if !item.isConnected or item.hydrated?
			warnNoGate(item) if $dev$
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
		if isAdoptPage! and item.classList.contains('_ssr_')
			watchServerEvents! if $dev$
			return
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
		#class = flags$ext = str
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

	# Called after each render in the browser. A server render does not call it.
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
		# In a server render in slices (renderStream), the component renders in
		# a later slice when the slice is past its deadline.
		if $node$ and serverSlice.active and serverSlice.current !== self and global.performance.now! > serverSlice.deadline
			serverSlice.deferred.add(self)
			__F |= $EL_UNRENDERED$
			return self
		if !(__F & $EL_RENDERED$) and ##claimAt !== undefined
			# first render of an adopted component
			return claim.commit(self)
		__F |= $EL_RENDERING$
		render && render()
		rendered() if $web$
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
		# During an adoption, the first render of a component can wait for a later
		# task, also when a render outside the adoption reaches the component. A
		# suspended component renders at `unsuspend` and does not wait.
		if (claim.depth or claim.waiting) and ##claimAt !== undefined and !(__F & ($EL_RENDERED$ | $EL_SUSPENDED$)) and claim.defer(self)
			return
		visit()
		##visitContext = null if ##visitContext

	# can override if the element itself wants ot deal with this
	def #insertInto parent, before = null
		if claim.depth
			return self if claim.insert(self,parent)
			before ||= claim.before(parent)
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
			return self if claim.insert(#domNode or self,parent)
			before ||= claim.before(parent)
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
