# Checks the rule index of a stylesheet (buildRuleIndex in
# src/bundler/rule-index.imba) and the rules that it gives for the names of a
# page (RuleIndex in src/imba/rule-index.imba).
# Run via `npm run test-bundler` (also part of CI).
import assert from 'node:assert'
import fs from 'node:fs'
import os from 'node:os'
import np from 'node:path'
import {buildRuleIndex} from '../../src/bundler/rule-index'
import {RuleIndex} from '../../src/imba/rule-index'
import {asset} from '../../src/imba/assets'

let failed = 0

def check name, cb
	try
		await cb!
		console.log "ok - {name}"
	catch e
		failed++
		console.error "not ok - {name}"
		console.error "    {e.message}"

# The rules of `sheet` (a list of rule texts) that a page with the class names
# `classes` and the tag names `tags` needs, as a list of rule texts.
def pick sheet, classes, tags = [], page = null
	let text = sheet.join('\n')
	let rules = new RuleIndex(text,JSON.parse(JSON.stringify(buildRuleIndex(text,'test.css'))))
	let out = rules.select({classes: classes, tags: tags},page)
	out ? out.split('\n') : []

def main
	await check "a page needs a rule when it has all the classes of one of its selectors" do
		let sheet = ['.a .b{color:red}','.c,.a.d{color:blue}','.e{color:green}']
		assert.deepEqual pick(sheet,['a']), []
		assert.deepEqual pick(sheet,['a','b']), ['.a .b{color:red}']
		assert.deepEqual pick(sheet,['c']), ['.c,.a.d{color:blue}']
		assert.deepEqual pick(sheet,['d','a']), ['.c,.a.d{color:blue}']

	await check "a tag name with a dash is a need, a tag name without a dash is not" do
		let sheet = ['app-nav .x{color:red}','div .x, span{color:blue}','ul > li.x{color:green}']
		assert.deepEqual pick(sheet,['x']), ['div .x, span{color:blue}','ul > li.x{color:green}']
		assert.deepEqual pick(sheet,['x'],['app-nav']), sheet

	await check "class names with escapes need the class name that the escape stands for" do
		let sheet = ['.\\@off{color:red}','.\\31 0{color:blue}','.\\$ref .\\%title{color:green}']
		assert.deepEqual pick(sheet,['@off','10']), sheet.slice(0,2)
		assert.deepEqual pick(sheet,['$ref']), []
		assert.deepEqual pick(sheet,['$ref','%title']), sheet.slice(2)

	await check "pseudo-class arguments, attribute selectors and pseudo-elements add no need" do
		let sheet = ['.a:not(.b){color:red}','.a:is(.c .d):where(.e){color:blue}','.a[data-x="]."]::before{content:"x"}','.a:has(> app-x){color:green}']
		assert.deepEqual pick(sheet,['a']), sheet

	await check "rules without needs and at-rules are in the rules of each page" do
		let sheet = ['@import url("a.css");',':root{--x:1}','html,body{margin:0}','@font-face{font-family:A}','@property --y{syntax:"*";inherits:false}','.a{color:red}']
		assert.deepEqual pick(sheet,[]), sheet.slice(0,5)

	await check "a rule with nested rules is in the rules of each page" do
		let sheet = ['.a{color:red;& .b{color:blue}}','.c{color:red}']
		assert.deepEqual pick(sheet,[]), sheet.slice(0,1)

	await check "the rules come in the order of the sheet, in the blocks of their at-rules" do
		let sheet = ['@media (min-width: 600px){.a{color:red}.b{color:blue}}','.c{color:green}','@supports (display:grid){@media print{.a{display:grid}}.c{color:red}}']
		assert.deepEqual pick(sheet,['a','c']), ['@media (min-width: 600px){','.a{color:red}','}','.c{color:green}','@supports (display:grid){','@media print{','.a{display:grid}','}','.c{color:red}','}']
		assert.deepEqual pick(sheet,['b']), ['@media (min-width: 600px){','.b{color:blue}','}']

	await check "a named layer stays without rules, so the order of the layers stays" do
		let sheet = ['@layer base{.a{color:red}}','@layer{.b{color:blue}}','@layer top{.c{color:green}}']
		assert.deepEqual pick(sheet,['c']), ['@layer base{','','}','@layer top{','','.c{color:green}','}']

	await check "a @keyframes rule comes with the rules that use its name" do
		let sheet = ['@keyframes spin{to{rotate:1turn}}','@keyframes fade{to{opacity:0}}','.a{animation:1s spin}','.b{--anim:fade}']
		assert.deepEqual pick(sheet,[]), []
		assert.deepEqual pick(sheet,['a']), [sheet[0],sheet[2]]
		assert.deepEqual pick(sheet,['b']), [sheet[1],sheet[3]]

	await check "a later part gets only the rules that its names and the page names need together and that the page does not have" do
		let sheet = [':root{--x:1}','.a{color:red}','.a .b{color:blue}','.c{color:green}','.b{color:gray}']
		let page = {classes: ['a'], tags: []}
		assert.deepEqual pick(sheet,['b'],[],page), ['.a .b{color:blue}','.b{color:gray}']
		assert.deepEqual pick(sheet,['a'],[],page), []

	await check "a name in the page names and in the part names counts one time" do
		let sheet = ['.a.b{color:red}']
		assert.deepEqual pick(sheet,['a'],[],{classes: ['a'], tags: []}), []

	await check "the index has the offsets of the rules in the stylesheet text" do
		let text = '/* x */ .a{color:red}\n@media print{ .b{color:blue} }'
		let index = buildRuleIndex(text,'test.css')
		assert.equal index.file, 'test.css'
		assert.deepEqual index.keys, ['.a','.b']
		assert.deepEqual index.rules.map(do text.slice($1[0],$1[1])), ['.a{color:red}','.b{color:blue}']
		assert.deepEqual index.groups.map(do text.slice($1[0],$1[1] + 1)), ['@media print{']

	await check "rulesFor reads the new stylesheet after a rebuild changes the manifest" do
		let dir = fs.mkdtempSync(np.join(os.tmpdir!,'imba-rule-index-'))
		let write = do(name,text)
			let path = np.join(dir,name + '.css')
			let rules = np.join(dir,name + '.rules.json')
			fs.writeFileSync(path,text)
			fs.writeFileSync(rules,JSON.stringify(buildRuleIndex(text,name + '.css')))
			return {url: '/' + name + '.css', path: path, rules: rules}
		let names = {classes: ['a'], tags: []}
		global.IMBA_MANIFEST = {'*?css': write('one','.a{color:red}')}
		assert.equal asset('*?css').rulesFor(names), '.a{color:red}'
		global.IMBA_MANIFEST = {'*?css': write('two','.a{color:blue}')}
		assert.equal asset('*?css').rulesFor(names), '.a{color:blue}'
		fs.rmSync(dir,recursive: yes, force: yes)

	process.exit(1) if failed

main!
