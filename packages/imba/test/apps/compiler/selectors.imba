import * as imbac from 'imba/compiler'

test 'ancestor modifiers avoid wildcard relation selectors' do
	let res = imbac.compile("""
		css .abc ..visited c:blue
		css .def ^.active c:red
	""", sourcePath: 'selectors.imba')

	ok res.css.match(/\.abc:is\(\.visited :where\([^)]*\.abc\)\)/)
	ok res.css.match(/\.def:is\(\.active > :where\([^)]*\.def\)\)/)
	ok !res.css.match(/:(?:is|where)\([^\n]*\*/)

# Nested selectors that join a selector with a list in `@not()`, as the parent
# or as the child, and a parent list that joins one.
let nested = '''
global css
	.ostats
		op-stat@not(@first-child,hr + *)
			mt:1
			@before content:'|'
		.box@not(op-button,.ofield)
			@has(op-stack) c:green
	.p1, .p2
		@not(.a,.b) c:red
'''

# Returns the selector of each rule in the CSS `text`, without the `:not(#_)`
# and `:not(._0)` parts that the compiler adds to set the specificity.
def selectors text
	let rules = text.split('\n').filter do(line) line.includes('{')
	rules.map do(line) line.slice(0,line.indexOf('{')).replace(/:not\((#_|\._0?)+\)/g,'').trim!

test 'a nested selector keeps the list of @not in one :not()' do
	let res = imbac.compile(nested, sourcePath: 'selectors.imba')
	eq selectors(res.css), [
		'.ostats op-stat:not(:first-child, hr + *)',
		'.ostats op-stat:not(:first-child, hr + *)::before',
		'.ostats .box:not(op-button, .ofield):has(op-stack)',
		'.p1:not(.a, .b),.p2:not(.a, .b)'
	]
