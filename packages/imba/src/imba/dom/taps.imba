# imba$stdlib=1

# The click recorder of a page that the browser adopts. The server writes its
# code into each page, so the code is short plain JavaScript that uses no
# function of the runtime.
#
# The recorder keeps an event in the list `imba.taps` and stops its default
# action. `adopt` of `imba/adopt` adds each element that it takes to
# `imba.taps.roots`, and sends the kept events of that element again. The
# recorder keeps no event in such an element. It keeps an event while the
# `<html>` element has `data-imba-adopt`, when the target is in a server
# component (class `_ssr_`), when no listener before it stopped the default
# action, and when the event is:
#
# - a click on which the browser does not act. The browser acts on a click on
#   a link, a summary, a label, a form field, media controls, a button that
#   opens a popover or a dialog, and a button that sends a form that has an
#   action or the dialog method. A plain click on an element of the selector
#   `keep` is kept also when the browser acts on it.
# - the Enter key on an element that is not a link, a button, a summary, a
#   form field or media controls. For the Enter key on a link or a button, the
#   browser makes a click, which the recorder gets.
#
# An event of the same type and target as the last kept event replaces that
# event. A person who gets no answer taps the same element again, and a second
# click on a toggle closes it again.
const NATIVE = 'a[href],area[href],summary,select,textarea,[contenteditable],audio[controls],video[controls]'
const NATIVE_CLICK = NATIVE + ',label,[popovertarget],[commandfor],input:not([type=button],[type=submit],[type=reset],[type=image])'
const NATIVE_KEY = NATIVE + ',button,input'

const RECORDER = [
	'function(d,keep){'
	'var m=window.imba||(window.imba={}),q;'
	'if(m.taps)return;'
	'q=m.taps=[];q.roots=[];'
	'function take(e){'
	'var t=e.target,i,l;'
	'if(e.defaultPrevented||!d.documentElement.hasAttribute("data-imba-adopt")||!t.closest("._ssr_"))return;'
	'for(i=0;i<q.roots.length;i++)if(q.roots[i].contains(t))return;'
	'e.preventDefault();'
	'l=q[q.length-1];'
	'if(l&&l.target==t&&l.type==e.type)q.pop();'
	'q.push(e)}'
	'd.addEventListener("click",function(e){'
	'var t=e.target,b;'
	'if(!t.closest)return;'
	'if(!(keep&&!(e.metaKey||e.ctrlKey||e.shiftKey||e.altKey)&&t.closest(keep))){'
	'if(t.closest("' + NATIVE_CLICK + '"))return;'
	'b=t.closest("button,input");'
	'if(b&&b.form&&b.type!="button"&&(b.form.hasAttribute("action")||b.hasAttribute("formaction")||b.form.method=="dialog"))return}'
	'take(e)});'
	'd.addEventListener("keydown",function(e){'
	'var t=e.target;'
	'if(e.key=="Enter"&&!e.isComposing&&t.closest&&!t.closest("' + NATIVE_KEY + '"))take(e)})}'
].join('')

###
Gives the code of the click recorder for the head of a page that the browser
adopts. Before the adoption, the recorder keeps the clicks and the Enter keys
on the server components and stops their default actions. `adopt` of
`imba/adopt` sends each kept event again when it takes the component. The
recorder keeps no click on which the browser acts, for example a click on a
link, a summary, a label or a form field.

- `keep`: a CSS selector of more elements whose plain clicks the recorder
  keeps, for example the links that the app opens without a page load.

Write the code into a script element before the server HTML. A second
recorder on the page does nothing.
###
export def adoptScript o = {}
	# A script element ends at the first `</script`, so each `<` of the
	# selector gets an escape.
	let keep = JSON.stringify(String(o.keep or '')).replace(/</g,'\\u003c')
	'(' + RECORDER + ')(document,' + keep + ')'
