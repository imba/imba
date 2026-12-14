# The first render of an adopted root throws before its template. The server
# nodes stay, and they keep their server class: the classes that the adoption
# holds for the render do not go into the page.
import {adopt} from 'imba/adopt'
import {S,setState,caseHTML,runElement} from './cases.imba'
import {allNodes,ser,watchClasses,trapErrors} from './helpers.imba'

export def server
	return {body: runElement('throw-root',caseHTML('throw-root')), attributes: {'data-imba-adopt': ''}}

def run
	setState('throw-root')
	let app = global.document.getElementById('throw-root')
	let root = app.firstElementChild
	let errors = trapErrors!
	let res = {}
	try
		let nodes = allNodes(root)
		let before = ser(app)
		let classes = watchClasses(global.document.body)
		# the render of the root in the browser throws
		S.fail = yes
		try
			adopt(root)
		catch e
			res.error = e.message
		res.classWrites = classes.end(new Set(nodes)).writes
		res.kept = nodes.filter(do $1.isConnected and root.contains($1)).length
		res.total = nodes.length
		res.same = ser(app) == before
	finally
		S.fail = no
		res.errors = errors.stop!
	return res

let runs = null
def result
	runs ||= run!

test "adopt throws the error of the render" do
	let r = await result!
	eq r.error, 'render failed'

test "no server element gets a class write" do
	let r = await result!
	eq r.classWrites, 0

test "the page keeps each server node, as the server wrote it" do
	let r = await result!
	eq r.kept, r.total
	eq r.same, yes

test "the run has no error" do
	let r = await result!
	eq r.errors, []
