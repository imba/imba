import {compile} from 'imba/compiler'

test 'source columns and generated spans count UTF-16 units across lines' do
	let code = 'let item = "🙂"\nlet a = item'
	let res = compile(code, sourcePath: 'unicode.imba', sourcemap: true)
	eq res.errors.length, 0
	eq res.sourcemap.mappings, ';;AAAI,IAAA,IAAI,GAAG,IAAI;AACX,IAAA,CAAC,GAAG,IAAI;AAAA;'
	eq res.locs.spans[1], [21,25,11,15]
	eq res.locs.spans[4], [35,39,24,28]

test 'nested calls keep the spans of the arguments and the entire call' do
	let code = 'let answer = x(1, y(2, 3))'
	let res = compile(code, sourcePath: 'nested.imba', sourcemap: true)
	eq res.errors.length, 0
	eq res.locs.spans[6], [27,33,18,25]
	eq res.locs.spans[9], [23,34,13,26]

test 'removing a marker that completes another marker preserves later offsets' do
	let prefix = '/' + '*%'
	let code = 'let x = "' + prefix + prefix + '1$*/2$*/"'
	let res = compile(code, sourcePath: 'markers.imba', sourcemap: true)
	eq res.errors.length, 0
	eq res.sourcemap.mappings, ';;AAAI,IAAA,CAAC,GAAG,IAAP,HAAC,CAAsB;AAAA;'
	eq res.locs.spans[1], [18,20,8,24]

test 'a Unicode line separator inside a string does not stall TypeScript mapping' do
	let code = 'let name = "aa' + String.fromCharCode(0x2028) + 'bb"'
	let res = compile(code, sourcePath: 'separator.imba', platform: 'tsc')
	eq res.errors.length, 0
	ok res.js.includes(code)
	eq res.locs.spans[0].slice(2), [11,18]

test 'TypeScript chains preserve source marker pairs and argument ranges' do
	let code = 'let a = x\nlet b = y\na.add("a").add(b.x, 2).get().end(3)'
	let res = compile(code, sourcePath: 'chain.imba', platform: 'tsc')
	eq res.errors.length, 0
	ok res.js.includes('a.add("a").add(b.x,2).get().end(3)')
	ok res.rawResult.js.includes('55|47$*/')
	eq res.locs.spans.slice(-1), [[112,115,52,55]]

test 'long TypeScript chains keep distinct spans for every link' do
	let code = 'let a = x\na' + '.x("s")'.repeat(64)
	let res = compile(code, sourcePath: 'long.imba', platform: 'tsc')
	eq res.errors.length, 0
	ok res.js.includes('a' + '.x("s")'.repeat(64))
	eq res.locs.spans.length, 64 * 3
