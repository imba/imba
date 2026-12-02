# DEV
# A development build warns one time when an event reaches a server component
# that no `adopt` call took. This page has the `data-imba-adopt` attribute and
# does not load `imba/adopt`.
import {warningsWith,eventWarning,stopWarnings,runtimeSource} from './warn-spy.imba'
import {listHTML} from './list.imba'

export def server
	{body: "<div id=\"app\">{listHTML(['a','b'])}</div>", attributes: {'data-imba-adopt': ''}}

test "a click on a server component that no adopt call took warns one time" do
	let span = document.querySelector('#app ad-item span')
	span.click!
	span.click!
	let list = warningsWith('which no adopt call took')
	eq list.length, 1
	eq list[0][0], eventWarning('click','ad-item')
	assert list[0][1] === span.parentNode
	eq warningsWith('data-imba-adopt attribute').length, 0

test "the runtime of the page has the texts of the warnings" do
	let source = await runtimeSource!
	assert source.includes('which no adopt call took')
	assert source.includes('has no data-imba-adopt attribute')
	stopWarnings!
