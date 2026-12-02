// Checks the platform nodeweb: browser code that runs on node with the server
// DOM of Imba. It builds a small project with bin/imba and runs the bundle.
// Run via `npm run test-bundler` (also part of CI).
import { spawnSync } from 'child_process'
import assert from 'assert'
import path from 'path'
import fs from 'fs'
import os from 'os'
import { fileURLToPath } from 'url'

const __dirname = path.dirname(fileURLToPath(import.meta.url))
const imba = path.resolve(__dirname, '..', '..', 'bin', 'imba')
const tmp = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'imba-nodeweb-')))

const pkg = (name) => JSON.stringify({ name, version: '1.0.0', main: 'index.js' })

const files = {
	'package.json': JSON.stringify({ name: 'nodeweb-app', version: '1.0.0', dependencies: { 'pkg-bundled': '1.0.0', 'pkg-external': '1.0.0' } }),
	'.env': 'APP_NAME=app-name\nAPP_SECRET_KEY=secret-value\nAPP_PUBLIC_KEY=public-value\n',
	'web-or-node.web.imba': "export const value = 'web'\n",
	'web-or-node.node.imba': "export const value = 'node'\n",
	'web-or-node.imba': "export const value = 'default'\n",
	'node-or-default.node.imba': "export const value = 'node'\n",
	'node-or-default.imba': "export const value = 'default'\n",
	'nodeweb-or-web.nodeweb.imba': "export const value = 'nodeweb'\n",
	'nodeweb-or-web.web.imba': "export const value = 'web'\n",
	'node_modules/pkg-bundled/package.json': pkg('pkg-bundled'),
	'node_modules/pkg-bundled/index.js': "exports.value = 'bundled-code'\n",
	'node_modules/pkg-external/package.json': pkg('pkg-external'),
	'node_modules/pkg-external/index.js': "exports.value = 'external-code'\n",
	// The bundle loads this package at run time, with a name that the build cannot see.
	'node_modules/pkg-plugin/package.json': pkg('pkg-plugin'),
	'node_modules/pkg-plugin/index.js': "exports.value = 'plugin-code'\n",
	'loader.cjs': "module.exports = (name) => require(name).value\n",
	'main.imba': [
		"import {value as webOrNode} from './web-or-node'",
		"import {value as nodeOrDefault} from './node-or-default'",
		"import {value as nodewebOrWeb} from './nodeweb-or-web'",
		"import {value as bundled} from 'pkg-bundled'",
		"import {value as external} from 'pkg-external?external'",
		"import load from './loader.cjs'",
		"",
		"tag app-page",
		"\t<self> <p> window.location.pathname",
		"",
		"def render",
		"\tString(<app-page>)",
		"",
		"console.log JSON.stringify({",
		"\tflags: [$web$, $browser$, $node$, $nodeish$]",
		"\tfiles: [webOrNode, nodeOrDefault, nodewebOrWeb]",
		"\thtml: render!",
		"\tenv: [process.env.APP_NAME, process.env.APP_PUBLIC_KEY, process.env.APP_SECRET_KEY, process.env.HOME, process.env.NODE_ENV]",
		"\tpackages: [bundled, external, load('pkg-plugin')]",
		"})",
		"",
	].join('\n'),
}

for (const [name, text] of Object.entries(files)) {
	const file = path.join(tmp, name)
	fs.mkdirSync(path.dirname(file), { recursive: true })
	fs.writeFileSync(file, text)
}

// A process that does not stop in time fails the check. The builds keep
// their files in the project folder.
const env = { ...process.env, IMBA_ALIASDIR: path.join(tmp, 'aliases') }
function imbaCommand(args) {
	return spawnSync(process.execPath, [imba, ...args], { cwd: tmp, env, encoding: 'utf8', timeout: 120000 })
}

// Returns the value of the last line of stdout that is a JSON object.
function result(res) {
	assert.strictEqual(res.status, 0, 'exit code ' + res.status + ' (' + (res.signal || res.error || 'no signal') + '), stderr: ' + res.stderr)
	const line = res.stdout.trim().split('\n').reverse().find((l) => l.startsWith('{'))
	assert.ok(line, 'no JSON line in stdout: ' + res.stdout)
	return JSON.parse(line)
}

const built = imbaCommand(['build', '--platform', 'nodeweb', 'main.imba', '-o', 'out'])
assert.strictEqual(built.status, 0, 'build failed: ' + built.stdout + built.stderr)
const bundleFile = path.join(tmp, 'out', 'main.mjs')
const code = fs.readFileSync(bundleFile, 'utf8')
const out = result(spawnSync(process.execPath, [bundleFile], { cwd: tmp, encoding: 'utf8' }))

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

test('the code has the flags of a browser build', () => {
	assert.deepStrictEqual(out.flags, [true, true, false, false])
})

test('a file takes the nodeweb variant, then the web variant, then the node variant', () => {
	assert.deepStrictEqual(out.files, ['web', 'node', 'nodeweb'])
})

test('the Imba runtime is the server DOM, and window is its window', () => {
	assert.strictEqual(out.html, '<app-page class="_ssr_"><p>/</p></app-page>')
})

test('env values follow the rule of a browser build', () => {
	assert.deepStrictEqual(out.env, ['app-name', 'public-value', null, null, 'production'])
	assert.ok(!code.includes('secret-value'), 'the bundle contains a secret')
})

test('the dependencies are bundled, and an import with ?external stays external', () => {
	assert.deepStrictEqual(out.packages, ['bundled-code', 'external-code', 'plugin-code'])
	assert.ok(code.includes('bundled-code'), 'pkg-bundled is not in the bundle')
	assert.ok(!code.includes('external-code'), 'pkg-external is in the bundle')
	assert.match(code, /from\s*["']pkg-external["']/)
})

// The process of a run stops when the entry is done, because the runtime
// modules that no code uses are not in the bundle.
test('imba run --platform nodeweb runs the entry in development mode, and stops', () => {
	const ran = result(imbaCommand(['run', '--platform', 'nodeweb', 'main.imba']))
	assert.deepStrictEqual(ran, { ...out, env: ['app-name', 'public-value', null, null, 'development'] })
})

test('--esm keeps the platform nodeweb', () => {
	const esm = imbaCommand(['build', '--platform', 'nodeweb', '--esm', 'main.imba', '-o', 'out-esm'])
	assert.strictEqual(esm.status, 0, 'build failed: ' + esm.stdout + esm.stderr)
	const ran = result(spawnSync(process.execPath, [path.join(tmp, 'out-esm', 'main.mjs')], { cwd: tmp, encoding: 'utf8' }))
	assert.deepStrictEqual(ran.flags, [true, true, false, false])
})

test('imba run stops with an error for an unknown platform', () => {
	const res = imbaCommand(['run', '--platform', 'nodweb', 'main.imba'])
	assert.notStrictEqual(res.status, 0, 'the run did not fail: ' + res.stdout)
	assert.match(res.stdout + res.stderr, /unknown platform 'nodweb'/)
})

fs.rmSync(tmp, { recursive: true, force: true })

if (failed) {
	console.error(failed + ' test(s) failed')
	process.exit(1)
}
