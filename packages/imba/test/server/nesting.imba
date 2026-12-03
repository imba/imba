# Checks that the server writes a warning for an element that the HTML parser
# of the browser puts in another place (src/imba/dom/nesting.imba).
# Run via `npm run test-server` (also part of CI).
import assert from 'node:assert'
import {nestingCheck} from '../../src/imba/dom/nesting'

let failed = 0

def check name, cb
	try
		cb!
		console.log "ok - {name}"
	catch e
		failed++
		console.error "not ok - {name}"
		console.error "    {e.message}"

# Gives the texts that console.warn gets while `cb` runs.
def warnings cb
	let list = []
	let warn = console.warn
	console.warn = do(text) list.push(text)
	try
		cb!
	finally
		console.warn = warn
	return list

def reasons trees
	warnings(do String(tree) for tree in trees)

nestingCheck.active = yes

tag nest-card
	<self> <div.body> "card"

# The valid trees come first. The server writes each warning text one time
# only, so after the invalid trees, a wrong warning with the same text would not
# show.
check "the server warns about each element that the HTML parser closes or moves, and about no other element" do
	let valid = [
		<p> <span> "x"
		<p> <button> <div> "x"
		<p> <svg> <foreignObject> <div> "x"
		<table>
			<caption> "c"
			<colgroup> <col>
			<tbody> <tr> <td> <p> "x"
			" "
		<table> <input type='hidden'>
		<ul> <li> <ul> <li> "x"
		<a href='/a'> <table> <tbody> <tr> <td> <a href='/b'> "x"
		<button> <table> <tbody> <tr> <td> <button> "x"
		<table> <form>
		<h1> <span> <h2> "x"
		<dl>
			<dt> "t"
			<dd> "d"
		<td> "a cell with no parent"
	]
	assert.deepEqual reasons(valid), []
	let show = yes
	let invalid = [
		<p> <nest-card>
		<p> if show
			<section> "s"
		<table> <tr> <td> "x"
		<table> <tbody> <td> "x"
		<div> <td> "x"
		<table> <div> "x"
		<table> "text"
		<a href='/a'> <span> <a href='/b'> "x"
		<button> <button> "x"
		<form> <div> <form> "x"
		<h1> <h2> "x"
		<ul> <li> <span> <li> "x"
		<select> <option> <option> "x"
		<div> <option> <optgroup> "x"
		<ul> <li> <div> <li> "x"
		<ul> <li> <p> <li> "x"
		<dl> <dt> <div> <dd> "x"
		<form> <table> <tbody> <tr> <td> <form> "x"
		<table> <form> <tr> <td> "x"
		<table> <input>
		<table> <colgroup> <div>
		<table> <td> "x"
		<table> <col>
	]
	let place = 'Imba: invalid HTML nesting at '
	assert.deepEqual reasons(invalid), [
		place + 'nest-card > div: the HTML parser of the browser closes the <p> before this <div>.'
		place + 'p > section: the HTML parser of the browser closes the <p> before this <section>.'
		place + 'table > tr: the HTML parser of the browser puts this <tr> into a new <tbody>.'
		place + 'table > tbody > td: the HTML parser of the browser puts this <td> into a new <tr>.'
		place + 'div > td: the HTML parser of the browser does not keep a <td> inside a <div>.'
		place + 'table > div: the HTML parser of the browser moves this <div> to the place before the <table>.'
		place + 'table: the HTML parser of the browser moves the text in this <table> to the place before the <table>.'
		place + 'a > span > a: the HTML parser of the browser closes the outer <a> before this <a>.'
		place + 'button > button: the HTML parser of the browser closes the outer <button> before this <button>.'
		place + 'form > div > form: the HTML parser of the browser ignores the <form> tag inside a <form>.'
		place + 'h1 > h2: the HTML parser of the browser closes the <h1> before this <h2>.'
		place + 'ul > li > span > li: the HTML parser of the browser closes the outer <li> before this <li>.'
		place + 'select > option > option: the HTML parser of the browser closes the <option> before this <option>.'
		place + 'div > option > optgroup: the HTML parser of the browser closes the <option> before this <optgroup>.'
		place + 'ul > li > div > li: the HTML parser of the browser closes the outer <li> before this <li>.'
		place + 'ul > li > p > li: the HTML parser of the browser closes the outer <li> before this <li>.'
		place + 'dl > dt > div > dd: the HTML parser of the browser closes the outer <dt> before this <dd>.'
		place + 'form > table > tbody > tr > td > form: the HTML parser of the browser ignores the <form> tag inside a <form>.'
		place + 'table > form: the HTML parser of the browser closes this <form> at once, so its content is not in it.'
		place + 'table > form > tr: the HTML parser of the browser does not keep a <tr> inside a <form>.'
		place + 'table > input: the HTML parser of the browser moves this <input> to the place before the <table>.'
		place + 'table > colgroup > div: the HTML parser of the browser does not keep a <div> inside a <colgroup>.'
		place + 'table > td: the HTML parser of the browser puts this <td> into a new <tbody> and <tr>.'
		place + 'table > col: the HTML parser of the browser puts this <col> into a new <colgroup>.'
	]

check "the server warns one time for each place, only when the check is active, and writes the same HTML" do
	let one = do <ol> <li> <p> <div> "x"
	nestingCheck.active = no
	let inactive = warnings(do String(one!))
	nestingCheck.active = yes
	assert.deepEqual inactive, []
	let html = []
	let list = warnings do
		html.push(String(one!)) for i in [0,1]
	assert.deepEqual html, ['<ol><li><p><div>x</div></p></li></ol>','<ol><li><p><div>x</div></p></li></ol>']
	assert.deepEqual list, ['Imba: invalid HTML nesting at ol > li > p > div: the HTML parser of the browser closes the <p> before this <div>.']

process.exit(1) if failed
