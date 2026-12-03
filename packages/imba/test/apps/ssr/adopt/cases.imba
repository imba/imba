# SKIP
# The cases of the adoption tests, for node and for the browser. A case has a
# root tag, a state function and an update function. The server renders the
# root with the state. In the browser, a test adopts that HTML, then applies
# the update and renders again.
import {adopt} from 'imba/adopt'
import {count,startCounting,stopCounting,created,ser,allNodes,frame,watchClasses,trapErrors} from './helpers.imba'
$node$ import {writeHTML,renderContext} from 'imba'

export const S = {}
export const CASES = []

def add name, root, state, update
	CASES.push({name: name, root: root, state: state, update: update})

def reset o
	for own k of S
		delete S[k]
	Object.assign(S, {mounts: [], setups: [], clicks: 0}, o)

export def setState name
	let c = CASES.find(do $1.name == name)
	reset(c.state!)
	return c

# ---------------------------------------------------------------------------

tag a-static
	def render
		<self>
			<header.top title="t"> <h1> "Title"
			<p.lead> "Static text"
			<ul.links>
				<li> <a href="/a"> "A"
				<li> <a href="/b"> "B"
			<hr>
			<p> "a < b & c"

add 'static', 'a-static', (do {}), (do S.x = 1)

tag a-text
	def render
		<self>
			<p.one> "Hello {S.name}"
			<p.two>
				S.first
				S.last
			<p.three> S.empty
			<p.four>
				S.empty
				S.first
				S.empty
			<p.five> S.num
			<p.six>
				"a"
				S.first
				<b> "x"
				S.last
				"z"

add 'text', 'a-text', (do {name: 'Ada', first: 'Ada', last: 'Lovelace', empty: '', num: 42}), do
	S.name = 'Grace'
	S.first = ''
	S.last = 'Hopper'
	S.empty = 'now'
	S.num = 0

tag a-attrs
	def render
		<self>
			<div.box title=S.name data-n=S.num .on=S.on .off=S.off .tone-{S.tone}> "box"
			<a href="/x/{S.id}" aria-label=S.label> "link"
			<input type='checkbox' checked=S.on>
			<input type='text' value=S.name>
			<span hidden=S.off> "shown"

add 'attrs', 'a-attrs', (do {name: 'Ada', num: 1, on: yes, off: no, tone: 'red', id: 7, label: 'Go'}), do
	S.name = 'Bo'
	S.num = 2
	S.on = no
	S.off = yes
	S.tone = 'blue'
	S.id = 8
	S.label = null

# The value attribute holds the value of these inputs. A checkbox or a radio
# button with no value attribute has the value 'on'.
tag a-values
	def render
		<self>
			<input type='checkbox' name='answer' value=S.empty>
			<input type='radio' name='pick' value=S.empty>
			<input type='hidden' name='token' value=S.token>

add 'values', 'a-values', (do {empty: '', token: 't1'}), do
	S.empty = 'x'
	S.token = ''

tag a-branches
	def render
		<self>
			if S.on
				<b.yes> "on"
			else
				<i.no> "off"
			if S.off
				<span.never> "never"
			<p> S.on ? "a" : "b"
			if S.on
				<div.wrap>
					if S.inner
						<em> "inner"
					<span> "after"
			<footer> "end"

add 'branches', 'a-branches', (do {on: yes, off: no, inner: yes}), do
	S.on = no
	S.off = yes
	S.inner = no

tag a-row
	prop item
	def render
		<self.row .done=item.done>
			<span.title> item.title
			if item.note
				<em> item.note

tag a-lists
	def render
		<self>
			<ul.plain> for item in S.items
				<li> item.title
			<ol.keyed> for item in S.items
				<li key=item.id> <a-row item=item>
			<div.none> for item in S.none
				<span> item
			<section>
				for item in S.items
					<h3> item.title
				<p> "after list"

add 'lists', 'a-lists', (do {none: [], items: [{id: 1, title: 'A', done: yes, note: 'n1'}, {id: 2, title: 'B', done: no}, {id: 3, title: 'C'}]}), do
	S.items = [S.items[2], {id: 4, title: 'D', note: 'n4'}, S.items[0]]
	S.none = ['x']

tag a-leaf
	prop label
	css c:blue
	def mount
		S.mounts.push("leaf:{label}")
	def render
		<self .big=(label.length > 3)> <span> label

tag a-mid
	prop user
	def mount
		S.mounts.push('mid')
	def render
		<self>
			<a-leaf label=user.name>
			<a-leaf label="static">
			<p> "mid {user.age}"

tag a-components
	def mount
		S.mounts.push('root')
	def render
		<self>
			<a-mid user=S.user>
			<a-leaf label=S.user.city>

add 'components', 'a-components', (do {user: {name: 'Ada', age: 36, city: 'London'}}), do
	S.user = {name: 'Al', age: 40, city: 'Paris'}

tag a-card
	def render
		<self>
			<header> <slot name="head"> "default head"
			<div.body> <slot>
			<footer> <slot name="foot"> "default foot"

tag a-slots
	def render
		<self>
			<a-card>
				<h3 slot="head"> S.title
				<p> "Hello {S.name}"
				if S.pro
					<b> "pro"
				<span> "static"
			<a-card> "only text {S.name}"

add 'slots', 'a-slots', (do {title: 'T', name: 'Ada', pro: yes}), do
	S.title = 'T2'
	S.name = 'Bo'
	S.pro = no

tag a-dynamic
	def part
		<em.part> "part {S.name}"
	def frag
		<>
			<b> "x"
			<i> S.name
	def render
		<self>
			<(part!)>
			<(S.on ? <b.dyn> "on" : null)>
			<(frag!)>
			<p> "after"

add 'dynamic', 'a-dynamic', (do {name: 'Ada', on: yes}), do
	S.name = 'Bo'
	S.on = no

tag a-fragment
	def render
		<self>
			<div.f>
				<>
					<span> "one"
					if S.on
						<span> "two"
				<p> "tail"

add 'fragment', 'a-fragment', (do {on: yes}), (do S.on = no)

tag a-svg
	def render
		<self>
			<svg.icon viewBox="0 0 10 10" width=S.size>
				<path d="M0 0L10 10">
				<circle cx=5 cy=5 r=S.r>
			<p> "after"

add 'svg', 'a-svg', (do {size: 10, r: 2}), do
	S.size = 20
	S.r = 3

tag a-events
	def bump
		S.clicks++
	def render
		<self>
			<button @click=bump> "Clicks {S.clicks}"
			<input.name bind=S.name>

add 'events', 'a-events', (do {name: 'Ada'}), (do S.name = 'Bo')

# A part of a course page: a header, a list of lessons in sections, cards and
# icons.
tag a-lesson
	prop lesson
	def render
		<self.lesson .done=lesson.done .locked=lesson.locked>
			<span.num> lesson.num
			<span.title> lesson.title
			<span.time> "{lesson.min} min"
			if lesson.locked
				<svg.lock viewBox="0 0 8 8"> <path d="M1 4h6v4H1z">

tag a-section
	prop section
	def render
		<self.section>
			<h3> section.title
			<div.lessons> for lesson in section.lessons
				<a-lesson key=lesson.id lesson=lesson>

tag a-course
	def render
		<self>
			<header.hero>
				<h1> S.course.title
				<p.desc> S.course.desc
				<a-card>
					<span slot="head"> "{S.course.count} lessons"
					<p> S.course.teacher
			<main> for section in S.course.sections
				<a-section key=section.id section=section>

def course n
	let sections = []
	let id = 0
	for s in [0 ... n]
		let lessons = []
		for l in [0 ... 6]
			id++
			lessons.push({id: id, num: id, title: "Lesson {id}", min: (id % 7) + 2, done: id % 3 == 0, locked: id % 5 == 0})
		sections.push({id: s + 1, title: "Section {s + 1}", lessons: lessons})
	{title: 'Learn JavaScript', desc: 'A course', teacher: 'Sam', count: id, sections: sections}

add 'course', 'a-course', (do {course: course(4)}), do
	S.course.sections[0].lessons[0].done = yes
	S.course.sections[1].lessons.reverse!
	S.course.title = 'Learn JS'

add 'course-big', 'a-course', (do {course: course(30)}), do
	S.course.sections[0].lessons[0].done = yes
	S.course.sections[20].lessons.reverse!

# Islands: each `a-isle` can be adopted alone, before the page.
tag a-isle
	prop label
	def setup
		S.setups.push("isle:{label}")
	def mount
		S.mounts.push("isle:{label}")
	def bump
		S.clicks++
	def render
		<self>
			<button @click=bump> "isle {label} {S.clicks}"

tag a-islands
	def setup
		S.setups.push('page')
	def mount
		S.mounts.push('page')
	def render
		<self>
			<h1> "page"
			<a-isle label="one">
			<p> "between"
			<a-isle label="two">

add 'islands', 'a-islands', (do {}), (do S.clicks = 5)

# ---------------------------------------------------------------------------

# Elements with a reference name (`$body`). A getter of the component makes
# the element, so the claim must take the server element at its place.
tag a-refs
	def mount
		S.mounts.push('refs')
	def render
		<self>
			<div$body.body>
				<p> "inside {S.label}"
				<a-leaf$leaf label=S.label>
			if S.on
				<b$flag.flag> "on"
			<span.after> "after"

add 'refs', 'a-refs', (do {label: 'Ada', on: yes}), do
	S.label = 'Eve'
	S.on = no

# Reference elements that the render reads before their place, as a render
# that reads `$nav..open?` in an `unless` block before `<a-early-nav$nav>`.
# The getter makes the element at that read, so the claim must take the
# server element then. The outer a-tree reads its `$toggle` before a nested
# a-tree that has a `$toggle` too, so a search by the class name alone finds
# the element of the nested tree. The fault `taken-early` removes the
# a-early-nav before `$nav`: its creation call then finds the server element
# of `$nav` at the cursor.
tag a-early-nav
	open? = no
	def mount
		S.mounts.push("nav {data}")
	def render
		<self .open=open?>
			<b> "nav"
			<slot>

tag a-tree
	depth = 0
	def mount
		S.mounts.push("tree {depth}")
	def render
		<self>
			<span.state> ($toggle..open? ? 'open' : 'shut')
			if depth < 1
				<a-tree depth=(depth + 1)>
			<a-early-nav$toggle data="toggle {depth}">

tag a-refs-early
	def mount
		S.mounts.push('refs-early')
	def render
		<self>
			<header.top>
				unless S.sheets
					<i.icon> ($nav..open? ? 'close' : 'menu')
				<b.kind> ($box ? 'box' : 'none')
			<a-early-nav.first data='first'>
			<a-early-nav$nav data='main'>
				<p> "menu {S.label}"
			<div$box.box> "box {S.label}"
			<a-tree>

add 'refs-early', 'a-refs-early', (do {label: 'Ada', sheets: no}), do
	S.label = 'Eve'
	S.sheets = yes

# The slot content of a button reads `$nav` before `<a-early-nav$nav>`
# renders. The button has a named slot, and a slot with fallback content in a
# reference element.
tag a-slot-btn
	def render
		<self>
			<slot name='badge'>
			<$body.main>
				<slot>
					if S.icon
						<i.icon> "i"
					if S.lbl
						<span.lbl> S.lbl

tag a-slot-early
	def render
		<self>
			unless S.sheets
				<a-slot-btn$ham.ham>
					<a-sd-leaf label=($nav..open? ? 'close' : 'menu')>
			<div.glow> "glow"
			<div.noise> "noise"
			<a-early-nav$nav data='main'>
				<p> "menu {S.label}"
			<div.container>
				<p> "page {S.label}"
				<a-slot-btn> <b> "go {S.label}"

add 'slot-early', 'a-slot-early', (do {label: 'Ada', sheets: no, icon: no, lbl: 'L'}), do
	S.label = 'Eve'
	S.sheets = yes

# A component that renders itself: its `render?` is no, so `commit` does not
# render it. It must still mount.
tag a-selfdraw
	get render?
		no
	def mount
		S.mounts.push('selfdraw')
		flags.add('mounted')

tag a-contours
	def render
		<self>
			<a-selfdraw>
			<a-selfdraw$ring>
			<p> "text"

add 'self-render', 'a-contours', (do {}), (do S.x = 1)

# Class names that a method adds before the render places the element, and
# flags of a dynamic tag.
tag a-plain
	def render
		<self> <span> "plain"

tag a-classes
	def make-div
		let el = <div.base> "view"
		el.flags.add('added')
		return el
	def make-plain
		let el = <a-plain>
		el.flags.add('typed')
		return el
	def render
		<self>
			<(#div ||= make-div!) .fixed .dyn=S.on>
			<(#plain ||= make-plain!) .wide .dyn=S.on>
			<p.plain .on=S.on> "p"

add 'classes', 'a-classes', (do {on: yes}), (do S.on = no)

# A component with a class field that its init sets. Its `unmount` reads the
# field. The faulty server HTML has it where the browser render has none.
tag a-field
	els = {}
	def unmount
		for own name, el of els
			S.mounts.push("field {name}")
	def render
		<self> <i> "field"

# `<global>` and `<teleport>`: the server writes the element of each hook and
# no content. After the adoption the hooks add their listeners, and the
# browser renders their content into the body and into `#modal`, as a client
# render does.
tag a-modal
	def mount
		S.mounts.push('modal')
	def render
		<self> <p> "modal {S.label}"

tag a-teleports
	def hit
		S.hits++
	def render
		<self>
			<p.before> "before"
			<global @hit=hit>
			<global.overlay> <b.glob> "glob {S.label}"
			<teleport to="#modal"> <a-modal>
			<span.after> "after {S.label}"

add 'teleports', 'a-teleports', (do {label: 'Ada', hits: 0}), (do S.label = 'Eve')

# Content set with `innerHTML=` and with the `src` of an `<svg>`: the server
# writes the hash of the content in `data-ssr-h`. The browser keeps the server
# nodes when it sets a value with the same hash. The adoption takes the child
# nodes that follow such content, as `section.intro` has.
tag a-mark
	def render
		<self> <svg.mark src=S.mark>

tag a-regions
	def render
		<self>
			<article.md innerHTML=S.md>
			<div.empty innerHTML=S.empty>
			<span.ico innerHTML=S.icon>
			<section.intro innerHTML=S.intro>
				<button.copy> "Copy"
				"by {S.label}"
			<a-mark>
			<p.after> "after {S.label}"

const MD = '<h3>Start</h3>\n<p>Learn <b>Imba</b> with <a href="/docs?a=1&amp;b=2">the docs</a>.<br>Next line</p>\n<ul><li>one</li><li>two &amp; three</li></ul>'
const MARK = {type: 'svg', attributes: {viewBox: '0 0 8 8', fill: 'none'}, content: '<rect width="8" height="8"></rect><circle cx="4" cy="4" r="2"></circle>'}
const MARK2 = {type: 'svg', attributes: {viewBox: '0 0 8 8', fill: 'none'}, content: '<path d="M0 0L8 8"></path>'}

add 'regions', 'a-regions', (do {md: MD, empty: '', icon: '<svg viewBox="0 0 10 10"><path d="M0 0h10v10z"></path></svg>', intro: '<em>Intro</em> text', mark: MARK, label: 'Ada'}), do
	S.label = 'Eve'
	S.md = MD + '<p>new</p>'
	S.mark = MARK2

# A component that extends a native element. The server writes its `is`
# attribute. In a browser with customized built-in elements, a new element of
# the component has no `is` attribute.
tag a-native-btn < button
	prop label
	def render
		<self .on=S.on> label

tag a-native
	def render
		<self>
			<a-native-btn.go label=S.label>
			<p.after> "after {S.label}"

add 'native', 'a-native', (do {label: 'Go', on: yes}), do
	S.label = 'Stop'
	S.on = no

# Dynamic tags whose value is a string, as a view that returns a text: the
# browser takes the server text node.
def word kind
	return S.name if kind == 'name'
	return S.empty if kind == 'empty'
	return S.num if kind == 'num'
	null

tag a-dyntext
	def render
		<self>
			<p.one>
				<word('name')>
				<b> "after"
			<p.two>
				"start "
				<word('name')>
				" end"
			<p.three>
				<word('empty')>
				<i> "x"
			<p.four> <word('num')>

add 'dyntext', 'a-dyntext', (do {name: 'Ada', num: 42, empty: ''}), do
	S.name = 'Eve'
	S.num = 43
	S.empty = 'now'

# Fallback content: what a `<slot>` renders when the component gets no
# children. One element, a list in an element, static elements, two `if`
# blocks in an element of the render, and the same in a dynamic tag.
tag a-fb-one
	def render
		<self> <slot> <div.one> "one {S.name}"

tag a-fb-list
	def render
		<self>
			<slot>
				<div.l> for x in S.items
					<span> x

tag a-fb-two
	def render
		<self>
			<slot>
				<i> "a"
				<b> "b {S.name}"

tag a-fb-ifs
	def render
		<self>
			<div.body>
				<slot>
					if S.icon
						<i.icon> "i"
					if S.name
						<span.lbl> S.name

tag a-fb-dyn
	def render
		<self>
			<{S.link ? 'a' : 'div'}.body>
				<slot>
					if S.icon
						<i.icon> "i"
					if S.name
						<span.lbl> S.name

tag a-fallback
	def render
		<self>
			<a-fb-one>
			<a-fb-list>
			<a-fb-two>
			<a-fb-ifs>
			<a-fb-dyn>
			<a-fb-one> <p.given> "given {S.name}"
			<a-fb-dyn> <p.given> "given"

add 'fallback', 'a-fallback', (do {name: 'Ada', items: ['x','y'], icon: no, link: no}), do
	S.name = 'Eve'
	S.items = ['x','y','z']
	S.icon = yes

# A dynamic tag name that names a plain element
tag a-dynname
	def render
		<self>
			<{S.link ? 'a' : 'div'}.box title=S.name>
				<span> S.name
				<b> "x"
			<p> "after"

add 'dynname', 'a-dynname', (do {name: 'Ada', link: no}), do
	S.name = 'Eve'
	S.link = yes

# Dynamic tags whose expression makes a tag: in an `if` branch, after another
# element of a branch, in a nested branch, in a branch of `<self>`, and in a
# method that returns a dynamic tag with a branch. The made tag takes the
# server node at the place of its dynamic tag.
def same el
	el

tag a-made
	def turn
		let el = #turn ||= <div.turn>
		<(el) .open=S.on>
			if S.on
				<(same(<p.in-turn> "turn {S.name}")) .box>
	def render
		<self>
			<div.one>
				if S.on
					<(same(<p.made> "one {S.name}")) .box>
			<div.two>
				if S.on
					<b> "first"
					<(same(<p.made> "two")) .box>
			<div.three>
				if S.on
					if S.name
						<(same(<p.made> "three")) .box>
			if S.on
				<(same(<p.made.four> "four")) .box>
			<(turn!)>

add 'made', 'a-made', (do {on: yes, name: 'Ada'}), (do S.name = 'Eve')

# Dynamic tags in the content of a slot: an element, a component and a text
# that a method returns, in a named slot, with a key, in an `if` block and in
# a list.
tag a-sd-leaf
	prop label
	def render
		<self> <i> label

tag a-slotdyn
	def icon
		<span.icon> "icon {S.name}"
	def leaf
		<a-sd-leaf label=S.name>
	def text
		S.name
	def row x
		<b.row> x
	def render
		<self>
			<a-card>
				<(icon!) slot="head">
				<(icon!)>
				<(leaf!)>
				<(text!)>
				<(icon!) key=S.k>
				if S.on
					<(icon!)>
				for x in S.items
					<(row(x))>
			<a-card> <(icon!)>
			<p.after> "after {S.name}"

add 'slotdyn', 'a-slotdyn', (do {name: 'Ada', on: yes, items: ['x','y'], k: 1}), do
	S.name = 'Eve'
	S.on = no
	S.items = ['x','y','z']
	S.k = 2

# The fallback content of a slot holds a list of stats that methods of other
# objects return. A stat is a component with a slot. Its content is a
# component, two tags that methods return, or a list of stats.
tag a-stat
	def render
		<self> <slot>

class AStatProp
	def constructor name
		key = name
	def icon
		<i.icon> key
	def label
		<span.lbl> "{key} {S.label}"
	def stat
		<a-stat data-name=key>
			<(icon!)>
			<(label!)>

class ATeachersProp
	def stat
		<a-stat.teachers> <a-sd-leaf label=S.label>

class ALabelsProp
	def stat
		return null unless S.labels.length
		<a-stat.labels>
			for lbl of S.labels
				<a-stat.ostat>
					<i.icon> lbl
					<span> lbl

tag a-stats
	def render
		<self.ostats>
			<slot>
				<div.list> for p in S.props
					<(p.stat!)>

tag a-stats-page
	def render
		<self>
			<h1> "page"
			<a-stats>

def statProps
	[new ATeachersProp, new AStatProp('duration'), new AStatProp('level'), new ALabelsProp, new AStatProp('certs')]

add 'stats', 'a-stats-page', (do {label: 'Ada', labels: ['Hot'], props: statProps!}), do
	S.label = 'Eve'
	S.labels = ['Hot','New']

# Roots with a static class and a flag that the update turns off. The server
# writes both in the class of the root. `a-root-ns` has a style, so its class
# also has the style class of the tag.
tag a-root-cls
	def render
		<self.rootcls .on=S.on>
			<p .on=S.on> "flag {S.label}"

tag a-root-ns
	css c:blue
	def render
		<self.rootcls .on=S.on>
			<p .on=S.on> "flag {S.label}"

add 'root-class', 'a-root-cls', (do {label: 'Ada', on: yes}), do
	S.label = 'Eve'
	S.on = no

add 'root-class-ns', 'a-root-ns', (do {label: 'Ada', on: yes}), do
	S.label = 'Eve'
	S.on = no

# A method makes a tag that no render places, then returns a tag with the same
# name.
tag a-drop-icon
	prop name
	def render
		<self> <i> name

tag a-drop
	def gated
		<a-drop-icon name="gated {S.label}">
	def lock
		if S.gated
			<a-drop-icon name='keyhole'>
			<gated()>
	def render
		<self>
			<div.row>
				<span> "row {S.label}"
				<lock()>
				<em> "end"

add 'dropped', 'a-drop', (do {label: 'Ada', gated: yes}), do
	S.label = 'Eve'

# The same shape with a plain element in place of the component.
tag a-drop-el
	def gated
		<b.gate> "gated {S.label}"
	def lock
		if S.gated
			<b.gate> "keyhole"
			<gated()>
	def render
		<self>
			<div.row>
				<span> "row {S.label}"
				<lock()>
				<em> "end"

add 'dropped-el', 'a-drop-el', (do {label: 'Ada', gated: yes}), do
	S.label = 'Eve'

# Nodes that code adds outside a render during the adoption. `a-out-self`
# appends a node to itself in `rendered`. `a-outside` appends a node to its
# element `$box` in `rendered`. The claim keeps these nodes.
tag a-out-self
	prop label
	def rendered
		unless #note
			#note = <i.note> "note"
			appendChild(#note)
	def render
		<self> <b> label

tag a-outside
	def rendered
		unless #tag
			#tag = <i.tag> "tag"
			$box.appendChild(#tag)
	def render
		<self>
			<a-out-self label=S.name>
			<div$box.box> <b> "box"
			<p.after> "after {S.name}"

add 'outside', 'a-outside', (do {name: 'Ada'}), (do S.name = 'Eve')

# Content that `renderHTML` sets from a source text. The server writes the
# hash of the source in `data-ssr-s`. The browser keeps the server nodes when
# it sets the same source, and does not call the render function. In the
# browser, the setter changes the links after the call, also the server links.
def renderSource source
	S.sourceRenders++
	return '' unless source
	let html = source.replace(/\*\*(.+?)\*\*/g,'<b>$1</b>').replace(/\[(.+?)\]\((.+?)\)/g,'<a href="$2">$1</a>')
	return "<p>{html}</p>"

extend class Element
	set srcmd value
		if #srcmd =? value
			renderHTML(value,renderSource,'case-md')
			# the server DOM does not query elements
			if $web$
				for a in querySelectorAll('a')
					a.target = '_blank'

tag a-sources
	def render
		<self>
			<article.src srcmd=S.src>
			<div.none srcmd=S.none>
			<p.after> "after {S.label}"

const SRC = 'Learn **Imba** with [the docs](/docs).'

# The server HTML of an `<article.src>` whose content a server sets with
# `innerHTML=`. The server writes the hash of that HTML.
export def innerHTMLArticle html
	let el = <article.src>
	el.innerHTML = html
	writeHTML(el,adoptable: yes).html

add 'sources', 'a-sources', (do {src: SRC, none: '', label: 'Ada', sourceRenders: 0}), do
	S.label = 'Eve'
	S.src = SRC + ' **new**'

# Elements with `ease` that the server HTML shows: a component with
# `<self ease>`, an element in a branch, a tag that a method returns, and the
# items of a keyed list and of a list without keys. The update adds an
# element and a component with `ease`. A card writes the calls of its enter
# hooks to S.hooks, and the root writes each enter event to S.events.

# The run (`app` or `fresh`) that holds `el`
def rootOf el
	el.closest('[data-root]')..dataset.root or 'out'

# The name of an element with `ease` in S.events
def easeName el
	return "card {el.data}" if el.localName == 'a-ease-card'
	let kind = ['tip','badge','item','idx','more'].find do el.classList.contains($1)
	return "{kind} {el.textContent}" if kind == 'item' or kind == 'idx'
	return kind

tag a-ease-card
	css o:1 @off:0 ease:400ms
	def transition-in-init t
		S.hooks.push("{data} init {rootOf(self)}")
	def transition-in t
		S.hooks.push("{data} in {rootOf(self)}")
	def transition-in-end t
		S.hooks.push("{data} end {rootOf(self)}")
	def render
		<self ease> <span> "card {data} {S.label}"

tag a-eased
	css .tip, .badge, .item, .idx, .more o:1 @off:0 ease:400ms
	def badge
		<b.badge ease> "badge {S.label}"
	def entered e
		S.events.push("{easeName(e.target)} {e.type} {rootOf(e.target)}")
	def render
		<self @in=entered @inend=entered>
			<a-ease-card data='one'>
			if S.open
				<p.tip ease> "tip {S.label}"
			<(badge!)>
			<ul> for item in S.items
				<li.item key=item ease> item
			<ol> for item in S.items
				<li.idx ease> item
			if S.more
				<p.more ease> "more {S.label}"
				<a-ease-card data='two'>

add 'eased', 'a-eased', (do {label: 'Ada', open: yes, items: ['x','y'], more: no, hooks: [], events: []}), do
	S.label = 'Eve'
	S.more = yes

# The label of an element with `ease` in the checks of case `eased`
def easeLabel el
	return "card {el.data}" if el.localName == 'a-ease-card'
	let kind = ['tip','badge','item','idx','more'].find do el.classList.contains($1)
	"{el.localName}.{kind}"

# The state of case `eased` in `app`: the animations that are not in
# `before`, the opacity of each element with `ease`, the calls of the enter
# hooks of the cards, and the enter events.
def easeState app, before
	{
		hooks: S.hooks.slice!
		events: S.events.slice!
		anims: global.document.getAnimations!.filter(do(a) !before.has(a) and a.effect..target and app.contains(a.effect.target)).map(do(a) "{easeLabel(a.effect.target)} {a.transitionProperty}")
		opacity: Array.from(app.querySelectorAll('._ease_')).map(do(el) "{easeLabel(el)} {global.getComputedStyle(el).opacity}")
	}

# The elements with `ease` of the server HTML of case `eased`
const EASED = ['badge','card one','idx x','idx y','item x','item y','tip']

# Returns the names of the checks of case `eased` that fail for the result
# `r` of `runCase`. The adoption starts no animation, and each element with
# `ease` is at its end opacity. Each one has one `in` and one `inend` event,
# as in a client render, and the card has its three enter hooks. After the
# update, the new elements enter with their transition, and no element of
# the adoption enters again.
export def easeFaults r
	let e = r.ease
	let a = r.easeAfter
	let appEvents = do(s) s.events.filter(do $1.endsWith(' app')).map(do $1.slice(0,-4))
	let fails = []
	fails.push('animations') if e.anims.length
	fails.push('opacity') unless e.opacity.length == EASED.length and e.opacity.every(do $1.endsWith(' 1'))
	fails.push('events') unless appEvents(e).sort!.join! == EASED.flatMap(do [$1 + ' in',$1 + ' inend']).sort!.join!
	fails.push('hooks') unless e.hooks.join! == 'one init app,one in app,one end app'
	fails.push('events after the update') unless appEvents(a).filter(do $1.endsWith(' in')).sort!.join! == 'card two in,more in'
	fails.push('animations after the update') unless a.anims.includes('p.more opacity') and a.anims.includes('card two opacity')
	fails.push('hooks after the update') unless a.hooks.includes('two in app')
	return fails

# ---------------------------------------------------------------------------

# Texts next to elements in a branch. The code of a branch makes the elements
# of the branch before it places the texts of the branch. The second branch
# has a component and a tag that a method returns after a text.
tag a-mixed-tag
	def render
		<self> <i> "tag {S.label}"

tag a-mixed
	def mark
		<em.mark> "mark {S.label}"
	def render
		<self>
			<summary.more>
				if S.narrow
					<div.pair>
						<span.m> "more"
						<span.l> "less"
				else
					"Show "
					<span.m> "more"
					<span.l> "less"
					"..."
			<p.by>
				if S.label
					"by "
					<a-mixed-tag>
					" with "
					<(mark!)>
					" and "
					<b> S.label
			<p.after> "after {S.label}"

add 'mixed', 'a-mixed', (do {narrow: no, label: 'Ada'}), do
	S.narrow = yes
	S.label = 'Eve'

# Lists in a branch, next to texts: a list after a text, a list alone, a
# keyed list after a text, and an element, a text and an element. The code of
# a branch makes the items of its lists before it places the texts.
tag a-mixed-lists
	def render
		<self>
			<p.l1>
				if S.on
					"Items: "
					for item in S.items
						<b> item
					"end"
			<p.l2>
				if S.on
					for item in S.items
						<i> item
			<ol.l3>
				if S.on
					"keys: "
					for item in S.items
						<li key=item> item
					"."
			<p.l4>
				if S.on
					<u> "u"
					"text"
					<s> "s"
			<p.after> "after"

add 'mixed-lists', 'a-mixed-lists', (do {on: yes, items: ['x','y']}), do
	S.items = ['x','y','z']

# Fragments, empty places and texts that methods return, in a branch after a
# text: a fragment that a method returns, a method that returns null, an
# inline fragment, a text that a method returns, and an `if` in the branch
# that has no node before an element. Then a list of fragments that a method
# returns, in order and in a branch. The update changes the texts that the
# render contexts keep.
tag a-mixed-parts
	def frag
		<>
			"f "
			<b.f> "x"
	def pair x
		<>
			"p "
			<b.p> x
	def maybe
		S.extra ? <u.maybe> "u" : null
	def label
		"label {S.name}"
	def render
		<self>
			<p.f>
				if S.on
					"t "
					<(frag!)>
					<(maybe!)>
					" end"
			<p.i>
				if S.on
					"t "
					<>
						<b.i> "x"
						"y"
						<i.i> S.name
			<p.r>
				if S.on
					"t "
					<(label!)>
					" e"
			<p.n>
				if S.on
					"t"
					if S.extra
						<i.n> "i"
					<u.n> "u"
			<p.k>
				for x in S.items
					<(pair(x))>
			<p.kb>
				if S.on
					"t "
					for x in S.items
						<(pair(x))>
			<p.after> "after {S.name}"

add 'mixed-parts', 'a-mixed-parts', (do {on: yes, extra: no, name: 'Ada', items: ['x','y']}), do
	S.extra = yes
	S.name = 'Eve'
	S.items = ['x','y','z']

# Nodes that a call site keeps, in a fragment that a method returns: a text
# that a method returns, a text, and an empty `if`. The code places such a
# fragment after it made the children, in a branch (`p.f`) and after a text
# (`p.o`). The claim makes these nodes new, and each one takes the place of its
# server node.
tag a-mixed-new
	def label
		"label {S.name}"
	def frag
		<>
			"f "
			<(label!)>
			<i.n> S.name
			S.name
			if S.extra
				<i.x> "x"
	def render
		<self>
			<p.f>
				if S.on
					"t "
					<(frag!)>
			<p.o>
				"o "
				<(frag!)>
			<p.after> "after {S.name}"

add 'mixed-new', 'a-mixed-new', (do {on: yes, extra: no, name: 'Ada'}), do
	S.extra = yes
	S.name = 'Eve'

# An empty `if` before a tag that a method returns as null, in a branch. The
# creation call of the tag comes first, and it takes the first empty comment
# of the server, which is the place of the `if`.
tag a-mixed-empty
	def maybe
		S.extra ? <u.maybe> "u" : null
	def render
		<self>
			<p.e>
				if S.on
					"t "
					if S.extra
						<i.e> "i"
					<(maybe!)>
			<p.after> "after"

add 'mixed-empty', 'a-mixed-empty', (do {on: yes, extra: no}), do
	S.extra = yes

# Tags that a method makes and that no render places in the adoption, before
# elements in order. The creation call of such a tag takes the server element
# of the next element with its tag name, so the claim makes that element
# again. The update places the tags that the methods made.
tag a-mixed-dropped
	def m
		let t = <b.x> "never {S.label}"
		S.show ? t : null
	def n
		let t = <b.y> "never {S.label}"
		S.show ? t : null
	def render
		<self>
			<p.d>
				<(m!)>
				<b.x> "real {S.label}"
			<p.e>
				<(n!)>
				<b.y> "real {S.label}"
				<u> "u"
			<p.after> "after"

add 'mixed-dropped', 'a-mixed-dropped', (do {label: 'Ada', show: no}), do
	S.label = 'Eve'
	S.show = yes

# Keyed lists in the slot of a component and in an element: fragment items
# with a text and an element, fragments that a method returns, and fragment
# items of a list in a branch after a text. A keyed list in order places each
# item after its children; in a slot, the list has no parent node then.
tag a-mixed-box
	def render
		<self> <slot>

tag a-mixed-slot
	def pair x
		<>
			<b.p> x
			<i.p> "i"
	def render
		<self>
			<a-mixed-box.k>
				for x in S.items
					<fragment key=x>
						"x {x} "
						<b.k> x
			<a-mixed-box.m>
				for x in S.items
					<(pair(x))>
			<a-mixed-box.b>
				if S.on
					"t "
					for x in S.items
						<fragment key=x> <b.b> x
			<p.k>
				for x in S.items
					<fragment key=x>
						"x {x} "
						<b.k> x
			<p.after> "after {S.name}"

add 'mixed-slot', 'a-mixed-slot', (do {on: yes, name: 'Ada', items: ['x','y']}), do
	S.name = 'Eve'
	S.items = ['x','y','z']

# An `if` branch with one element at the end of its parent, and an `if`
# branch with one element before a text. In the faults, the server has an
# empty comment in place of the element of the branch.
tag a-branch-end
	def render
		<self>
			<div.last>
				<p.lead> "lead {S.name}"
				if S.on
					<b.dyn> "on"
			<div.text>
				<p.lead> "lead"
				if S.on
					<i.dyn> "on"
				"tail {S.name}"

add 'branch-end', 'a-branch-end', (do {on: yes, name: 'Ada'}), do
	S.name = 'Eve'

# Loops whose body ends with a text or a value (`"{item} "`, `item`): each
# item is a node, and the server writes `<!--|-->` between two texts. In an
# `if` branch, and in a fragment that the code places later, the code places
# the list after the other nodes of the branch.
tag a-loop-text
	def render
		<self>
			<p.order>
				"a "
				for item in S.items
					"{item} "
				"b"
			<p.branch>
				if S.on
					"a "
					for item in S.items
						"{item} "
			<p.alone>
				if S.on
					for item in S.items
						"{item} "
			<p.values>
				<b> "n"
				if S.on
					<i> "i"
					for item in S.vals
						item
					"end"
			<p.frag>
				if S.on
					<>
						"f "
						for item in S.items
							"{item}-"
			<p.after> "after {S.name}"

add 'loop-text', 'a-loop-text', (do {on: yes, name: 'Ada', items: ['x','y'], vals: [1,null,2]}), do
	S.name = 'Eve'
	S.items = ['x','y','z']
	S.vals = [1,null,2,3]

# A root whose call site gives it classes: a static class and an inline style.
# The server and the browser make this root with `siteRoot` (`S.site`), as an
# app makes its root with one function on both sides.
tag a-root-site
	def render
		<self.rootcls .on=S.on>
			<p .on=S.on> "site {S.label}"

export def siteRoot
	new <a-root-site.rootsite[c:blue]>

add 'root-site', 'a-root-site', (do {label: 'Ada', on: yes, site: yes}), do
	S.label = 'Eve'
	S.on = no

# A `details` that the visitor can open or close before the adoption. The open
# state of `.mod` is a field of the component, and `toggled` takes the state
# of the element. `.other` has no handler.
tag a-details
	expanded = no
	def toggled e
		expanded = e.target.open
		S.toggles.push("{e.constructor.name} {e.target.open ? 'open' : 'closed'}")
	def render
		<self>
			<details.mod open=expanded @toggle=toggled>
				<summary> "Module {S.label}"
				if expanded
					<ul> <li> "row"
				else
					<a href="/l1"> "Lesson"
			<details.other open=S.otherOpen>
				<summary> "Other"
				<p> "text"

add 'details', 'a-details', (do {label: 'Ada', otherOpen: yes, toggles: []}), do
	S.label = 'Eve'

# A component whose `rendered` hook reads its class with `className`, as code
# that does not use the flags of Imba. In a client render, the hook sees the
# classes of the render.
tag a-hook-class
	def rendered
		S.seen.push(String(className).split(/\s+/).filter(Boolean).sort!.join(' '))
	def render
		<self.hook .on=S.on>
			<p .on=S.on> "hook {S.label}"

add 'hook-class', 'a-hook-class', (do {label: 'Ada', on: yes, seen: []}), do
	S.label = 'Eve'
	S.on = no

# A root whose first render in the browser fails with an error before its
# template when `S.fail` is set.
tag a-throw-root
	def render
		if S.fail
			throw new Error('render failed')
		<self.troot .on=S.on>
			<p .on=S.on> "text {S.label}"

add 'throw-root', 'a-throw-root', (do {label: 'Ada', on: yes}), do
	S.label = 'Eve'

# A component whose render adds a class with `classList` after its template,
# as code that does not use the flags of Imba. Only the browser adds the
# class, so in an adoption the change shows in the class of the page.
tag a-direct-class
	def render
		<self.dbox>
			<p> "direct {S.label}"
		classList.add('direct') if global.matchMedia

add 'direct-class', 'a-direct-class', (do {label: 'Ada'}), do
	S.label = 'Eve'

# Waits `ms` milliseconds without a break, as a render with much work.
def busy ms
	let t = global.performance.now!
	while global.performance.now! - t < ms
		yes

def waitItems n
	let list = []
	let i = 0
	while i < n
		i++
		list.push({id: i, label: "Item {i}", on: i % 2 == 0})
	return list

# Items whose render takes `S.work` milliseconds. Each render of an item
# records where it ran: in the first render of the root (`root1`), in a later
# render of the root (`root2`), or in a task of the adoption (`step`). With
# `S.times`, the item also records the time of its mount and the times before
# and after the work of its render.
tag a-wait-item
	prop item
	def mount
		S.mounts.push("item {item.id}")
		S.times..push(['mount',item.id,global.performance.now!])
	def render
		S.times..push(['render',item.id,global.performance.now!])
		busy(S.work) if S.work
		S.times..push(['rendered',item.id,global.performance.now!])
		S.renders.push("{item.id} {S.inRoot ? 'root' + S.rootRenders : 'step'}")
		<self.witem .on=item.on .k{item.id % 3}>
			<span> item.label

tag a-wait-root
	def render
		S.rootRenders++
		S.inRoot = yes
		<self.wroot>
			for item in S.items
				<a-wait-item key=item.id item=item>
		S.inRoot = no

def waitState n
	{items: waitItems(n), work: 0, renders: [], times: null, rootRenders: 0, inRoot: no}

def waitUpdate
	S.items[0].on = !S.items[0].on

add 'defer-mount', 'a-wait-root', (do waitState(8)), waitUpdate
add 'step-gaps', 'a-wait-root', (do waitState(32)), waitUpdate
add 'wait-40', 'a-wait-root', (do waitState(40)), waitUpdate

# Items with a button in a child component, beside the link of the item. The
# handlers and the mounts record their order in `S.hits`.
tag a-tap-btn
	prop item
	def hit kind
		S.hits.push("{kind} {item.id}")
	def mount
		S.hits.push("mount btn {item.id}")
	def render
		<self.tbtn>
			<button.b @pointerdown=hit('pointerdown') @click=hit('click')> item.label

tag a-tap-item
	prop item
	def hit kind
		S.hits.push("{kind} {item.id}")
	def mount
		S.hits.push("mount item {item.id}")
	def render
		<self.titem .on=item.on>
			<a-tap-btn item=item>
			<a.next href="/next-{item.id}" @click=hit('link')> "Next"

tag a-tap-root
	def render
		<self.troot>
			for item in S.items
				<a-tap-item key=item.id item=item>

add 'tap', 'a-tap-root', (do {items: waitItems(6), hits: []}), do
	S.items[0].on = !S.items[0].on

# ---------------------------------------------------------------------------

# A new client render of the root of case `c`, not in the document.
export def newRoot c
	S.site ? siteRoot! : <{c.root}>

# The server HTML of the root of case `name`, with the adoption marks.
export def caseHTML name
	let c = setState(name)
	renderContext.context = null
	writeHTML(newRoot(c),adoptable: yes).html

# An element of the server HTML of a page that holds the HTML of one run.
# `data-changed` tells whether a fault changed the HTML of its case.
export def runElement id, html, changed = null
	let attrs = changed === null ? '' : " data-changed=\"{changed ? 'yes' : 'no'}\""
	"<div id=\"{id}\" data-root=\"app\"{attrs}>{html}</div>"

# The content of the hooks of case `teleports`: tag, sorted classes and text
# of each `b.glob`, and each `a-modal` in `#modal` as text.
def copies
	{
		glob: Array.from(global.document.querySelectorAll('b.glob')).map(do(b) b.localName + '|' + Array.from(b.classList).sort!.join(' ') + '|' + b.textContent)
		modal: Array.from(global.document.querySelectorAll('#modal > a-modal')).map(do(m) ser(m))
	}

def label node
	return node.localName if node.nodeType == 1
	(node.nodeType == 3 ? '#text ' : '#comment ') + JSON.stringify(node.data.slice(0,24))

# Adopts the server HTML of case `name` in the element with the id `id`.
# Then it compares the page with a client render of the same state, before
# and after the update of the case. It returns the values that the tests
# check. At the end, the run removes its elements: later commits must not
# render them with the state of another case.
export def runCase id, name
	let c = setState(name)
	let app = global.document.getElementById(id)
	let root = app.firstElementChild
	let fresh = global.document.createElement('div')
	fresh.dataset.root = 'fresh'
	global.document.body.appendChild(fresh)
	let errors = trapErrors!
	let res = {}
	try
		let before = allNodes(root)
		res.upgraded = root.constructor !== global.HTMLElement
		let bodyBefore = new Set(allNodes(global.document.body))
		# The server nodes that the adoption inserts again (moves). A moved node
		# loses the focus, the caret and the selection, and a moved scroll
		# container loses its scroll position.
		let serverNodes = new Set(before)
		let moves = new global.MutationObserver(do yes)
		moves.observe(global.document.body,childList: yes, subtree: yes)
		let classes = watchClasses(global.document.body)
		let animsBefore = name == 'eased' ? new Set(global.document.getAnimations!) : null
		let result = null
		startCounting!
		adopt(root,dev: yes, done: do(r) result = r)
		stopCounting!
		let moved = new Set
		for m in moves.takeRecords!
			for node in Array.from(m.addedNodes)
				moved.add(node) if serverNodes.has(node)
		moves.disconnect!
		res.moved = moved.size
		res.movedNodes = Array.from(moved).slice(0,8).map(label)
		res.classWrites = classes.end(serverNodes)
		res.count = Object.assign({},count)
		res.created = created!
		res.doneAtReturn = !!result
		res.stats = result and {claimed: result.claimed, created: result.created, repaired: result.repaired}
		res.kinds = result ? result.report.map(do $1.kind) : null
		res.total = before.length
		res.kept = before.filter(do $1.isConnected and root.contains($1)).length
		res.mounted = root.mounted?
		# the calls of the render function of `renderHTML` (case `sources`)
		res.sourceRenders = S.sourceRenders
		res.ease = easeState(app,animsBefore) if name == 'eased'
		# the nodes that the adoption added, in the root and outside it (the
		# content of teleports)
		let added = allNodes(global.document.body).filter(do !bodyBefore.has($1))
		res.addedInRoot = added.filter(do root.contains($1)).length
		res.addedOutside = added.length - res.addedInRoot
		if name == 'teleports'
			global.dispatchEvent(new CustomEvent('hit'))
			res.hits = S.hits
		let mountsAdopted = S.mounts.slice!
		let seenAdopted = S.seen ? S.seen.slice! : null
		# a new client render with the same state
		setState(name)
		let freshRoot = imba.mount(newRoot(c),fresh)
		# the elements with `ease` of the client render enter when the render
		# places them, and their enter ends in a promise callback
		await frame! if name == 'eased'
		res.mounts = {adopted: mountsAdopted, fresh: S.mounts.slice!}
		res.seen = {adopted: seenAdopted, fresh: S.seen ? S.seen.slice! : null}
		if name == 'root-site'
			res.color = global.getComputedStyle(root).color
			res.colorFresh = global.getComputedStyle(freshRoot).color
		res.adopted = ser(app)
		res.expected = ser(fresh)
		res.copies = copies! if name == 'teleports'
		if name == 'events'
			root.querySelector('button').click!
			root.querySelector('button').click!
			res.clicks = S.clicks
			let input = root.querySelector('input')
			input.value = 'Typed'
			input.dispatchEvent(new Event('input', bubbles: yes))
			res.bound = S.name
			setState(name)
		# a later update: both roots render the new state
		c.update!
		startCounting!
		await imba.commit!
		await frame!
		stopCounting!
		res.updateCreated = created!
		res.easeAfter = easeState(app,animsBefore) if name == 'eased'
		res.adoptedAfter = ser(app)
		res.expectedAfter = ser(fresh)
		res.copiesAfter = copies! if name == 'teleports'
		res.keptAfterUpdate = before.filter(do $1.isConnected and root.contains($1)).length
	finally
		stopCounting!
		app.remove!
		fresh.remove!
		await imba.commit!
		res.errors = errors.stop!
	return res
