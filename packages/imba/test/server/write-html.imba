# Checks `writeHTML` of the server DOM (src/imba/dom/core.imba).
# Run via `npm run test-server` (also part of CI).
import assert from 'node:assert'

let failed = 0

def check name, cb
	try
		cb!
		console.log "ok - {name}"
	catch e
		failed++
		console.error "not ok - {name}"
		console.error "    {e.message}"

tag wh-card
	<self> <div.body> <slot>

tag wh-page
	name = 'Ada'
	<self>
		<p> "Hello " + name
		<p>
			"a"
			name
		<wh-card> <b> "inside"

tag wh-broken
	def dehydrate
		throw new Error('no HTML')

check "writeHTML gives the HTML of String(node)" do
	let page = <wh-page>
	assert.equal imba.writeHTML(page).html, String(page)

check "writeHTML with adoptable writes the adoption marks of a rendered node" do
	let page = <wh-page>
	let html = imba.writeHTML(page, adoptable: yes).html
	assert.ok html.indexOf('<wh-card class="_ssr_" data-ssr="1"><div class="body"><!--[1--><b>inside</b>') >= 0, html
	assert.ok html.indexOf('<p>a<!--|-->Ada</p>') >= 0, html

check "HTML without the adoption marks has no slot start after a write with them" do
	let card = <wh-card> <b> "inside"
	imba.writeHTML(card, adoptable: yes)
	assert.equal String(card.firstChild), '<div class="body"><b>inside</b><!--slot--></div>'

check "writeHTML sets the adoption marks back when the HTML throws" do
	assert.throws(do imba.writeHTML(<wh-broken>, adoptable: yes))
	let html = String(<wh-page>)
	assert.equal html.indexOf('data-ssr'), -1, html

check "writeHTML with adoptable escapes adjacent script texts as one string" do
	let a = 'let s = "</scr'
	let b = 'ipt>"'
	let script = <script>
		a
		b
	let html = imba.writeHTML(script, adoptable: yes).html
	assert.equal html.indexOf('</script'), html.length - '</script>'.length, html
	assert.equal html.indexOf('<!--|-->'), -1, html

process.exit(1) if failed
