# A tag whose parent tag is not defined throws a clear error when it loads.
# test/server/undefined-parent-tag.imba checks the server, where the error
# comes when code makes an element of the tag.

# Defines a tag whose parent tag is not defined, and gives the error.
def defineLateChild
	try
		tag late-child < late-base
			<self> "child"
		return null
	catch e
		return e

test "a tag whose parent tag is not defined throws a clear error when it loads" do
	let error = defineLateChild!
	eq error..message, "A tag extends <late-base>, which is not defined. Load the code that defines <late-base> before the tags that extend it."
