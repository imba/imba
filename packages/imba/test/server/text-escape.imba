# Checks the html that the server DOM (src/imba/dom/core.imba) writes.
# Run via `npm run test-server` (also part of CI).
import assert from 'node:assert'

const MARKUP = '</title><script>alert(1)</script>'
const ESCAPED = '&lt;/title&gt;&lt;script&gt;alert(1)&lt;/script&gt;'

let failed = 0

def check name, cb
	try
		cb!
		console.log "ok - {name}"
	catch e
		failed++
		console.error "not ok - {name}"
		console.error "    {e.message}"

tag text-escape-card
	prop heading = ''

	def render
		<self>
			<h2> heading

check "dynamic text is escaped" do
	assert.equal String(<title> MARKUP), "<title>{ESCAPED}</title>"

check "interpolated text is escaped" do
	assert.equal String(<p> "Lesson: {MARKUP}"), "<p>Lesson: {ESCAPED}</p>"

check "text rendered by a component is escaped" do
	let html = String(<text-escape-card heading=MARKUP>)
	assert.ok html.indexOf('<script>') == -1, html
	assert.ok html.indexOf(ESCAPED) >= 0, html

check "ampersands in text and attributes are escaped" do
	let name = 'Tom &amp; Jerry'
	assert.equal String(<p> name), "<p>Tom &amp;amp; Jerry</p>"
	assert.equal String(<p> "AT&T"), "<p>AT&amp;T</p>"
	let url = '/search?q=a&b=c'
	assert.equal String(<a href=url>), "<a href=\"/search?q=a&amp;b=c\"></a>"

check "dynamic text in script and style stays raw" do
	let json = '{"name":"a > b & c"}'
	assert.equal String(<script type="application/ld+json"> json), "<script type=\"application/ld+json\">{json}</script>"
	let rule = '.row > div \{ color: red; \}'
	assert.equal String(<style> rule), "<style>{rule}</style>"

check "script text cannot end the script element" do
	let json = JSON.stringify({name: '</script><script>alert(1)</script><!--'})
	let html = String(<script type="application/ld+json"> json)
	let text = html.slice(html.indexOf('>') + 1, html.lastIndexOf('</script>'))
	assert.ok !(/<\/script|<!--/i).test(text), html
	assert.deepEqual JSON.parse(text), JSON.parse(json)

check "script code keeps a comparison with a name that starts with script" do
	let code = 'for (let i = 0; i<scripts.length; i++) count++'
	assert.equal String(<script> code), "<script>{code}</script>"

check "style text cannot end the style element" do
	let rule = '.a::after \{ content: "</style><script>alert(1)</script>"; \}'
	let html = String(<style> rule)
	assert.equal html.indexOf('</style'), html.length - '</style>'.length, html

check "a leading line feed in pre and textarea stays" do
	assert.equal String(<pre> "\nline"), "<pre>\n\nline</pre>"
	assert.equal String(<textarea> "\nline"), "<textarea>\n\nline</textarea>"

check "carriage returns in text and attributes stay" do
	assert.equal String(<p title="a\rb"> "a\r\nb"), '<p title="a&#13;b">a&#13;\nb</p>'

check "two text children cannot together end a script or style element" do
	let a = 'let s = "</scr'
	let b = 'ipt>"'
	let script = <script>
		a
		b
	let html = String(script)
	assert.equal html.indexOf('</script'), html.length - '</script>'.length, html
	let c = '.a::after \{ content: "</sty'
	let d = 'le>"; \}'
	let style = <style>
		c
		d
	html = String(style)
	assert.equal html.indexOf('</style'), html.length - '</style>'.length, html

check "the HTML of innerHTML and a text after it cannot together end a script or style element" do
	let script = <script>
	script.innerHTML = 'let s = "</scr'
	script.appendChild(document.createTextNode('ipt><script>alert(1)</script>"'))
	let html = String(script)
	assert.equal html.indexOf('</script'), html.length - '</script>'.length, html
	let style = <style>
	style.innerHTML = '.a::after \{ content: "</sty'
	style.appendChild(document.createTextNode('le><script>alert(1)</script>"; \}'))
	html = String(style)
	assert.equal html.indexOf('</style'), html.length - '</style>'.length, html

check "style text keeps the case of an escaped end tag" do
	let rule = '.a::after \{ content: "</STYLE>"; \}'
	let html = String(<style> rule)
	assert.ok html.indexOf('<\\/STYLE>') >= 0, html

process.exit(1) if failed
