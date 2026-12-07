# DEV
# A development build does not warn at an event on a server component that an
# adoption took. With the `data-imba-adopt` attribute, the hydrator does not
# render the server components again, so it does not warn.
import {warningsWith,stopWarnings} from './warn-spy.imba'
import {adopt} from 'imba/adopt'
import {listHTML} from './list.imba'

export def server
	let body = "<div id=\"after\">{listHTML(['a','b'])}</div>"
	{body: body, attributes: {'data-imba-adopt': ''}}

test "a click after the adoption does not warn" do
	let app = document.getElementById('after')
	adopt(app.firstElementChild,props: {items: ['a','b']})
	app.querySelector('ad-item span').click!
	eq app.querySelectorAll('._ssr_').length, 0
	eq warningsWith('which no adopt call took').length, 0

test "the hydrator does not warn when the page has the data-imba-adopt attribute" do
	eq warningsWith('data-imba-adopt attribute').length, 0
	stopWarnings!
