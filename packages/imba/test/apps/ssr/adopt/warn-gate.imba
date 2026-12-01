# DEV
# A development build warns one time when the hydrator renders a server
# component again on a page that loads `imba/adopt` and has no
# `data-imba-adopt` attribute.
import {warningsWith,gateWarning,stopWarnings} from './warn-spy.imba'
import 'imba/adopt'
import {listHTML} from './list.imba'

export def server
	"<div id=\"app\">{listHTML(['a','b'])}{listHTML(['a','b'])}</div>"

test "the hydrator warns one time when the page has no data-imba-adopt attribute" do
	let list = warningsWith('data-imba-adopt attribute')
	eq list.length, 1
	eq list[0][0], gateWarning('ad-list')
	assert list[0][1] === document.querySelector('#app ad-list')
	eq warningsWith('which no adopt call took').length, 0
	stopWarnings!
