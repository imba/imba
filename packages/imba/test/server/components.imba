# Checks how the server DOM (src/imba/dom/core.imba) creates components.
# Run via `npm run test-server` (also part of CI).
import assert from 'node:assert'
import {setFlagsFromString} from 'node:v8'
import {runInNewContext} from 'node:vm'
import {createElement,defineTag,HTMLElement as ServerHTMLElement} from '../../src/imba/dom/core'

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

class LateCard < ServerHTMLElement

check "createElement gives the class of a tag that is defined after the first use of its name" do
	assert.ok !(createElement('late-card',null,null,null) isa LateCard)
	defineTag('late-card',LateCard)
	assert.ok createElement('late-card',null,null,null) isa LateCard

class ConstructorTag < ServerHTMLElement

check "createElement gives the class of a defined tag with the name of a member of Object" do
	defineTag('constructor',ConstructorTag)
	assert.ok createElement('constructor',null,null,null) isa ConstructorTag

# The garbage collector of node, which the test calls before it reads the heap size.
setFlagsFromString('--expose-gc')
const gc = runInNewContext('gc')

def heapUsed
	gc!
	process.memoryUsage!.heapUsed

check "createElement keeps nothing for a tag name that is not known" do
	for i in [0 ... 1000]
		createElement("first-name-{i}",null,null,null)
	let before = heapUsed!
	for i in [0 ... 100000]
		createElement("unknown-name-{i}",null,null,null)
	let kept = heapUsed! - before
	assert.ok kept < 2000000, "{kept} bytes kept"

check "createElementNS keeps nothing for an SVG tag name that is not known" do
	let ns = 'http://www.w3.org/2000/svg'
	for i in [0 ... 1000]
		document.createElementNS(ns,"first-svg-name-{i}")
	let before = heapUsed!
	for i in [0 ... 100000]
		document.createElementNS(ns,"unknown-svg-name-{i}")
	let kept = heapUsed! - before
	assert.ok kept < 2000000, "{kept} bytes kept"

tag hooks-page
	def render
		<self>
			<global.overlay> <b> "global content"
			<teleport to="#modal"> <i> "teleport content"
			<p> "after"

check "teleport and global write their element and no content" do
	let hook = 'style="display:none !important;"></i-'
	assert.equal String(<hooks-page>), "<hooks-page class=\"_ssr_\"><i-global class=\"_ssr_ overlay\" {hook}global><i-teleport class=\"_ssr_\" {hook}teleport><p>after</p></hooks-page>"

tag ref-menu
	open? = no
	def render
		<self> <b> "menu"

tag ref-page
	def render
		<self>
			<p.state> $menu..open? ? "open" : "closed"
			<div.bar>
				<ref-menu$menu>
				<span$label> "label"

check "an adoptable write marks a reference element that the render reads before its place" do
	assert.equal imba.writeHTML(<ref-page>, adoptable: yes).html, '<ref-page class="_ssr_" data-ssr="1"><p class="state">closed</p><div class="bar"><ref-menu class="_ssr_ $menu" data-ssr-ref="1"><b>menu</b></ref-menu><span class="$label">label</span></div></ref-page>'

tag ref-bar
	def render
		<self>
			<div.bar>
				<ref-menu$menu>

check "a later render does not mark a reference element that an earlier render placed" do
	let bar = <ref-bar>
	bar.render!
	assert.equal imba.writeHTML(bar, adoptable: yes).html, '<ref-bar class="_ssr_"><div class="bar"><ref-menu class="_ssr_ $menu"><b>menu</b></ref-menu></div></ref-bar>'

process.exit(1) if failed
