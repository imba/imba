tag hy-row
	def render
		<self> 'new'

tag hy-list
	def render
		<self>
			<ul> <li> <hy-row>

# The first render of the server `hy-list` removes its server content. The
# server `hy-row` stays in that removed subtree and keeps its parent node.
test "the hydrator skips a server component that a render removed" do
	document.body.insertAdjacentHTML('beforeend','<hy-list class="_ssr_"><ul><li><hy-row class="_ssr_">old</hy-row></li></ul></hy-list>')
	let list = document.body.lastElementChild
	let old = list.querySelector('hy-row')
	await imba.commit!
	eq list.textContent, 'new'
	eq old.isConnected, no
	eq old.rendered?, no
	eq old.mounted?, no
