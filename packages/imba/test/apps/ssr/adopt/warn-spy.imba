# SKIP
# Records the calls of `console.warn` from the load of the page. A page must
# import this module before the modules that define its tags, so that the
# record starts before the browser upgrades the server components.

# The arguments of each call of `console.warn`, in order.
export const warnings = []

const original = global.console.warn
global.console.warn = do(...args) warnings.push(args)

# Puts back the `console.warn` of the page.
export def stopWarnings
	global.console.warn = original

# The calls with a text that contains `part`.
export def warningsWith part
	warnings.filter do(args) String(args[0]).includes(part)

# The text of the development warning at an event on a server component that
# no `adopt` call took.
export def eventWarning type, name
	"Imba: a {type} event reached the server component <{name}>, which no adopt call took. Its event handlers do not run before adopt of imba/adopt takes it."

# The text of the development warning at a render of the hydrator on a page
# that loads `imba/adopt` and has no `data-imba-adopt` attribute.
export def gateWarning name
	"Imba: the server component <{name}> renders again and loses its server content, because the <html> element has no data-imba-adopt attribute. Add the attribute to the server HTML, so that adopt of imba/adopt takes the server components."

# The source text of the Imba runtime of this page.
export def runtimeSource
	let map = JSON.parse(global.document.querySelector('script[type=importmap]').textContent)
	let res = await global.fetch(map.imports.imba)
	await res.text!
