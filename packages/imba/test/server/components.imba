# Checks how the server DOM (src/imba/dom/core.imba) creates components.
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

tag nodash
	def render
		<self> <b> "inside"

check "a tag without a dash in its name renders" do
	assert.equal String(<nodash>), '<nodash-tag class="_ssr_"><b>inside</b></nodash-tag>'

tag hooks-page
	def render
		<self>
			<global.overlay> <b> "global content"
			<teleport to="#modal"> <i> "teleport content"
			<p> "after"

check "teleport and global write their element and no content" do
	let hook = 'style="display:none !important;"></i-'
	assert.equal String(<hooks-page>), "<hooks-page class=\"_ssr_\"><i-global class=\"_ssr_ overlay\" {hook}global><i-teleport class=\"_ssr_\" {hook}teleport><p>after</p></hooks-page>"

process.exit(1) if failed
