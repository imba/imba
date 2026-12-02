# Checks the DOM classes that the server DOM (src/imba/dom/core.imba) sets as
# globals on node. Run via `npm run test-server` (also part of CI).
import assert from 'node:assert'
import * as dom from '../../src/imba/dom/core'

let failed = 0

def check name, cb
	try
		await cb!
		console.log "ok - {name}"
	catch e
		failed++
		console.error "not ok - {name}"
		console.error "    {e.message}"

# Code for the browser extends the DOM classes when it loads, as op does.
extend class HTMLAnchorElement
	set newtab value
		target = '_blank' if value

extend class SVGGraphicsElement
	get graphics?
		yes

const NAMES = [
	'Node', 'Text', 'Comment', 'Element', 'DocumentFragment', 'ShadowRoot'
	'HTMLElement', 'HTMLAnchorElement', 'HTMLHtmlElement', 'HTMLSelectElement'
	'HTMLInputElement', 'HTMLTextAreaElement', 'HTMLButtonElement', 'HTMLOptionElement'
	'HTMLScriptElement', 'HTMLLinkElement', 'HTMLStyleElement'
	'SVGElement', 'SVGGraphicsElement', 'SVGSVGElement'
	'UIEvent', 'FocusEvent', 'MouseEvent', 'PointerEvent', 'KeyboardEvent'
	'DOMPoint', 'DOMRect'
]

def main
	await check "the classes of the server DOM are globals" do
		for name in NAMES
			assert.ok global[name], "{name} is not a global"
			assert.equal global[name], dom[name], name

	await check "each element interface of the schema is a global with the class of its elements" do
		assert.equal HTMLImageElement.name, 'HTMLImageElement'
		assert.ok dom.document.createElement('img') isa HTMLImageElement
		assert.ok dom.document.createElement('canvas') isa HTMLCanvasElement
		assert.ok HTMLImageElement.prototype isa HTMLElement
		assert.ok (<svg> <path>).firstChild isa SVGGeometryElement

	await check "node keeps its own Event and CustomEvent" do
		assert.notEqual global.Event, dom.Event
		assert.notEqual global.CustomEvent, dom.CustomEvent
		assert.ok new EventTarget!.dispatchEvent(new Event('x'))

	await check "an extension of HTMLAnchorElement applies to the links of a render" do
		let html = String(<a newtab=yes href='/x'> "x")
		assert.equal html, '<a target="_blank" href="/x">x</a>'

	await check "SVGSVGElement and the shapes extend SVGGraphicsElement, as in browsers" do
		let svg = <svg> <g> <rect>
		assert.equal svg.graphics?, yes
		assert.equal svg.firstChild.graphics?, yes
		assert.equal svg.firstChild.firstChild.graphics?, yes

	await check "DOMRect gives the edges of the box, and DOMPoint has the default values of browsers" do
		let rect = new DOMRect(10,20,-4,6)
		assert.deepEqual [rect.left,rect.top,rect.right,rect.bottom], [6,20,10,26]
		assert.deepEqual rect.toJSON!, {x: 10, y: 20, width: -4, height: 6, top: 20, right: 10, bottom: 26, left: 6}
		assert.deepEqual DOMRect.fromRect(width: 2).toJSON!, {x: 0, y: 0, width: 2, height: 0, top: 0, right: 2, bottom: 0, left: 0}
		assert.deepEqual new DOMPoint!.toJSON!, {x: 0, y: 0, z: 0, w: 1}
		assert.deepEqual DOMPoint.fromPoint(x: 1).toJSON!, {x: 1, y: 0, z: 0, w: 1}

	await check "DOMRect and DOMPoint convert the coordinates to numbers, and read null as an empty object" do
		let rect = new DOMRect('10','20','4','6')
		assert.deepEqual [rect.x,rect.left,rect.top,rect.right,rect.bottom], [10,10,20,14,26]
		assert.deepEqual DOMRect.fromRect(null).toJSON!, new DOMRect!.toJSON!
		assert.deepEqual new DOMPoint('2','3').toJSON!, {x: 2, y: 3, z: 0, w: 1}
		assert.deepEqual DOMPoint.fromPoint(null).toJSON!, {x: 0, y: 0, z: 0, w: 1}

	process.exit(1) if failed

main!
