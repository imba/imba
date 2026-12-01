# DEV
# A development build does not warn at an event on a server component that an
# adoption took, or that an adoption with a time budget renders in a later
# task. With the `data-imba-adopt` attribute, the hydrator does not render the
# server components again, so it does not warn.
import {warningsWith,stopWarnings} from './warn-spy.imba'
import {adopt} from 'imba/adopt'
import {listHTML} from './list.imba'
import {adoptAndWait} from './helpers.imba'

export def server
	let body = "<div id=\"after\">{listHTML(['a','b'])}</div><div id=\"waits\">{listHTML(['a','b','c'])}</div>"
	{body: body, attributes: {'data-imba-adopt': ''}}

test "a click after the adoption does not warn" do
	let app = document.getElementById('after')
	adopt(app.firstElementChild,props: {items: ['a','b']})
	app.querySelector('ad-item span').click!
	eq app.querySelectorAll('._ssr_').length, 0
	eq warningsWith('which no adopt call took').length, 0

test "a click while the adoption waits does not warn" do
	let app = document.getElementById('waits')
	let ended = adoptAndWait(adopt,app.firstElementChild,{props: {items: ['a','b','c'], slow: 3}, budget: 1},5000)
	let waiting = app.querySelectorAll('._ssr_').length
	app.querySelector('ad-item:last-child ad-leaf i').click!
	await ended
	app.querySelector('ad-item span').click!
	assert waiting > 0
	eq warningsWith('which no adopt call took').length, 0

test "the hydrator does not warn when the page has the data-imba-adopt attribute" do
	eq warningsWith('data-imba-adopt attribute').length, 0
	stopWarnings!
