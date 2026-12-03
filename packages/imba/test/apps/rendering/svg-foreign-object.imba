# The children of foreignObject are HTML elements, as in the HTML parser. A child
# whose own name is an SVG name, such as svg, is an SVG element.
# test/server/element-names.imba checks the same tags on the server.

tag fo-label
	<self> "label"

tag app-root
	prop show = yes
	prop items = [1,2]
	<self>
		<svg width=200 height=200>
			<foreignObject width=200 height=200>
				<div.box title='t'> "box"
				if show
					<p> "p"
				for item in items
					<span> item
				<fo-label>
				<svg> <circle r=1>

let app = imba.mount <app-root>

test "a child of foreignObject is an HTML element" do
	let [div,p,one,two,label,inner] = app.querySelector('foreignObject').children
	ok div isa HTMLDivElement
	eq div.title, 't'
	ok p isa HTMLParagraphElement
	ok one isa HTMLSpanElement
	ok two isa HTMLSpanElement
	ok label isa HTMLElement
	eq label.textContent, 'label'
	ok inner isa SVGSVGElement
	ok inner.firstChild isa SVGCircleElement

test "an HTML child of foreignObject has a layout box" do
	let div = app.querySelector('foreignObject .box')
	ok div.getBoundingClientRect!.height > 0
