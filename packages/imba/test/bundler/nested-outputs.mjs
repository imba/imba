// Checks the outputs of bundles that a node entry imports: a web bundle
// (`?web`), a bundle of browser code that runs on node (`?nodeweb`) and a
// node bundle (`?esm`). The nodeweb bundle must run as its own program, also
// when it bundles CommonJS code that requires a node builtin. An image that
// the web and nodeweb bundles import must be in the public folder, because
// the browser loads it. The node bundle must keep its own env and code.
// A second build of the same app sets `splitting: true` for nodeweb bundles:
// then the dynamic imports load chunks, as in a browser, and a module in a
// shared chunk runs before the first import of the entry (a limit of
// esbuild).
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
process.on('exit', () => fs.rmSync(dir, { recursive: true, force: true }))

// A PNG of 1×1 pixel
const PNG = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==', 'base64')

// Options of imbaconfig.json: a define of the base preset, which all bundles
// share, and a banner of the esm preset that declares require
const options = {
	base: { define: { 'globalThis.APP_BUILD': '"nested"' } },
	esm: { banner: "import { createRequire } from 'module'; const require = createRequire(import.meta.url);" }
}

const app = {
	'package.json': JSON.stringify({ name: 'nested-outputs-app', version: '1.0.0' }),
	'imbaconfig.json': JSON.stringify({ options }),
	'pic.png': PNG,
	// CommonJS packages that require a node builtin, as the `debug` package does
	'node_modules/needs-tty/package.json': JSON.stringify({ name: 'needs-tty', version: '1.0.0', main: 'index.js' }),
	'node_modules/needs-tty/index.js': "const tty = require('tty');\nexports.isatty = typeof tty.isatty;\n",
	'node_modules/needs-os/package.json': JSON.stringify({ name: 'needs-os', version: '1.0.0', main: 'index.js' }),
	'node_modules/needs-os/index.js': "const os = require('os');\nexports.platform = typeof os.platform;\n",
	// The first import of the render entry sets a global, as the environment
	// module of a server render does
	'env.js': "globalThis.ENV_READY = 'yes'\n",
	// Reads the global when it loads. The render entry and the lazy module
	// shared.imba both import it, so with chunks it is in a shared chunk.
	'reads-env.js': "export const seen = globalThis.ENV_READY ?? 'missing'\n",
	// The web bundle and the nodeweb bundle both import shared.imba lazily
	'client.imba': "import pic from './pic.png'\nconsole.log String(pic)\nexport def later\n\tawait import('./shared')\n",
	'shared.imba': "import {seen} from './reads-env.js'\nexport const S = 'shared'\nexport const env = seen\n",
	// The module fails to load when FAIL is set
	'broken.imba': "export const first = 1\nif global.FAIL\n\tthrow new Error('module load failed')\nexport const second = 2\n",
	// Only a chunk of the nodeweb bundle has this package
	'uses-os.imba': "import {platform} from 'needs-os'\nexport const os = platform\n",
	// The stack of the error on line 12 starts at column 16. The minified code of
	// line 12 comes after two chunk imports on the same line.
	'loader.js': [
		'export async function attempt (fail) {',
		'\tglobalThis.FAIL = fail',
		'\ttry {',
		"\t\tconst m = await import('./broken.imba')",
		'\t\treturn {loaded: true, second: m.second ?? null}',
		'\t} catch (e) {',
		'\t\treturn {loaded: false, error: e.message}',
		'\t}',
		'}',
		'export async function later () {',
		"\tconst s = await import('./shared.imba')",
		"\tconst where = new Error('mark').stack.split('\\n')[1]",
		'\treturn {shared: s.S, where}',
		'}'
	].join('\n') + '\n',
	'render.imba': [
		"import './env.js'",
		"import pic from './pic.png'",
		"import {isatty} from 'needs-tty'",
		"import {seen} from './reads-env.js'",
		"import {attempt, later} from './loader.js'",
		'',
		'let first = await attempt(yes)',
		'let again = await attempt(no)',
		"let used = await import('./uses-os')",
		'let res = await later!',
		'console.log JSON.stringify({isatty: isatty, pic: String(pic), seen: seen, first: first, again: again, os: used.os, shared: res.shared, where: res.where})'
	].join('\n') + '\n',
	// The server imports the render bundle through a second module. So the build
	// starts the render bundle after the web bundle, as in an app server.
	'server.imba': "import client from './client.imba?web'\nimport {renderer, worker} from './pool.imba'\n\nconsole.log JSON.stringify(\{render: renderer.path, job: worker.path\})\n",
	'pool.imba': "import render from './render.imba?nodeweb'\nimport job from './job.mjs?esm'\nexport const renderer = render\nexport const worker = job\n",
	// A node module that calls require
	'job.mjs': "console.log(JSON.stringify({ env: process.env.APP_RUNTIME, fs: typeof require('fs').readFile }))\n"
}

function write(folder, files) {
	for (const [name, body] of Object.entries(files)) {
		fs.mkdirSync(path.dirname(path.join(folder, name)), { recursive: true })
		fs.writeFileSync(path.join(folder, name), body)
	}
}

const split = path.join(dir, 'split')
const splitApp = { ...app, 'imbaconfig.json': JSON.stringify({ options: { ...options, nodeweb: { splitting: true } } }) }
write(dir, app)
write(split, splitApp)

const env = { ...process.env, IMBA_CACHEDIR: path.join(dir, 'cache') }

// Builds server.imba of `folder` into `folder/out`
function build(folder, ...flags) {
	return spawnSync(process.execPath, [imba, 'build', 'server.imba', '-o', 'out', ...flags], { cwd: folder, env, encoding: 'utf8', timeout: 120000 })
}

// Runs a built file of the folder `out` with node and returns what it printed.
function run(out, file, ...flags) {
	const res = spawnSync(process.execPath, [...flags, file], { cwd: out, env: { ...process.env, APP_RUNTIME: 'runtime-value' }, encoding: 'utf8' })
	assert.strictEqual(res.status, 0, 'run of ' + file + ' failed: ' + res.stdout + res.stderr)
	return JSON.parse(res.stdout.trim().split('\n').pop())
}

// Builds the app in `folder`, runs its server and then its render bundle.
// Gives what the server and the render bundle printed.
function render(folder) {
	const res = build(folder, '-s')
	assert.strictEqual(res.status, 0, 'build failed: ' + res.stdout + res.stderr)
	const out = path.join(folder, 'out')
	const server = run(out, path.join(out, 'server.js'))
	return { server, result: run(out, server.render, '--enable-source-maps') }
}

// The paths in `folder` of the files whose name matches `pattern`
function find(folder, pattern) {
	return fs.readdirSync(folder, { recursive: true }).filter((name) => pattern.test(name)).map((name) => path.join(folder, name))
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

const out = path.join(dir, 'out')
const { server, result } = render(dir)

test('the nodeweb bundle runs as its own program and can require a node builtin', () => {
	assert.strictEqual(result.isatty, 'function')
})

test('an image that the web bundle and the nodeweb bundle import is in the public folder', () => {
	const names = fs.readdirSync(path.join(out, 'public', 'assets')).filter((name) => name.startsWith('pic.'))
	assert.strictEqual(names.length, 1, 'no image in out/public/assets: ' + fs.readdirSync(path.join(out, 'public', 'assets')))
})

test('a node bundle next to a nodeweb bundle reads the env of its process', () => {
	assert.strictEqual(run(out, server.job).env, 'runtime-value')
})

test('a node bundle whose config banner declares require runs', () => {
	assert.strictEqual(run(out, server.job).fs, 'function')
})

const splitOut = path.join(split, 'out')
const { server: splitServer, result: chunked } = render(split)
// The JS files of the nodeweb bundle. The public folder has the files of the
// web bundle, and the file of the node bundle is not part of the nodeweb bundle.
const renderFiles = find(path.join(splitOut, 'assets'), /\.m?js$/).filter((file) => file !== path.resolve(splitOut, splitServer.job))

test('with splitting, a module of the nodeweb bundle that fails to load fails again at the next import', () => {
	assert.deepStrictEqual(chunked.first, { loaded: false, error: 'module load failed' })
	assert.deepStrictEqual(chunked.again, { loaded: false, error: 'module load failed' })
})

test('with splitting, a chunk of the nodeweb bundle can require a node builtin', () => {
	assert.strictEqual(chunked.os, 'function')
})

test('with splitting, a module that both bundles import lazily is a chunk of each bundle, and only the web chunk is public', () => {
	assert.strictEqual(chunked.shared, 'shared')
	const own = find(path.join(splitOut, 'assets', 'chunks'), /^shared\..*\.m?js$/)
	const pub = find(path.join(splitOut, 'public', 'assets', 'chunks'), /^shared\..*\.m?js$/)
	assert.strictEqual(own.length, 1, 'chunks of the nodeweb bundle: ' + own)
	assert.strictEqual(pub.length, 1, 'public chunks: ' + pub)
	for (const file of find(path.join(splitOut, 'public'), /\.m?js$/)) {
		assert.doesNotMatch(fs.readFileSync(file, 'utf8'), /createRequire/, 'a file of the nodeweb bundle in the public folder: ' + file)
	}
})

test('with splitting, the nodeweb bundle has one copy of the manifest', () => {
	const heads = renderFiles.filter((file) => fs.readFileSync(file, 'utf8').includes('IMBA_MANIFEST='))
	assert.ok(renderFiles.length >= 4, 'files of the nodeweb bundle: ' + renderFiles)
	assert.strictEqual(heads.length, 1, 'files with the manifest: ' + heads)
})

test('with splitting, the source map of the nodeweb bundle gives the line and column of code after a chunk import', () => {
	assert.match(chunked.where, /loader\.js:12:16\)?$/)
})

test('with splitting, a module in a shared chunk runs before the first import of the entry', () => {
	// The entry file of esbuild imports its chunks before its own modules
	// (esbuild issue 399). reads-env.js is in a shared chunk, and env.js is
	// in the entry file.
	assert.strictEqual(chunked.seen, 'missing')
})

if (failed) {
	console.error(failed + ' test(s) failed')
	process.exit(1)
}
