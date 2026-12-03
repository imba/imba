# A component can write the state of a control in `rendered` and again in
# `mount`, for example the value of an input from the state of the app. In the
# first render of an adoption, the claim keeps the change that the visitor made
# before the adoption. The adoption mounts the components at its end. The
# change must stay also then, and the app must get the events of the change
# after the mounts. A control that the visitor did not change gets no event.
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

# The state of the form. The server renders the form with no value for the
# select and the range: its HTML has no `selected` option and no `value`
# attribute on the range input. Before the adoption, `runForm` sets these
# values in the state.
const F = {only: '', heard: '', pick: null, picks: 0, level: null, moves: 0, choice: 'b', size: 's', tags: ['x']}

tag m-form
	# writes the select and the range from the state of the app
	def rendered
		$pick.value = F.pick if F.pick
		$level.value = F.level if F.level !== null

	def mount
		$only.value = F.only

	def heard
		F.heard = $handled.value

	def picked
		F.picks++

	def moved
		F.moves++

	def render
		<self>
			<input$only.only type='text'>
			<input$handled.handled type='text' @input=heard>
			<select$pick @change=picked>
				<option value='a'> "A"
				<option value='b'> "B"
			<input$level type='range' min=0 max=100 @input=moved>
			<input.a type='radio' name='choice' value='a' bind=F.choice>
			<input.b type='radio' name='choice' value='b' bind=F.choice>
			<select.size bind=F.size>
				<option value='s'> "S"
				<option value='m'> "M"
				<option value='l'> "L"
			<select.tags multiple bind=F.tags>
				<option value='x'> "X"
				<option value='y'> "Y"
				<option value='z'> "Z"

export def server
	renderContext.context = null
	let search = writeHTML(<m-search>,adoptable: yes).html
	let broken = writeHTML(<m-broken>,adoptable: yes).html
	let form = writeHTML(<m-form>,adoptable: yes).html
	return {body: "<div id=\"search\">{search}</div><div id=\"broken\">{broken}</div><div id=\"form\">{form}</div>", attributes: {'data-imba-adopt': ''}}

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

# The values of the selected options of the select `el`
def chosen el
	Array.from(el.selectedOptions).map(do $1.value).join(',')

# The visitor types into the two text inputs, checks the first radio button
# and chooses options in the two bound selects. The first select and the range
# stay as the server wrote them. Then the app sets the values of the first
# select and the range, and the page adopts the HTML.
def runForm
	let app = global.document.getElementById('form')
	let el = do(selector) app.querySelector(selector)
	let errors = trapErrors!
	let res = {}
	try
		await spec.click('#form input.only')
		await spec.keyboard.type('kept')
		await spec.click('#form input.handled')
		await spec.keyboard.type('heard')
		await spec.click('#form input.a')
		await global.puppy('selectOption',['#form select.size','l'])
		await global.puppy('selectOption',['#form select.tags',['y']])
		res.before = [el('select').value,el('input[type=range]').value,el('input.b').checked,el('input.a').checked,el('select.size').value,chosen(el('select.tags'))]
		F.pick = 'b'
		F.level = 30
		adopt(app.firstElementChild)
		await wait(300)
		res.only = el('input.only').value
		res.heard = [el('input.handled').value,F.heard]
		res.select = [el('select').value,F.picks]
		res.range = [el('input[type=range]').value,F.moves]
		res.radios = [el('input.a').checked,el('input.b').checked,F.choice]
		res.size = [el('select.size').value,F.size]
		res.tags = [chosen(el('select.tags')),F.tags.join(',')]
	finally
		res.errors = errors.stop!
	return res

let search = null
let broken = null
let form = null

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

test "the form has the state of the server and the changes of the visitor before the adoption" do
	form ||= runForm!
	let r = await form
	eq r.before, ['a','50',no,yes,'l','y']

test "an input that only a mount writes keeps the typed text" do
	form ||= runForm!
	let r = await form
	eq r.only, 'kept'

test "the input handler of an input that no code writes gets the typed text" do
	form ||= runForm!
	let r = await form
	eq r.heard, ['heard','heard']

test "the app writes the value of a select that the visitor did not change, with no change event" do
	form ||= runForm!
	let r = await form
	eq r.select, ['b',0]

test "the app writes the value of a range that the visitor did not change, with no input event" do
	form ||= runForm!
	let r = await form
	eq r.range, ['30',0]

test "a bound radio group gets the radio button that the visitor checked" do
	form ||= runForm!
	let r = await form
	eq r.radios, [yes,no,'a']

test "a bound select keeps the option that the visitor chose" do
	form ||= runForm!
	let r = await form
	eq r.size, ['l','l']

test "a bound select with `multiple` keeps the options that the visitor chose" do
	form ||= runForm!
	let r = await form
	eq r.tags, ['y','y']

test "the run of the form has no error" do
	form ||= runForm!
	let r = await form
	eq r.errors, []
