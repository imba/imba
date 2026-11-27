# Checks a tag whose parent tag is not defined when the tag is defined
# (getSuperTagType in src/imba/dom/core.imba) on the server: the tag loads, and
# code that makes its element gets a clear error before the code of the tag
# runs. test/apps/rendering/undefined-parent-tag.imba checks the browser, where
# the error comes when the tag loads.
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

# Gives the message of the error that `cb` throws, or null.
def errorOf cb
	try
		cb!
	catch e
		return e.message
	return null

let builds = 0

tag late-child < late-base
	def build
		builds++
	<self> "child"

tag late-grandchild < late-child
	<self> "grandchild"

tag late-base
	<self> "base"

check "code that makes the element of a tag whose parent tag was not defined gets a clear error" do
	let message = "The tag <late-child> extends <late-base>, which was not defined before the tags that extend it. Load the code that defines <late-base> first."
	assert.equal errorOf(do <late-child>), message
	assert.equal errorOf(do imba.createComponent('late-child',null,null,null)), message
	assert.equal builds, 0

check "a tag that extends such a tag gets the same error" do
	assert.equal errorOf(do <late-grandchild>), "The tag <late-grandchild> extends <late-base>, which was not defined before the tags that extend it. Load the code that defines <late-base> first."

process.exit(1) if failed
