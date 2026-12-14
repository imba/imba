# imba$stdlib=1
import {Event,CustomEvent,Element} from '../dom/core'

export def use_events_selection
	global.imba.uses_events_selection = yes
	yes

let selHandler
let handledSym = Symbol!

def activateSelectionHandler
	unless selHandler
		selHandler = do(e)
			return if e[handledSym]
			e[handledSym] = yes

			let target = global.document.activeElement
			if target and target.matches('input,textarea')
				let custom = new CustomEvent('selection',{
					detail: {
						start: target.selectionStart
						end: target.selectionEnd
					}
				})
				target.dispatchEvent(custom)
		global.document.addEventListener('selectionchange',selHandler)

extend class Element
	def on$selection mods, context, handler,o
		# The server DOM sends no events, so a server render adds no listener
		# to the document.
		activateSelectionHandler() if $web$
		self.addEventListener('selection',handler,o)
		return handler