# imba$stdlib=1
import {Element} from '../dom/core'
import {humanize,htmlify} from './hotkey.shared'

export def use_events_hotkey
	global.imba.uses_events_hotkey = yes
	yes

export const hotkeys = new class HotKeyManager

	def humanize combo, platform = 'auto'
		humanize(combo,platform)

	def htmlify combo, platform = 'auto'
		htmlify(combo,platform)

# The server DOM sends no events, so a server render registers no hotkey.
# It writes the `data-hotkey` attribute of the browser: the combos of all
# hotkey handlers of the element.
extend class Element
	def on$hotkey mods, scope, handler, o
		#hotkeyHandlers ||= []
		#hotkeyHandlers.push(handler)
		mods.#visit = do #updateHotKeys!
		#updateHotKeys!
		return handler

	def #updateHotKeys
		let combos = {}
		for handler in #hotkeyHandlers
			for combo in handler.params.options[0].split('|')
				combos[combo] = yes
		dataset.hotkey = Object.keys(combos).join(' ')
		self
