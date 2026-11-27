let clicks = []
let hasGlobal = yes
let hasNested = no

tag NestedItem
	def render
		<self>
			<div> "nested"
			<teleport to='.app' @click=clicks.push('app')>
			<teleport to=#parent @click=clicks.push('parent')>

tag App
	def render
		<self.app>
			<div.bubble @click=clicks.push('bubble')> "Hello"
			<div.stop @click.stop> "Hello"

			if hasNested
				<NestedItem>

			# listen to global click event
			if hasGlobal
				<global @click=clicks.push('global')> <div.global-div> "Global div"

def click sel, expected = []
	clicks = []
	await spec.click(sel,no)
	eq clicks,expected
	return clicks

test "click" do
	let app = <App>
	# should not trigger before clicking
	await click('body',[])

	imba.mount(app)

	ok document.querySelector('body > .global-div')

	await click('body',['global'])
	# eq clicks, 1
	await click('.bubble',['bubble','global'])
	# eq clicks, 3
	await click('.stop',[])

	hasGlobal = no
	app.render!
	await click('body',[])
	ok !document.querySelector('body > .global-div')

	hasNested = yes
	app.render!
	await click('.app',['app','parent'])

tag LateTarget
	def render
		<self>
			<teleport to='#late-target'> <b.late-content> "late"

test "content goes into a target that is added after the mount" do
	let app = imba.mount(<LateTarget>)
	assert !document.querySelector('.late-content')
	let target = document.createElement('div')
	target.id = 'late-target'
	document.body.appendChild(target)
	app.render!
	eq document.querySelector('.late-content')..parentNode, target
