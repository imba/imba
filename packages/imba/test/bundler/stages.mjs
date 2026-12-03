// Checks the bundler option `stages` (src/imba/stages.mjs). A web build with
// this option evaluates its modules in stages, with a pause between two stages.
// The test runs the web entry with node, which evaluates modules as a browser
// does. Node has no scheduler.yield, so a pause waits for a MessageChannel
// message.
// Run via `npm run test-bundler` (also part of CI).
import { spawnSync } from 'child_process'
import assert from 'assert'
import path from 'path'
import fs from 'fs'
import os from 'os'
import { fileURLToPath } from 'url'

const __dirname = path.dirname(fileURLToPath(import.meta.url))
const imba = path.resolve(__dirname, '..', '..', 'bin', 'imba')
const dir = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'imba-stages-')))
process.on('exit', () => fs.rmSync(dir, { recursive: true, force: true }))

const push = (name) => `(global.LOG ||= []).push '${name}'\n`

const files = {
	'package.json': JSON.stringify({ name: 'stages-app', version: '1.0.0' }),
	// Three web entries in one web bundle. The modules of a.imba and of b.imba
	// go into two chunks that do not import each other.
	'server.imba': [
		"import main from './main.imba?web'",
		"import onlya from './onlya.imba?web'",
		"import onlyb from './onlyb.imba?web'",
		"import client from './client.imba?iife'",
		"import work from './work.imba?webworker'",
		"console.log 'server'"
	].join('\n') + '\n',
	// The entry imports the lazy module 100 ms after its start. The lint does not
	// warn for this timer, because the top level of an entry runs after all its
	// imports.
	'main.imba': [
		"import {A} from './a'",
		"import {B} from './b'",
		"import {T} from './timer'",
		'(global.LOG ||= []).push "main {A + B}"',
		'let resolve',
		'export const done = new Promise do resolve = $1',
		"setTimeout(&,100) do resolve(await import('./lazy'))"
	].join('\n') + '\n',
	'onlya.imba': "import {A} from './a'\nimport './later'\nconsole.log A\n",
	// The lint does not warn for an awaited import.
	'later.imba': "export const L = (await import('./other')).O\n",
	'onlyb.imba': "import {B} from './b'\nconsole.log B\n",
	// The lint warns for lines 1 and 5. toString is a name of Object.prototype.
	// The module runs for 6 ms, so that a budget of 5 ms pauses before main.imba.
	// During that pause, the timer of line 1 checks as a chunk does.
	'timer.imba': [
		'setTimeout(&,0) do',
		"\tlet api = global[Symbol.for('imba.stages')]",
		"\tawait api.pause('task') if api and api.mustPause!",
		"\tglobal.LOG.push 'task'",
		"import('./other')",
		'let t = performance.now!',
		'while performance.now! - t < 6',
		'\tyes',
		'def later',
		'\tsetTimeout(&,0) do 2',
		'export const T = [1].toString!'
	].join('\n') + '\n',
	'other.imba': 'export const O = 1\n',
	'lazy.imba': push('lazy'),
	'client.imba': "console.log 'client'\n",
	'work.imba': "console.log 'work'\n",
	// Runs the main web entry of a build and prints the log of its modules and
	// the stages. The chunks import each other by their public url (/assets/...).
	'run.mjs': `import fs from 'fs'
import path from 'path'
import {pathToFileURL} from 'url'
import {register} from 'module'
const out = path.resolve(process.argv[2])
const pub = pathToFileURL(path.join(out, 'public') + '/').href
const manifest = JSON.parse(fs.readFileSync(path.join(out, 'manifest.json'), 'utf8'))
fs.writeFileSync(path.join(out, 'public', 'package.json'), '{"type":"module"}')
register('data:text/javascript,' + encodeURIComponent('export async function resolve(spec, ctx, next) { return next(spec.startsWith("/assets/") ? ' + JSON.stringify(pub) + ' + spec.slice(1) : spec, ctx) }'))
const entry = await import(pub + manifest['entry:main.imba?web'].url.slice(1))
await entry.done
const api = globalThis[Symbol.for('imba.stages')]
process.stdout.write(JSON.stringify({log: globalThis.LOG, stages: api ? api.stages : null}) + '\\n', () => process.exit(0))
`
}

for (const x of ['a', 'b']) {
	for (const i of [1, 2, 3]) files[`${x}${i}.imba`] = push(x + i)
	files[`${x}.imba`] = `import './${x}1'\nimport './${x}2'\nimport './${x}3'\nexport const ${x.toUpperCase()} = 1\n`
}
// The chunk of b.imba starts with a module that is not an Imba module, so only
// the check at the start of the chunk keeps its order.
files['b.imba'] = "import './vendor.js'\n" + files['b.imba']
files['vendor.js'] = "(globalThis.LOG ||= []).push('vendor')\n"

for (const [name, body] of Object.entries(files)) {
	fs.writeFileSync(path.join(dir, name), body)
}

const env = { ...process.env, IMBA_CACHEDIR: path.join(dir, 'cache') }

// Builds the project into `out` and returns the output of the build.
function build(out, ...args) {
	const res = spawnSync(process.execPath, [imba, 'build', 'server.imba', '-o', out, ...args], { cwd: dir, env, encoding: 'utf8', timeout: 120000 })
	assert.strictEqual(res.status, 0, 'build of ' + out + ' failed: ' + res.stdout + res.stderr)
	return res.stdout + res.stderr
}

// Runs the main web entry of a build and returns its log and its stages.
function run(out) {
	const res = spawnSync(process.execPath, [path.join(dir, 'run.mjs'), path.join(dir, out)], { cwd: dir, encoding: 'utf8', timeout: 60000 })
	assert.strictEqual(res.status, 0, 'run of ' + out + ' failed: ' + res.stdout + res.stderr)
	return JSON.parse(res.stdout.trim().split('\n').pop())
}

// The text of the JS files of a build whose name matches the pattern
function outputs(out, pattern) {
	const all = fs.readdirSync(path.join(dir, out), { recursive: true }).filter((name) => pattern.test(name))
	return all.map((name) => fs.readFileSync(path.join(dir, out, name), 'utf8'))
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

const WARNING = 'at the top level of a module schedules work'
// The check at the start of each chunk (src/bundler/bundle.imba). The code of
// timer.imba contains the other names of the check.
const BANNER = 'if(s&&s.mustPause())await s.pause()'
const logs = {
	plain: build('plain'),
	zero: build('zero', '--web.stages', '0'),
	unminified: build('unminified', '-M', '--web.stages', '0'),
	narrow: build('narrow', '--web.stages', '5'),
	wide: build('wide', '--web.stages', '50')
}
const plain = run('plain')
const zero = run('zero')
const unminified = run('unminified')
const narrow = run('narrow')
const wide = run('wide')

test('the modules run in the same order with stages as without stages', () => {
	assert.deepStrictEqual(plain.log, ['a1', 'a2', 'a3', 'vendor', 'b1', 'b2', 'b3', 'main 2', 'task', 'lazy'])
	assert.strictEqual(plain.stages, null)
	assert.deepStrictEqual(zero.log, plain.log)
	assert.deepStrictEqual(unminified.log, plain.log)
	assert.deepStrictEqual(wide.log, plain.log)
})

test('a check by a task during a pause waits until the pause ends', () => {
	assert.deepStrictEqual(narrow.log, plain.log)
	assert.ok(narrow.stages.length >= 1, narrow.stages.length + ' pauses')
})

test('a build with a budget of 0 ms pauses before each Imba module', () => {
	const paths = unminified.stages.map(([ms, at]) => at).filter((at) => at && at.endsWith('.imba')).sort()
	const modules = ['a.imba', 'a1.imba', 'a2.imba', 'a3.imba', 'b.imba', 'b1.imba', 'b2.imba', 'b3.imba', 'lazy.imba', 'main.imba', 'other.imba', 'timer.imba']
	assert.deepStrictEqual(paths, modules)
	assert.ok(zero.stages.length >= modules.length, zero.stages.length + ' pauses')
})

test('a module that the app imports after its start starts a new stage, and does not pause', () => {
	assert.deepStrictEqual(wide.stages, [])
})

test('iife, worker and node bundles, and a build without stages, have no checks', () => {
	for (const out of ['zero', 'unminified']) {
		const texts = outputs(out, /(\.iife\.js|\.worker\.js|^server\.js)$/)
		assert.strictEqual(texts.length, 3, 'outputs of ' + out)
		for (const text of texts) assert.doesNotMatch(text, /imba\.stages|mustPause/)
		assert.ok(outputs(out, /^public\/assets\/main\..*\.js$/)[0].includes(BANNER), 'no check in the main chunk of ' + out)
	}
	for (const text of outputs('plain', /\.js$/)) assert.ok(!text.includes(BANNER), 'a check in the plain build')
})

test('the build warns for top-level code that schedules work, but not in an entry, in a function or for an awaited import', () => {
	assert.strictEqual(logs.zero.split(WARNING).length - 1, 2, logs.zero)
	assert.match(logs.zero, /timer\.imba:1:0/)
	assert.match(logs.zero, /timer\.imba:5:0/)
	assert.strictEqual(logs.plain.split(WARNING).length - 1, 0, logs.plain)
})

if (failed) {
	console.error(failed + ' test(s) failed')
	process.exit(1)
}
