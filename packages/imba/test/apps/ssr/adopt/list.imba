# SKIP
# A list component for the tests of `done` and of the development warnings of
# the adoption. `slow` is the time of each render in milliseconds, so that an
# adoption with a time budget leaves parts for later tasks. `global.renders`
# counts the renders of the items.
$node$ import {writeHTML} from 'imba'

def spin ms
	let t = global.performance.now!
	while global.performance.now! - t < ms
		yes
	return

tag ad-leaf
	text = ''
	<self> <i> text

tag ad-item
	text = ''
	slow = 0
	def render
		spin(slow)
		global.renders = (global.renders or 0) + 1
		<self>
			<span> text
			<ad-leaf text=text>

tag ad-list
	items = []
	slow = 0
	def render
		spin(slow)
		<self>
			<h2> "Items"
			for item in items
				<ad-item text=item slow=slow>

# The server HTML of a list with the texts `items`.
export def listHTML items
	writeHTML(<ad-list items=items>,adoptable: yes).html
