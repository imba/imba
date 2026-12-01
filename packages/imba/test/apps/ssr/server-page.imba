# A server page. The test runner calls `server` on node and puts its HTML
# into the page before this file runs in the browser. The cleanup of the spec
# after a `describe` keeps these nodes.

def card name
	<article.card title="Card of {name}">
		<h2> "Hello {name}"
		<p> "a < b & c > d"
		<a href="/people/{name}"> "Profile"

def items list
	<ul.items> for item in list
		<li> item

def picture
	<svg viewBox="0 0 10 10"> <circle cx=5 cy=5 r=2>

export def server
	let body = <main>
		<section#card> <(card('Ada'))>
		<section#items> <(items(['a','b','c']))>
		<section#picture> <(picture!)>
	return {body: body, attributes: {lang: 'en', 'data-page': 'server'}}

test "the page has the server HTML and the attributes of the html element" do
	ok document.querySelector('main > #card > article.card')
	eq document.documentElement.getAttribute('data-page'), 'server'
	eq document.documentElement.lang, 'en'

test "the browser parses the server HTML into the DOM of a client render" do
	eq document.getElementById('card').innerHTML, card('Ada').outerHTML
	eq document.getElementById('items').innerHTML, items(['a','b','c']).outerHTML
	eq document.getElementById('picture').innerHTML, picture!.outerHTML

describe "a group" do
	test "a test adds a node to the body" do
		document.body.appendChild(<p#added> "added")
		ok document.getElementById('added')

describe "the next group" do
	test "the node of the test is removed and the server nodes stay" do
		ok !document.getElementById('added')
		ok document.getElementById('card')
