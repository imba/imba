import {skipToken,closingIndex,splitTopLevel} from './utils'

# At-rules whose blocks hold rules that the index reads one by one.
const GroupRule = /^@(media|supports|container|layer)\b/i
const KeyframesRule = /^@(-\w+-)?keyframes\s/i

###
Gives the rule index of a stylesheet: its rules in their order, with the class
names and the tag names with a dash that each rule needs. A server gives the
rules for the names of a page with RuleIndex (src/imba/rule-index.imba).
`file` is the name of the stylesheet file. The index is a JSON value:

- `file`: the name of the stylesheet. The offsets are offsets in its text.
- `keys`: the names that rules need: a dot and a class name, or a tag name.
- `groups`: the @media, @supports, @container and @layer blocks, each as
  [offset of the at-rule, offset of its `{`, index of the enclosing group or -1].
- `rules`: [start, end, group, need] and an optional list of the @keyframes
  names that the rule uses. `need` is 0 for a rule that each page needs, a
  @keyframes name for a @keyframes rule, or one list of keys for each selector:
  a page needs the rule when it has all keys of one of its selectors.

A selector needs the classes and the tag names of its compound selectors.
Arguments of pseudo-classes such as :not(), :is() and :has() add no needs, so
the index can give more rules than a page needs, but never fewer.
###
export def buildRuleIndex text, file
	let index = new RuleIndexBuilder
	scanRules(text,0,-1,index)
	index.addFrameUses(text)
	return {version: 1, file: file, keys: index.keys, groups: index.groups, rules: index.rules}

class RuleIndexBuilder
	keys = []
	keyIds = new Map
	groups = []
	rules = []
	frames = new Set

	# The index of `key` in `keys`
	def keyOf key
		let id = keyIds.get(key)
		if id == undefined
			id = keys.length
			keyIds.set(key,id)
			keys.push(key)
		return id

	# Adds to each rule the @keyframes names that its declarations use.
	def addFrameUses text
		return unless frames.size
		let names = Array.from(frames).map(do $1.replace(/[^\w-]/g,'\\$&'))
		let pattern = new RegExp('(?:^|[\\s:,(])(' + names.join('|') + ')(?![\\w-])','g')
		for rule in rules when typeof rule[3] != 'string'
			let body = text.slice(rule[0],rule[1])
			let open = body.indexOf('{')
			continue if open == -1
			let uses = new Set
			for found of body.slice(open + 1).matchAll(pattern)
				uses.add(found[1])
			rule.push(Array.from(uses)) if uses.size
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
			index.rules.push([start,i,group,0])
			continue

		if GroupRule.test(prelude)
			let id = index.groups.length
			index.groups.push([start,i,group])
			# an empty rule keeps a named layer, so the order of the layers stays
			index.rules.push([i + 1,i + 1,id,0]) if (/^@layer\s+[^\s{]/i).test(prelude)
			i = scanRules(text,i + 1,id,index) + 1
			continue

		let close = closingIndex(text,i,'{','}')
		let end = close == -1 ? len : close + 1
		# Each page needs the other at-rules (such as @font-face and @property)
		# and the rules with nested rules (CSS nesting).
		let need = 0
		if KeyframesRule.test(prelude)
			need = prelude.split(/\s+/)[1].replace(/^["']|["']$/g,'')
			index.frames.add(need)
		elif prelude[0] != '@' and text.slice(i + 1,end - 1).indexOf('\{') == -1
			need = selectorListNeeds(prelude,index)
		index.rules.push([start,end,group,need])
		i = end
	return i
