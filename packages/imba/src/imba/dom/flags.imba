# imba$stdlib=1

# The class names in the class text `text`, each one time, in their order.
export def classNames text
	let names = []
	for name in String(text or '').split(/\s+/)
		names.push(name) if name and names.indexOf(name) == -1
	return names

# The classes of an element. While an adoption holds the class of the element
# (`##claimClass`, see `#class` in `core.web.imba`), the methods read and
# change that class, as `classList` does with the class of the element.
export class Flags

	def constructor dom
		dom = dom
		string = ""

	def contains ref
		let held = dom.##claimClass
		return dom.classList.contains(ref) if held === undefined
		return classNames(held).indexOf(ref) != -1

	def has ref
		return contains(ref)

	def add ref
		return self if contains(ref)
		string += (string ? ' ' : '') + ref
		let held = dom.##claimClass
		if held === undefined
			dom.classList.add(ref)
		else
			dom.##claimClass = classNames(held).concat(ref).join(' ')
		# now this should be said to be synced?
		return self
	
	def set name, val
		#named ||= {}
		let prev = #named[name]
		if prev != val
			if prev
				decr(prev)
			if val
				incr(val)
			#named[name] = val
		return self

	def remove ref
		return self unless contains(ref)

		let regex = new RegExp('(^|\\s)' + ref + '(?=\\s|$)', 'g')
		string = string.replace(regex, '')
		let held = dom.##claimClass
		if held === undefined
			dom.classList.remove(ref)
		else
			dom.##claimClass = classNames(held).filter(do $1 != ref).join(' ')
		return self

	def toggle ref, bool
		bool = !contains(ref) if bool === undefined
		bool ? add(ref) : remove(ref)

	def incr ref, duration = 0
		let m = stacks
		let c = m[ref] or 0
		add(ref) if c < 1

		if duration > 0
			setTimeout(&,duration) do decr(ref)

		return m[ref] = Math.max(c,0) + 1

	def decr ref
		let m = stacks
		let c = m[ref] or 0
		remove(ref) if c == 1
		return m[ref] = Math.max(c,1) - 1

	def reconcile sym, str, statics
		# only for functional tag syncing?
		let syms = #symbols
		let vals = #batches
		let dirty = yes
		unless syms
			syms = #symbols = [sym]
			vals = #batches = [str or '']

			if statics and (dom.#class or '').indexOf(statics) == -1
				syms.push(sym)
				vals.push(statics)

			self.toString = self.valueOf = self.#toStringDeopt
		else
			let idx = syms.indexOf(sym)
			let val = str or ''
			if idx == -1
				syms.push(sym)
				vals.push(val)

				if statics and (dom.#class or '').indexOf(statics) == -1
					syms.push(sym)
					vals.push(statics)


			elif vals[idx] != val
				vals[idx] = val
			else
				dirty = no

		if dirty
			#extras = ' ' + vals.join(' ')
			sync!
		return

	def valueOf
		string

	def toString
		string

	def #toStringDeopt
		string + (#extras or '')

	def sync
		dom.flagSync$!

	get stacks
		#stacks ||= {}