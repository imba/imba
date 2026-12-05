# imba$stdlib=1
import fs from 'fs'
import np from 'path'

###
The rules of a stylesheet with the names that each rule needs and uses, from
the rule index that the bundler writes for the stylesheet (buildRuleIndex in
src/bundler/rule-index.imba). `select` gives the CSS text of the rules that an
HTML with some class names and tag names can match.
###
export class RuleIndex
	# The path of the rule index file, when `load` read it
	path = null

	# Reads the stylesheet and the rule index of the manifest entry of `src`.
	static def load entry, src
		unless entry and entry.rules
			throw new Error("The stylesheet {src} has no rule index. The bundler writes one for the stylesheet of <style src='*'>.")
		let index = JSON.parse(fs.readFileSync(entry.rules,'utf8'))
		if index.file != np.basename(entry.path)
			throw new Error("The rule index {entry.rules} is for {index.file}, not for {entry.path}.")
		let rules = new RuleIndex(fs.readFileSync(entry.path,'utf8'),index)
		rules.path = entry.rules
		return rules

	def constructor text, index
		if index.version != 2
			throw new Error("The rule index of {index.file} has version {index.version}. Build the stylesheet again.")
		#text = text
		#rules = index.rules
		#groups = index.groups
		#keys = new Map(index.keys.map(do(key,i) [key,i]))
		# The selectors of the rules: the rule of each one, its number of keys,
		# and for each key the selectors that need it. The selectors of a rule
		# have the numbers from #firstSelector[r].
		#selectorRule = []
		#selectorSize = []
		#firstSelector = new Int32Array(#rules.length)
		#byKey = index.keys.map(do [])
		# The rules that each page needs, and the rules that a page needs when
		# one of its rules uses their name
		#always = []
		#named = new Map
		# The custom property declarations of the rules, by name, as
		# [rule, position in the rule, number]. The declarations of a rule have
		# the numbers from #firstProp[r].
		#props = new Map
		#firstProp = new Int32Array(#rules.length)
		let props = 0
		for rule,r in #rules
			let need = rule[3]
			#firstSelector[r] = #selectorRule.length
			if need === 0
				#always.push(r)
			elif typeof need == 'string'
				#named.set(need,[]) unless #named.has(need)
				#named.get(need).push(r)
			else
				for keys in need
					let s = #selectorRule.length
					#selectorRule.push(r)
					#selectorSize.push(keys.length)
					for k in keys
						#byKey[k].push(s)
			#firstProp[r] = props
			for prop,p in (rule[5] ? rule[5].props : [])
				#props.set(prop[2],[]) unless #props.has(prop[2])
				#props.get(prop[2]).push([r,p,props++])
		#propCount = props
		#counts = new Int32Array(#selectorRule.length)
		# The groups around each group, outermost first. Item 0 is for the rules
		# outside of a group.
		#chains = [[]]
		for group,g in #groups
			#chains.push(#chains[group[2] + 1].concat([g]))

	###
	Gives the CSS text of the rules that an HTML with `names` ({classes, tags,
	vars}) can match, in the order of the stylesheet, inside their @media,
	@supports, @container and @layer blocks. A rule comes with only the
	selectors that the HTML can match, and with only the custom properties
	that the rules or the HTML use. `vars` has the custom properties that the
	HTML uses outside of the stylesheet, such as in a style attribute. With
	`page` (also {classes, tags, vars}), it gives only the rules, selectors and
	custom properties that `page` and `names` need together and that `page`
	alone does not need.
	###
	def select names, page = null
		let all = mark([names,page])
		write(all,page ? mark([page]) : null)

	###
	Gives the parts of the stylesheet that an HTML with all the names of the
	items of `sets` needs, each as a Uint8Array with a 1 for each part that it
	needs: `rules`, `selectors` and `props` (the custom property declarations).
	###
	def mark sets
		let kept = new Uint8Array(#rules.length)
		for r in #always
			kept[r] = 1
		#counts.fill(0)
		let seen = new Set
		for names in sets when names
			for name of (names.classes or [])
				#visit('.' + name,seen,kept)
			for name of (names.tags or [])
				#visit(name,seen,kept)
		let selectors = new Uint8Array(#selectorRule.length)
		for count,s in #counts when count == #selectorSize[s]
			selectors[s] = 1
		# The names that the kept rules use, and the custom properties and named
		# rules that come with them
		let props = new Uint8Array(#propCount)
		let used = new Set
		let queue = []
		let use = do(list)
			for name of (list or [])
				continue if used.has(name)
				used.add(name)
				queue.push(name)
		for names in sets when names
			use(names.vars)
		for rule,r in #rules when kept[r]
			use(rule[4])
			use(#groups[g][3]) for g in #chains[rule[2] + 1]
		while queue.length
			let name = queue.pop!
			for r in (#named.get(name) or []) when !kept[r]
				kept[r] = 1
				use(#rules[r][4])
				use(#groups[g][3]) for g in #chains[#rules[r][2] + 1]
			for [r,p,n] in (#props.get(name) or []) when kept[r]
				props[n] = 1
				use(#rules[r][5].props[p][3])
		return {rules: kept, selectors: selectors, props: props}

	# Counts `key` for the selectors that need it, one time for each mark.
	def #visit key, seen, kept
		let k = #keys.get(key)
		return if k == undefined or seen.has(k)
		seen.add(k)
		for s in #byKey[k]
			kept[#selectorRule[s]] = 1 if ++#counts[s] == #selectorSize[s]
		return

	###
	Gives the text of the parts that `all` marks (see mark). With `before`, it
	gives only the parts that `all` marks and `before` does not mark.
	###
	def write all, before = null
		let out = []
		let open = []
		for rule,r in #rules when all.rules[r]
			let selectors = do(s) all.selectors[s]
			let props = do(n) all.props[n]
			let texts = []
			if before and before.rules[r]
				# The parts of the rule that `before` does not have: its new
				# selectors with all declarations, and its new custom properties
				# for the selectors of `before`
				let added = do(s) all.selectors[s] and !before.selectors[s]
				let old = do(s) before.selectors[s]
				let added-props = do(n) all.props[n] and !before.props[n]
				texts.push(#rule(r,added,props,yes)) if #some(r,added)
				texts.push(#rule(r,old,added-props,no))
			else
				texts.push(#rule(r,selectors,props,yes))
			texts = texts.filter(do $1 != null)
			continue unless texts.length
			let chain = #chains[rule[2] + 1]
			let same = 0
			while same < open.length and same < chain.length and open[same] == chain[same]
				same++
			while open.length > same
				open.pop!
				out.push('}')
			while open.length < chain.length
				let g = chain[open.length]
				out.push(#text.slice(#groups[g][0],#groups[g][1] + 1))
				open.push(g)
			out.push(...texts)
		while open.length
			open.pop!
			out.push('}')
		return out.join('\n')

	# Whether `selector` gives yes for one of the selectors of rule `r`
	def #some r, selector
		let need = #rules[r][3]
		return no unless need and typeof need != 'string'
		for keys,i in need
			return yes if selector(#firstSelector[r] + i)
		return no

	###
	The text of rule `r` with the selectors for which `selector` gives yes and
	the custom property declarations for which `declaration` gives yes. With
	`other` no, the text has no other declarations. Gives null for a rule with
	no selector or no declaration. `selector` and `declaration` get the numbers
	of the selectors and of the declarations (see mark).
	###
	def #rule r, selector, declaration, other
		let rule = #rules[r]
		let parts = rule[5]
		unless parts
			return other ? #text.slice(rule[0],rule[1]) : null
		let head = #text.slice(rule[0],parts.open)
		if parts.selectors
			let list = []
			for [from,to],i in parts.selectors when selector(#firstSelector[r] + i)
				list.push(#text.slice(from,to))
			return null unless list.length
			head = list.join(',')
		let first = #firstProp[r]
		unless other
			let list = []
			for [from,to],p in parts.props when declaration(first + p)
				list.push(#text.slice(from,to).replace(/;$/,''))
			return list.length ? head + '{' + list.join(';') + '}' : null
		let body = ''
		let at = parts.open
		let kept = 0
		for [from,to],p in parts.props
			if declaration(first + p)
				kept++
			else
				body += #text.slice(at,from)
				at = to
		return null if parts.bare and !kept
		head + body + #text.slice(at,rule[1])
