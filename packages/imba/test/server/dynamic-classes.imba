# Checks the class names of a dynamic tag (`<{expr}.name>`, `<(expr).name>`;
# src/compiler/nodes.mjs) on the server: its element gets each static class one
# time, also when the value is an element that the tag does not make.
# test/apps/rendering/dynamic-tag-classes.imba checks the same tags in Chromium.
# Run via `npm run test-server` (also part of CI).
import assert from 'node:assert'

let failed = 0

def check name, cb
	try
		cb!
		console.log "ok - {name}"
	catch e
		failed++
		console.error "not ok - {name}"
		console.error "    {e.message}"

# Gives the class names of `el` in alphabetical order. A class name that the
# class attribute has two times is in the result two times.
def names el
	sorted(...el.className.split(/\s+/).filter(do $1))

def sorted ...items
	items.sort!.join(' ')

tag dyn-item
	<self> "item"

tag dyn-other
	css d:block
	<self> "other"

tag dyn-list
	css .body c:red
	prop kind = 'dyn-item'
	prop name = 'div'
	prop on = yes
	def make-box
		let el = <div.box> "box"
		el.flags.add('made')
		return el
	<self>
		<{kind}.body.main>
		<{name}.body .on=on>
		<(#box ||= make-box!) .body .on=on>

check "a dynamic tag gives its element each static class one time" do
	let el = <dyn-list>
	let scope = el._ns_.trim!
	let [item,plain,box] = el.children
	assert.equal names(item), sorted('body','main',scope)
	assert.equal names(plain), sorted('body','on',scope)
	assert.equal names(box), sorted('body','box','made','on',scope)

check "a new value and a change of a flag keep each class one time" do
	let el = <dyn-list>
	let scope = el._ns_.trim!
	el.on = no
	el.kind = 'dyn-other'
	el.name = 'span'
	el.render!
	let [item,plain,box] = el.children
	assert.equal item.nodeName, 'DYN-OTHER'
	assert.equal names(item), sorted(item.flags$ns.trim!,'body','main',scope)
	assert.equal names(plain), sorted('body',scope)
	assert.equal names(box), sorted('body','box','made',scope)

check "the HTML of a dynamic tag has each static class one time" do
	let el = <dyn-list>
	let scope = el._ns_.trim!
	assert.equal String(el.children[0]), "<dyn-item class=\"_ssr_ body main {scope}\">item</dyn-item>"
	assert.equal String(el.children[1]), "<div class=\"body on {scope}\"></div>"

process.exit(1) if failed
