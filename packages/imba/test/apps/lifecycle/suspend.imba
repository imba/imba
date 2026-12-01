let renders = 0

tag suspend-app
	prop msg = 'a'
	def render
		renders++
		<self> msg

let app = imba.mount(<suspend-app>)

test "unsuspend renders only after a skipped render" do
	await imba.commit!
	renders = 0
	app.suspend!
	app.unsuspend!
	eq renders, 0
	app.suspend!
	app.msg = 'b'
	app.commit!
	eq renders, 0
	eq app.textContent, 'a'
	app.unsuspend!
	eq renders, 1
	eq app.textContent, 'b'
