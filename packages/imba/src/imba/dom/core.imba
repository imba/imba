# imba$stdlib=1

###
Very basic shim for the DOM to support rendering on the server
We want to support this in webworkers as well, so the asynclocalstorage
should move elsewhere
###

import {ELEMENTS,INTERFACES} from './schema.mjs'
import {AsyncLocalStorage} from '../bindings'
import {Flags} from './flags'
import {createRenderContext,renderContext} from './context'
import {hasExtensionSetter$} from 'imba/runtime'
import {hashString,sourceHash} from './hash'
import {nestingCheck,reportInvalidNesting} from './nesting'

const manifest = {}

# Called on an object with a key, these give the setter and the getter of the
# closest property `key` of the object and its prototypes. A data property gives
# undefined.
const lookupSetter = Object.prototype.__lookupSetter__
const lookupGetter = Object.prototype.__lookupGetter__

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

# The types of the tags that defineTag defined, by tag name and by element name.
const TYPES = {}

# The element class of each tag name of the schema and of each defined tag,
# after createElement resolved the name. createElementNS keeps the classes of
# SVG elements as `svg_` and the local name. defineTag removes the entries of
# the names that it defines. It has no prototype, so that a name such as
# `constructor` finds no member of Object.
const ELEMENT_CLASSES = Object.create(null)

# The classes of this file that implement a DOM interface, by interface name.
const SERVER_CLASSES = {}

# The class of each DOM interface that is in use, by interface name.
const INTERFACE_CLASSES = {}

# The classes of each list of interface names that Element#implements$ got.
const INTERFACE_LISTS = {}

# The values of the IDL properties that no attribute shows, such as `checked` of an input.
const STATE = Symbol('state')

# Gives the text of the class attribute of the element `el`, as it was set.
def classText el
	el[CLASS_TEXT] or ''

# Sets the text of the class attribute of the element `el`. A new class
# attribute comes after the attributes that the element has, as in the
# browser: `#classAt` keeps the number of attributes before it.
def setClassText el, text
	if el[CLASS_TEXT] == null and el.attributes !== NO_ATTRIBUTES
		el.#classAt = Object.keys(el.attributes).length
	el[CLASS_TEXT] = text

# Gives the text of the style attribute of the element `el`: the text that
# setAttribute stored, then the declarations that code set on `style`.
def styleText el
	let own = el.attributes.style
	let rules = el.##style ? el.##style.toString() : ''
	if own and rules
		return own + (/;\s*$/.test(own) ? ' ' : '; ') + rules
	rules or own or ''

# These functions get a valid attribute name in the case that the element
# stores. The attribute names of the IDL properties are such names.

# Gives yes for the attributes that change the selection of a select (see
# #attributeChanged).
def changesSelection name
	name == 'selected' or name == 'multiple' or name == 'size'

# Stores the attribute `name` of the element `el`. The class names hold the
# `class` attribute. The text of the `style` attribute replaces the
# declarations of `style`, as in the browser.
def storeAttribute el, name, value
	if name == 'class'
		setClassText(el,value)
		return
	el.##style.#clear! if name == 'style' and el.##style
	nonceAttributeChanging(el,value) if name == 'nonce'
	# With no prototype, a name such as `__proto__` is an own key as any other.
	el.attributes = Object.create(null) if el.attributes === NO_ATTRIBUTES
	if changesSelection(name)
		let old = HAS_OWN.call(el.attributes,name) ? el.attributes[name] : null
		el.attributes[name] = value
		el.#attributeChanged(name,old)
	else
		el.attributes[name] = value
	return

# Removes the attribute `name` of the element `el`.
def deleteAttribute el, name
	if name == 'class'
		el[CLASS_TEXT] = null
		return
	el.##style.#clear! if name == 'style' and el.##style
	let attrs = el.attributes
	return unless HAS_OWN.call(attrs,name)
	let old = attrs[name]
	# If the attribute is before the class attribute, the class attribute is now one place earlier.
	el.#classAt -= 1 if el.#classAt and Object.keys(attrs).indexOf(name) < el.#classAt
	nonceAttributeChanging(el,null) if name == 'nonce'
	delete attrs[name]
	el.#attributeChanged(name,old) if changesSelection(name)
	return

# Gives the value of the attribute `name` of the element `el`, or null. The
# server writes no empty `class` attribute, so an empty class gives null.
def readAttribute el, name
	if name == 'class'
		return classText(el) or null
	let attrs = el.attributes
	if name == 'style'
		let text = styleText(el)
		return (text or HAS_OWN.call(attrs,'style')) ? text : null
	HAS_OWN.call(attrs,name) ? attrs[name] : null

# Gives the nonce of the element `el`: the value of the nonce attribute, until
# code sets the nonce.
def nonceOf el
	let state = el[STATE]
	return state.nonce if state and Reflect.has(state,'nonce')
	readAttribute(el,'nonce') ?? ''

# Runs before the nonce attribute of the element `el` gets the value `value`, or
# before its removal if `value` is null. As in Chromium, a value that is not empty
# becomes the nonce, an empty value keeps the nonce, and a removal empties it.
def nonceAttributeChanging el, value
	if value === ''
		(el[STATE] ||= {}).nonce = nonceOf(el)
	elif el[STATE]
		delete el[STATE].nonce
	return

# Gives `copy` the states `names` that code set on the element `el`.
def copyStates el, copy, names
	let state = el[STATE]
	return unless state
	for name in names
		(copy[STATE] ||= {})[name] = state[name] if Reflect.has(state,name)
	return

# Gives the names of the attributes of the element `el`, in the order in which
# code added them. A style attribute that only `style` declarations give comes last.
def attributeNames el
	let names = el.attributes === NO_ATTRIBUTES ? [] : Object.keys(el.attributes)
	names.splice(el.#classAt or 0,0,'class') if classText(el)
	names.push('style') if styleText(el) and names.indexOf('style') == -1
	names

# Adds the attribute `name` of the element `el` with an empty value if it is
# absent, and removes it if it is present. A `force` of yes only adds it, and
# a `force` of no only removes it. Gives yes if the element then has the attribute.
def toggleStoredAttribute el, name, force
	let given = force !== undefined
	if readAttribute(el,name) == null
		return no if given and !force
		storeAttribute(el,name,'')
		return yes
	return yes if given and force
	deleteAttribute(el,name)
	return no

const ASCII_WHITESPACE = /[\t\n\f\r ]/
const ASCII_WHITESPACES = /[\t\n\f\r ]+/

# Gives the tokens of the text in their order, each token one time.
def parseTokens text
	let tokens = []
	for token in text.split(ASCII_WHITESPACES)
		tokens.push(token) if token and tokens.indexOf(token) == -1
	tokens

def emptyTokenError method
	new DOMException("Failed to execute '{method}' on 'DOMTokenList': The token provided must not be empty.",'SyntaxError')

def spaceTokenError method, token
	new DOMException("Failed to execute '{method}' on 'DOMTokenList': The token provided ('{token}') contains HTML space characters, which are not valid in tokens.",'InvalidCharacterError')

# Gives the token as a string. An empty token or a token with ASCII
# whitespace throws, as in the browser.
def validToken method, token
	token = String(token)
	throw emptyTokenError(method) if token == ''
	throw spaceTokenError(method,token) if ASCII_WHITESPACE.test(token)
	token

# The DOMTokenList of the attribute `name` of the element `el`, such as
# `classList` for `class` and `relList` for `rel`. It has the rules of
# Chromium: the tokens are the words of the attribute, in their order, each
# word one time. A change writes the tokens again, with one space between
# them.
export class DOMTokenList
	def constructor el, name
		#el = el
		#name = name
		#text = ''
		#tokens = []

	# Gives the tokens. The list parses the attribute again only when its text changed.
	get #list
		let text = readAttribute(#el,#name) ?? ''
		unless text === #text
			#text = text
			#tokens = parseTokens(text)
		#tokens

	def #write tokens
		#text = tokens.join(' ')
		#tokens = tokens
		storeAttribute(#el,#name,#text)
		return

	get length
		#list.length

	get value
		readAttribute(#el,#name) ?? ''

	set value value
		storeAttribute(#el,#name,String(value))

	def item index
		#list[index >>> 0] ?? null

	def contains token
		#list.indexOf(String(token)) >= 0

	def add ...tokens
		tokens = tokens.map(do(token) validToken('add',token))
		let list = #list.slice!
		for token in tokens
			list.push(token) if list.indexOf(token) == -1
		#write(list)
		return

	# On an element without the attribute, a remove changes nothing, as in Chromium.
	def remove ...tokens
		tokens = tokens.map(do(token) validToken('remove',token))
		return if readAttribute(#el,#name) == null
		#write(#list.filter(do(token) tokens.indexOf(token) == -1))
		return

	def toggle token, force
		token = validToken('toggle',token)
		let list = #list
		if list.indexOf(token) >= 0
			return yes if force !== undefined and force
			#write(list.filter(do(item) item != token))
			return no
		return no if force !== undefined and !force
		#write(list.concat([token]))
		return yes

	# The new token takes the place of the first of the two tokens, and the
	# other one goes.
	def replace token, newToken
		token = String(token)
		newToken = String(newToken)
		throw emptyTokenError('replace') if token == '' or newToken == ''
		for item in [token,newToken]
			throw spaceTokenError('replace',item) if ASCII_WHITESPACE.test(item)
		let list = #list
		return no if list.indexOf(token) == -1
		let next = []
		let placed = no
		for item in list
			if item == token or item == newToken
				next.push(newToken) unless placed
				placed = yes
			else
				next.push(item)
		#write(next)
		return yes

	# Only the browser knows the tokens that `rel`, `sandbox` and other
	# attributes support, so for them the server DOM throws an error.
	def supports token
		if #name == 'class'
			throw new TypeError("Failed to execute 'supports' on 'DOMTokenList': DOMTokenList has no supported tokens.")
		throw new Error("The server DOM does not know the tokens that the attribute '{#name}' supports.")

	def forEach callback, thisArg
		for token, index in #list.slice!
			callback.call(thisArg,token,index,self)
		return

	def entries
		#list.slice!.entries!

	def keys
		#list.slice!.keys!

	def values
		#list.slice!.values!

	def [Symbol.iterator]
		#list.slice!.values!

	def toString
		self.value

# Returns the property descriptor of the IDL property `name`.
# `members` holds the types of the IDL properties of the interface, as in schema.mjs.
def idlDescriptor name, members
	let entry = members[name]
	let [type,attr,...details] = entry isa Array ? entry : [entry,name.toLowerCase!]
	let nullable = type[1] == '?'
	let kind = nullable ? type[0] : type
	let empty = nullable ? null : ''
	let getter
	let setter = do(value)
		if nullable and value == null
			deleteAttribute(this,attr)
		else
			storeAttribute(this,attr,String(value))

	if kind == 's' or kind == 'u'
		# The server has no base URL: a URL property returns the attribute value.
		getter = do readAttribute(this,attr) ?? empty
	elif kind == 'e'
		getter = do
			let value = readAttribute(this,attr)
			value == null ? (details[0] ?? empty) : String(value).toLowerCase!
	elif kind == 't'
		# Each read gives the same list, as in the browser.
		getter = do (this.##tokenLists ||= {})[attr] ||= new DOMTokenList(this,attr)
	elif kind == 'b'
		getter = do readAttribute(this,attr) != null
		setter = do(value) value ? storeAttribute(this,attr,'') : deleteAttribute(this,attr)
	elif kind == 'h'
		getter = do
			let value = readAttribute(this,attr)
			return no if value == null
			String(value).toLowerCase! == 'until-found' ? 'until-found' : yes
		setter = do(value)
			if typeof value == 'string' and value.toLowerCase! == 'until-found'
				storeAttribute(this,attr,'until-found')
			elif value
				storeAttribute(this,attr,'')
			else
				deleteAttribute(this,attr)
	elif kind == 'k'
		let [whenTrue,whenFalse,absent] = details
		getter = do
			let value = String(readAttribute(this,attr) ?? '').toLowerCase!
			value == whenTrue ? yes : (value == whenFalse ? no : absent)
		setter = do(value) storeAttribute(this,attr,value ? whenTrue : whenFalse)
	elif kind == 'l'
		getter = do
			let value = parseInt(readAttribute(this,attr),10)
			Number.isNaN(value) ? (details[0] ?? 0) : value
		setter = do(value) storeAttribute(this,attr,String(value | 0))
	elif kind == 'd'
		getter = do
			let value = parseFloat(readAttribute(this,attr))
			Number.isFinite(value) ? value : (details[0] ?? 0)
		setter = do(value) storeAttribute(this,attr,String(Number(value)))
	elif kind == 'text'
		getter = do this.textContent ?? ''
		setter = do(value) this.textContent = String(value)
	elif kind == 'v'
		# The holder is the IDL property that writes the state into the HTML,
		# like `defaultChecked` for `checked`. The parsed HTML then has the same state.
		# A state without a holder has the value of a new element until code sets it.
		let holder = details[0]
		let initial = details[1]
		let held = holder and members[holder]
		let flag = held and (held isa Array ? held[0] : held) == 'b'
		let holderAttr = held isa Array ? held[1] : (held and held != 'text' ? holder.toLowerCase! : null)
		getter = do
			let state = this[STATE]
			if state and Reflect.has(state,name)
				return state[name]
			holder ? this[holder] : initial
		setter = do(value)
			# The value gets the type of the state, as WebIDL converts it.
			if holder
				value = flag ? !!value : (value == null ? '' : String(value))
			elif typeof initial == 'boolean'
				value = !!value
			elif typeof initial == 'number'
				value = Number(value)
			elif typeof initial == 'string'
				value = String(value)
			(this[STATE] ||= {})[name] = value
			if holder
				if value === '' and holderAttr
					deleteAttribute(this,holderAttr)
				else
					this[holder] = value
	# An IDL property is enumerable, as in the browser (WebIDL).
	return {get: getter, set: setter, configurable: yes, enumerable: yes}

# Returns the class of the DOM interface `name`. The class extends the class of the
# parent interface and has the IDL properties of the interface.
def interfaceClass name
	let cls = INTERFACE_CLASSES[name]
	return cls if cls
	let item = INTERFACES[name]
	return null unless item
	let up = item[0] ? interfaceClass(item[0]) : null
	cls = SERVER_CLASSES[name]
	unless cls
		cls = class element < up
		Object.defineProperty(cls,'name',value: name)
	let proto = cls.prototype
	for own key of item[1]
		# A property that this file or an extension defines wins.
		continue if Object.getOwnPropertyDescriptor(proto,key)
		Object.defineProperty(proto,key,idlDescriptor(key,item[1]))
	INTERFACE_CLASSES[name] = cls
	return cls

# Returns the name of the DOM interface of the native tag `name`, such as
# HTMLImageElement for `img`, or null if `name` is not a native tag. `klass` is
# the name of the interface, if known.
def nativeInterface name, klass
	return klass if INTERFACES[klass]
	let svg = name.indexOf('svg:') == 0 or name.indexOf('svg_') == 0
	ELEMENTS[svg ? 'svg:' + name.slice(4) : name] or null

# Returns the class of the tag `name`. `klass` is the name of its DOM interface, if known.
export def getTagType name, klass
	return TYPES[name].klass if TYPES[name]
	let svg = name.indexOf('svg:') == 0 or name.indexOf('svg_') == 0
	return interfaceClass(nativeInterface(name,klass) or (svg ? 'SVGElement' : 'HTMLElement'))

# Returns the parent class of a tag whose parent tag `name` is not defined. Its
# elements throw an error when code makes them, before the code of the tag
# runs. So node can load code that defines such a tag, if no render makes its
# elements.
def undefinedTagClass name, cmp
	let cls = class UndefinedTagElement < cmp
		def setup$
			let tag = constructor.nodeName
			throw new Error("The tag <{tag}> extends <{name}>, which was not defined before the tags that extend it. Load the code that defines <{name}> first.")
	return cls

# The parent class of the customized built-in tags of each element interface
# class, such as the parent class of `tag x-avatar < img` for HTMLImageElement.
const BUILTIN_CLASSES = new WeakMap

export def getSuperTagType name, klass, cmp
	return undefinedTagClass(name,cmp) unless TYPES[name] or nativeInterface(name,klass)
	let typ = getTagType(name,klass)
	let custom = typ == cmp or typ.prototype isa cmp or typ.prototype.#htmlNodeName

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

# Gives the error of the element query `method`, such as querySelector, when
# code calls it on `target` ('element' or 'document') with `arg`.
def noElementQuery method, arg, target = 'element'
	new Error("{target}.{method}({JSON.stringify(String(arg))}): the server DOM does not query elements, so a server render cannot call it")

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

	get nodeType
		9

	get nodeName
		'#document'

	# The flags of an html element, as in the browser. The server document has
	# no element tree, so it keeps an html element only for its flags.
	get flags
		(#root ||= self.createElement('html')).flags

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
			ELEMENT_CLASSES[name] = ctor if TYPES[name] or ELEMENTS[name]
		let el = new ctor(name)
		el.#elementName = name
		return el

	def createElementNS ns, name
		if ns == "http://www.w3.org/2000/svg"
			let key = 'svg_' + name
			let typ = ELEMENT_CLASSES[key]
			unless typ
				typ = getTagType(key)
				# As in createElement, the class of an unknown name is not kept.
				ELEMENT_CLASSES[key] = typ if TYPES[key] or ELEMENTS['svg:' + name]
			let el = new typ
			el.#elementName = name
			return el
		return self.createElement(name)

	# `createTextNode(undefined)` gives "undefined", as in the browser.
	def createTextNode value
		return new Text(String(value))

	def createComment value
		return new Comment(String(value))

	def createDocumentFragment
		return new DocumentFragment

	# The server DOM does not query elements. These queries throw an error that
	# names the call and its argument.
	def getElementById id
		throw noElementQuery('getElementById',id,'document')

	def getElementsByClassName names
		throw noElementQuery('getElementsByClassName',names,'document')

	def getElementsByName name
		throw noElementQuery('getElementsByName',name,'document')

	def getElementsByTagName name
		throw noElementQuery('getElementsByTagName',name,'document')

	def querySelector selectors
		throw noElementQuery('querySelector',selectors,'document')

	def querySelectorAll selectors
		throw noElementQuery('querySelectorAll',selectors,'document')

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

	# Removes all declarations.
	def #clear
		for own key of self
			delete self[key]
		return

	def toString
		let items = []
		for own k,v of self
			unless v isa Function
				items.push("{cssPropertyName(k)}: {v}")
		return items.join(';')

const HTML_NAMESPACE = 'http://www.w3.org/1999/xhtml'
const HAS_OWN = Object.prototype.hasOwnProperty
const SVG_NAMESPACE = 'http://www.w3.org/2000/svg'

def invalidAttributeName name
	new DOMException("'{name}' is not a valid attribute name.",'InvalidCharacterError')

# Gives `name` in ASCII uppercase.
def asciiUppercase name
	name.replace(/[a-z]+/g) do(m) m.toUpperCase!

# The node name of each local name of an HTML element: `div` gives `DIV`.
const HTML_NODE_NAMES = Object.create(null)

const NON_ASCII = /[^\x00-\x7f]/

# Gives `name` in ASCII lowercase.
def asciiLowercase name
	let i = name.length
	while i > 0
		let code = name.charCodeAt(--i)
		if code <= 90 and code >= 65
			# toLowerCase also changes the letters outside ASCII
			return name.toLowerCase! unless NON_ASCII.test(name)
			return name.replace(/[A-Z]+/g) do(m) m.toLowerCase!
	return name

# Gives the attribute name that setAttribute stores, in ASCII lowercase if `lower`
# is yes. As in the browser, a name that is empty or has a space, NULL, `/`, `=`
# or `>` throws an InvalidCharacterError. Such a name would break the HTML.
def checkedAttributeName name, lower
	name = String(name)
	let i = name.length
	let upper = no
	throw invalidAttributeName(name) if i == 0
	while i > 0
		let code = name.charCodeAt(--i)
		continue if code > 90
		if code >= 65
			upper = yes
		elif code == 32 or code == 47 or code == 61 or code == 62 or code == 0 or code == 9 or code == 10 or code == 12 or code == 13
			throw invalidAttributeName(name)
	lower and upper ? asciiLowercase(name) : name

# Gives the attribute name of the dataset key `key`: `fooBar` gives `data-foo-bar`.
def dataAttributeName key
	'data-' + key.replace(/[A-Z]/g) do(m) '-' + m.toLowerCase!

# Gives the dataset key of the attribute `name`: `data-foo-bar` gives `fooBar`.
# Gives null if `name` is not the name of a data attribute.
def datasetKey name
	return null unless name.startsWith('data-') and !(/[A-Z]/).test(name)
	name.slice(5).replace(/-([a-z])/g) do(m,letter) letter.toUpperCase!

# The proxy handler of `dataset` (DOMStringMap in the browser). Each key is a
# data attribute of the element: `dataset.fooBar` is the attribute `data-foo-bar`.
class DataSet
	def constructor el
		self.el = el

	# Gives the value of the data attribute of `key`, or null.
	def #value key
		return null unless typeof key == 'string'
		let name = dataAttributeName(key)
		datasetKey(name) === key ? el.getAttribute(name) : null

	def get target, key
		self.#value(key) ?? target[key]

	def set target, key, value
		return Reflect.set(target,key,value) unless typeof key == 'string'
		if (/-[a-z]/).test(key)
			throw new DOMException("'{key}' is not a valid name for a data attribute.",'SyntaxError')
		el.setAttribute(dataAttributeName(key),value)
		return yes

	def has target, key
		self.#value(key) != null or Reflect.has(target,key)

	# Removes the data attribute only when `key` is the key of a data attribute,
	# as in the browser: `delete dataset['foo-bar']` keeps `data-foo-bar`.
	def deleteProperty target, key
		return Reflect.deleteProperty(target,key) if self.#value(key) == null
		el.removeAttribute(dataAttributeName(key))
		return yes

	# Gives the keys of the data attributes, then the own keys of `target`,
	# for example a symbol that code set on `dataset`.
	def ownKeys target
		let keys = []
		for own name of el.attributes
			let key = datasetKey(name)
			keys.push(key) unless key == null
		for key in Reflect.ownKeys(target)
			keys.push(key) unless keys.indexOf(key) >= 0
		return keys

	def getOwnPropertyDescriptor target, key
		let value = self.#value(key)
		return Reflect.getOwnPropertyDescriptor(target,key) if value == null
		{value: value, writable: yes, enumerable: yes, configurable: yes}

const contextHandler =
	def get target, name
		let ctx = target
		let val = undefined
		while ctx and val == undefined
			if ctx = ctx.#parent
				val = ctx[name]
		return val

# The characters between two class names in a class attribute value.
const CLASS_SEPARATORS = /[\t\n\f\r ]+/

# The name of a custom property in var()
const VAR_USE = /var\(\s*(--[^\s,)]+)/g

# True for the character codes that the HTML standard reads as white space.
const isHTMLSpace = do(code) code == 32 or code == 10 or code == 9 or code == 12 or code == 13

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
	# SlotStart writes, or references that its render reads before their
	# place, which the reference elements write in `data-ssr-ref`.
	adoptIds = null
	# renderStream sets `deferred` to the components that render later. The
	# writer stops at the first one (`stop`), and `frames` keeps the open
	# nodes around it, innermost first, to go on from (see writeChildren).
	deferred = null
	stop = null
	frames = null
	# The options that have the `selected` attribute in the HTML, by select
	# element (see writtenSelection).
	selections = null
	# When the writer collects names (writeHTML, renderStream): the class names
	# and the tag names with a dash that the HTML has, the custom properties
	# that its style attributes use, and the class attribute values that
	# addNames has read. Else null.
	classes = null
	tags = null
	vars = null
	classTexts = null

	# Starts to collect the names of the elements that the writer writes.
	def collect
		classes = new Set
		tags = new Set
		vars = new Set
		classTexts = new Set
		self

	# Adds the names of an element. `cls` is its class attribute value, or null.
	def addNames tag, cls
		tags.add(tag) if tag.indexOf('-') > 0
		if cls and !classTexts.has(cls)
			classTexts.add(cls)
			for name in cls.split(CLASS_SEPARATORS) when name
				classes.add(name)
		return

	# Adds the custom properties that `style`, a style attribute value, uses in var().
	def addVars style
		for found of style.matchAll(VAR_USE)
			vars.add(found[1])
		return

	# The collected names as {classes, tags, vars}, three arrays of strings.
	get names
		{classes: Array.from(classes), tags: Array.from(tags), vars: Array.from(vars)}

# The index of the first character at or after `i` that is not white space.
const skipHTMLSpace = do(html,i)
	while i < html.length and isHTMLSpace(html.charCodeAt(i))
		i++
	return i

# The index of the first character at or after `i` that ends a tag name or an
# attribute name: white space, `/` or `>`, and `=` when `equals` is yes.
const htmlNameEnd = do(html,i,equals)
	while i < html.length
		let code = html.charCodeAt(i)
		break if isHTMLSpace(code) or code == 47 or code == 62 or (equals and code == 61)
		i++
	return i

# Adds the names of the elements of an HTML text to `out` (see
# HTMLWriter#addNames and HTMLWriter#addVars). The text of an element that the
# browser reads as text, such as a script, is not read.
def collectHTMLNames out, html
	let len = html.length
	let i = 0
	while (i = html.indexOf('<',i)) >= 0
		if html.startsWith('<!--',i)
			i = html.indexOf('-->',i + 4)
			return if i == -1
			i += 3
			continue
		i++
		let code = html.charCodeAt(i)
		# a start tag starts with an ASCII letter
		continue unless (code >= 97 and code <= 122) or (code >= 65 and code <= 90)
		let end = htmlNameEnd(html,i,no)
		let tag = html.slice(i,end).toLowerCase!
		let cls = null
		i = end
		# the attributes, up to the end of the start tag
		while i < len
			code = html.charCodeAt(i)
			if code == 62 # >
				i++
				break
			if isHTMLSpace(code) or code == 47 # /
				i++
				continue
			end = htmlNameEnd(html,i,yes)
			let attr = html.slice(i,end)
			i = skipHTMLSpace(html,end)
			continue unless html.charCodeAt(i) == 61 # =
			i = skipHTMLSpace(html,i + 1)
			let quote = html[i]
			let value
			if quote == '"' or quote == "'"
				end = html.indexOf(quote,i + 1)
				end = len if end == -1
				value = html.slice(i + 1,end)
				i = end + 1
			else
				end = i
				while end < len and !isHTMLSpace(html.charCodeAt(end)) and html.charCodeAt(end) != 62
					end++
				value = html.slice(i,end)
				i = end
			if attr.length == 5
				let name = attr.toLowerCase!
				cls = value if name == 'class'
				out.addVars(value) if name == 'style'
		out.addNames(tag,cls)
		if textOnlyElements[tag]
			let close = new RegExp('</' + tag,'ig')
			close.lastIndex = i
			return unless close.test(html)
			i = close.lastIndex
	return

# The server render slice that runs now (renderStream). During a slice,
# Component#commit leaves a component unrendered when the slice is past its
# deadline, and adds the component to `deferred`. `current` is the component
# that renderStream renders now: it does not wait.
export const serverSlice = {active: no, deadline: 0, deferred: null, current: null}

# The node type constants of the DOM standard.
const NODE_TYPES = {
	ELEMENT_NODE: 1
	ATTRIBUTE_NODE: 2
	TEXT_NODE: 3
	CDATA_SECTION_NODE: 4
	ENTITY_REFERENCE_NODE: 5
	ENTITY_NODE: 6
	PROCESSING_INSTRUCTION_NODE: 7
	COMMENT_NODE: 8
	DOCUMENT_NODE: 9
	DOCUMENT_TYPE_NODE: 10
	DOCUMENT_FRAGMENT_NODE: 11
	NOTATION_NODE: 12
}

# The child nodes of a text or comment node.
const NO_NODES = Object.freeze([])

# Gives the node that append, prepend, before, after, replaceWith and
# replaceChildren insert, as in the DOM standard: a string becomes a text
# node, and two or more nodes go into a fragment. No nodes give null.
# It converts all strings before it moves a node, so a failed conversion
# leaves the tree as it was.
def nodeFrom items
	return null unless items.length
	let nodes = items.map do(item) item isa Node ? item : new Text(String(item))
	return nodes[0] if nodes.length == 1
	let frag = new DocumentFragment
	for node in nodes
		frag.appendChild(node)
	return frag

# Gives the first sibling after `node` that is not in `nodes`.
def viableNextSibling node, nodes
	let next = node.nextSibling
	while next and nodes.indexOf(next) >= 0
		next = next.nextSibling
	return next

# Throws a HierarchyRequestError when `node` is `parent` or an ancestor of
# `parent`, as the DOM does: the insert would make a cycle in the tree.
# A node with no `childNodes`, such as a custom server node, has no descendants.
def checkHierarchy parent, node
	if node === parent or (node.childNodes..length and node.contains(parent))
		throw new DOMException('The new child element contains the parent.','HierarchyRequestError')
	return

# Removes the children of the fragment `frag` and returns them in order.
def takeChildren frag
	let nodes = frag.childNodes.slice(0)
	let options = 0
	frag.childNodes.length = 0
	for node in nodes
		node.parentNode = null
		options += node.#optionCount or 0
	addOptionCount(frag,-options) if options
	return nodes

# Gives the text of the descendants of `el`, as `textContent` in the browser.
# With `noScripts`, the text in script elements is not in it.
def descendantText el, noScripts = no
	let text = ''
	for node in el.childNodes
		if node isa Text
			text += String(node.textContent ?? '')
		elif node isa Element
			text += descendantText(node,noScripts) unless noScripts and node.localName == 'script'
		elif node != null and typeof node != 'object'
			text += String(node)
	return text

# Replaces each run of ASCII whitespace with one space, and removes the
# spaces at the start and the end.
def stripAndCollapse text
	text.replace(/[\t\n\f\r\x20]+/g,' ').replace(/^\x20|\x20$/g,'')

# Select elements and their options. The server DOM keeps the selectedness of
# each option, and runs the rules of the browser when the options change. The
# HTML that the server writes has the `selected` attributes that give the same
# selection when the browser parses the HTML (see writtenSelection).

# Calls `fn` with each option of the list of options in `node`, in tree order,
# and stops when `fn` gives yes. Gives the option where it stopped, or null.
# As in Chromium, the list has the options in the select, except the options
# in an option, a datalist, another select, or an optgroup in an optgroup.
# `grouped` is yes in an optgroup.
def eachOption node, fn, grouped = no
	for child in node.childNodes
		continue unless child isa HTMLElement
		let name = child.localName
		if name == 'option'
			return child if fn(child)
		elif name == 'optgroup' ? !grouped : (name != 'datalist' and name != 'select')
			let found = eachOption(child,fn,grouped or name == 'optgroup')
			return found if found
	return null

def listOptions select
	let options = []
	eachOption(select) do(option)
		options.push(option)
		return no
	return options

# Gives the select element that has `option` in its list of options, or null.
def ownerSelect option
	let groups = 0
	let node = option.parentNode
	while node isa HTMLElement
		let name = node.localName
		return (groups < 2 ? node : null) if name == 'select'
		return null if name == 'option' or name == 'datalist'
		groups++ if name == 'optgroup'
		node = node.parentNode
	return null

# Gives the select element whose list of options can change when the children
# of `node` change, or null.
def selectAround node
	while node isa HTMLElement
		let name = node.localName
		return node if name == 'select'
		return null if name == 'option' or name == 'datalist'
		node = node.parentNode
	return null

# Adds `count` to the option count of `node` and of each ancestor of `node`.
# The option count of a node is the number of option elements in its subtree,
# the node included. Thus a change of children runs the rules of a select only
# when it moves options.
def addOptionCount node, count
	while node
		node.#optionCount = (node.#optionCount or 0) + count
		node = node.parentNode
	return

# Gives the number of the `size` attribute text `value`, or 0.
def displaySize value
	let size = parseInt(value,10)
	size > 0 ? size : 0

# Gives yes if the select shows one option at a time: it has no `multiple`
# attribute, and its `size` attribute gives no number above 1.
def showsOneOption select
	!select.hasAttribute('multiple') and displaySize(select.getAttribute('size')) <= 1

# Gives yes if `option`, an option in the list of options of a select, is
# disabled. As in Chromium, the closest optgroup above the option disables it.
def optionDisabled option
	return yes if option.hasAttribute('disabled')
	let node = option.parentNode
	while node isa HTMLElement
		let name = node.localName
		return node.hasAttribute('disabled') if name == 'optgroup'
		return no if name == 'select'
		node = node.parentNode
	return no

def deselectOthers select, option
	for item in listOptions(select)
		item.#selectedness = no unless item === option
	return

# Runs the selectedness setting algorithm of HTML. A select without `multiple`
# has one selected option at most. When it has none and the select shows one
# option, the first option that is not disabled becomes selected.
def resetSelection select
	return if !showsOneOption(select) or eachOption(select,do(option) option.#selectedness)
	let option = eachOption(select,do(option) !optionDisabled(option))
	option.#selectedness = yes if option
	return

# Runs after `child`, a node with options in its subtree, was inserted into
# `parent`. Updates the option counts, then runs the rules of the browser. In a
# select without `multiple`, an inserted option that is selected becomes the
# only selected option. Then the select runs the selectedness setting algorithm.
def optionsInserted parent, child
	addOptionCount(parent,child.#optionCount)
	let select = selectAround(parent)
	return unless select and !select.hasAttribute('multiple')
	if child isa HTMLOptionElement and !child.#selectedness
		# An option that is not selected changes nothing when an option is selected.
		return if eachOption(select,do(option) option.#selectedness)
	else
		# Of the inserted options, the last selected option stays selected.
		let last = null
		for option in listOptions(select) when option.#selectedness and child.contains(option)
			last = option
		deselectOthers(select,last) if last
	resetSelection(select)
	return

# Runs after nodes with `count` options in their subtrees were removed from
# `parent`. Updates the option counts, then runs the selectedness setting
# algorithm.
def optionsRemoved parent, count
	addOptionCount(parent,-count)
	let select = selectAround(parent)
	resetSelection(select) if select
	return

# Runs the rules of the browser when the `selected` attribute of `option` is
# added (`added` is yes) or removed. The attribute sets the selectedness of an
# option until code sets the selectedness. As in Chromium, nothing changes when
# the selectedness of the option stays the same.
def selectedAttributeChanged option, added
	return if option.#dirtiness or !!option.#selectedness == added
	option.#selectedness = added
	let select = ownerSelect(option)
	return unless select
	if !added
		resetSelection(select)
	elif !select.hasAttribute('multiple')
		deselectOthers(select,option)
	return

# Gives the option that the HTML parser selects in `select`, which has no
# `multiple` attribute: the last option with the `selected` attribute, else the
# first option that is not disabled if the select shows one option.
def parsedSelection select, options, marked
	return marked[marked.length - 1] if marked.length
	return null unless showsOneOption(select)
	for option in options
		return option unless optionDisabled(option)
	return null

# Gives the options of `select` that have the `selected` attribute in the HTML,
# so that the HTML parser selects the options that are selected now. An option
# keeps its attribute if the parser then gives the same selection.
def writtenSelection select, out
	let cache = out.selections ||= new Map
	let written = cache.get(select)
	return written if written
	let options = listOptions(select)
	let marked = options.filter(do(option) readAttribute(option,'selected') != null)
	let selected = options.filter(do(option) option.#selectedness)
	if select.hasAttribute('multiple')
		written = selected
	else
		let chosen = selected[0] or null
		if parsedSelection(select,options,marked) === chosen
			written = marked
		elif chosen
			# The parser selects the last option with the attribute.
			let index = options.indexOf(chosen)
			written = marked.filter(do(option) options.indexOf(option) < index).concat(chosen)
		else
			written = []
	written = new Set(written)
	cache.set(select,written)
	return written

# Appends the attributes of `el` to `out.html`, except the attribute `skip`.
# The id and the style come from #writeElement when `idattr` and `style` are set.
def writeAttributes el, out, idattr, style, skip
	let attrs = el.attributes
	return if attrs === NO_ATTRIBUTES
	for own key,value of attrs
		continue if key == 'id' and idattr
		continue if key == 'style' and style
		continue if key === skip
		out.html += ' ' + key + '="' + escapeAttributeValue(value) + '"'
	return

export class Node

	def toString
		this.outerHTML

	get outerHTML
		''

	# Appends the HTML of the node to `out.html` (an HTMLWriter).
	# `parentName` is the local name of the parent element.
	def #writeHTML out, parentName
		out.html += self.outerHTML

	def text$ item
		self.textContent = item
		self

	get ownerDocument
		##document ||= get_document!

	get parentElement
		let up = self.parentNode
		up isa Element and !(up isa DocumentFragment) ? up : null

	get firstChild
		self.childNodes[0] ?? null

	get lastChild
		let nodes = self.childNodes
		nodes[nodes.length - 1] ?? null

	get previousSibling
		let nodes = self.parentNode..childNodes
		let i = nodes ? nodes.indexOf(self) : -1
		i > 0 ? nodes[i - 1] : null

	get nextSibling
		let nodes = self.parentNode..childNodes
		let i = nodes ? nodes.indexOf(self) : -1
		i >= 0 and i + 1 < nodes.length ? nodes[i + 1] : null

	get previousElementSibling
		let nodes = self.parentNode..childNodes
		let i = nodes ? nodes.indexOf(self) : -1
		while i > 0
			let node = nodes[--i]
			return node if node isa Element
		return null

	get nextElementSibling
		let nodes = self.parentNode..childNodes
		let i = nodes ? nodes.indexOf(self) : -1
		return null if i < 0
		while ++i < nodes.length
			return nodes[i] if nodes[i] isa Element
		return null

	def hasChildNodes
		self.childNodes.length > 0

	# Returns yes if `other` is this node or a descendant of this node.
	def contains other
		let node = other
		while node
			return yes if node === self
			node = node.parentNode
		return no

	def getRootNode
		let node = self
		while node.parentNode
			node = node.parentNode
		return node

	# Gives yes if the root of the node is a document, as in the browser.
	get isConnected
		self.getRootNode!.nodeType == 9

	def remove
		self.parentNode..removeChild(self)
		return

	def before ...nodes
		let parent = self.parentNode
		return unless parent
		let prev = self.previousSibling
		while prev and nodes.indexOf(prev) >= 0
			prev = prev.previousSibling
		let node = nodeFrom(nodes)
		parent.insertBefore(node,prev ? prev.nextSibling : parent.firstChild) if node
		return

	def after ...nodes
		let parent = self.parentNode
		return unless parent
		let next = viableNextSibling(self,nodes)
		let node = nodeFrom(nodes)
		parent.insertBefore(node,next) if node
		return

	def replaceWith ...nodes
		let parent = self.parentNode
		return unless parent
		let next = viableNextSibling(self,nodes)
		let node = nodeFrom(nodes)
		if self.parentNode === parent
			node ? parent.replaceChild(node,self) : parent.removeChild(self)
		elif node
			parent.insertBefore(node,next)
		return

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
			# An object that is not a node gives its text
			if !item.#insertInto
				return #placeChild(String(item),f,prev)

			return prev ? prev.#replaceWith(item,this) : item.#insertInto(this,null)
		return

# A node that is in no parent gives a parentNode of null, as in the browser.
Node.prototype.parentNode = null

export class Text < Node

	def constructor value = ''
		super()
		#data = String(value)
		self

	get nodeType
		3

	get nodeName
		'#text'

	get childNodes
		NO_NODES

	get data
		#data

	# `null` gives an empty text and `undefined` gives "undefined", as in the browser.
	set data value
		#data = value === null ? '' : String(value)

	get nodeValue
		#data

	set nodeValue value
		self.textContent = value

	get textContent
		#data

	# `null` and `undefined` give an empty text, as in the browser.
	set textContent value
		#data = value == null ? '' : String(value)

	get length
		self.data.length

	def cloneNode
		new Text(#data)

	get outerHTML
		self.textContent

	def #writeHTML out, parentName
		out.html += escapeTextContent(self.textContent,parentName)

export class Comment < Node

	def constructor value = ''
		super()
		self.value = String(value)

	get nodeType
		8

	get nodeName
		'#comment'

	get childNodes
		NO_NODES

	get data
		String(self.value ?? '')

	# `null` gives an empty text and `undefined` gives "undefined", as in the browser.
	set data value
		self.value = value === null ? '' : String(value)

	get nodeValue
		self.data

	set nodeValue value
		self.textContent = value

	get textContent
		self.data

	# `null` and `undefined` give an empty text, as in the browser.
	set textContent value
		self.value = value == null ? '' : String(value)

	def cloneNode
		new Comment(self.data)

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
		let id = out.adoptIds..get(slot.##up)
		return unless id
		let name = slot.#slotName
		out.html += "<!--[{id}{name == '__' ? '' : '.' + name}-->"

# Called by fragments for slot content. The start writes HTML only into a
# writer with the adoption marks, so a render can come before that write.
export def createSlotStart slot
	new SlotStart(slot)

###
Gives the HTML of `node` and the names that the CSS rules of a page can need:
{html, names}. For an element, the HTML is the text of `String(node)`.
`names.classes` holds each class name of the HTML, `names.tags` each tag name
with a dash, and `names.vars` each custom property that a style attribute
uses in var(), one time each, in the order of their first use. The names
include the elements of the HTML that an `innerHTML` value sets. With
`adoptable: yes`, the HTML also has the adoption marks, which `adopt` of
`imba/adopt` reads in the browser. The `adoptable` option is experimental, as
`imba/adopt` is.
###
export def writeHTML node, o = {}
	let out = new HTMLWriter
	out.adoptable = !!o.adoptable
	out.collect!
	writeNode(node,out,null)
	return {html: out.html, names: out.names}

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
# that child to `out.frames`. `name` is the local name of `el`. In a script or
# a style, `text` comes before the children and is escaped with their text.
def writeChildren el, out, from, name = el.localName, text = ''
	let nodes = el.childNodes
	let len = nodes.length
	let i = from
	# the browser reads the content of these elements as text: no marks
	unless out.adoptable and !textOnlyElements[name]
		# Adjacent text children are escaped as one string:
		# in a script or a style, each of them can hold a part of an end tag.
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

	# `name` is the name of the tag: `div`, `circle`, or the name of a
	# component, such as `app-link` for `<a is='app-link'>`.
	def constructor name
		super()
		#elementName = name
		self.childNodes = []
		self.attributes = NO_ATTRIBUTES
		self

	def emit name, detail, o = {bubbles: true}
		console.warn 'Element#emit not supported on node'
		return

	get nodeType
		1

	get namespaceURI
		HTML_NAMESPACE

	# The name of the element in the HTML: `div`, or `a` for a component
	# that extends `a`.
	get localName
		#htmlNodeName or #elementName

	# An HTML element gives its local name in ASCII uppercase, as in the browser.
	get nodeName
		let name = #htmlNodeName or #elementName
		name ? (HTML_NODE_NAMES[name] ||= asciiUppercase(name)) : name

	get tagName
		self.nodeName

	get classList
		##classList ||= new DOMTokenList(self,'class')

	get style
		##style ||= new StyleDeclaration

	# A text set to `style` becomes the style attribute, as `style.cssText` in the browser.
	set style value
		setAttribute('style',value == null ? '' : String(value))

	get dataset
		##dataset ||= new Proxy({},new DataSet(self))

	get richValue
		value

	set richValue value
		self.value = value

	set asset asset
		#asset = asset

	get asset
		#asset

	# As in the DOM, a node that has a parent moves, and a fragment inserts its children.
	def appendChild child
		checkHierarchy(self,child)
		if child isa DocumentFragment
			for node in takeChildren(child)
				self.appendChild(node)
			return child
		child.parentNode.removeChild(child) if child.parentNode
		self.childNodes.push(child)
		child.parentNode = self
		optionsInserted(self,child) if child.#optionCount
		return child

	def removeChild child
		let idx = self.childNodes.indexOf(child)
		if idx >= 0
			self.childNodes.splice(idx, 1)
			child.parentNode = null
			optionsRemoved(self,child.#optionCount) if child.#optionCount
		return child

	def replaceChild newChild, oldChild
		checkHierarchy(self,newChild)
		unless oldChild and oldChild.parentNode === self
			throw new DOMException('The node to be replaced is not a child of this node.','NotFoundError')
		return oldChild if newChild == oldChild
		if newChild isa DocumentFragment
			for node in takeChildren(newChild)
				self.insertBefore(node,oldChild)
			return self.removeChild(oldChild)
		newChild.parentNode.removeChild(newChild) if newChild.parentNode
		let idx = childNodes.indexOf(oldChild)
		if idx >= 0
			childNodes.splice(idx,1,newChild)
			newChild.parentNode = self
			oldChild.parentNode = null
			optionsRemoved(self,oldChild.#optionCount) if oldChild.#optionCount
			optionsInserted(self,newChild) if newChild.#optionCount
		return oldChild

	def insertBefore node, before
		checkHierarchy(self,node)
		before = before.nextSibling if before === node
		return appendChild(node) unless before
		if node isa DocumentFragment
			for item in takeChildren(node)
				self.insertBefore(item,before)
			return node
		node.parentNode.removeChild(node) if node.parentNode
		let idx = self.childNodes.indexOf(before)
		if idx >= 0
			self.childNodes.splice(idx, 0, node)
		else
			self.childNodes.push(node)
		node.parentNode = self
		optionsInserted(self,node) if node.#optionCount
		return node

	# Stores the value as a string, as the browser does: `null` gives the text "null".
	# An HTML element stores the name in ASCII lowercase.
	def setAttribute name, value
		storeAttribute(self,checkedAttributeName(name,yes),String(value))
		return

	# The HTML has the qualified name `name`, such as `xlink:href`. The browser gets
	# the namespace `ns` from the prefix when it parses the HTML.
	def setAttributeNS ns, name, value
		storeAttribute(self,checkedAttributeName(name,no),String(value))
		return

	# Sets the attribute `prefix:name`, such as `xlink:href`. `null` and `undefined` remove it.
	def setns$ prefix, name, value
		self.setAttr$(prefix + ':' + name,value)

	# Gives the value of the attribute `name`, or null.
	def getAttribute name
		readAttribute(self,asciiLowercase(String(name)))

	def hasAttribute name
		readAttribute(self,asciiLowercase(String(name))) != null

	# Gives the value of the attribute `name` in the namespace `ns`, or null.
	def getAttributeNS ns, name
		let prefix = ATTRIBUTE_PREFIXES[ns]
		readAttribute(self,prefix ? prefix + ':' + name : String(name))

	def removeAttribute name
		deleteAttribute(self,asciiLowercase(String(name)))
		return

	# Adds the attribute `name` with an empty value if it is absent, and removes
	# it if it is present. `force` yes only adds it, and `force` no only removes it.
	# Gives yes if the element then has the attribute.
	def toggleAttribute name, force
		toggleStoredAttribute(self,checkedAttributeName(name,yes),force)

	# Gives the names of the attributes in the order in which code added them.
	def getAttributeNames
		attributeNames(self)

	def hasAttributes
		attributeNames(self).length > 0

	# noop
	def addEventListener
		self

	# noop
	def removeEventListener
		self

	def resolve
		self

	# The server keeps the HTML as text, so the tree members do not see its nodes.
	# `null` gives an empty text and `undefined` gives "undefined", as in the browser.
	set innerHTML value
		#clearChildren!
		#innerHTML = value === null ? '' : String(value)

	# Sets the content to the HTML that `render(source)` returns. `id` names
	# the render function and its options. When the page can be adopted, the
	# page HTML gets the hash of `source` and `id` in `data-ssr-s`.
	def renderHTML source, render, id = ''
		innerHTML = render(source)
		#htmlSource = sourceHash(source,id)
		return yes

	get innerHTML
		# a component that renderStream deferred renders before its children are read
		renderDeferred(self) if serverSlice.deferred..has(self)
		let out = new HTMLWriter
		self.#writeInner(out)
		out.html

	# Removes the children and the HTML that innerHTML set.
	def #clearChildren
		let nodes = self.childNodes
		let options = 0
		for node in nodes
			if node and typeof node == 'object'
				node.parentNode = null
				options += node.#optionCount or 0
		nodes.length = 0
		#innerHTML = null if #innerHTML
		#htmlSource = null if #htmlSource
		optionsRemoved(self,options) if options

	# The text of the descendants. The text of the HTML that innerHTML set is not in it.
	get textContent
		descendantText(self)

	# Replaces the children with one text node, as in the browser.
	set textContent value
		let text = value == null ? '' : String(value)
		#clearChildren!
		self.appendChild(new Text(text)) if text

	get children
		let items = []
		for node in self.childNodes
			items.push(node) if node isa Element
		return items

	get childElementCount
		let count = 0
		for node in self.childNodes
			count++ if node isa Element
		return count

	def append ...nodes
		let node = nodeFrom(nodes)
		self.appendChild(node) if node
		return

	def prepend ...nodes
		let node = nodeFrom(nodes)
		self.insertBefore(node,self.firstChild) if node
		return

	def replaceChildren ...nodes
		let node = nodeFrom(nodes)
		checkHierarchy(self,node) if node
		#clearChildren!
		self.appendChild(node) if node
		return

	# Gives a copy of the element and its attributes. With `deep`, the copy also
	# has copies of the child nodes, as in the browser.
	def cloneNode deep = no
		let copy = new self.constructor(#elementName)
		copy.#elementName = #elementName
		unless self.attributes === NO_ATTRIBUTES
			for own name,value of self.attributes
				storeAttribute(copy,name,value)
		copy[CLASS_TEXT] = self[CLASS_TEXT]
		copy.#classAt = #classAt
		Object.assign(copy.style,##style) if ##style
		self.#cloneState(copy)
		if deep
			copy.#innerHTML = #innerHTML
			for child in self.childNodes
				copy.appendChild(child.cloneNode(yes))
		return copy

	# Gives `copy` the states that a copy keeps in the browser. As in Chromium,
	# a copy keeps the nonce if the element has a nonce attribute.
	def #cloneState copy
		copyStates(self,copy,['nonce']) if readAttribute(self,'nonce') != null
		return

	# The server DOM does not query elements. These queries throw an error that
	# names the call and its argument.
	def matches selectors
		throw noElementQuery('matches',selectors)

	def closest selectors
		throw noElementQuery('closest',selectors)

	def querySelector selectors
		throw noElementQuery('querySelector',selectors)

	def querySelectorAll selectors
		throw noElementQuery('querySelectorAll',selectors)

	def getElementsByTagName name
		throw noElementQuery('getElementsByTagName',name)

	def getElementsByClassName names
		throw noElementQuery('getElementsByClassName',names)

	get outerHTML
		let out = new HTMLWriter
		writeNode(self,out,null)
		out.html

	def #writeHTML out, parentName
		self.#writeElement(out)

	# Appends the attributes to `out.html`. #writeElement writes the id when
	# `idattr` is set, and the style when `style` is set.
	def #writeAttributes out, idattr, style
		writeAttributes(self,out,idattr,style,null)

	# Runs after a change of an attribute for which changesSelection gives yes.
	# `old` is the value before the change, or null.
	def #attributeChanged name, old
		return

	# Appends the HTML of the children to `out.html`. The HTML that innerHTML
	# set comes first, then the nodes that were added after it. `name` is the
	# local name of the element. `hash` is the hash of the HTML in the adoption
	# marks (`data-ssr-h`), or null.
	def #writeInner out, name = self.localName, hash = null
		let html = #innerHTML
		# In a script or a style, the HTML and the text after it are escaped as
		# one string, as two adjacent texts are: together they can end the element.
		if html and (name == 'script' or name == 'style') and self.childNodes.length
			return writeChildren(self,out,0,name,String(html))
		if html
			out.html += html
			collectHTMLNames(out,String(html)) if out.classes and !textOnlyElements[name]
		# `imba.adopt` takes the nodes after this comment for the nodes after the HTML
		out.html += '<!--/' + hash + '-->' if hash and self.childNodes.length and !textOnlyElements[name]
		writeChildren(self,out,0,name)

	# Appends the HTML of the element and its children to `out.html`.
	def #writeElement out
		reportInvalidNesting(self) if nestingCheck.active
		let typ = #elementName
		let nativeType = #htmlNodeName
		let idattr = self.id
		# The spaces at the start and end of the class text have no meaning
		# for the class names, so the HTML does not get them.
		let cls = classText(self).trim!

		if self.dehydrate
			cls = (cls ? ('_ssr_ ' + cls) : '_ssr_')
			self.dehydrate!

		let adoptable = out.adoptable
		let adoptId = 0
		# the classes that the call site gave the root component of the HTML
		let site = ''
		if adoptable
			out.ids = 0 if out.depth == 0
			site = String(self.flags$ext or '').trim! if out.depth == 0 and self.dehydrate
			# the number of a component with slot content or with references
			# that its render reads before their place
			if #refsBeforePlace
				adoptId = ++out.ids
			elif self.__slots
				for own name,slot of self.__slots
					if slot and slot.parentNode
						adoptId = ++out.ids
						break
			(out.adoptIds ||= new Map).set(self,adoptId) if adoptId

		if nativeType
			out.html += "<{nativeType} is='{typ}'"
			typ = nativeType
		else
			out.html += '<' + typ

		out.html += ' id="' + escapeAttributeValue(idattr) + '"' if idattr
		out.html += ' class="' + escapeAttributeValue(cls) + '"' if cls
		out.addNames(typ,cls) if out.classes
		let hash = null
		if adoptable
			out.html += ' data-ssr="' + adoptId + '"' if adoptId
			# `imba.adopt` gives these classes to the root again
			out.html += ' data-ssr-c="' + escapeAttributeValue(site) + '"' if site
			# a reference element that the render of its owner reads before its place
			let ownerId = #refOwner ? out.adoptIds..get(#refOwner) : 0
			out.html += ' data-ssr-ref="' + ownerId + '"' if ownerId
			# `imba.adopt` keeps this content when the browser sets content with
			# the same hash of its source (`renderHTML`) or of its HTML
			if #htmlSource
				hash = #htmlSource
				out.html += ' data-ssr-s="' + hash + '"'
			elif #innerHTML
				hash = hashString(String(#innerHTML))
				out.html += ' data-ssr-h="' + hash + '"'

		let attrs = self.attributes
		let style = ##style
		self.#writeAttributes(out,idattr,style)

		if style
			let rules = styleText(self)
			out.html += ' style="' + escapeAttributeValue(rules) + '"' if rules or HAS_OWN.call(attrs,'style')
		out.addVars(styleText(self)) if out.vars

		out.html += '>'
		return if voidElements[typ]

		out.depth++
		if leadingNewlineElements[typ]
			# The HTML parser drops a line feed right after the start tag. The
			# content goes into its own string, because a read of the first
			# character copies all of the string.
			let before = out.html
			out.html = ''
			self.#writeInner(out,typ,hash)
			let inner = out.html
			out.html = before + (inner.charCodeAt(0) === 10 ? '\n' : '') + inner
		else
			self.#writeInner(out,typ,hash)
		out.depth--
		if out.stop
			# renderStream writes the end tag when it goes on after the stop
			out.frames[out.frames.length - 1].end = '</' + typ + '>'
			return
		out.html += '</' + typ + '>'
		return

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
		classText(self)

	# The value becomes a string, as in the browser: `null` gives the class name "null".
	set className value
		setClassText(self,String(value))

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

	# The class that `flag$` of a component writes. In the browser, an
	# adoption can hold it (see `#class` in `core.web.imba`).
	get #class
		self.className

	set #class value
		self.className = value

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
		unless lookupSetter.call(this,key)
			setAttr$(key,value)
			return
		if value === 'true' or value === 'false'
			let getter = lookupGetter.call(this,key)
			# Boolean IDL properties like spellcheck make any non-empty string
			# (also 'false') true, so the strings become booleans.
			value = value === 'true' if getter and typeof getter.call(this) == 'boolean'
		self[key] = value
		return

	# Returns yes if this element is a native element that implements one of the
	# DOM interfaces `names`, such as 'HTMLAnchorElement HTMLAreaElement'. An element
	# of a tag class, such as a component, gives no: a dynamic tag then sets a
	# property, as a static tag of a tag class does. The constructor of a tag
	# class sets `__F`.
	def implements$ names
		return no if __F !== undefined
		let classes = INTERFACE_LISTS[names] ||= names.split(' ').map(do(name) interfaceClass(name)).filter(do(cls) cls)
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

# Element.prototype.appendChild$  = Element.prototype.appendChild
# Element.prototype.removeChild$  = Element.prototype.removeChild
# Element.prototype.insertBefore$ = Element.prototype.insertBefore
# Element.prototype.replaceChild$ = Element.prototype.replaceChild
Element.prototype.#isRichElement = yes

# The prefixes that the HTML parser gives to the attributes in these XML namespaces.
const ATTRIBUTE_PREFIXES = {
	'http://www.w3.org/1999/xlink': 'xlink'
	'http://www.w3.org/XML/1998/namespace': 'xml'
	'http://www.w3.org/2000/xmlns/': 'xmlns'
}

export class DocumentFragment < Element
	def constructor
		super()

	get nodeType
		11

	get nodeName
		'#document-fragment'

	# A fragment has no tag name, local name or namespace, as in the browser.
	get tagName
		undefined

	get localName
		undefined

	get namespaceURI
		undefined

	def #writeHTML out, parentName
		self.#writeInner(out)

export class ShadowRoot < DocumentFragment

export class HTMLElement < Element

	# An element that is not rendered gives the text of its descendants, as
	# in the browser. The server has no layout, so this is always the case.
	get innerText
		self.textContent

	# Sets the text, with a `br` element for each line break, as in the browser.
	# `null` gives an empty text and `undefined` gives "undefined".
	set innerText value
		let parts = (value === null ? '' : String(value)).split(/\r\n|\r|\n/)
		#clearChildren!
		for part,i in parts
			self.appendChild(doc.createElement('br')) if i > 0
			self.appendChild(new Text(part)) if part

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

	get type
		self.hasAttribute('multiple') ? 'select-multiple' : 'select-one'

	# As in Chromium, a change of `multiple` keeps the first selected option, and
	# a change of the display size runs the selectedness setting algorithm.
	def #attributeChanged name, old
		if name == 'multiple'
			return if (old != null) == self.hasAttribute('multiple')
			let first = eachOption(self,do(option) option.#selectedness)
			first ? deselectOthers(self,first) : resetSelection(self)
		elif name == 'size'
			resetSelection(self) if displaySize(old) != displaySize(self.getAttribute('size'))
		return

	# Gives an array. The browser gives a live HTMLOptionsCollection.
	get options
		listOptions(self)

	get length
		listOptions(self).length

	# Gives an array. The browser gives a live HTMLCollection.
	get selectedOptions
		listOptions(self).filter(do(option) option.#selectedness)

	get selectedIndex
		for option,i in listOptions(self)
			return i if option.#selectedness
		return -1

	set selectedIndex value
		let index = value | 0
		for option,i in listOptions(self)
			option.#selectedness = i == index
			option.#dirtiness = yes if i == index
		return

	get value
		let option = eachOption(self,do(option) option.#selectedness)
		option ? option.value : ''

	# Selects the first option with the value, and deselects the other options.
	set value value
		let text = String(value)
		let found = null
		for option in listOptions(self)
			found = option if !found and option.value == text
			option.#selectedness = option === found
		found.#dirtiness = yes if found
		return

# The input types whose value attribute holds the value (the value modes
# "default" and "default/on" of HTML), with the value when the attribute is absent.
const VALUE_IN_ATTRIBUTE = new Map([
	['hidden',''], ['submit',''], ['image',''], ['reset',''], ['button','']
	['checkbox','on'], ['radio','on']
])
const INPUT_VALUE = idlDescriptor('value',INTERFACES.HTMLInputElement[1])

export class HTMLInputElement < HTMLElement
	get value
		let type = self.type
		if VALUE_IN_ATTRIBUTE.has(type)
			return self.getAttribute('value') ?? VALUE_IN_ATTRIBUTE.get(type)
		INPUT_VALUE.get.call(self)

	set value value
		if VALUE_IN_ATTRIBUTE.has(self.type)
			self.setAttribute('value',value === null ? '' : String(value))
		else
			INPUT_VALUE.set.call(self,value)

	# A copy keeps the value and the checked and indeterminate states, as in the browser.
	def #cloneState copy
		super
		copyStates(self,copy,['value','checked','indeterminate'])

export class HTMLTextAreaElement < HTMLElement

	# A copy keeps the value, as in the browser.
	def #cloneState copy
		super
		copyStates(self,copy,['value'])

export class HTMLButtonElement < HTMLElement

export class HTMLOptionElement < HTMLElement

	def constructor name
		super(name)
		# The option count of an option includes the option.
		#optionCount = 1

	get selected
		!!#selectedness

	# As in Chromium, an option in a select does not change when its selectedness
	# stays the same.
	set selected value
		let selected = !!value
		let select = ownerSelect(self)
		return if select and selected == !!#selectedness
		#dirtiness = yes
		#selectedness = selected
		if !select or select.hasAttribute('multiple')
			return
		elif selected
			deselectOthers(select,self)
		else
			resetSelection(select)

	def #attributeChanged name, old
		return unless name == 'selected'
		let added = readAttribute(self,name) != null
		selectedAttributeChanged(self,added) if added != (old != null)
		return

	# The `value` attribute, else the text.
	get value
		readAttribute(self,'value') ?? self.text

	set value value
		storeAttribute(self,'value',String(value))

	# The text without the text of script elements, with each run of ASCII
	# whitespace as one space and no space at the start or the end.
	get text
		stripAndCollapse(descendantText(self,yes))

	set text value
		self.textContent = String(value)

	# The `label` attribute, else the text.
	get label
		readAttribute(self,'label') ?? self.text

	set label value
		storeAttribute(self,'label',String(value))

	get index
		let select = ownerSelect(self)
		select ? listOptions(select).indexOf(self) : 0

	# The HTML parser selects the options by their `selected` attribute, so the
	# HTML has the attribute on the options that are selected now.
	def #writeAttributes out, idattr, style
		let select = ownerSelect(self)
		let want = select ? writtenSelection(select,out).has(self) : !!#selectedness
		if want == (readAttribute(self,'selected') != null)
			writeAttributes(self,out,idattr,style,null)
		else
			writeAttributes(self,out,idattr,style,'selected')
			out.html += ' selected=""' if want
		return

export class HTMLMediaElement < HTMLElement

	# The server plays no media, so a media element stays paused, as in the
	# browser before it plays.
	get paused
		yes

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
			#elementName = 'link'
			setAttribute('rel','stylesheet')
			setAttribute('href',String(src))
			super(out,parentName)
			#elementName = 'style'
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

	get namespaceURI
		SVG_NAMESPACE

	# An SVG element keeps the case of its name, such as `foreignObject`.
	get nodeName
		self.localName

	get tagName
		self.localName

	# An SVG element keeps the case of attribute names, such as `viewBox`.
	def setAttribute name, value
		storeAttribute(self,checkedAttributeName(name,no),String(value))
		return

	def getAttribute name
		readAttribute(self,String(name))

	def hasAttribute name
		readAttribute(self,String(name)) != null

	def removeAttribute name
		deleteAttribute(self,String(name))
		return

	def toggleAttribute name, force
		toggleStoredAttribute(self,checkedAttributeName(name,no),force)

	def set$ key,value
		let cache = descriptorCache[#elementName] ||= {}
		let desc = getDescriptor(this,key,cache)

		if !desc or !desc.set
			setAttr$(key,value)
		else
			self[key] = value
		return

# The nonce is the value of the nonce attribute, until code sets the nonce, as in
# the browser. It is enumerable, as an IDL property is.
const NONCE = {
	get: do nonceOf(this)
	set: do(value) (this[STATE] ||= {}).nonce = String(value)
	enumerable: yes
	configurable: yes
}
Object.defineProperty(HTMLElement.prototype,'nonce',NONCE)
Object.defineProperty(SVGElement.prototype,'nonce',NONCE)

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

Object.assign(SERVER_CLASSES,{
	Element: Element
	HTMLElement: HTMLElement
	HTMLHtmlElement: HTMLHtmlElement
	HTMLSelectElement: HTMLSelectElement
	HTMLInputElement: HTMLInputElement
	HTMLTextAreaElement: HTMLTextAreaElement
	HTMLButtonElement: HTMLButtonElement
	HTMLOptionElement: HTMLOptionElement
	HTMLMediaElement: HTMLMediaElement
	HTMLScriptElement: HTMLScriptElement
	HTMLStyleElement: HTMLStyleElement
	HTMLLinkElement: HTMLLinkElement
	SVGElement: SVGElement
	SVGGraphicsElement: SVGGraphicsElement
	SVGSVGElement: SVGSVGElement
	HTMLAnchorElement: HTMLAnchorElement
})

# Components extend these classes without getTagType, so their properties must exist now.
interfaceClass('HTMLElement')
interfaceClass('SVGElement')

# Returns the element of the reference `name` (`<div$name>`) of `owner`, with
# `up` as its parent in the render tree. `place` is the node that a detached
# element is placed under.
export def getReference owner, name, up, place
	let before = owner.hasOwnProperty(name)
	let el = owner[name]
	if before and el.##up === undefined
		# The render read the reference before its first place. An adoptable
		# write marks the element with the number of `owner`, so that the
		# browser can take the server element at that read. In a later render,
		# the element has its parent from the earlier place.
		el.#refOwner = owner
		owner.#refsBeforePlace = yes
	el.##up = up
	return el

export def getReferencePlace owner, name
	null

# Calls `fn`, which renders a view and returns its root, and returns that root.
export def unit fn
	fn!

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
			el.#elementName = name.nodeName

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
first, total, names}: the times in ms, and the names of the HTML as `writeHTML`
gives them.
###
export def renderStream create, write, o = {}
	let budget = o.budget ?? 5
	let pause = o.pause or do new Promise(do(resolve) global.setImmediate(resolve))
	let deferred = new Set
	let out = new HTMLWriter
	out.adoptable = !!o.adoptable
	out.collect!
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
			comp.#writeHTML(out,at ? at.node.localName : null)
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
	return {slices: slices, longest: longest, first: first, total: global.performance.now! - t0, names: out.names}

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

for own name,value of NODE_TYPES
	Object.defineProperty(Node,name,value: value, enumerable: yes)
	Object.defineProperty(Node.prototype,name,value: value, enumerable: yes)

# The class of each element interface in the schema, for example HTMLAnchorElement.
for own name of INTERFACES
	DOM_GLOBALS[name] = interfaceClass(name)

for own name,value of DOM_GLOBALS
	global[name] ??= value

# The node code of the Imba runtime reads `window` from the imba object
# at `globalThis[Symbol.for('#imba')]`. In the browser it is the global `imba`.
global.imba.window ??= window
global.#imba ??= global.imba