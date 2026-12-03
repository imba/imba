# imba$stdlib=1

import {Flags} from './flags'
import {getDeepPropertyDescriptor} from '../utils'
import {hasExtensionSetter$} from 'imba/runtime'
import {RenderContext,createRenderContext,renderer} from './context'
import {claim,claimDOM} from './claim-state'

const IEvent = window.Event
const IUIEvent = window.UIEvent
const IFocusEvent = window.FocusEvent
const IMouseEvent = window.MouseEvent
const IPointerEvent = window.PointerEvent
const IKeyboardEvent = window.KeyboardEvent
const ICustomEvent = window.CustomEvent
const INode = window.Node
const IComment = window.Comment
const IText = window.Text
const IElement = window.Element
const IHTMLElement = window.HTMLElement
const IHTMLHtmlElement = window.HTMLHtmlElement
const IHTMLSelectElement = window.HTMLSelectElement
const IHTMLInputElement = window.HTMLInputElement
const IHTMLTextAreaElement = window.HTMLTextAreaElement
const IHTMLButtonElement = window.HTMLButtonElement
const IHTMLOptionElement = window.HTMLOptionElement
const IHTMLScriptElement = window.HTMLScriptElement
const ISVGElement = window.SVGElement
const IDocumentFragment = window.DocumentFragment
const IShadowRoot = window.ShadowRoot
const IDocument = window.Document
const IWindow = window.Window
const IcustomElements = window.customElements

export {
	IEvent as Event,
	IUIEvent as UIEvent,
	IFocusEvent as FocusEvent,
	IMouseEvent as MouseEvent,
	IPointerEvent as PointerEvent,
	IKeyboardEvent as KeyboardEvent,
	ICustomEvent as CustomEvent,
	INode as Node,
	IComment as Comment,
	IText as Text,
	IElement as Element,
	IHTMLElement as HTMLElement,
	IHTMLHtmlElement as HTMLHtmlElement,
	IHTMLSelectElement as HTMLSelectElement,
	IHTMLInputElement as HTMLInputElement,
	IHTMLTextAreaElement as HTMLTextAreaElement,
	IHTMLButtonElement as HTMLButtonElement,
	IHTMLOptionElement as HTMLOptionElement,
	IHTMLScriptElement as HTMLScriptElement,
	ISVGElement as SVGElement,
	IDocumentFragment as DocumentFragment,
	IShadowRoot as ShadowRoot,
	IDocument as Document,
	IWindow as Window,
	IcustomElements as customElements
}

###
export const {
	Event,
	UIEvent,
	MouseEvent,
	PointerEvent,
	KeyboardEvent,
	CustomEvent,
	Node,
	Comment,
	Text,
	Element,
	HTMLElement,
	HTMLHtmlElement,
	HTMLSelectElement,
	HTMLInputElement,
	HTMLTextAreaElement,
	HTMLButtonElement,
	HTMLOptionElement,
	HTMLScriptElement,
	SVGElement,
	DocumentFragment,
	ShadowRoot,
	Document,
	Window,
	customElements
} = global.window
###

const descriptorCache = {}
def getDescriptor item,key,cache
	if !item
		return cache[key] = null

	if cache[key] !== undefined
		return cache[key]

	let desc = Object.getOwnPropertyDescriptor(item,key)

	if desc !== undefined or item == SVGElement
		return cache[key] = desc or null

	getDescriptor(Reflect.getPrototypeOf(item),key,cache)

# export const document = global.window.document
const CustomTagConstructors = {}
const CustomTagToElementNames = {}
export const TYPES = {}
export const CUSTOM_TYPES = {}
export def get_document
	global.document

export def use_window
	global.imba.uses_window = yes
	yes

# Basic node extensions

const contextHandler =
	def get target, name
		let ctx = target
		let val = undefined
		while ctx and val == undefined
			if ctx = ctx.#parent
				val = ctx[name]
		return val

	def set target, name, value
		let ctx = target
		let val = undefined
		while ctx and val == undefined
			let desc = getDeepPropertyDescriptor(ctx,name,Element)
			if desc
				ctx[name] = value
				return yes
			else
				ctx = ctx.#parent
		return yes

extend class Document
	get flags
		self.documentElement.flags

	def emit ...params
		self.documentElement.emit(...params)

# @ts-ignore
Node.prototype.#__init__ = do this

extend class Node

	###
	@custom
	@summary Reference to the parentNode even before element has been attached
	###
	get #parent\ParentNode
		##parent or self.parentNode or ##up

	get #closestNode
		this

	get #parentNode\ParentNode
		#parent..#closestNode

	get #context
		##context ||= new Proxy(self,contextHandler)

	def ##inited
		this

	def #getRenderContext sym
		createRenderContext(self,sym)

	def #getDynamicContext sym,key
		#getRenderContext(sym).#getRenderContext(key)

	# The node that holds the claim cursor for children made under this node,
	# while it is under adoption; otherwise null.
	get #claimHolder
		##claimAt === undefined ? null : self

	def #insertChild newnode, refnode
		newnode.#insertInto(self,refnode)

	def #appendChild newnode
		newnode.#insertInto(self,null)

	def #replaceChild newnode, oldnode
		let res = #insertChild(newnode,oldnode)
		#removeChild(oldnode)
		return res

	def #removeChild node
		node.#removeFrom(self)

	# can override if the element itself wants ot deal with this
	def #insertInto parent, before = null
		if claim.depth
			return this if claim.insert(self,parent)
			before ||= claim.before(parent)
		# TODO add renderer.moving handling
		if before
			parent.insertBefore(self,before)
		else
			parent.appendChild(self)
		return this

	def #insertIntoDeopt parent, before
		if claim.depth
			return this if claim.insert(#domNode or self,parent)
			before ||= claim.before(parent)
		# TODO add renderer.moving handling
		if before
			parent.insertBefore(#domNode or self,before)
		else
			parent.appendChild(#domNode or self)
		return this

	def #removeFrom parent
		parent.removeChild(self)

	def #removeFromDeopt parent
		parent.removeChild(#domNode or self)

	def #replaceWith other, parent
		parent.#replaceChild(other,self)

	def #replaceWithDeopt other, parent
		parent.#replaceChild(other,#domNode or self)

	get #placeholderNode
		let c
		##placeholderNode ||= (c = global.document.createComment("placeholder"),c.#forNode = self,c)

	set #placeholderNode value
		let prev = ##placeholderNode
		##placeholderNode = value
		value.#forNode = self
		if prev and prev != value and prev.parentNode
			prev.#replaceWith(value)

	def #attachToParent
		let ph = #domNode
		let par = ph and ph.parentNode
		if ph and par and ph != self
			#domNode = null
			#insertInto(par,ph)
			ph.#removeFrom(par)
		this

	def #detachFromParent
		if #domDeopt =? yes
			#replaceWith = #replaceWithDeopt
			#removeFrom = #removeFromDeopt
			#insertInto = #insertIntoDeopt
			##up ||= #parent

		let ph = #placeholderNode
		if parentNode and ph != self
			ph.#insertInto(parentNode,self)
			#removeFrom(parentNode)

		#domNode = ph
		# self.#replaceWith(ph,parentNode)
		this

	def #placeChild item, f, prev
		if claim.depth and prev === undefined and ##claimAt !== undefined
			# An object that is not a node gives its text, as in a client render
			item = String(item) if item and typeof item == 'object' and !item.#insertInto
			return claim.place(self,item)

		let type = typeof item

		if type === 'undefined' or item === null
			# what if the prev value was the same?
			if prev and prev isa Comment # check perf
				return prev

			let el = document.createComment('')
			return prev ? prev.#replaceWith(el,self) : el.#insertInto(this,null)

		# dont reinsert again
		if item === prev
			return item

		# what if this is null or undefined -- add comment and return? Or blank text node?
		elif type !== 'object'
			let res
			let txt = item

			if prev
				if prev isa Text # check perf
					# writing identical text would still reset caret/selection inside the node
					prev.textContent = txt unless prev.textContent === String(txt)
					return prev
				else
					res = document.createTextNode(txt)
					prev.#replaceWith(res,self)
					return res
			else
				self.appendChild(res = document.createTextNode(txt))
				return res

		else
			# Coerce the object to string if it is not
			if !item.#insertInto
				return #placeChild( String(item),f,prev )

			return prev ? prev.#replaceWith(item,this) : item.#insertInto(this,null)
		return

# Basic element extensions
extend class Element

	def log ...params
		console.log(...params)

	get hidden?
		let style = global.getComputedStyle(self)
		if style.display == 'none' or style.visibility == 'hidden'
			return true
		if offsetParent or self === global.document.body
			return false
		return parentElement..hidden? ?? true

	# Element is detached from document?

	get detached?
		!global.document.documentElement.contains(self)

	###
	Is the element visible inside viewport and clickable?
	###
	get unobstructed?
		let box = getBoundingClientRect!
		let vp = window.visualViewport
		let x = box.left + box.width * 0.5
		let y = box.top + box.height * 0.5

		if vp.width > x > 0 and vp.height > y > 0
			let hit = document.elementFromPoint(x,y)
			return no unless hit and (hit.contains(self) or self.contains(hit))
			return yes

		return no
		

	get focus?
		document.activeElement == self

	get focin?
		contains(document.activeElement)

	def emit name\string, detail\any?, o = {}
		if detail != undefined
			o.detail ??= detail
		o.bubbles ??= true
		o.cancelable ??= true
		
		let event = new CustomEvent(name, o)

		if o.original
			event.originalEvent = o.original

		let res = self.dispatchEvent(event)
		return event

	# inline in files or remove all together?
	def text$ item
		if claim.depth and ##claimAt !== undefined
			claim.text(self,item)
			return this
		self.textContent = item
		this

	###
	Sets the content to the HTML that `render(source)` returns. `id` names
	the render function and its options. The server and the browser must give
	the same HTML for the same `source` and `id`.

	The server writes the hash of `source` and `id` in the page HTML. When
	`imba.adopt` adopts the element and the hash is the same, the server nodes
	stay and `render` does not run. Returns no in that case, else yes. Change
	the nodes in the content after this call, so that the change applies to
	the server nodes too.
	###
	def renderHTML source, render, id = ''
		return no if claim.depth and ##claimAt !== undefined and claim.source(self,source,id)
		innerHTML = render(source)
		return yes

	def #beforeReconcile
		this

	def #afterReconcile
		this

	def #afterVisit
		##visitContext = null if ##visitContext
		return

	get #visitContext
		##visitContext ||= {}

	get flags\Flags
		unless $flags
			# unless deopted - we want to first cache the extflags
			$flags = new Flags(self)
			if flag$ == Element.prototype.flag$
				flags$ext = #class
			flagDeopt$()
		return $flags

	# The class that the flag methods write. While an adoption holds the class
	# of a server element (`claimHoldClass` in `claim.imba`), this class is in
	# `##claimClass`, and the element keeps its server class.
	get #class
		##claimClass ?? self.className

	set #class value
		if ##claimClass === undefined
			self.className = value
		else
			##claimClass = value

	def flag$ str
		# Potentially slow
		let ns = flags$ns
		#class = ns ? (ns + (flags$ext = str)) : (flags$ext = str)
		return

	def flagDeopt$
		self.flag$ = self.flagExt$ # do(str) self.flagSync$(flags$ext = str)
		self.flagSelf$ = do(str) self.flagSync$(flags$own = str)
		return

	def flagExt$ str
		self.flagSync$(flags$ext = str)

	def flagSelf$ str
		# if a tag receives flags from inside <self> we need to
		# redefine the flag-methods to later use both
		flagDeopt$()
		return flagSelf$(str)

	def flagSync$
		#class = ((flags$ns or '') + (flags$ext or '') + ' ' + (flags$own || '') + ' ' + ($flags or ''))

	def set$ key,value
		# FIXME relatively slow
		let desc = getDeepPropertyDescriptor(this,key,Element)
		if !desc or !desc.set
			setAttr$(key,value)
		else
			if (value === 'true' or value === 'false') and desc.get and typeof desc.get.call(this) == 'boolean'
				# boolean idl properties like spellcheck coerce any non-empty
				# string (including 'false') to true - convert to real booleans
				value = value === 'true'
			self[key] = value
		return

	# Returns yes if this element is a native element that implements one of the
	# DOM interfaces `names`, such as 'HTMLAnchorElement HTMLAreaElement'. An element
	# of a tag class, such as a component, gives no: a dynamic tag then sets a
	# property, as a static tag of a tag class does. The constructor of a tag
	# class sets `__F`.
	def implements$ names
		return no if __F !== undefined
		let classes = INTERFACE_LISTS[names] ||= names.split(' ').map(do(name) window[name]).filter(do(cls) cls)
		for cls in classes
			return yes if self isa cls
		return no

	# Sets the attribute `name`. `null` and `undefined` remove it.
	def setAttr$ name, value
		value == null ? removeAttribute(name) : setAttribute(name,value)
		return

	# Sets the attribute `name`. `null` and `undefined` remove it.
	# If a tag extension defines the setter `key`, the setter gets the value.
	def attr$ name, value, key = name
		if hasExtensionSetter$(self,key)
			self[key] = value
		else
			setAttr$(name,value)
		return

	# Sets the boolean attribute `name`: a false value removes it, and a string is the attribute text.
	# If a tag extension defines the setter `key`, the setter gets the value.
	def attrBool$ name, value, key = name
		if hasExtensionSetter$(self,key)
			self[key] = value
		elif value
			setAttribute(name,typeof value == 'string' ? value : '')
		else
			removeAttribute(name)
		return

	# Sets the attribute `name` that holds the keyword `on` or `off` for a boolean, as `spellcheck` does.
	# A string is the attribute text. `null` and `undefined` remove the attribute.
	# If a tag extension defines the setter `key`, the setter gets the value.
	def attrKeyword$ name, value, on, off, key = name
		if hasExtensionSetter$(self,key)
			self[key] = value
		elif value == null
			removeAttribute(name)
		else
			setAttribute(name,typeof value == 'string' ? value : (value ? on : off))
		return

	get richValue
		value

	set richValue value
		self.value = value

	# Sets the attribute `prefix:name`, such as `xlink:href`. On an SVG or MathML element, the prefixes
	# `xlink`, `xml` and `xmlns` put the attribute in its XML namespace, as the HTML parser does.
	# `null` and `undefined` remove the attribute.
	def setns$ prefix, name, value
		let ns = namespaceURI != HTML_NAMESPACE and ATTRIBUTE_NAMESPACES[prefix]
		if value == null
			ns ? removeAttributeNS(ns,name) : removeAttribute(prefix + ':' + name)
		else
			ns ? setAttributeNS(ns,prefix + ':' + name,value) : setAttribute(prefix + ':' + name,value)
		return

# The classes of each list of interface names that Element#implements$ got.
const INTERFACE_LISTS = {}

const HTML_NAMESPACE = 'http://www.w3.org/1999/xhtml'
const ATTRIBUTE_NAMESPACES = {
	xlink: 'http://www.w3.org/1999/xlink'
	xml: 'http://www.w3.org/XML/1998/namespace'
	xmlns: 'http://www.w3.org/2000/xmlns/'
}

# Element.prototype.set$ = Element.prototype.setAttribute
Element.prototype.#isRichElement = yes

# Returns the element of the reference `name` (`<div$name>`) of `owner`, with
# `up` as its parent in the render tree. `place` is the node that a detached
# element is placed under; for other elements, `up` is the place. During an
# adoption, the getter of the reference takes the server element there.
export def getReference owner, name, up, place
	let el = claim.depth ? claim.reference(owner,name,place or up) : owner[name]
	el.##up = up
	return el

# Returns the place for the creation call in the getter of the reference
# `name` of `owner`, or null. During an adoption, this place gives the server
# element of the reference, also when the render reads the reference before
# its place.
export def getReferencePlace owner, name
	claim.depth ? claim.referencePlace(owner,name) : null

# Calls `fn`, which renders a view and returns its root, and returns that
# root. During an adoption past its time budget, the unit can return the
# server element of the root instead and call `fn` in a later task.
export def unit fn
	(claim.depth or claim.waiting) ? claim.unit(fn) : fn!

# `place` is the node that a detached element (an `if` branch, a keyed list
# item, a tag that a method returns) is placed under.
export def createElement name, parent, flags, text, place
	return claim.element(name,parent,flags,text,place,no) if claim.depth
	makeElement(name,parent,flags,text)

def makeElement name, parent, flags, text
	let el = document.createElement(name)

	el.className = flags if flags

	if text !== null
		el.text$(text)

	if parent and parent.#appendChild
		parent.#appendChild(el)
		# el.#insertInto(parent)

	return el

# svg elements expose className as an SVGAnimatedString. Let it answer
# the string reads flag syncing does on className, against baseVal.
extend class SVGAnimatedString

	def indexOf ...params
		baseVal.indexOf(...params)

extend class SVGElement

	get flags
		unless $flags
			$flags = new Flags(self)
			if flag$ == SVGElement.prototype.flag$
				flags$ext = #class
			flagDeopt$()
		return $flags

	# See `#class` of Element.
	get #class
		##claimClass ?? self.className.baseVal

	set #class value
		if ##claimClass === undefined
			self.setAttribute('class',value)
		else
			##claimClass = value

	def set$ key,value
		let cache = descriptorCache[nodeName] ||= {}
		let desc = getDescriptor(this,key,cache)

		if !desc or !desc.set
			setAttr$(key,value)
		else
			self[key] = value
		return

	def flag$ str
		let ns = flags$ns
		#class = ns ? (ns + (flags$ext = str)) : (flags$ext = str)
		return

	def flagSelf$ str
		# if a tag receives flags from inside <self> we need to
		# redefine the flag-methods to later use both
		self.flag$ = do(str) self.flagSync$(flags$ext = str)
		self.flagSelf$ = do(str) self.flagSync$(flags$own = str)
		return flagSelf$(str)

	def flagSync$
		#class = (flags$ns or '') + (flags$ext or '') + ' ' + (flags$own || '') + ' ' + ($flags or '')

extend class SVGSVGElement

	set src value
		if #src =? value
			if value and value.adoptNode
				value.adoptNode(self)
			elif value and value.type == 'svg'
				if value.attributes
					for own k,v of value.attributes
						setAttribute(k,v)
				innerHTML = value.content
		return

export def createSVGElement name, parent, flags, text, place
	return claim.element(name,parent,flags,text,place,yes) if claim.depth
	makeSVGElement(name,parent,flags,text)

def makeSVGElement name, parent, flags, text
	let el = document.createElementNS("http://www.w3.org/2000/svg",name)

	if flags
		el.className.baseVal = flags

	if parent and parent.#appendChild
		parent.#appendChild(el) # .#appendChild(parent)

	if text
		el.textContent = text

	return el

export def createComment text
	document.createComment(text)

# Only the server writes slot start markers.
export def createSlotStart slot
	null

export def createTextNode text
	document.createTextNode(text)

export def createFragment
	document.createDocumentFragment!

const navigator = global.navigator
const vendor = navigator and navigator.vendor or ''
const ua = navigator and navigator.userAgent or ''

const isSafari = vendor.indexOf('Apple') > -1 || ua.indexOf('CriOS') >= 0 || ua.indexOf('FxiOS') >= 0
const supportsCustomizedBuiltInElements = !isSafari
const CustomDescriptorCache = new Map

class CustomHook < HTMLElement
	def connectedCallback
		if supportsCustomizedBuiltInElements
			parentNode.removeChild(self)
		else
			parentNode.connectedCallback!

	def disconnectedCallback
		if !supportsCustomizedBuiltInElements
			parentNode.disconnectedCallback!

window.customElements.define('i-hook',CustomHook)

def getCustomDescriptors el, klass
	let props = CustomDescriptorCache.get(klass)

	unless props
		props = {}
		let proto = klass.prototype
		let protos = [proto]
		while proto = (proto and Object.getPrototypeOf(proto))
			break if proto.constructor == el.constructor
			protos.unshift(proto)

		for item in protos
			let desc = Object.getOwnPropertyDescriptors(item)
			Object.assign(props,desc)
		CustomDescriptorCache.set(klass,props)

	return props

# Registry
export def createComponent name, parent, flags, text, place
	return claim.component(name,parent,flags,text,place) if claim.depth
	makeComponent(name,parent,flags,text)

def makeComponent name, parent, flags, text
	# the component could have a different web-components name?
	let el

	if typeof name != 'string'
		if name and name.nodeName
			name = name.nodeName

	let cmpname = CustomTagToElementNames[name] or name

	if CustomTagConstructors[name]
		let cls = CustomTagConstructors[name]
		let typ = cls.prototype.#htmlNodeName
		if typ and supportsCustomizedBuiltInElements
			el = document.createElement(typ,is: cmpname)
		elif cls.create$ and typ
			el = document.createElement(typ)
			el.setAttribute('is',cmpname)
			let props = getCustomDescriptors(el,cls)
			Object.defineProperties(el,props)
			el.__slots = {}
			# check if we need a hook though?
			el.appendChild(document.createElement('i-hook'))
		elif cls.create$
			el = cls.create$(el)
			el.__slots = {}
		else
			console.warn "could not create tag {name}"
	else
		el = document.createElement(CustomTagToElementNames[name] or name)

	el.##parent = parent
	el.#__init__!
	el.##inited! # .inited(el) if el.#__hooks__

	# potentially

	if text !== null
		el.#getSlot('__').text$(text)

	if flags or el.flags$ns # or nsflag
		el.flag$(flags or '')
	return el

# The parts of this module that the claim functions of `imba/adopt` use: they
# make the nodes that the server HTML does not have, and find the server
# element of a component.
Object.assign(claimDOM,{
	element: makeElement
	svg: makeSVGElement
	component: makeComponent
	constructors: CustomTagConstructors
	types: CUSTOM_TYPES
	names: CustomTagToElementNames
	builtins: supportsCustomizedBuiltInElements
})

export def createDynamic value, parent, flags, text, place
	if value == null or value == undefined
		if claim.depth
			let node = claim.empty(parent,place)
			return node if node
		return createComment('')
	elif value isa Node
		# check if node already exists somewhere else in dom
		return value
	elif value.#isRichElement
		return value
	else
		return createComponent(value,parent,flags,text,place)

export def getTagType name, klass
	# TODO follow same structure as ssr TYPES
	if TYPES[name]
		return TYPES[name]

	if window[klass]
		return window[klass]

	if window[name]
		return window[name]

# The parent class of the customized built-in tags of each element interface
# class, such as the parent class of `tag x-avatar < img` for HTMLImageElement.
const BUILTIN_CLASSES = new WeakMap

export def getSuperTagType name, klass, cmp
	let typ = getTagType(name,klass)
	if !typ
		throw new Error("A tag extends <{name}>, which is not defined. Load the code that defines <{name}> before the tags that extend it.")

	let custom = typ == cmp or (typ.prototype instanceof cmp) or typ.prototype.#htmlNodeName

	if !custom
		let cls = BUILTIN_CLASSES.get(typ)

		if !cls
			cls = class CustomBuiltInElement < typ
				def constructor
					super
					__slots = {}
					__F = 0

			BUILTIN_CLASSES.set(typ,cls)
			let descriptors = Object.getOwnPropertyDescriptors(cmp.prototype)
			Object.defineProperties(cls.prototype,descriptors)
			cls.prototype.#htmlNodeName = name

		return cls

	return typ

export def defineTag name, klass, options = {}
	TYPES[name] = CUSTOM_TYPES[name] = klass

	klass.nodeName = name

	let componentName = name
	let proto = klass.prototype

	if name.indexOf('-') == -1
		componentName = "{name}-tag"
		CustomTagToElementNames[name] = componentName

	# if options.cssns
	if options.cssns
		let ns = (proto._ns_ || proto.#cssns || '') + ' ' + (options.cssns or '')
		proto._ns_ = ns.trim! + ' '
		proto.#cssns = options.cssns

	if options.cssid
		let ids = (proto.flags$ns || '') + ' ' + options.cssid
		proto.#cssid = options.cssid
		proto.flags$ns = ids.trim! + ' '

	if proto.#htmlNodeName and !options.extends
		options.extends = proto.#htmlNodeName

	if options.extends
		proto.#htmlNodeName = options.extends
		CustomTagConstructors[name] = klass

		if supportsCustomizedBuiltInElements
			window.customElements.define(componentName,klass,extends: options.extends)
	else
		window.customElements.define(componentName,klass)

	return klass

let instance = global.imba ||= {}
instance.document = global.document

declare extend class Element
	###
	Gives dynamic elements and elements inside lists a stable identity.
	Any value (both objects and primitive values) may be used as a key.
	@idl
	###
	set key value\any
		this

	declare data\any