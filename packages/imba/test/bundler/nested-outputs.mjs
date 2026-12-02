// Checks the outputs of bundles that a node entry imports: a web bundle
// (`?web`), a bundle of browser code that runs on node (`?nodeweb`) and a
// node bundle (`?esm`). The nodeweb bundle must run as its own program, also
// when it bundles CommonJS code that requires a node builtin. An image that
// the web and nodeweb bundles import must be in the public folder, because
// the browser loads it. The node bundle must keep its own env and code.
// Run via `npm run test-bundler` (also part of CI).
import { spawnSync } from 'child_process'
import assert from 'assert'
import path from 'path'
import fs from 'fs'
import os from 'os'
import { fileURLToPath } from 'url'

const __dirname = path.dirname(fileURLToPath(import.meta.url))
const imba = path.resolve(__dirname, '..', '..', 'bin', 'imba')
const dir = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'imba-nested-outputs-')))

// A PNG of 1×1 pixel
const PNG = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==', 'base64')

const files = {
	'package.json': JSON.stringify({ name: 'nested-outputs-app', version: '1.0.0' }),
	// A define of the base preset, which all bundles share, and a banner of the
	// esm preset that declares require
	'imbaconfig.json': JSON.stringify({ options: {
		base: { define: { 'globalThis.APP_BUILD': '"nested"' } },
		esm: { banner: "import { createRequire } from 'module'; const require = createRequire(import.meta.url);" }
	} }),
	'pic.png': PNG,
	// A CommonJS package that requires a node builtin, as the `debug` package does
	'node_modules/needs-tty/package.json': JSON.stringify({ name: 'needs-tty', version: '1.0.0', main: 'index.js' }),
	'node_modules/needs-tty/index.js': "const tty = require('tty');\nexports.isatty = typeof tty.isatty;\n",
	'client.imba': "import pic from './pic.png'\nconsole.log String(pic)\n",
	'render.imba': "import pic from './pic.png'\nimport {isatty} from 'needs-tty'\n\nconsole.log JSON.stringify(\{isatty: isatty, pic: String(pic)\})\n",
	// The server imports the render bundle through a second module. So the build
	// starts the render bundle after the web bundle, as in an app server.
	'server.imba': "import client from './client.imba?web'\nimport {renderer, worker} from './pool.imba'\n\nconsole.log JSON.stringify(\{render: renderer.path, job: worker.path\})\n",
	'pool.imba': "import render from './render.imba?nodeweb'\nimport job from './job.mjs?esm'\nexport const renderer = render\nexport const worker = job\n",
	// A node module that calls require
	'job.mjs': "console.log(JSON.stringify({ env: process.env.APP_RUNTIME, fs: typeof require('fs').readFile }))\n"
}

for (const [name, body] of Object.entries(files)) {
	fs.mkdirSync(path.dirname(path.join(dir, name)), { recursive: true })
	fs.writeFileSync(path.join(dir, name), body)
}

const env = { ...process.env, IMBA_CACHEDIR: path.join(dir, 'cache'), IMBA_ALIASDIR: path.join(dir, 'aliases') }

const build = spawnSync(process.execPath, [imba, 'build', 'server.imba', '-o', 'out'], { cwd: dir, env, encoding: 'utf8', timeout: 120000 })
assert.strictEqual(build.status, 0, 'build failed: ' + build.stdout + build.stderr)

// Runs a built file and returns what it printed.
function run(file) {
	const res = spawnSync(process.execPath, [file], { cwd: path.join(dir, 'out'), env: { ...process.env, APP_RUNTIME: 'runtime-value' }, encoding: 'utf8' })
	assert.strictEqual(res.status, 0, 'run of ' + file + ' failed: ' + res.stdout + res.stderr)
	return JSON.parse(res.stdout.trim().split('\n').pop())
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

const server = run(path.join(dir, 'out', 'server.js'))

test('the nodeweb bundle runs as its own program and can require a node builtin', () => {
	const res = run(server.render)
	assert.strictEqual(res.isatty, 'function')
})

test('an image that the web bundle and the nodeweb bundle import is in the public folder', () => {
	const names = fs.readdirSync(path.join(dir, 'out', 'public', 'assets')).filter((name) => name.startsWith('pic.'))
	assert.strictEqual(names.length, 1, 'no image in out/public/assets: ' + fs.readdirSync(path.join(dir, 'out', 'public', 'assets')))
})

test('a node bundle next to a nodeweb bundle reads the env of its process', () => {
	assert.strictEqual(run(server.job).env, 'runtime-value')
})

test('a node bundle whose config banner declares require runs', () => {
	assert.strictEqual(run(server.job).fs, 'function')
})

fs.rmSync(dir, { recursive: true, force: true })

if (failed) {
	console.error(failed + ' test(s) failed')
	process.exit(1)
}
