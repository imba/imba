# A production build does not have the development warnings: the hydrator
# does not warn on a page that loads `imba/adopt` and has no
# `data-imba-adopt` attribute.
import {warnings,stopWarnings,runtimeSource} from './warn-spy.imba'
import 'imba/adopt'
import {listHTML} from './list.imba'

export def server
	"<div id=\"app\">{listHTML(['a','b'])}{listHTML(['a','b'])}</div>"

test "the hydrator does not warn when the page has no data-imba-adopt attribute" do
	eq warnings.length, 0

test "the runtime of the page does not have the texts of the warnings" do
	let source = await runtimeSource!
	assert !source.includes('which no adopt call took')
	assert !source.includes('has no data-imba-adopt attribute')
	stopWarnings!
