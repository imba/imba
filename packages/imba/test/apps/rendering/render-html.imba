# Outside an adoption, `renderHTML` sets the content to the HTML that the
# render function gives for each source.
test do
	let sources = []
	let render = do(source)
		sources.push(source)
		"<b>{source}</b>"
	let el = <div>
	eq el.renderHTML('hello',render,'md'), yes
	eq el.innerHTML, '<b>hello</b>'
	eq el.renderHTML('bye',render), yes
	eq el.innerHTML, '<b>bye</b>'
	eq sources.join(','), 'hello,bye'
