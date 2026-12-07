# SKIP
# A list component for the tests of `done` and of the development warnings of
# the adoption.
$node$ import {writeHTML} from 'imba'

tag ad-leaf
	text = ''
	<self> <i> text

tag ad-item
	text = ''
	def render
		<self>
			<span> text
			<ad-leaf text=text>

tag ad-list
	items = []
	def render
		<self>
			<h2> "Items"
			for item in items
				<ad-item text=item>

# The server HTML of a list with the texts `items`.
export def listHTML items
	writeHTML(<ad-list items=items>,adoptable: yes).html
