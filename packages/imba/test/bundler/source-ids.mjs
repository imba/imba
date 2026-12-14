// Checks that each build of the same source gives the same CSS class names, in
// each process and in each folder. It builds a small project with bin/imba in
// some folders, for the browser and for the platform nodeweb.
// Run via `npm run test-bundler` (also part of CI).
import { spawnSync } from 'child_process'
import assert from 'assert'
import path from 'path'
import fs from 'fs'
import os from 'os'
import { fileURLToPath } from 'url'

const __dirname = path.dirname(fileURLToPath(import.meta.url))
const imba = path.resolve(__dirname, '..', '..', 'bin', 'imba')
const tmp = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'imba-source-ids-')))
process.on('exit', () => fs.rmSync(tmp, { recursive: true, force: true }))
const home = path.join(tmp, 'home')
fs.mkdirSync(home)

const main = 'tag app-card\n\tcss .title c:red\n\t<self> <h1.title> "Hi"\n\nconsole.log String(<app-card>)\n'

// Writes the package into the new folder `name`, and returns the path of the folder.
function project(name, version) {
	const dir = path.join(tmp, name)
	fs.mkdirSync(dir)
	fs.writeFileSync(path.join(dir, 'package.json'), JSON.stringify({ name: 'ids-app', version }))
	fs.writeFileSync(path.join(dir, 'main.imba'), main)
	return dir
}

// Builds the project in dir. Each folder has its own cache folder, and HOME is a folder of this test.
// The build runs without CI, because CI stops the reads of the cache folder.
function build(dir, ...args) {
	const env = { ...process.env, HOME: home, IMBA_CACHEDIR: path.join(dir, 'cache') }
	delete env.CI
	const res = spawnSync(process.execPath, [imba, 'build', ...args, 'main.imba', '-o', 'out'], { cwd: dir, env, encoding: 'utf8', timeout: 120000 })
	assert.strictEqual(res.status, 0, 'build failed: ' + res.stdout + res.stderr)
}

// Returns the class of the h1 element in the HTML that the nodeweb bundle renders.
function renderedClass(dir) {
	const res = spawnSync(process.execPath, [path.join(dir, 'out', 'main.mjs')], { cwd: dir, encoding: 'utf8' })
	const match = res.stdout.match(/<h1 class="title ([a-z]+_[a-z]+)">/)
	assert.ok(match, 'no h1 element in: ' + res.stdout + res.stderr)
	return match[1]
}

// Returns the class of the .title rule in the CSS file of the browser bundle.
function browserClass(dir) {
	const out = path.join(dir, 'out')
	const manifest = JSON.parse(fs.readFileSync(path.join(out, 'manifest.json'), 'utf8'))
	const css = Object.keys(manifest).find((name) => name.endsWith('.css'))
	assert.ok(css, 'no CSS file in the browser bundle')
	const match = fs.readFileSync(path.join(out, css), 'utf8').match(/\.([a-z]+_[a-z]+)\.title/)
	assert.ok(match, 'no .title rule in the CSS of the browser bundle')
	return match[1]
}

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

const browser = project('browser', '1.0.0')
build(browser, '--web')
const render = project('render', '1.0.0')
build(render, '--platform', 'nodeweb')

test('a render bundle and a browser bundle from two processes in two folders have the same class names', () => {
	assert.strictEqual(renderedClass(render), browserClass(browser))
})

test('a new version of the package gives new class names, also with the cache of the old version', () => {
	const before = browserClass(browser)
	fs.writeFileSync(path.join(browser, 'package.json'), JSON.stringify({ name: 'ids-app', version: '2.0.0' }))
	build(browser, '--web')
	const fresh = project('fresh', '2.0.0')
	build(fresh, '--web')
	assert.notStrictEqual(browserClass(browser), before)
	assert.strictEqual(browserClass(browser), browserClass(fresh))
})

test('the builds write no file in the home folder', () => {
	assert.ok(!fs.existsSync(path.join(home, '.imba')), 'the home folder has a .imba folder')
})

if (failed) {
	console.error(failed + ' test(s) failed')
	process.exit(1)
}
