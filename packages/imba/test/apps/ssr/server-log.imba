# A server page whose render writes to stdout. The output of the render does
# not change the result of `server`.
export def server
	console.log "a line of the server render on stdout"
	<p#logged> "The server render wrote this element."

test "a server render that writes to stdout gives its HTML" do
	ok document.getElementById('logged')
