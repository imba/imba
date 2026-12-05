# The element of a dynamic tag (`<{expr}.name>`, `<(expr).name>`) gets each
# static class one time, also when the value is an element that the tag does
# not make. test/server/dynamic-classes.imba checks the same tags on the server.

# Gives the class names in the class attribute of `el` in alphabetical order. A
# class name that the attribute has two times is in the result two times.
def names el
	sorted(...(el.getAttribute('class') or '').split(/\s+/).filter(do $1))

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

let app = imba.mount <dyn-list>
let scope = app._ns_.trim!

test "a dynamic tag gives its element each static class one time" do
	let [item,plain,box] = app.children
	eq names(item), sorted('body','main',scope)
	eq names(plain), sorted('body','on',scope)
	eq names(box), sorted('body','box','made','on',scope)

test "a new value and a change of a flag keep each class one time" do
	app.on = no
	app.kind = 'dyn-other'
	app.name = 'span'
	app.render!
	let [item,plain,box] = app.children
	eq item.nodeName, 'DYN-OTHER'
	eq names(item), sorted(item.flags$ns.trim!,'body','main',scope)
	eq names(plain), sorted('body',scope)
	eq names(box), sorted('body','box','made',scope)
