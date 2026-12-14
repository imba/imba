import {skipToken,closingIndex,splitTopLevel} from './utils'

# At-rules whose blocks hold rules that the index reads one by one.
const GroupRule = /^@(media|supports|container|layer)\b/i
const KeyframesRule = /^@(-\w+-)?keyframes\s/i
const FontFaceRule = /^@font-face\b/i
const PropertyRule = /^@property\s/i
# A use of a custom property
const VarUse = /var\(\s*(--[^\s,)]+)/g
# The properties whose values can name a @keyframes rule
const AnimationProp = /^(-\w+-)?animation(-name)?$/i
# The properties whose values can name the font family of a @font-face rule
const FontProp = /^font(-family)?$/i

# A pattern that finds each name of `names` as a word in a CSS value, or null
# when `names` is empty.
def namePattern names
	return null unless names.size
	let words = Array.from(names).map(do $1.replace(/[^\w-]/g,'\\$&'))
	return new RegExp('(?:^|[\\s:,("\'])(' + words.join('|') + ')(?![\\w-])','g')

###
Gives the rule index of a stylesheet: its rules in their order, with the class
names and the tag names with a dash that each rule needs, and the names that
each rule uses. A server gives the rules for the names of a page with
RuleIndex (src/imba/rule-index.imba). `file` is the name of the stylesheet
file. The index is a JSON value:

- `file`: the name of the stylesheet. The offsets are offsets in its text.
- `keys`: the names that rules need: a dot and a class name, or a tag name.
- `groups`: the @media, @supports, @container and @layer blocks, each as
  [offset of the at-rule, offset of its `{`, index of the enclosing group or
  -1], and the custom properties that the condition of the at-rule names.
- `rules`: [start, end, group, need, uses, parts]:
  - `need` is 0 for a rule that each page needs, a name for a rule that a page
    needs when a rule of the page uses that name, or one list of keys for each
    selector: a page needs the rule when it has all keys of one of its
    selectors. The named rules are @keyframes (the name of the animation),
    @font-face (the font family) and @property (the custom property).
  - `uses` is 0, or the names that the rule uses outside of its custom
    property declarations: custom properties in var(), the names of the
    @keyframes rules in an animation, and the font families of the
    @font-face rules in a font.
  - `parts` is 0, or for a style rule with no nested rules: `open`, the offset
    of its `{`; `selectors`, the [start, end] of each selector when the rule
    has more than one selector with keys; `props`, the [start, end, name, uses]
    of each custom property declaration, where `end` includes the `;`; and
    `bare`, yes when the rule has no other declarations.

A selector needs the classes and the tag names of its compound selectors.
Arguments of pseudo-classes such as :not(), :is() and :has() add no needs, so
the index can give more rules than a page needs, but never fewer.
###
export def buildRuleIndex text, file
	let index = new RuleIndexBuilder
	scanRules(text,0,-1,index)
	index.addUses(text)
	return {version: 2, file: file, keys: index.keys, groups: index.groups, rules: index.rules}

class RuleIndexBuilder
	keys = []
	keyIds = new Map
	groups = []
	rules = []
	# The names of the @keyframes rules
	animations = new Set
	# The font families of the @font-face rules
	fonts = new Set
	# The [start, end, property] of the declaration values of each rule with
	# parts, other than the values of custom properties. addUses reads them.
	values = new Map

	# The index of `key` in `keys`
	def keyOf key
		let id = keyIds.get(key)
		if id == undefined
			id = keys.length
			keyIds.set(key,id)
			keys.push(key)
		return id

	# Sets the `uses` of each rule and of each custom property declaration. The
	# value of a property other than a custom property uses the name of a
	# @keyframes rule only in an animation, and the font family of a @font-face
	# rule only in a font.
	def addUses text
		let animationNames = namePattern(animations)
		let fontNames = namePattern(fonts)
		# `prop` is the property of the value, or null for any property
		let usesIn = do(from,to,list,prop = null)
			let value = text.slice(from,to)
			for found of value.matchAll(VarUse)
				list.add(found[1])
			if animationNames and (!prop or AnimationProp.test(prop))
				for found of value.matchAll(animationNames)
					list.add(found[1])
			if fontNames and (!prop or FontProp.test(prop))
				for found of value.matchAll(fontNames)
					list.add(found[1])
			return list
		for rule,r in rules
			let parts = rule[5]
			let uses = new Set
			if parts
				for [from,to,prop] in values.get(r)
					usesIn(from,to,uses,prop)
				for prop in parts.props
					let own = usesIn(prop[3],prop[1],new Set)
					prop[3] = Array.from(own)
			else
				let open = text.indexOf('{',rule[0])
				usesIn(open + 1,rule[1],uses) if open != -1 and open < rule[1]
				uses.delete(rule[3]) if typeof rule[3] == 'string'
			rule[4] = uses.size ? Array.from(uses) : 0
		values.clear!
		return

# True for a character code that can be in a CSS name without an escape.
def isNameCode code
	(code >= 97 and code <= 122) or (code >= 65 and code <= 90) or (code >= 48 and code <= 57) or code == 45 or code == 95 or code >= 128

# Reads the CSS name at `i` and resolves its escapes. Returns [name, end].
def readName text, i
	let name = ''
	let len = text.length
	while i < len
		let code = text.charCodeAt(i)
		if code == 92 # backslash
			let hex = text.slice(i + 1,i + 7).match(/^[0-9a-fA-F]{1,6}/)
			if hex
				let point = parseInt(hex[0],16)
				point = 0xFFFD if point == 0 or point > 0x10FFFF or (point >= 0xD800 and point <= 0xDFFF)
				name += String.fromCodePoint(point)
				i += 1 + hex[0].length
				# one white space after a hex escape is part of the escape
				if text[i] == '\r' and text[i + 1] == '\n'
					i += 2
				elif text[i] == ' ' or text[i] == '\t' or text[i] == '\n' or text[i] == '\r' or text[i] == '\f'
					i++
			else
				name += text[i + 1] or ''
				i += 2
		elif isNameCode(code)
			name += text[i]
			i++
		else
			break
	return [name,i]

# The keys that a selector needs, or null for a selector with CSS nesting (`&`).
def selectorNeeds selector
	let needs = []
	let len = selector.length
	let i = 0
	# yes at the start of a compound selector, the place of a type selector
	let start = yes
	while i < len
		let chr = selector[i]
		let code = selector.charCodeAt(i)
		if code <= 32 or chr == '>' or chr == '+' or chr == '~'
			start = yes
			i++
		elif chr == '.'
			let [name,end] = readName(selector,i + 1)
			needs.push('.' + name) if name
			i = end
			start = no
		elif chr == '#'
			i = readName(selector,i + 1)[1]
			start = no
		elif chr == '[' or chr == '('
			let close = closingIndex(selector,i,chr,chr == '[' ? ']' : ')')
			i = close == -1 ? len : close + 1
			start = no
		elif chr == ':'
			i++
			i++ if selector[i] == ':'
			i = readName(selector,i)[1]
			start = no
		elif chr == '&'
			return null
		elif chr == '/' and selector[i + 1] == '*'
			i = skipToken(selector,i)
		elif code == 92 or isNameCode(code)
			let [name,end] = readName(selector,i)
			needs.push(name.toLowerCase!) if start and name.indexOf('-') > 0
			i = end
			start = no
		else
			# `*`, a namespace bar and other characters
			start = no if chr == '*'
			i++
	return needs

# The `need` of a style rule (see buildRuleIndex): 0 when one of its selectors
# needs no key, else the list of keys of each selector.
def selectorListNeeds prelude, index
	let list = []
	for selector in splitTopLevel(prelude,',')
		let needs = selectorNeeds(selector)
		return 0 if !needs or needs.length == 0
		list.push(Array.from(new Set(needs)).map(do index.keyOf($1)))
	return list

# Adds the rules of `text` from `i` to `index`, up to the `}` that closes the
# group with the index `group`. Returns the offset of that `}`, or the length
# of the text.
def scanRules text, i, group, index
	let len = text.length
	while i < len
		let chr = text[i]
		return i if chr == '}'
		if chr == ';' or chr.charCodeAt(0) <= 32
			i++
			continue
		if chr == '/' and text[i + 1] == '*'
			i = skipToken(text,i)
			continue

		let start = i
		while i < len
			chr = text[i]
			break if chr == '{' or chr == ';' or chr == '}'
			let k = skipToken(text,i)
			i = k > i ? k : i + 1
		let prelude = text.slice(start,i).trim!

		if i >= len or chr != '{'
			# a statement such as @import or `@layer a, b;`
			i++ if chr == ';' and i < len
			index.rules.push([start,i,group,0,0,0])
			continue

		if GroupRule.test(prelude)
			let id = index.groups.length
			let props = prelude.match(/--[\w-]+/g)
			index.groups.push(props ? [start,i,group,Array.from(new Set(props))] : [start,i,group])
			# an empty rule keeps a named layer, so the order of the layers stays
			index.rules.push([i + 1,i + 1,id,0,0,0]) if (/^@layer\s+[^\s{]/i).test(prelude)
			i = scanRules(text,i + 1,id,index) + 1
			continue

		let close = closingIndex(text,i,'{','}')
		let end = close == -1 ? len : close + 1
		# Each page needs the other at-rules and the rules with nested rules
		# (CSS nesting).
		let need = 0
		let parts = 0
		if KeyframesRule.test(prelude)
			need = prelude.split(/\s+/)[1].replace(/^["']|["']$/g,'')
			index.animations.add(need)
		elif FontFaceRule.test(prelude)
			need = fontFamily(text.slice(i + 1,end - 1)) or 0
			index.fonts.add(need) if need
		elif PropertyRule.test(prelude)
			need = prelude.split(/\s+/)[1]
		elif prelude[0] != '@' and text.slice(i + 1,end - 1).indexOf('\{') == -1
			need = selectorListNeeds(prelude,index)
			parts = ruleParts(text,start,i,end,need,index)
		index.rules.push([start,end,group,need,0,parts])
		i = end
	return i

# The font family of a @font-face rule with the declarations `body`, or null
def fontFamily body
	for [from,to] in topLevelRanges(body,0,body.length,';')
		let decl = body.slice(from,to)
		let colon = decl.indexOf(':')
		continue unless colon > 0 and decl.slice(0,colon).trim!.toLowerCase! == 'font-family'
		return decl.slice(colon + 1).trim!.replace(/^(["'])(.*)\1$/,'$2') or null
	return null

###
The `parts` of the style rule from `start` to `end`, with its `{` at `open`
and its `need` (see buildRuleIndex). Keeps the ranges of the other
declaration values in `index.values` for addUses.
###
def ruleParts text, start, open, end, need, index
	let parts = {open: open, props: [], bare: yes}
	if need and need.length > 1
		let selectors = topLevelRanges(text,start,open,',')
		parts.selectors = selectors.map(do [$1[0],$1[1]]) if selectors.length == need.length
	let values = []
	for [from,to,next] in topLevelRanges(text,open + 1,end - 1,';')
		let colon = text.indexOf(':',from)
		continue if colon == -1 or colon >= to
		let prop = text.slice(from,colon).trim!
		if prop.startsWith('--')
			# the start of the value, which addUses replaces with the uses
			parts.props.push([from,next,prop,colon + 1])
		else
			parts.bare = no
			values.push([colon + 1,to,prop])
	index.values.set(index.rules.length,values)
	return parts

###
The parts of `text` from `from` to `to` between the `separator` characters
that are outside of brackets, strings and comments, with no white space at
their ends: [start, end, next], where `next` is the offset after the
separator, or `to`.
###
def topLevelRanges text, from, to, separator
	let ranges = []
	let depth = 0
	let i = from
	let start = from
	let add = do(end,next)
		let s = start
		s++ while s < end and text.charCodeAt(s) <= 32
		let e = end
		e-- while e > s and text.charCodeAt(e - 1) <= 32
		ranges.push([s,e,next]) if e > s
	while i < to
		let k = skipToken(text,i)
		if k > i
			i = k
			continue
		let chr = text[i]
		if chr == '(' or chr == '['
			depth++
		elif chr == ')' or chr == ']'
			depth--
		elif chr == separator and depth == 0
			add(i,i + 1)
			start = i + 1
		i++
	add(to,to)
	return ranges
