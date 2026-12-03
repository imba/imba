# imba$stdlib=1
import fs from 'fs'
import np from 'path'

###
The rules of a stylesheet with the names that each rule needs, from the rule
index that the bundler writes for the stylesheet (buildRuleIndex in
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
		#text = text
		#rules = index.rules
		#groups = index.groups
		#keys = new Map(index.keys.map(do(key,i) [key,i]))
		# The selectors of the rules: the rule of each one, its number of keys,
		# and for each key the selectors that need it.
		#selectorRule = []
		#selectorSize = []
		#byKey = index.keys.map(do [])
		# The rules that each page needs, the @keyframes rules by name, and the
		# rules that use @keyframes names.
		#always = []
		#frames = new Map
		#users = []
		for rule,r in #rules
			let need = rule[3]
			if need === 0
				#always.push(r)
			elif typeof need == 'string'
				#frames.set(need,[]) unless #frames.has(need)
				#frames.get(need).push(r)
			else
				for keys in need
					let s = #selectorRule.length
					#selectorRule.push(r)
					#selectorSize.push(keys.length)
					for k in keys
						#byKey[k].push(s)
			#users.push(r) if rule[4]
		#counts = new Int32Array(#selectorRule.length)
		# The groups around each group, outermost first. Item 0 is for the rules
		# outside of a group.
		#chains = [[]]
		for group,g in #groups
			#chains.push(#chains[group[2] + 1].concat([g]))

	###
	Gives the CSS text of the rules that an HTML with `names` ({classes, tags})
	can match, in the order of the stylesheet, inside their @media, @supports,
	@container and @layer blocks. With `page` (also {classes, tags}), it gives
	only the rules that `page` and `names` need together and that `page` alone
	does not need.
	###
	def select names, page = null
		let kept = mark([names,page])
		if page
			let before = mark([page])
			for value,r in before when value
				kept[r] = 0
		return write(kept)

	# Gives a Uint8Array with a 1 for each rule that an HTML with all the names
	# of the items of `sets` can match.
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
		for r in #users when kept[r]
			for name in #rules[r][4]
				for f in (#frames.get(name) or [])
					kept[f] = 1
		return kept

	# Counts `key` for the selectors that need it, one time for each mark.
	def #visit key, seen, kept
		let k = #keys.get(key)
		return if k == undefined or seen.has(k)
		seen.add(k)
		for s in #byKey[k]
			kept[#selectorRule[s]] = 1 if ++#counts[s] == #selectorSize[s]
		return

	# Gives the text of the rules that `kept` marks (see mark).
	def write kept
		let out = []
		let open = []
		for rule,r in #rules when kept[r]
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
			out.push(#text.slice(rule[0],rule[1]))
		while open.length
			open.pop!
			out.push('}')
		return out.join('\n')
