# A component can write the state of a control in `rendered` and again in
# `mount`, for example the value of an input from the state of the app. In the
# first render of an adoption, the claim keeps the change that the visitor made
# before the adoption. The adoption mounts the components at its end. The
# change must stay also then, and the app must get the events of the change
# after the mounts.
import {adopt} from 'imba/adopt'
import {wait,trapErrors} from './helpers.imba'
$node$ import {writeHTML,renderContext} from 'imba'

const M = {query: '', name: '', open: no, other: ''}

tag m-search
	# writes the text of the app into the input after each render
	def rendered
		$query.value = M.query

	# writes the state of the app into the controls
	def mount
		$query.value = M.query
		$name.value = M.name
		M.open ? $more.setAttribute('open','') : $more.removeAttribute('open')

	def typed
		M.query = $query.value

	def toggled
		M.open = $more.open

	def render
		<self>
			<input$query.query type='text' @input=typed>
			<input$name.name type='text' bind=M.name>
			<details$more open=M.open @toggle=toggled>
				<summary> "More"
				<p> "Hidden text"

tag m-broken
	def rendered
		$other.value = M.other

	def mount
		$other.value = M.other
		throw new Error('mount failed')

	def typed
		M.other = $other.value

	def render
		<self>
			<input$other type='text' @input=typed>

export def server
	renderContext.context = null
	let search = writeHTML(<m-search>,adoptable: yes).html
	let broken = writeHTML(<m-broken>,adoptable: yes).html
	return {body: "<div id=\"search\">{search}</div><div id=\"broken\">{broken}</div>", attributes: {'data-imba-adopt': ''}}

# The visitor types into the two inputs and opens the `details`. Then the page
# adopts the HTML.
def runSearch
	let app = global.document.getElementById('search')
	let el = do(selector) app.querySelector(selector)
	let errors = trapErrors!
	let res = {}
	try
		await spec.click('#search input.query')
		await spec.keyboard.type('typed')
		await spec.click('#search input.name')
		await spec.keyboard.type('Ada')
		await spec.click('#search summary')
		res.before = [el('input.query').value,el('input.name').value,el('details').open]
		adopt(app.firstElementChild)
		await wait(300)
		res.values = [el('input.query').value,el('input.name').value]
		res.open = el('details').open
		res.state = [M.query,M.name,M.open]
	finally
		res.errors = errors.stop!
	return res

# The visitor types into the input of a component whose `mount` throws.
def runBroken
	let app = global.document.getElementById('broken')
	let input = app.querySelector('input')
	let res = {}
	await spec.click('#broken input')
	await spec.keyboard.type('more')
	try
		adopt(app.firstElementChild)
	catch e
		res.thrown = e.message
	await wait(100)
	res.value = input.value
	res.state = M.other
	return res

let search = null
let broken = null

test "the visitor changed the controls before the adoption" do
	search ||= runSearch!
	let r = await search
	eq r.before, ['typed','Ada',yes]

test "the inputs keep the typed text when a mount writes their values" do
	search ||= runSearch!
	let r = await search
	eq r.values, ['typed','Ada']

test "the details stays open when a mount closes it" do
	search ||= runSearch!
	let r = await search
	eq r.open, yes

test "the app gets the changes of the visitor after the mounts" do
	search ||= runSearch!
	let r = await search
	eq r.state, ['typed','Ada',yes]

test "the run has no error" do
	search ||= runSearch!
	let r = await search
	eq r.errors, []

test "the app gets the typed text also when a mount throws" do
	await (search ||= runSearch!)
	broken ||= runBroken!
	let r = await broken
	eq r.thrown, 'mount failed'
	eq r.value, 'more'
	eq r.state, 'more'
