# A named element (`<div$name>`) gets a getter on its tag, which makes the
# element with its classes and content. Where the compiler cannot make that
# getter, it gives an error.
tag app-named
	prop name = 'section'
	prop items = [1,2]
	def render
		<self>
			<{name}.box>
				<$inDynamic.label> "Home"
			for item in items
				<$inLoop> item
			<$keyed key=name>
	def build
		<$outsideRender>

# @error 279-289 named element inside a dynamic parent
# @error 330-337 named element inside a loop
# @error 348-354 named element with a key
# @error 379-393 named element outside the render method
