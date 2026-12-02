# SKIP
# Helpers of the adoption tests. They count the nodes that the page makes,
# write a subtree as text for comparisons, record the class writes on
# elements, and collect the errors of the page.

const NODE_FUNCTIONS = ['createElement','createElementNS','createTextNode','createComment','importNode']
const COUNTED = NODE_FUNCTIONS.concat(['cloneNode','innerHTML','textContent'])

# The calls since the last `startCounting`, by DOM function or setter.
export const count = {}
let counting = no
let installed = no

def counted fn, key
	return do(...args)
		count[key]++ if counting
		fn.apply(this,args)

def countedSetter desc, key
	return Object.assign({},desc,{set: do(value)
		count[key]++ if counting
		desc.set.call(this,value)
	})

# Replaces the DOM functions that make nodes, and the setters of `innerHTML`
# and `textContent`, with functions that also count their calls. An adoption
# replaces some setters while it runs and then puts back the setters that it
# found. So call this before the first adoption of the page.
export def installCounting
	return if installed
	installed = yes
	let doc = global.Document.prototype
	for name in NODE_FUNCTIONS
		doc[name] = counted(doc[name],name)
	global.Node.prototype.cloneNode = counted(global.Node.prototype.cloneNode,'cloneNode')
	for [proto,prop] in [[global.Node.prototype,'textContent'],[global.Element.prototype,'innerHTML']]
		Object.defineProperty(proto,prop,countedSetter(Object.getOwnPropertyDescriptor(proto,prop),prop))
	resetCount!

export def resetCount
	for key in COUNTED
		count[key] = 0
	return

export def startCounting
	installCounting!
	resetCount!
	counting = yes

export def stopCounting
	counting = no

# The number of nodes that the page made while it counted.
export def created
	count.createElement + count.createElementNS + count.createTextNode + count.createComment + count.cloneNode + count.importNode

const FORM = {input: 1, textarea: 1, select: 1, option: 1}

# Writes the children of `node` as text, to compare two subtrees. The text
# leaves out what an adoption adds and what the browser does not show: the
# separator, slot start and `innerHTML` end comments, empty texts, `data-ssr`,
# `_ssr_`, and the order of the classes and attributes. Form values come from
# properties.
export def ser node
	let s = ''
	let text = null
	for c in Array.from(node.childNodes)
		if c.nodeType == 3
			text = (text ?? '') + c.data if c.data !== ''
			continue
		continue if c.nodeType == 8 and (c.data == '|' or c.data.charCodeAt(0) == 91 or c.data.charCodeAt(0) == 47)
		continue unless c.nodeType == 1 or c.nodeType == 8
		if text !== null
			s += JSON.stringify(text)
			text = null
		if c.nodeType == 8
			s += '<!--' + c.data + '-->'
			continue
		let attrs = []
		let form = FORM[c.localName]
		for a in Array.from(c.attributes)
			continue if a.name == 'data-ssr'
			continue if form and (a.name == 'value' or a.name == 'checked' or a.name == 'selected')
			let value = a.value
			if a.name == 'class'
				value = value.split(/\s+/).filter(do $1 and $1 != '_ssr_').sort!.join(' ')
				continue unless value
			attrs.push(a.name + '=' + JSON.stringify(value))
		attrs.sort!
		attrs.push('.value=' + JSON.stringify(c.value), '.checked=' + !!c.checked) if form
		s += '<' + c.localName + (attrs.length ? ' ' + attrs.join(' ') : '') + '>' + ser(c) + '</' + c.localName + '>'
	s += JSON.stringify(text) if text !== null
	return s

# The first place where the texts `a` and `b` differ, with some text around
# it, or null when they are equal.
export def difference a, b
	return null if a === b
	let i = 0
	i++ while i < a.length and a[i] == b[i]
	let start = Math.max(0,i - 40)
	return "at {i}: {JSON.stringify(a.slice(start,i + 60))} and {JSON.stringify(b.slice(start,i + 60))}"

# The count `n` and the noun `word`, with an "s" for a count other than 1.
export def plural n, word
	n == 1 ? "1 {word}" : "{n} {word}s"

# `root` and the element, text and comment nodes in it, in tree order.
export def allNodes root
	let list = [root]
	let walker = global.document.createTreeWalker(root,global.NodeFilter.SHOW_ELEMENT | global.NodeFilter.SHOW_TEXT | global.NodeFilter.SHOW_COMMENT)
	let node
	list.push(node) while node = walker.nextNode!
	return list

# Waits for the next animation frame and one task after it.
export def frame
	new Promise do(resolve) global.requestAnimationFrame(do global.setTimeout(resolve,0))

# Waits `ms` milliseconds with the `setTimeout` that the page had at load.
const setTimeoutAtLoad = global.setTimeout
export def wait ms
	new Promise do(resolve) setTimeoutAtLoad(resolve,ms)

# Records the writes of the `class` attribute under `node`. `end(nodes)` stops
# the record and counts the faults on the elements in the set `nodes`:
#   flips: an element with a class name that goes off and on again, or on and
#     off again
#   same: an element with class writes that do not change its class names
# A change of the class names makes the browser compute the styles of the
# element again.
export def watchClasses node
	let records = []
	let observer = new global.MutationObserver(do(list) records.push(...list))
	observer.observe(node,subtree: yes, attributes: yes, attributeFilter: ['class'], attributeOldValue: yes)
	let names = do(value) new Set(String(value ?? '').split(/\s+/).filter(do $1))
	return {end: do(nodes)
		records.push(...observer.takeRecords!)
		observer.disconnect!
		let values = new Map
		for m in records
			continue unless nodes.has(m.target)
			values.set(m.target,[]) unless values.has(m.target)
			values.get(m.target).push(m.oldValue)
		let res = {elements: values.size, writes: 0, flips: 0, same: 0, examples: []}
		for [el,list] of values
			res.writes += list.length
			list.push(el.getAttribute('class'))
			let sets = list.map(names)
			let all = new Set(sets.flatMap(do Array.from($1)))
			let flipped = Array.from(all).filter do(name)
				let changes = 0
				for i in [1 ... sets.length]
					changes++ if sets[i].has(name) != sets[i - 1].has(name)
				changes > 1
			let changed = Array.from(all).filter do(name) !sets.every(do $1.has(name))
			let fault = null
			if flipped.length
				res.flips++
				fault = "flip {flipped.join(',')}"
			elif !changed.length
				res.same++
				fault = 'same'
			res.examples.push("{fault}: {el.localName} {JSON.stringify(list)}") if fault and res.examples.length < 12
		return res
	}

# Collects the errors of the page until the call of `stop` on the returned
# list: uncaught errors, rejected promises without a handler, and calls of
# `console.error`. The test spec stops a page at an uncaught error, so
# without this trap an error in a later task ends all tests of the page.
export def trapErrors
	let list = []
	let onerror = global.onerror
	let onrejection = global.onunhandledrejection
	let consoleError = global.console.error
	global.onerror = do(e) list.push(String(e and e.message or e))
	global.onunhandledrejection = do(e) list.push(String(e.reason and e.reason.message or e.reason))
	global.console.error = do(...args) list.push('console: ' + args.join(' '))
	list.stop = do
		global.onerror = onerror
		global.onunhandledrejection = onrejection
		global.console.error = consoleError
		return list
	return list

# Calls `adopt` and returns a promise of the result that `done` gets. The
# promise fails when `done` does not run within `ms` milliseconds. In the
# result, `doneAtReturn` tells whether `done` ran before `adopt` returned, and
# `calls` counts the calls of `done`, also the calls after the first one.
export def adoptAndWait adopt, el, o = {}, ms = 10000
	let returned = no
	let first = null
	let promise = new Promise do(resolve,reject)
		let timer = setTimeoutAtLoad(&,ms) do reject(new Error("done did not run in {ms} ms"))
		adopt(el,Object.assign({},o,{done: do(result)
			if first
				first.calls++
				return
			global.clearTimeout(timer)
			first = result
			result.calls = 1
			result.doneAtReturn = !returned
			resolve(result)
		}))
	returned = yes
	return promise
