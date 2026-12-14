# DEV
# A development build does not warn at a click that the click recorder of
# `adoptScript` keeps: `adopt` sends the click again. This page has the
# `data-imba-adopt` attribute and does not load `imba/adopt`.
import {warningsWith,eventWarning,stopWarnings} from './warn-spy.imba'
import {listHTML} from './list.imba'
$node$ import {adoptScript} from 'imba'

export def server
	{body: "<script>{adoptScript!}</script><div id=\"app\">{listHTML(['a','b'])}</div>", attributes: {'data-imba-adopt': ''}}

test "a click that the recorder keeps does not warn" do
	let span = document.querySelector('#app ad-item span')
	span.click!
	eq global.imba.taps.length, 1
	eq warningsWith('which no adopt call took').length, 0

test "an event that the recorder does not keep warns" do
	let span = document.querySelector('#app ad-item span')
	span.dispatchEvent(new global.KeyboardEvent('keydown',key: 'a', bubbles: yes))
	let list = warningsWith('which no adopt call took')
	eq list.length, 1
	eq list[0][0], eventWarning('keydown','ad-item')
	assert list[0][1] === span.parentNode
	stopWarnings!
