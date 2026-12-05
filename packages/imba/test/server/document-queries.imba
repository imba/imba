# Checks that the element queries of the server document (src/imba/dom/core.imba)
# throw an error that names the call and its argument.
# Run via `npm run test-server` (also part of CI).
import assert from 'node:assert'
import * as dom from '../../src/imba/dom/core'

let failed = 0

def check name, cb
	try
		cb!
		console.log "ok - {name}"
	catch e
		failed++
		console.error "not ok - {name}"
		console.error "    {e.message}"

const QUERIES = [
	['getElementById','app']
	['getElementsByClassName','card']
	['getElementsByName','email']
	['getElementsByTagName','main']
	['querySelector','#app']
	['querySelectorAll','.card']
]

# Checks that each query of QUERIES on `document` throws its error.
def checkQueries document
	for [method,arg] in QUERIES
		let call = do document[method](arg)
		assert.throws(call,{name: 'Error', message: "document.{method}(\"{arg}\"): the server DOM does not query elements, so a server render cannot call it"})

check "each element query of the server document throws an error that names the call and its argument" do
	checkQueries(dom.document)

check "the document of a render also throws an error for each element query" do
	checkQueries(dom.Document.create(location: 'http://example.com/') do yes)

process.exit(1) if failed
