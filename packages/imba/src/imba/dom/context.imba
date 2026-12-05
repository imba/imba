# imba$stdlib=1
import {claim} from './claim-state'

export const renderContext = {
	context: null
	document: null
	createTextNode: do(text) global.document.createTextNode(text)
}

# The node for the text `text` that the call site of the render context `ctx`
# gets during an adoption: the server text at its place. `ahead`: the call
# site is in an `if` branch. In a branch, and in a list or a fragment that the
# code places later, the call that places the node takes the server text.
def claimRunText ctx, text, ahead
	return claim.aheadText(ctx,text,yes) if ahead
	ctx._..#claimAhead ? claim.aheadText(ctx,text,no) : claim.place(ctx._,text)

class Renderer

	stack = []
	moving = new Set

	def push el
		stack.push(el)

	def pop el
		stack.pop!

export const renderer = new Renderer

export class RenderContext < Map
	declare value\any
	declare text\any?

	def constructor parent,sym = null
		super()
		self._ = parent
		self.sym = sym

	def pop
		renderContext.context = null

	# Returns the child context for `sym` and does not make it current.
	# Items of keyed lists use it: nothing in such an item reads the current context.
	def #getContext sym
		let out = self.get(sym)
		out || self.set(sym,out = new RenderContext(self._,sym))
		return out

	# Returns the child context for `sym` and makes it current, for the call
	# that follows (a tag built by a method or function reads it).
	def #getRenderContext sym
		return renderContext.context = #getContext(sym)

		# createRenderContext(self,sym)
	def #getDynamicContext sym, key
		#getRenderContext(sym).#getRenderContext(key)

	def #removeFromCache sym
		let el = self[sym]
		if el
			self.delete(el)
			self[sym] = null
			if value == el
				value = null
		self

	# `ahead`: the call site is in an `if` branch, whose code places the nodes
	# after it made them.
	def run value, flags = 1, ahead = no
		self.value = value

		if renderContext.context == self
			# Means it was not correctly popped inside
			renderContext.context = null

		# Handling of plain text nodes returned from this. The number
		# coercion must only happen on this path - for keyed lookups the
		# value must stay untouched so it matches what cache() stores.
		if flags == 0
			let text = value
			if typeof text == 'number'
				text = String(text)
			if typeof text == 'string'
				# during an adoption, the server node at the place of the call site
				let node = self.text ||= (claim.depth and claimRunText(self,text,ahead)) or renderContext.createTextNode(text)
				if text != node.textContent
					if node.nodeType == 3
						node.textContent = text
					elif text
						# the separator that the server writes for an empty
						# text: the call site puts the new node in its place
						node = self.text = renderContext.createTextNode(text)
				return node

		return self.get(value)

	def cache val
		self.set(self.value,val)
		return val

export def createRenderContext cache,key = Symbol!,up = cache
	return renderContext.context = cache[key] ||= new RenderContext(up,key)

export def getRenderContext
	let ctx = renderContext.context
	let res = ctx or new RenderContext(null)
	if global.DEBUG_IMBA
		if !ctx and renderer.stack.length > 0
			console.trace "detected unmemoized nodes in",renderer.stack.slice(0),"see https://imba.io",res

	renderContext.context = null if ctx
	return res
	# {map:new Map}