# Checks the router in a server process (src/imba/router/history.imba and
# src/imba/router/index.imba). A server process has no browser history, so
# the router keeps its states in memory. `router.go` and `router.replace`
# change the location and the states as in the browser.
# Run via `npm run test-server` (also part of CI).
import assert from 'node:assert'
import {Router} from '../../src/imba/router/index'

let failed = 0

def check name, cb
	try
		cb!
		console.log "ok - {name}"
	catch e
		failed++
		console.error "not ok - {name}"
		console.error "    {e.message}"

def routerAt path
	new Router(imba.document,url: "http://localhost{path}")

check "a router starts with the state of its location" do
	let router = routerAt('/start')
	assert.equal router.state.path, '/start'
	assert.equal router.state.data.initial, yes
	assert.equal router.states.length, 1

check "router.go adds a state and router.replace changes the location" do
	let router = routerAt('/start')
	let modes = []
	router.on('change') do(req) modes.push(req.mode)
	router.go('/a',{nr: 1})
	assert.equal router.path, '/a'
	assert.equal router.state.data.nr, 1
	assert.equal router.state.prev.path, '/start'
	router.replace('/b')
	assert.equal router.path, '/b'
	assert.equal router.state.path, '/b'
	assert.deepEqual modes, ['push','replace']

check "router.state= sets the data of the current state" do
	let router = routerAt('/start')
	router.state = {nr: 2}
	assert.equal router.state.data.nr, 2

tag start-page
	def setup
		router.replace('/home') if router.path == '/'

	<self> "path {router.path}"

check "the setup of a tag can call router.replace in a server render" do
	assert.equal String(<start-page>), '<start-page class="_ssr_">path /home</start-page>'

process.exit(1) if failed
