# A production build does not have the development warnings: a click on a
# server component that no `adopt` call took does not warn.
import {warnings,stopWarnings,runtimeSource} from './warn-spy.imba'
import {listHTML} from './list.imba'

export def server
	{body: "<div id=\"app\">{listHTML(['a','b'])}</div>", attributes: {'data-imba-adopt': ''}}

test "a click on a server component that no adopt call took does not warn" do
	let span = document.querySelector('#app ad-item span')
	span.click!
	span.click!
	eq warnings.length, 0

test "the runtime of the page does not have the texts of the warnings" do
	let source = await runtimeSource!
	assert !source.includes('which no adopt call took')
	assert !source.includes('has no data-imba-adopt attribute')
	stopWarnings!
