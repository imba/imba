# A function or a method returns a dynamic tag `<(expr)>`, and the
# expression makes a tag. The render keeps the made tag in the cache of the
# function or the method.

def same el
	el

def free-part
	<(same(<p.free> "free"))>

tag app-root
	def part
		<(same(<p.made> "made"))>

	def render
		<self>
			<div.method> <(part!)>
			<div.function> <(free-part!)>

let app = <app-root>
imba.mount app

test do
	let made = app.querySelector('.method p.made')
	let free = app.querySelector('.function p.free')
	eq made.textContent, 'made'
	eq free.textContent, 'free'
	app.render!
	eq app.querySelector('.method p.made'), made
	eq app.querySelector('.function p.free'), free
