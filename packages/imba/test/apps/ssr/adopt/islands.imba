# Islands: an `adopt` call takes one component of the page before the page.
# The adoption of the page later keeps that component and its state.
import {adopt} from 'imba/adopt'
import {S,setState,caseHTML,runElement} from './cases.imba'
import {startCounting,stopCounting,resetCount,created,allNodes,frame,trapErrors,adoptAndWait} from './helpers.imba'

export def server
	{body: runElement('islands',caseHTML('islands')), attributes: {'data-imba-adopt': ''}}

# Adopts the second island, then the page, and clicks the button of each
# island.
def islands
	setState('islands')
	let app = global.document.getElementById('islands')
	let root = app.firstElementChild
	let isles = root.querySelectorAll('a-isle')
	let errors = trapErrors!
	let res = {}
	try
		let before = allNodes(root)
		startCounting!
		await adoptAndWait(adopt,isles[1],{dev: yes, props: {label: 'two'}})
		res.createdIsland = created!
		isles[1].querySelector('button').click!
		await imba.commit!
		resetCount!
		await adoptAndWait(adopt,root,{dev: yes})
		stopCounting!
		res.createdPage = created!
		res.setups = S.setups.slice!
		res.total = before.length
		res.kept = before.filter(do $1.isConnected and root.contains($1)).length
		root.querySelectorAll('a-isle')[0].querySelector('button').click!
		await imba.commit!
		await frame!
		res.clicks = S.clicks
		res.texts = Array.from(root.querySelectorAll('button')).map(do $1.textContent)
	finally
		stopCounting!
		app.remove!
		await imba.commit!
		res.errors = errors.stop!
	return res

let run = null
def result
	run ||= islands!

test "the adoption of the island makes no node" do
	let r = await result!
	eq r.createdIsland, 0

test "the adoption of the page after the island makes no node, and keeps each server node" do
	let r = await result!
	eq r.createdPage, 0
	eq r.kept, r.total

test "the buttons of the islands get the clicks" do
	let r = await result!
	eq r.clicks, 2
	eq r.texts, ['isle one 2','isle two 2']

test "each component runs its setup one time, the island first" do
	let r = await result!
	eq r.setups, ['isle:two','page','isle:one']

test "the run has no error" do
	let r = await result!
	eq r.errors, []
