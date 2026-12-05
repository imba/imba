# Finds the elements that the HTML parser of the browser puts in another place
# than the render, because their nesting is invalid HTML. For such an element,
# the browser makes another tree from the server HTML, and an adoption of that
# HTML makes new nodes. The rules come from the tree construction of the HTML
# standard, for a document in no-quirks mode.

const HTML = 'http://www.w3.org/1999/xhtml'

def names text
	let map = {}
	for name in text.split(' ')
		map[name] = yes
	return map

# The server writes a warning for invalid nesting when `active` is yes. By
# default, `active` is yes in a development build.
export const nestingCheck = {active: $dev$ ? yes : no}

# The start tags that close an open p element in button scope.
const CLOSES_P = names('address article aside blockquote center details dialog dir div dl fieldset figcaption figure footer form h1 h2 h3 h4 h5 h6 header hgroup hr li dd dt listing main menu nav ol p plaintext pre search section summary table ul xmp')

const HEADINGS = names('h1 h2 h3 h4 h5 h6')

# The elements that stop the search for an open element in scope, in button
# scope, and in the list of active formatting elements (the markers).
const SCOPE = names('applet caption html table td th marquee object template')
const BUTTON_SCOPE = names('applet caption html table td th marquee object template button')
const MARKERS = names('applet caption marquee object td template th')

# The special elements of the HTML standard, without address, div and p. They
# stop the search for an open li, dd or dt element.
const LIST_STOPS = names('applet area article aside base basefont bgsound blockquote body br button caption center col colgroup dd details dir dl dt embed fieldset figcaption figure footer form frame frameset h1 h2 h3 h4 h5 h6 head header hgroup hr html iframe img input keygen li link listing main marquee menu meta nav noembed noframes noscript object ol param plaintext pre script search section select source style summary table tbody td template textarea tfoot th thead title tr track ul wbr xmp')

# The parents that the HTML parser keeps for each element of a table.
const TABLE_PARENTS = {
	caption: names('table')
	colgroup: names('table')
	tbody: names('table')
	thead: names('table')
	tfoot: names('table')
	col: names('colgroup')
	tr: names('tbody thead tfoot')
	td: names('tr')
	th: names('tr')
}

# The parts of a table, from which the HTML parser moves the other elements and
# the text to the place before the table.
const TABLE_PARTS = names('table tbody thead tfoot tr')
const TABLE_SECTIONS = names('tbody thead tfoot')
const KEPT_IN_TABLE = names('script style template')

const NOT_SPACE = /[^\t\n\f\r ]/

def isHTML node
	node and node.nodeType == 1 and node.namespaceURI == HTML

# Gives the name of the first open element of `wants` above `node`, as the HTML
# parser searches the stack of open elements, or null. The search stops at an
# element of `stops` and at an element that is not an HTML element.
def openElement node, wants, stops
	while isHTML(node)
		let name = node.localName
		return name if wants[name]
		return null if stops[name]
		node = node.parentNode
	return null

def tableReason name, up
	if up == 'table' and name == 'col'
		return "puts this <col> into a new <colgroup>"
	if up == 'table' and name == 'tr'
		return "puts this <tr> into a new <tbody>"
	if up == 'table' and (name == 'td' or name == 'th')
		return "puts this <{name}> into a new <tbody> and <tr>"
	if TABLE_SECTIONS[up] and (name == 'td' or name == 'th')
		return "puts this <{name}> into a new <tr>"
	return "does not keep a <{name}> inside a <{up}>"

def hasText el
	for node in el.childNodes
		let text = typeof node == 'string' ? node : (node..nodeType == 3 ? node.data : null)
		return yes if text and NOT_SPACE.test(text)
	return no

def placeReason el, name
	let parent = el.parentNode
	return null unless isHTML(parent)
	let up = parent.localName

	if TABLE_PARENTS[name]
		return TABLE_PARENTS[name][up] ? null : tableReason(name,up)
	if TABLE_PARTS[up]
		if name == 'form'
			return el.childNodes.length ? "closes this <form> at once, so its content is not in it" : null
		if name == 'input' and String(el.getAttribute('type')).toLowerCase! == 'hidden'
			return null
		return KEPT_IN_TABLE[name] ? null : "moves this <{name}> to the place before the <table>"
	if up == 'colgroup' and name != 'template'
		return "does not keep a <{name}> inside a <colgroup>"

	# The checks below have the order in which the HTML parser handles a start tag.
	if name == 'form' and openElement(parent,{form: yes},{template: yes})
		return "ignores the <form> tag inside a <form>"
	let list = name == 'li' ? {li: yes} : (name == 'dd' or name == 'dt' ? {dd: yes, dt: yes} : null)
	let open = list and openElement(parent,list,LIST_STOPS)
	if open
		return "closes the outer <{open}> before this <{name}>"
	if CLOSES_P[name] and openElement(parent,{p: yes},BUTTON_SCOPE)
		return "closes the <p> before this <{name}>"
	if HEADINGS[name] and HEADINGS[up]
		return "closes the <{up}> before this <{name}>"
	if name == 'a' and openElement(parent,{a: yes},MARKERS)
		return "closes the outer <a> before this <a>"
	if name == 'button' and openElement(parent,{button: yes},SCOPE)
		return "closes the outer <button> before this <button>"
	if (name == 'option' or name == 'optgroup') and up == 'option'
		return "closes the <option> before this <{name}>"
	return null

# Gives what the HTML parser of the browser does with the HTML element `el`
# when its place or its text is invalid HTML, or null. An element that has no
# parent element gets no reason for its place.
export def invalidNesting el
	return null unless isHTML(el)
	let name = el.localName
	let reason = placeReason(el,name)
	if !reason and (TABLE_PARTS[name] or name == 'colgroup') and hasText(el)
		reason = "moves the text in this <{name}> to the place before the <table>"
	return reason

def placeOf el
	let list = [el.localName]
	let node = el.parentNode
	while node and node.nodeType == 1 and list.length < 6
		list.unshift(node.localName)
		break if node.localName.indexOf('-') > 0
		node = node.parentNode
	return list.join(' > ')

const reported = new Set

# Writes a warning for the invalid nesting of `el`, one time for each place
# and reason.
export def reportInvalidNesting el
	let reason = invalidNesting(el)
	return unless reason
	let text = "Imba: invalid HTML nesting at {placeOf(el)}: the HTML parser of the browser {reason}."
	return if reported.has(text)
	reported.add(text)
	console.warn text
