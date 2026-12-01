# A variable can have the name of a property of `Object.prototype`, for
# example `hasOwnProperty`, `__proto__` or `valueOf`.

import * as imbac from 'imba/compiler'

def compile code
	imbac.compile(code, sourcePath: 'snippet.imba', platform: 'browser').js

const hasOwnProperty = 1
let __proto__ = 2
let valueOf = 3

class Item
	def outer
		[hasOwnProperty, __proto__, valueOf]

	def inner
		let hasOwnProperty = 10
		let __proto__ = 20
		let add = do hasOwnProperty + __proto__
		add!

test 'module variables' do
	eq [hasOwnProperty, __proto__, valueOf], [1, 2, 3]
	eq (new Item).outer!, [1, 2, 3]

test 'variables of a method in a closure' do
	eq (new Item).inner!, 30

test 'an env block body with such a variable is unwrapped as other bodies are' do
	let code = 'export def f\n\tif $web$\n\t\tlet NAME = 1\n\t\tNAME\n'
	let plain = compile(code.replaceAll('NAME', 'other'))
	eq compile(code.replaceAll('NAME', 'valueOf')), plain.replaceAll('other', 'valueOf')
