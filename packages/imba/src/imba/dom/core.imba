# imba$stdlib=1

###
Very basic shim for the DOM to support rendering on the server
We want to support this in webworkers as well, so the asynclocalstorage
should move elsewhere
###

import {TYPES,MAP} from './schema'
import {AsyncLocalStorage} from '../bindings'
import {Flags} from './flags'
import {createRenderContext,renderContext} from './context'
import {getDeepPropertyDescriptor} from '../utils'
import {hashString} from './hash'

const manifest = {}

# The `use_*` functions of the runtime record the features that the program uses here.
global.imba ||= {}

let asl = null

export class Location < URL

export def use_window
	global.imba.uses_window = yes
	yes

# The HTML parser drops a line feed that comes right after these start tags.
const leadingNewlineElements = {pre: yes, textarea: yes, listing: yes}
const textOnlyElements = {script: yes, style: yes, textarea: yes, title: yes, xmp: yes, iframe: yes, noembed: yes, noframes: yes, noscript: yes, plaintext: yes}

const voidElements = {
	area: yes
	base: yes
	br: yes
	col: yes
	embed: yes
	hr: yes
	img: yes
	input: yes
	keygen: yes
	link: yes
	meta: yes
	param: yes
	source: yes
	track: yes
	wbr: yes
}

let HtmlContext = null

const CustomTagToElementNames = {}

class CustomElementRegistry

	def define
		self

	def get
		self

	def upgrade
		return

	def whenDefined
		return

export const customElements = new CustomElementRegistry

export const CUSTOM_TYPES = {}

# The element class of each tag name of the schema and of each defined tag,
# after createElement resolved the name. defineTag removes the entries of the
# names that it defines. It has no prototype, so that a name such as
# `constructor` finds no member of Object.
const ELEMENT_CLASSES = Object.create(null)

export def getTagType typ, klass

	let name = typ
	if typeof typ == 'string'
		typ = TYPES[typ] or MAP[typ] or TYPES[typ + 'Element'] or MAP['svg_' + typ]

	if typ isa Node
		return typ

	if !typ
		return getTagType('HTML')

	if typ and !typ.klass
		class element < getTagType(typ.up)
		Object.defineProperty(element,'name',value: typ.name)
		typ.klass = element

	if typ and !typ.idl
		typ.idl = yes
		let existing = Object.getOwnPropertyDescriptors(typ.klass.prototype)
		for own key,alias of typ[1]
			let name = alias == 1 ? key : alias
			continue if existing[name] or name == 'style'

			Object.defineProperty(typ.klass.prototype,key,{
				set: do(value)
					this.setAttribute(name,value)
					return
				get: do this.getAttribute(name)
			})

	return typ.klass

export def getSuperTagType name, klass, cmp
	let typ = getTagType(name,klass)
	let custom = typ == cmp or typ.prototype isa cmp or typ.prototype.#htmlNodeName

	if !custom
		let cls = typ.prototype.#ImbaElement

		if !cls
			cls = class CustomBuiltInElement < typ
				def constructor
					super
					__slots = {}
					__F = 0

			typ.prototype.#ImbaElement = cls
			let descriptors = Object.getOwnPropertyDescriptors(cmp.prototype)
			Object.defineProperties(cls.prototype,descriptors)
			cls.prototype.#htmlNodeName = name

		return cls

	return typ

# The HTML parser changes each carriage return to a line feed, so a carriage
# return is written as a character reference.
const ESCAPES = {'&': '&amp;', '"': '&quot;', '<': '&lt;', '>': '&gt;', '\r': '&#13;'}
const escapeChar = do(c) ESCAPES[c]
const ATTR_SPECIAL = /[&"\r]/
const ATTR_SPECIAL_ALL = /[&"\r]/g
const TEXT_SPECIAL = /[&"<>\r]/
const TEXT_SPECIAL_ALL = /[&"<>\r]/g

const escapeAttributeValue = do(val)
	let str = typeof val == 'string' ? val : String(val)
	if ATTR_SPECIAL.test(str)
		str = str.replace(ATTR_SPECIAL_ALL,escapeChar)
	return str

# Text of a script or style element must not end the element early.
# In a script, `</script` ends the element, and `<!--` before `<script` makes the HTML
# parser skip the next `</script>`. So `<script` alone, as in `i<scripts.length`, stays.
# `\u003C` means `<` in JavaScript and JSON strings. `\/` means `/` in CSS.
const escapeRawText = do(str, nodeName)
	if nodeName == 'style'
		return str.replace(/<\/(style)/gi) do(m,name) '<\\/' + name
	return str.replace(/<(!--|\/script)/gi) do(m,rest) '\\u003C' + rest

const escapeTextContent = do(val, nodeName)
	let str = typeof val == 'string' ? val : String(val)

	if nodeName == 'script' or nodeName == 'style'
		return escapeRawText(str,nodeName)

	if TEXT_SPECIAL.test(str)
		str = str.replace(TEXT_SPECIAL_ALL,escapeChar)
	return str

# could create a fake document
export class Document

	static def create ctx, cb
		let doc = new Document
		doc.#context = ctx
		doc.location = ctx.location
		asl ||= new AsyncLocalStorage
		asl.run(doc,cb)
		return doc

	def constructor
		self

	get flags
		# should be the html root
		#flags ||= new Flags({classList: new DOMTokenList(self)})

	get scripts
		#scripts ||= []

	set location value
		if typeof value == 'string'
			value = new Location(value)
		#location = value

	get location
		#location ||= new Location('http://localhost/')

	def createElement name
		let ctor = ELEMENT_CLASSES[name]
		unless ctor
			ctor = getTagType(name)
			# An unknown name gets HTMLElement. It is not kept, because there
			# is no limit to the number of unknown names.
			ELEMENT_CLASSES[name] = ctor if TYPES[name] or MAP[name]
		let el = new ctor(name)
		el.nodeName = name
		return el

	def createElementNS ns, name
		if ns == "http://www.w3.org/2000/svg"
			let typ = getTagType('svg_'+name)
			let el = new typ
			el.nodeName = name
			return el
		return self.createElement(name)

	def createTextNode value
		return new Text(value)

	def createComment value
		return new Comment(value)

	def createDocumentFragment
		return new DocumentFragment

	def getElementById id
		return null

const doc = new Document

renderContext.createTextNode = do(text) doc.createTextNode(text)
	

export const document = doc

export def get_document
	asl && asl..getStore! or doc

# The window of the server DOM. Its document is the document of the current
# render (see get_document).
export class Window
	get document
		get_document!

	get location
		self.document.location

# Code that Imba compiles for node reads `window` from here.
export const window = new Window

# could optimize by using a dictionary in addition to keys
# where we cache the indexes?
# export these as well?
class DOMTokenList

	def constructor dom, classes
		this.classes = classes or []
		this.dom = dom

	def add flag
		self.classes.push(flag) unless self.classes.indexOf(flag) >= 0
		self

	def remove flag
		# TODO implement!
		# self.classes.push(flag) unless self.classes.indexOf(flag) >= 0
		let idx = self.classes.indexOf(flag)
		if idx >= 0
			self.classes.splice(idx,1)
		self

	def toggle flag
		self.contains(flag) ? self.remove(flag) : self.add(flag)
		self

	def contains flag
		self.classes.indexOf(flag) >= 0

	def clone dom
		new DOMTokenList(dom,self.classes.slice(0))

	def toString
		# beware of perf
		self.classes.join(" ").trim()

# Gives the CSS name of the style property `name`, as the browser does:
# `backgroundImage` is `background-image`, `webkitLineClamp` is
# `-webkit-line-clamp`. A custom property (`--size`) keeps its name.
def cssPropertyName name
	return name if name[0] == '-'
	return 'float' if name == 'cssFloat'
	let dashed = name.replace(/[A-Z]/g) do(m) '-' + m.toLowerCase!
	dashed = '-' + dashed if (/^(webkit|moz|ms)-/).test(dashed)
	return dashed

export class StyleDeclaration

	def constructor
		self

	def removeProperty key
		delete self[key]

	def setProperty name, value
		self[name] = value

	def toString
		let items = []
		for own k,v of self
			unless v isa Function
				items.push("{cssPropertyName(k)}: {v}")
		return items.join(';')

class DataSet
	static def wrap node
		node.attributes = {} if node.attributes === NO_ATTRIBUTES
		new Proxy(node.attributes,new DataSet)

	def set target, key, value
		target["data-" + key] = value
		return true

	def get target, key
		target["data-" + key]

const contextHandler =
	def get target, name
		let ctx = target
		let val = undefined
		while ctx and val == undefined
			if ctx = ctx.#parent
				val = ctx[name]
		return val

# Collects the HTML that the #writeHTML methods of the nodes append to `html`.
export class HTMLWriter
	html = ''
	# Yes when the HTML gets the adoption marks (`writeHTML` or `renderStream`
	# with `adoptable: yes`). A String call makes a writer without them.
	adoptable = no
	# The last ` data-ssr` number, and the number of open elements.
	# The number starts again for each element at depth 0.
	ids = 0
	depth = 0
	# The ` data-ssr` number of each component that has slot content, which
	# SlotStart writes.
	slotIds = null
	# renderStream sets `deferred` to the components that render later. The
	# writer stops at the first one (`stop`), and `frames` keeps the open
	# nodes around it, innermost first, to go on from (see writeChildren).
	deferred = null
	stop = null
	frames = null

# The server render slice that runs now (renderStream). During a slice,
# Component#commit leaves a component unrendered when the slice is past its
# deadline, and adds the component to `deferred`. `current` is the component
# that renderStream renders now: it does not wait.
export const serverSlice = {active: no, deadline: 0, deferred: null, current: null}

export class Node

	def toString
		this.outerHTML

	get outerHTML
		''

	# Appends the HTML of the node to `out.html` (an HTMLWriter).
	# `parentName` is the node name of the parent element.
	def #writeHTML out, parentName
		out.html += self.outerHTML

	def text$ item
		self.textContent = item
		self

	get ownerDocument
		##document ||= get_document!

	get #parent
		##parent or this.parentNode or ##up

	get #context
		##context ||= new Proxy(self,contextHandler)

	get #closestNode
		self

	get #parentNode
		#parent..#closestNode

	def #__init__
		self

	def ##inited
		self

	def #getRenderContext sym
		createRenderContext(self,sym)

	def #getDynamicContext sym,key
		#getRenderContext(sym).#getRenderContext(key)

	def #replaceChild newnode, oldnode
		let res = #insertChild(newnode,oldnode)
		#removeChild(oldnode)
		return res

	def #appendChild newnode
		newnode.#insertInto(self,null)

	def #removeChild node
		node.#removeFrom(self)

	def #insertInto parent, before
		before ? parent.insertBefore(self,before) : parent.appendChild(self)
		return this

	def #insertChild newnode, refnode
		newnode.#insertInto(self,refnode)

	def #removeFrom parent
		parent.removeChild(self)

	def #removeFromDeopt parent
		parent.removeChild(#domNode or self)

	def #replaceWith other, parent
		parent.#replaceChild(other,self)

	def #replaceWithDeopt other, parent
		parent.#replaceChild(other,#domNode or self)

	get #placeholderNode
		##placeholderNode ||= doc.createComment("placeholder")

	set #placeholderNode value
		let prev = ##placeholderNode
		##placeholderNode = value
		if prev and prev != value and prev.parentNode
			prev.#replaceWith(value)

	def #attachToParent
		let ph = #domNode
		let par = ph and ph.parentNode
		if ph and par and ph != self
			#domNode = null
			#insertInto(par,ph)
			ph.#removeFrom(par)
		self

	def #detachFromParent
		if #domDeopt =? yes
			#replaceWith = #replaceWithDeopt
			#removeFrom = #removeFromDeopt
			#insertInto = #insertIntoDeopt

		let ph = #placeholderNode
		if parentNode and ph != self
			ph.#insertInto(parentNode,self)
			#removeFrom(parentNode)

		#domNode = ph
		# self.#replaceWith(ph,parentNode)
		self

	def #placeChild item, f, prev

		let type = typeof item

		if type === 'undefined' or item === null
			# what if the prev value was the same?
			if prev and prev isa Comment # check perf
				return prev

			let el = new Comment('')
			return prev ? prev.#replaceWith(el,self) : el.#insertInto(this,null)

		# dont reinsert again
		if item === prev
			return item

		# what if this is null or undefined -- add comment and return? Or blank text node?
		elif type !== 'object'
			let res
			let txt = item

			if (f & $TAG_FIRST_CHILD$) && (f & $TAG_LAST_CHILD$) and false
				# FIXME what if the previous one was not text? Possibly dangerous
				# when we set this on a fragment - it essentially replaces the whole
				# fragment?
				# log 'set textcontent raw',txt,prev
				self.textContent = txt
				return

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
			return prev ? prev.#replaceWith(item,this) : item.#insertInto(this,null)
		return

export class Text < Node

	def constructor str
		super()
		self.textContent = str ?? ''
		self

	get outerHTML
		self.textContent

	def #writeHTML out, parentName
		out.html += escapeTextContent(self.textContent,parentName)

export class Comment < Node

	def constructor value
		super()
		self.value = value

	get outerHTML
		# Data that starts with `>` or `->`, or has `-->` or `--!>`, would end the comment early.
		let data = String(self.value ?? '').replace(/--(!?>)/g,'- -$1').replace(/^-?>/,' $&')
		"<!--{data}-->"

	def toString
		if self.tag and self.tag.toNodeString
			return self.tag.toNodeString()
		self.outerHTML

# The start of slot content: `<!--[N-->` for the default slot of the
# component with ` data-ssr="N"`, `<!--[N.name-->` for a named slot.
class SlotStart < Comment
	def constructor slot
		super('')
		#slot = slot

	get outerHTML
		''

	def #writeHTML out, parentName
		let slot = #slot
		let id = out.slotIds..get(slot.##up)
		return unless id
		let name = slot.#slotName
		out.html += "<!--[{id}{name == '__' ? '' : '.' + name}-->"

# Called by fragments for slot content. The start writes HTML only into a
# writer with the adoption marks, so a render can come before that write.
export def createSlotStart slot
	new SlotStart(slot)

###
Gives the HTML of `node` in an object: {html}. For an element, the HTML is the
text of `String(node)`. With `adoptable: yes`, the HTML also has the adoption
marks, which `adopt` of `imba/adopt` reads in the browser. The `adoptable`
option is experimental, as `imba/adopt` is.
###
export def writeHTML node, o = {}
	let out = new HTMLWriter
	out.adoptable = !!o.adoptable
	writeNode(node,out,null)
	return {html: out.html}

# Renders a component that renderStream deferred, before a writer writes it.
def renderDeferred comp
	serverSlice.deferred.delete(comp)
	let prev = serverSlice.current
	serverSlice.current = comp
	try
		comp.commit!
	finally
		serverSlice.current = prev
	return

# Appends the HTML of `node` to `out.html` with its #writeHTML method. A
# component that renderStream deferred renders first, or the writer of
# renderStream stops at it.
def writeNode node, out, parentName
	let later = serverSlice.deferred
	if later and later.has(node)
		if out.deferred === later
			# renderStream renders this component, then goes on from here
			out.stop = node
			return
		# another writer (a String call in a render) needs the content now
		renderDeferred(node)
	node.#writeHTML(out,parentName)

# Appends the children of `el` from index `from` to `out.html`. With adoption
# markers, a Text node that follows another Text node, or that is empty, gets
# `<!--|-->` first, so the browser parser keeps one node for each.
# When the writer stops in a child (renderStream), this adds the place after
# that child to `out.frames`.
def writeChildren el, out, from
	let name = el.nodeName
	let nodes = el.childNodes
	let len = nodes.length
	let i = from
	# the browser reads the content of these elements as text: no marks
	unless out.adoptable and !textOnlyElements[name]
		# Adjacent text children are escaped as one string:
		# in a script or a style, each of them can hold a part of an end tag.
		let text = ""
		while i < len
			let item = nodes[i++]
			if typeof item == 'string'
				text += item
			elif item isa Number
				text += "" + item
			elif item isa Text
				text += item.textContent
			elif item
				if text
					out.html += escapeTextContent(text,name)
					text = ""
				if item.#writeHTML
					writeNode(item,out,name)
					if out.stop
						out.frames.push({node: el, next: i, depth: out.depth, end: ''})
						return
				else
					out.html += item.outerHTML
		out.html += escapeTextContent(text,name) if text
		return

	let textBefore = no
	while i < len
		let item = nodes[i++]
		let str = null
		if typeof item == 'string'
			str = item
		elif item isa Number
			str = "" + item
		elif item isa Text
			str = String(item.textContent ?? '')
		if str !== null
			if str === ''
				out.html += '<!--|-->'
				textBefore = no
				continue
			out.html += '<!--|-->' if textBefore
			textBefore = yes
			out.html += escapeTextContent(str,name)
		elif item
			textBefore = no
			if item.#writeHTML
				writeNode(item,out,name)
				if out.stop
					out.frames.push({node: el, next: i, depth: out.depth, end: ''})
					return
			else
				out.html += item.outerHTML
	return

# Shared by all elements that have no attributes. setAttribute replaces it.
const NO_ATTRIBUTES = Object.freeze({})

# The key of the class names of an element as one string. A `#name` field has
# the key `Symbol.for('#name')`, which a field of a tag can also have.
const CLASS_TEXT = Symbol('classText')

export class Element < Node

	def constructor name
		super()
		self.nodeName  = name
		self.childNodes = []
		self.attributes = NO_ATTRIBUTES
		self

	def emit name, detail, o = {bubbles: true}
		console.warn 'Element#emit not supported on node'
		return

	# The class names are one string (CLASS_TEXT) until code reads classList.
	# Then the DOMTokenList holds them.
	get classList
		unless ##classList
			let text = self[CLASS_TEXT]
			##classList = new DOMTokenList(self, text ? text.split(' ') : [])
			self[CLASS_TEXT] = null
		##classList

	get style
		##style ||= new StyleDeclaration

	get dataset
		##dataset ||= DataSet.wrap(self)

	get richValue
		value

	set richValue value
		self.value = value

	set asset asset
		#asset = asset

	get asset
		#asset

	# Like the DOM, inserting a node that already has a parent moves it.
	def appendChild child
		child.parentNode.removeChild(child) if child.parentNode
		self.childNodes.push(child)
		child.parentNode = self
		return child

	def removeChild child
		let idx = self.childNodes.indexOf(child)
		if idx >= 0
			self.childNodes.splice(idx, 1)
			child.parentNode = null
		return child

	def replaceChild newChild, oldChild
		return oldChild if newChild == oldChild
		newChild.parentNode.removeChild(newChild) if newChild.parentNode
		let idx = childNodes.indexOf(oldChild)
		if idx >= 0
			childNodes.splice(idx,1,newChild)
			newChild.parentNode = self
			oldChild.parentNode = null
		return oldChild

	def insertBefore node, before
		return appendChild(node) unless before
		node.parentNode.removeChild(node) if node.parentNode
		let idx = self.childNodes.indexOf(before)
		if idx >= 0
			self.childNodes.splice(idx, 0, node)
		else
			self.childNodes.push(node)
		node.parentNode = self
		return node

	def setAttribute key, value
		# match browser-observable behavior for imba tags - setting an
		# attribute to null/undefined removes it rather than rendering
		# the literal string "undefined"
		if value === undefined or value === null
			delete self.attributes[key] unless self.attributes === NO_ATTRIBUTES
		else
			self.attributes = {} if self.attributes === NO_ATTRIBUTES
			self.attributes[key] = value
		self

	def setAttributeNS ns, key, value
		self.setAttribute(ns + ':' + key,value)

	def getAttribute key
		self.attributes ? self.attributes[key] : undefined

	def getAttributeNS ns, key
		self.getAttribute(ns + ':' + key)

	def removeAttribute key
		delete self.attributes[key] unless self.attributes === NO_ATTRIBUTES
		true

	# noop
	def addEventListener
		self

	# noop
	def removeEventListener
		self

	def resolve
		self

	set innerHTML value
		#innerHTML = value

	get innerHTML
		return #innerHTML if #innerHTML
		# a component that renderStream deferred renders before its children are read
		renderDeferred(self) if serverSlice.deferred..has(self)
		let out = new HTMLWriter
		self.#writeInner(out)
		out.html

	get outerHTML
		let out = new HTMLWriter
		writeNode(self,out,null)
		out.html

	def #writeHTML out, parentName
		self.#writeElement(out)

	# Appends the HTML of the children to `out.html`.
	def #writeInner out
		if #innerHTML
			out.html += #innerHTML
			return

		if self.textContent != undefined
			out.html += escapeTextContent(self.textContent,self.nodeName)
			return

		writeChildren(self,out,0)

	# Appends the HTML of the element and its children to `out.html`.
	def #writeElement out
		let typ = self.nodeName
		let nativeType = #htmlNodeName
		let idattr = self.id
		let text = self[CLASS_TEXT]
		let cls = ##classList ? ##classList.toString! : (text ? text.trim! : '')

		if self.dehydrate
			cls = (cls ? ('_ssr_ ' + cls) : '_ssr_')
			self.dehydrate!

		let adoptable = out.adoptable
		let adoptId = 0
		if adoptable
			out.ids = 0 if out.depth == 0
			if self.__slots
				for own name,slot of self.__slots
					if slot and slot.parentNode
						adoptId = ++out.ids
						(out.slotIds ||= new Map).set(self,adoptId)
						break

		if nativeType
			out.html += "<{nativeType} is='{typ}'"
			typ = nativeType
		else
			out.html += '<' + typ

		out.html += ' id="' + escapeAttributeValue(idattr) + '"' if idattr
		out.html += ' class="' + escapeAttributeValue(cls) + '"' if cls
		if adoptable
			out.html += ' data-ssr="' + adoptId + '"' if adoptId
			# `imba.adopt` keeps this content when the browser sets a value with the same hash
			out.html += ' data-ssr-h="' + hashString(String(#innerHTML)) + '"' if #innerHTML

		let attrs = self.attributes
		let style = ##style
		if attrs !== NO_ATTRIBUTES
			for own key,value of attrs
				continue if key == 'id' and idattr
				continue if key == 'style' and style
				out.html += ' ' + key + '="' + escapeAttributeValue(value) + '"'

		if style
			let rules = style.toString!
			let own = attrs.style
			rules = own + (/;\s*$/.test(own) ? ' ' : '; ') + rules if own and rules
			rules ||= own
			out.html += ' style="' + escapeAttributeValue(rules) + '"' if rules

		out.html += '>'
		return if voidElements[typ]

		let start = out.html.length
		out.depth++
		self.#writeInner(out)
		out.depth--
		# the HTML parser drops a line feed right after the start tag
		if leadingNewlineElements[typ] and out.html.charCodeAt(start) === 10
			out.html = out.html.slice(0,start) + '\n' + out.html.slice(start)
		if out.stop
			# renderStream writes the end tag when it goes on after the stop
			out.frames[out.frames.length - 1].end = '</' + typ + '>'
			return
		out.html += '</' + typ + '>'
		return

	get firstChild
		self.childNodes[0]

	get lastChild
		self.childNodes[self.childNodes.length - 1]

	get firstElementChild
		let l = self.childNodes.length
		let i = 0
		while i < l
			let el = self.childNodes[i++]
			return el if el isa Element
		return null

	get lastElementChild
		let i = self.childNodes.length
		while i > 0
			let el = self.childNodes[--i]
			return el if el isa Element
		return null

	get className
		let text = self[CLASS_TEXT]
		##classList ? ##classList.toString() : (text ? text.trim() : '')

	set className value
		if ##classList
			##classList.classes = (value or '').split(' ')
		else
			self[CLASS_TEXT] = value or ''

	def log ...params
		console.log(...params)

	# inline in files or remove all together?
	def text$ item
		self.textContent = item
		self

	def #beforeReconcile
		self

	def #afterReconcile
		self

	def #afterVisit
		self.render() if self.render
		##visitContext = null if ##visitContext
		return

	get #visitContext
		##visitContext ||= {}

	get flags
		unless $flags
			# unless deopted - we want to first cache the extflags
			$flags = new Flags(self)
			if flag$ == Element.prototype.flag$
				flags$ext = self.className
			flagDeopt$()
		return $flags

	def flag$ str
		# Potentially slow
		let ns = flags$ns
		self.className = ns ? (ns + (flags$ext = str)) : (flags$ext = str)
		return
	
	def flagIf$
		self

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
		self.className = ((flags$ns or '') + (flags$ext or '') + ' ' + (flags$own || '') + ' ' + ($flags or ''))

	def set$ key, value
		let desc = getDeepPropertyDescriptor(this,key,Element)
		if !desc or !desc.set
			setAttribute(key,value)
		else
			self[key] = value
		return

# Element.prototype.appendChild$  = Element.prototype.appendChild
# Element.prototype.removeChild$  = Element.prototype.removeChild
# Element.prototype.insertBefore$ = Element.prototype.insertBefore
# Element.prototype.replaceChild$ = Element.prototype.replaceChild
Element.prototype.setns$ = Element.prototype.setAttributeNS
Element.prototype.#isRichElement = yes

export class DocumentFragment < Element
	def constructor
		super(null)

	def #writeHTML out, parentName
		self.#writeInner(out)

export class ShadowRoot < DocumentFragment

export class HTMLElement < Element

export class HTMLAnchorElement < HTMLElement

export class HTMLHtmlElement < HTMLElement
	prop hmr

	get scripts
		#scripts ||= []

	def #writeHTML out, parentName
		# The scripts and styles go into the head when all of the page is written.
		throw new Error('renderStream does not support an <html> element') if out.deferred
		# watch for assets that are collected etc
		let prev = HtmlContext
		HtmlContext = self
		let start = out.html.length
		self.#writeElement(out)
		let html = out.html.slice(start)
		# automatically include stylesheets?
		# add data-hmr yes or inject hmr script if hmr?
		let sheets = new Set
		let jsassets = []
		let inject = []

		if global.IMBA_HMR_PATH and hmr !== false
			inject.push("<script src='/__hmr__.js'></script>")

		if global.__vite_manifest__
			# in production
			for script, i in self.scripts when src = global.__vite_manifest__[script.src]
				inject.push "<script type=\"module\" src=\"{src.file}\"></script>"
				for css-file in src.css
					sheets.add url:css-file
		elif global.__vite__
			# in development
			inject.push '''
				<link rel='stylesheet' id='imba-dev-ssr' href='.dev-ssr/all.css'>
				<script>addEventListener('DOMContentLoaded', (event) => {
					document.getElementById("imba-dev-ssr").remove()
				});</script>
			'''
		# if we havent included any styles in the html at all
		unless self.styles
			# maybe only if there are no
			for script in self.scripts
				let src = script.src
				let asset = manifest[src]

				if asset and asset.css
					sheets.add(asset.css)
				# add preloads?

			for sheet of sheets
				inject.push("<link rel='stylesheet' href='{sheet.url}'>")
			# now go through the stylesheets?

		HtmlContext = prev

		if inject.length
			let pos = html.indexOf('</head>')
			pos = html.indexOf('<body>') if pos == -1
			pos = 0 if pos == -1
			html = html.slice(0,pos) + '\n' + inject.join('\n') + '\n' + html.slice(pos)
		out.html = out.html.slice(0,start) + "<!DOCTYPE html>" + html
		return

export class HTMLSelectElement < HTMLElement
export class HTMLInputElement < HTMLElement
export class HTMLTextAreaElement < HTMLElement
export class HTMLButtonElement < HTMLElement
export class HTMLOptionElement < HTMLElement

export class HTMLScriptElement < HTMLElement

	def #writeHTML out, parentName
		if HtmlContext
			(HtmlContext.scripts||=[]).push(self)
			if global.__vite_manifest__ and global.__vite_manifest__[self.src]
				# The HTMLElement will take care of resolving the entry
				# to js and css files as defined in the manifest
				return

		if #asset
			if #asset.js
				# add nomodule version as well?
				setAttribute('src',#asset.js.url)
				setAttribute('type','module')
			else
				console.warn "could not find browser entrypoint for {#asset.path}"

		super(out,parentName)

export class HTMLLinkElement < HTMLElement

	def #writeHTML out, parentName
		if #asset
			let rel = getAttribute('rel')
			let href
			if rel == 'stylesheet'
				unless href = #asset.css.url
					console.warn "could not find stylesheet for {#asset.path}"

			if href
				setAttribute('href',href)
		super(out,parentName)

export class HTMLStyleElement < HTMLElement

	set src value
		if #src =? value
			yes
		return

	get src
		#src

	def #writeHTML out, parentName
		if HtmlContext and src
			(HtmlContext.styles||=[]).push(self)

		if src
			# rewrite to a link? Too much magic?
			nodeName = 'link'
			setAttribute('rel','stylesheet')
			setAttribute('href',String(src))
			super(out,parentName)
			nodeName = 'style'
			return

		super(out,parentName)

### Event ###
export class Event
export class UIEvent < Event
export class FocusEvent < UIEvent
export class MouseEvent < UIEvent
export class PointerEvent < MouseEvent
export class KeyboardEvent < UIEvent
export class CustomEvent < Event

### Geometry ###
# As in browsers, the coordinates are numbers, and the `from` methods read null
# as an empty object.
export class DOMPoint
	def constructor x = 0, y = 0, z = 0, w = 1
		self.x = Number(x)
		self.y = Number(y)
		self.z = Number(z)
		self.w = Number(w)

	static def fromPoint o
		o ??= {}
		new self(o.x,o.y,o.z,o.w)

	def toJSON
		{x: x, y: y, z: z, w: w}

# A width or height below zero puts `left` or `top` on the other side of `x` or `y`.
export class DOMRect
	def constructor x = 0, y = 0, width = 0, height = 0
		self.x = Number(x)
		self.y = Number(y)
		self.width = Number(width)
		self.height = Number(height)

	static def fromRect o
		o ??= {}
		new self(o.x,o.y,o.width,o.height)

	get left
		Math.min(x,x + width)

	get top
		Math.min(y,y + height)

	get right
		Math.max(x,x + width)

	get bottom
		Math.max(y,y + height)

	def toJSON
		{x: x, y: y, width: width, height: height, top: top, right: right, bottom: bottom, left: left}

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

export class SVGElement < Element

	def set$ key,value
		let cache = descriptorCache[nodeName] ||= {}
		let desc = getDescriptor(this,key,cache)

		if !desc or !desc.set
			setAttribute(key,value)
		else
			self[key] = value
		return

export class SVGGraphicsElement < SVGElement

export class SVGSVGElement < SVGGraphicsElement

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

TYPES[''].klass = Element
TYPES['HTML'].klass = HTMLElement
TYPES['SVG'].klass = SVGElement

MAP['html'].klass = HTMLHtmlElement
MAP['a'].klass = HTMLAnchorElement
MAP['select'].klass = HTMLSelectElement
MAP['input'].klass = HTMLInputElement
MAP['textarea'].klass = HTMLTextAreaElement
MAP['button'].klass = HTMLButtonElement
MAP['option'].klass = HTMLOptionElement
MAP['script'].klass = HTMLScriptElement
MAP['style'].klass = HTMLStyleElement
MAP['link'].klass = HTMLLinkElement

TYPES['SVGGraphics'].klass = SVGGraphicsElement
MAP['svg_svg'].klass = SVGSVGElement

getTagType('')
getTagType('HTML')
getTagType('SVG')

# Returns the element of the reference `name` (`<div$name>`) of `owner`, with
# `up` as its parent in the render tree. `place` is the node that a detached
# element is placed under.
export def getReference owner, name, up, place
	let el = owner[name]
	el.##up = up
	return el

export def createElement name, parent, flags, text
	# struggling with this thing here
	let el = doc.createElement(name)
	el.className = flags if flags

	if text !== null
		el.text$(text)

	# FIXME
	if parent and parent.#appendChild
		parent.#appendChild(el)

	return el

export def createSVGElement name, parent, flags, text, ctx
	let el = doc.createElementNS("http://www.w3.org/2000/svg",name)

	if flags
		el.className = flags

	if parent and parent.#appendChild
		parent.#appendChild(el)

	if text
		el.textContent = text
	return el

export def createComment text
	doc.createComment(text)

export def createTextNode text
	doc.createTextNode(text)

export def createFragment
	doc.createDocumentFragment!

export def createComponent name, parent, flags, text, ctx
	# the component could have a different web-components name?
	let el

	if typeof name != 'string'

		if name.prototype isa HTMLElement
			el = new name()
			el.nodeName = name.nodeName

		elif name and name.nodeName
			name = name.nodeName

	el ||= doc.createElement(CustomTagToElementNames[name] or name)
	el.##parent = parent
	el.#__init__!

	if text !== null
		el.#getSlot('__').text$(text)

	if flags or el.flags$ns # or nsflag
		el.flag$(flags or '')
	return el

export def createDynamic value, parent, flags, text
	if value == null or value == undefined
		return createComment('')
	elif value isa Node
		# check if node already exists somewhere else in dom
		return value
	elif value.#isRichElement
		return value
	elif typeof value == 'string' or (value and value.prototype isa Node)
		return createComponent(value,parent,flags,text)

export def defineTag name, klass, options = {}
	delete ELEMENT_CLASSES[name]
	delete ELEMENT_CLASSES["{name}-tag"]
	TYPES[name] = CUSTOM_TYPES[name] = {
		idl: yes
		name: name
		klass: klass
	}
	let componentName = klass.nodeName = name
	let proto = klass.prototype

	if name.indexOf('-') == -1
		componentName = klass.nodeName = "{name}-tag"
		CustomTagToElementNames[name] = componentName
		# createComponent creates the element by this name
		TYPES[componentName] = TYPES[name]

	if options.extends
		proto.#htmlNodeName = options.extends

	if options.cssns
		let ns = (proto._ns_ || '') + ' ' + options.cssns
		proto._ns_ = ns.trim! + ' '
		proto.#cssns = options.cssns

	if options.cssid
		let ids = (proto.flags$ns || '') + ' ' + options.cssid
		proto.#cssid = options.cssid
		proto.flags$ns = ids.trim! + ' '

	return klass

###
Renders the node that `create` returns in slices of `o.budget` ms (default 5),
and calls `write` with its HTML in document order. A component that would
render after the end of a slice renders in a later slice. After a slice that
is past its deadline, this awaits `o.pause` (default: setImmediate), so that
other work on the event loop can run. When `write` returns a promise (for
example to wait for a socket), the next slice also waits for it. With
`adoptable: yes`, the HTML has the adoption marks, as in `writeHTML`. The
chunks together are the HTML that `writeHTML` gives with the same option, when
no render uses state that a later render changes. Returns {slices, longest,
first, total} in ms.
###
export def renderStream create, write, o = {}
	let budget = o.budget ?? 5
	let pause = o.pause or do new Promise(do(resolve) global.setImmediate(resolve))
	let deferred = new Set
	let out = new HTMLWriter
	out.adoptable = !!o.adoptable
	out.deferred = deferred
	out.frames = []
	let t0 = global.performance.now!
	let sliceStart = t0
	let deadline = 0
	let inSlice = no
	let slices = 1
	let longest = 0
	let first = null

	# A slice can start in a slice of another renderStream, for example in its
	# `create`. At its end, the slice sets the values of that slice again.
	let outer = null

	let startSlice = do
		sliceStart = global.performance.now!
		deadline = sliceStart + budget
		outer = {active: serverSlice.active, deadline: serverSlice.deadline, deferred: serverSlice.deferred}
		serverSlice.active = inSlice = yes
		serverSlice.deadline = deadline
		serverSlice.deferred = deferred

	let endSlice = do
		return unless inSlice
		inSlice = no
		Object.assign(serverSlice,outer)
		longest = Math.max(longest, global.performance.now! - sliceStart)

	# A promise from `write` that the next slice waits for.
	let waiting = null
	let send = do
		return unless out.html
		first ??= global.performance.now! - t0
		let res = write(out.html)
		out.html = ''
		waiting = res if res and res.then

	startSlice!
	try
		let root = create!
		writeNode(root,out,null)
		while out.stop
			let comp = out.stop
			out.stop = null
			send!
			let late = global.performance.now! > deadline
			if waiting or late
				endSlice!
				if waiting
					await waiting
					waiting = null
				# A promise from write can be fulfilled already, and then
				# no other work runs before the next slice.
				await pause! if late
				slices++
				startSlice!
			renderDeferred(comp) if deferred.has(comp)
			# the open nodes around the component, innermost first
			let frames = out.frames
			out.frames = []
			let at = frames[0]
			out.depth = at ? at.depth : 0
			comp.#writeHTML(out,at ? at.node.nodeName : null)
			let k = 0
			while k < frames.length and !out.stop
				let frame = frames[k++]
				out.depth = frame.depth
				writeChildren(frame.node,out,frame.next)
				if out.stop
					# the writer stopped in this node: its end tag waits too
					out.frames[out.frames.length - 1].end = frame.end
				else
					out.html += frame.end
			out.frames = out.frames.concat(frames.slice(k)) if out.stop
		send!
		if waiting
			endSlice!
			await waiting
	finally
		endSlice!
	return {slices: slices, longest: longest, first: first, total: global.performance.now! - t0}

global.#dom = {
	Location: Location
	Document: Document
}

# Code for the browser reads the DOM classes as globals, for example in
# `extend class HTMLElement` or `x isa DOMRect`. On node these globals are the
# classes of this DOM. A global that exists stays as it is: Node has its own
# `Event` and `CustomEvent`.
const DOM_GLOBALS = {
	Node: Node
	Text: Text
	Comment: Comment
	Element: Element
	DocumentFragment: DocumentFragment
	ShadowRoot: ShadowRoot
	Event: Event
	UIEvent: UIEvent
	FocusEvent: FocusEvent
	MouseEvent: MouseEvent
	PointerEvent: PointerEvent
	KeyboardEvent: KeyboardEvent
	CustomEvent: CustomEvent
	DOMPoint: DOMPoint
	DOMRect: DOMRect
}

# The class of each element interface in the schema, for example HTMLAnchorElement.
for own key,typ of TYPES
	DOM_GLOBALS[typ.name] = getTagType(key)

for own name,value of DOM_GLOBALS
	global[name] ??= value

# The node code of the Imba runtime reads `window` from the imba object
# at `globalThis[Symbol.for('#imba')]`. In the browser it is the global `imba`.
global.imba.window ??= window
global.#imba ??= global.imba