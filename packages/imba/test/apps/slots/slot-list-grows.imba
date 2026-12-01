# Lists that are the only content of a component go into the slot of the
# component. The render of the component places a footer after the slot.
let items = [1,2]
let keys = []

tag app-list
	def render
		<self>
			<slot>
			<footer> "footer"

tag app-root
	def render
		<self>
			<app-list.indexed> for item in items
				<div> "{item}"
			<app-list.keyed> for key in keys
				<div key=key> "{key}"

imba.mount <app-root>

# Returns the text of each child element of the list component `name`.
def texts name
	Array.from(document.querySelector("app-list.{name}").children).map do $1.textContent

test "a list in a slot adds an item before the elements after the slot" do
	eq texts('indexed'), ['1','2','footer']
	items.push(3)
	document.querySelector('app-root').render!
	eq texts('indexed'), ['1','2','3','footer']

test "a keyed list in a slot adds its first item before the elements after the slot" do
	eq texts('keyed'), ['footer']
	keys = ['a']
	document.querySelector('app-root').render!
	eq texts('keyed'), ['a','footer']
