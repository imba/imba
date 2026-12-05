// Checks the outputs of bundles that a node entry imports: a web bundle
// (`?web`), a bundle of browser code that runs on node (`?nodeweb`) and a
// node bundle (`?esm`). The nodeweb bundle must run as its own program, also
// when it bundles CommonJS code that requires a node builtin. An image that
// the web and nodeweb bundles import must be in the public folder, because
// the browser loads it. The node bundle must keep its own env and code.
// A second build of the same app sets `splitting: true` for nodeweb bundles:
// then the dynamic imports load chunks, as in a browser, and a module in a
// shared chunk runs before the first import of the entry (a limit of
// esbuild). A third build turns the chunks off with the flag
// `--nodeweb.splitting false`. Two bundles that write one file with different
// contents must stop the build. Two bundles that write one file with equal
// contents must also build again in watch mode.
// Run via `npm run test-bundler` (also part of CI).
import { spawn, spawnSync } from 'child_process'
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

// The file name of a service worker bundle has no hash. So two service
// workers with the same file name write one file.
const collide = {
	'package.json': JSON.stringify({ name: 'collide-app', version: '1.0.0' }),
	'a/sw.imba': "console.log 'a'\n",
	'b/sw.imba': "console.log 'b'\n",
	'server.imba': "import a from './a/sw.imba?serviceworker'\nimport b from './b/sw.imba?serviceworker'\nconsole.log String(a), String(b)\n"
}

// The web bundle and the nodeweb bundle both copy tool.js with `?file`, so
// both write one file with equal contents. The build changes the source map
// comment of the copy that it keeps, so the final text of that copy is not
// the text of the file.
const twice = {
	'package.json': JSON.stringify({ name: 'twice-app', version: '1.0.0' }),
	'tool.js': 'export const tool = 1\n//# sourceMappingURL=tool.js.map\n',
	'client.imba': "import tool from './tool.js?file'\nconsole.log String(tool)\n",
	'render.imba': "import tool from './tool.js?file'\nconsole.log String(tool)\n",
	'server.imba': "import client from './client.imba?web'\nimport render from './render.imba?nodeweb'\nconsole.log 'v0', String(client), String(render)\n"
}

function write(folder, files) {
	for (const [name, body] of Object.entries(files)) {
		fs.mkdirSync(path.dirname(path.join(folder, name)), { recursive: true })
		fs.writeFileSync(path.join(folder, name), body)
	}
}

const split = path.join(dir, 'split')
const flagged = path.join(dir, 'flagged')
const splitApp = { ...app, 'imbaconfig.json': JSON.stringify({ options: { ...options, nodeweb: { splitting: true } } }) }
write(dir, app)
write(split, splitApp)
write(flagged, splitApp)
write(path.join(dir, 'collide'), collide)
write(path.join(dir, 'twice'), twice)

const env = { ...process.env, IMBA_CACHEDIR: path.join(dir, 'cache') }

// Builds server.imba of `folder` into `folder/out`
function build(folder, ...flags) {
	return spawnSync(process.execPath, [imba, 'build', 'server.imba', '-o', 'out', ...flags], { cwd: folder, env, encoding: 'utf8', timeout: 120000 })
}

// Builds server.imba of `folder` in watch mode. After the first build, it
// changes server.imba each second until a second build is done, the process
// stops, or 90 seconds pass. Gives the state and the output of the process.
// Only server.imba changes, so the web and nodeweb bundles give the results
// of their first build again.
function watchBuild(folder) {
	return new Promise((resolve) => {
		const child = spawn(process.execPath, [imba, 'build', 'server.imba', '-o', 'out', '-w'], { cwd: folder, env })
		let text = ''
		let edits = 0
		let editor = null
		const builds = () => (text.match(/built /g) || []).length
		const finish = (state) => {
			clearTimeout(timer)
			clearInterval(editor)
			child.removeAllListeners('exit')
			child.kill()
			resolve({ state, text })
		}
		const timer = setTimeout(() => finish('timeout'), 90000)
		const read = (data) => {
			text += data
			if (builds() >= 2) return finish('built again')
			if (builds() >= 1 && !editor) {
				editor = setInterval(() => {
					edits++
					fs.writeFileSync(path.join(folder, 'server.imba'), twice['server.imba'].replace("'v0'", `'v${edits}'`))
				}, 1000)
			}
		}
		child.stdout.on('data', read)
		child.stderr.on('data', read)
		child.on('exit', (code) => finish('stopped with code ' + code))
	})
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

test('the flag --nodeweb.splitting false gives one file, also when imbaconfig.json sets splitting: true', () => {
	const res = build(flagged, '--nodeweb.splitting', 'false')
	assert.strictEqual(res.status, 0, 'build failed: ' + res.stdout + res.stderr)
	const flaggedOut = path.join(flagged, 'out')
	assert.ok(!fs.existsSync(path.join(flaggedOut, 'assets', 'chunks')), 'chunks of the nodeweb bundle: ' + find(path.join(flaggedOut, 'assets'), /\.m?js$/))
	const server = run(flaggedOut, path.join(flaggedOut, 'server.js'))
	assert.strictEqual(run(flaggedOut, server.render).seen, 'yes')
})

test('a build stops when two bundles write one file with different contents', () => {
	const res = build(path.join(dir, 'collide'))
	const text = res.stdout + res.stderr
	assert.notStrictEqual(res.status, 0, 'the build did not stop: ' + text)
	assert.match(text, /two bundles write \S*out\/sw\.worker\.js\S* with different contents/, text)
	assert.match(text, /a\/sw\.imba\?serviceworker/, text)
	assert.match(text, /b\/sw\.imba\?serviceworker/, text)
})

const watched = await watchBuild(path.join(dir, 'twice'))

test('in watch mode, a build after a change of the server keeps a file that two bundles write with equal contents', () => {
	assert.strictEqual(watched.state, 'built again', watched.text)
	assert.doesNotMatch(watched.text, /different contents|TypeError/, watched.text)
	const copies = find(path.join(dir, 'twice', 'out'), /(^|\/)tool\.[^/]*\.js$/)
	assert.strictEqual(copies.length, 1, 'copies of tool.js: ' + copies)
	assert.match(copies[0], /\/public\//, 'the copy is not in the public folder: ' + copies[0])
})

if (failed) {
	console.error(failed + ' test(s) failed')
	process.exit(1)
}
