# Checks that the element queries of the server DOM (src/imba/dom/core.imba)
# throw an error that names the call and its argument.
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

check "each element query throws an error that names the call and its argument" do
	let el = <div> <p.a> 'text'
	for method in ['matches','closest','querySelector','querySelectorAll','getElementsByTagName','getElementsByClassName']
		let call = do el[method]('.a')
		assert.throws(call,{name: 'Error', message: "element.{method}(\".a\"): the server DOM does not query elements, so a server render cannot call it"})

process.exit(1) if failed
