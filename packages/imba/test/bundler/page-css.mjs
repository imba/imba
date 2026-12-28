// Checks the page CSS of a server render with two bundles of one project. The
// render bundle (platform nodeweb) gives the names of the HTML with writeHTML.
// The server bundle gives the rules for these names with the `rulesFor` method
// of the stylesheet of all styles, from the rule index that the bundler writes
// for that stylesheet.
// Run via `npm run test-bundler` (also part of CI).
import { spawnSync } from 'child_process'
import assert from 'assert'
import path from 'path'
import fs from 'fs'
import os from 'os'
import { fileURLToPath } from 'url'

const __dirname = path.dirname(fileURLToPath(import.meta.url))
const imba = path.resolve(__dirname, '..', '..', 'bin', 'imba')
const dir = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'imba-page-css-')))
process.on('exit', () => fs.rmSync(dir, { recursive: true, force: true }))

// The tags of the pages, for both bundles
const card = `tag page-card
	css .title mt:11px
	css .unused mt:22px
	<self> <h1.title> "Hi"

tag page-later
	css .note mt:33px
	<self> <p.note> "Later"
`

// Prints the names of a page and of a part that comes later.
const render = `import {writeHTML} from 'imba'
import './card.imba'

console.log JSON.stringify([writeHTML(<page-card>).names, writeHTML(<page-later>).names])
`

// Reads the names that the render bundle printed, and prints the rules for them.
const main = `import sheet from '*?css'
import './card.imba'

let [page, later] = JSON.parse(process.argv[2])
console.log JSON.stringify({page: sheet.rulesFor(page), later: sheet.rulesFor(later, page: page), again: sheet.rulesFor(page, page: page), entry: sheet.entry})
`

fs.writeFileSync(path.join(dir, 'package.json'), JSON.stringify({ name: 'page-css-app', version: '1.0.0' }))
fs.writeFileSync(path.join(dir, 'card.imba'), card)
fs.writeFileSync(path.join(dir, 'render.imba'), render)
fs.writeFileSync(path.join(dir, 'main.imba'), main)

const env = { ...process.env, IMBA_CACHEDIR: path.join(dir, 'cache') }

function build(entry, out, ...args) {
	const res = spawnSync(process.execPath, [imba, 'build', ...args, entry, '-o', out], { cwd: dir, env, encoding: 'utf8', timeout: 120000 })
	assert.strictEqual(res.status, 0, 'build of ' + entry + ' failed: ' + res.stdout + res.stderr)
}

// Runs a built file and returns what it printed.
function run(file, ...args) {
	const res = spawnSync(process.execPath, [path.join(dir, file), ...args], { cwd: dir, encoding: 'utf8' })
	assert.strictEqual(res.status, 0, 'run of ' + file + ' failed: ' + res.stdout + res.stderr)
	return res.stdout.trim()
}

build('main.imba', 'out')
build('render.imba', 'out-render', '--platform', 'nodeweb')
const names = JSON.parse(run('out-render/render.mjs'))
const res = JSON.parse(run('out/main.js', JSON.stringify(names)))

let failed = 0
function test(name, fn) {
	try {
		fn()
		console.log('ok - ' + name)
	} catch (e) {
		failed++
		console.error('not ok - ' + name)
		console.error('    ' + e.message)
	}
}

test('the render bundle gives the class names and the tag names of the HTML', () => {
	assert.deepStrictEqual(names[0].tags, ['page-card'])
	assert.ok(names[0].classes.includes('title'), 'no class title in ' + names[0].classes)
})

test('the page CSS has the rules of the elements of the page, and no other rules', () => {
	assert.match(res.page, /margin-top:11px/)
	assert.doesNotMatch(res.page, /margin-top:22px/)
	assert.doesNotMatch(res.page, /margin-top:33px/)
})

test('the CSS of a later part has only the rules that the page does not have', () => {
	assert.match(res.later, /margin-top:33px/)
	assert.doesNotMatch(res.later, /margin-top:11px/)
	assert.strictEqual(res.again, '')
})

test('the rule index is in the output folder, and not in the public folder', () => {
	const { path: sheetPath, rules } = res.entry
	assert.ok(fs.existsSync(sheetPath), 'no stylesheet at ' + sheetPath)
	assert.ok(fs.existsSync(rules), 'no rule index at ' + rules)
	assert.ok(!path.relative(path.join(dir, 'out'), rules).startsWith('..'), 'the rule index is not in the output folder: ' + rules)
	assert.ok(path.relative(path.join(dir, 'out', 'public'), rules).startsWith('..'), 'the rule index is in the public folder: ' + rules)
})

if (failed) {
	console.error(failed + ' test(s) failed')
	process.exit(1)
}
