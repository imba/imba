# Each customized built-in tag (`tag x < img`) gets the class of its native
# element, also after a tag that extends an element with the interface
# HTMLElement, the parent interface of HTMLImageElement and HTMLDivElement.
# test/server/builtin-tags.imba checks the same tags on the server.

tag builtin-section < section
	<self> "section"

tag builtin-image < img
	<self src='/u.png' alt='Ada'>

tag builtin-box < div
	<self> "box"

test "a customized built-in tag gets the class of its native element" do
	let section = imba.mount <builtin-section>
	let img = imba.mount <builtin-image>
	let box = imba.mount <builtin-box>
	eq section.nodeName, 'SECTION'
	eq img.nodeName, 'IMG'
	eq box.nodeName, 'DIV'
	assert img isa HTMLImageElement
	assert box isa HTMLDivElement
	eq img.getAttribute('src'), '/u.png'
	eq img.getAttribute('alt'), 'Ada'
	eq box.textContent, 'box'
