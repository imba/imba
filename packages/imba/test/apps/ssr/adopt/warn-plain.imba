# DEV
# A development build does not warn when the hydrator renders the server
# components of a page that does not load `imba/adopt`: such a page uses the
# hydration of server HTML without adoption.
import {warningsWith,stopWarnings} from './warn-spy.imba'
import {listHTML} from './list.imba'

export def server
	"<div id=\"app\">{listHTML(['a','b'])}</div>"

test "the hydrator does not warn when the page does not load imba/adopt" do
	eq warningsWith('data-imba-adopt attribute').length, 0
	eq warningsWith('which no adopt call took').length, 0
	stopWarnings!
