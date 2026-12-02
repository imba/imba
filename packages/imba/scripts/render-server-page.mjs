// Renders the server part of a browser test page on node.
//
// A test file in test/apps with `export def server` is a server page.
// The test runner bundles the file for node, calls `server` in a new node
// process, and puts the result into the page before the browser code runs.
// `server` returns the HTML of the page body as a string or an element, or an
// object {body, attributes}: `attributes` are the attributes of the <html>
// element of the page.
import { execFile } from 'child_process'
import fs from 'fs'
import os from 'os'
import path from 'path'
import { createRequire } from 'module'

// The plugin that compiles the .imba files of the Imba package in `root` with
// the compiler options `options` (default: for node). It resolves `imba` and
// `imba/<name>` to the source files of the package, with the `imba` condition
// of its exports.
export function imbaPlugin(root, compiler, options = { platform: 'node' }) {
	const packageExports = JSON.parse(fs.readFileSync(path.join(root, 'package.json'), 'utf-8')).exports
	const resolveImba = (specifier) => {
		let entry = packageExports['.' + specifier.slice(4)]
		if (entry && typeof entry == 'object') entry = entry.imba || entry.default
		return entry ? path.join(root, entry) : null
	}
	return {
		name: 'imba-source',
		setup(build) {
			build.onResolve({ filter: /^imba(\/[\w-]+)?$/ }, (args) => {
				const file = resolveImba(args.path)
				return file ? { path: file } : null
			})
			build.onLoad({ filter: /\.imba$/ }, async (args) => {
				const body = await fs.promises.readFile(args.path, 'utf-8')
				const out = compiler.compile(body, Object.assign({ format: 'esm', sourcePath: args.path, raiseErrors: false }, options))
				if (out.errors && out.errors.length) {
					return { errors: out.errors.map((e) => ({ text: e.message, location: { file: args.path } })) }
				}
				return { contents: out.js, loader: 'js', resolveDir: path.dirname(args.path) }
			})
		},
	}
}

// The program of the node process: it loads the spec module first, so that
// the tests of the file only register, then it writes the result of `server`
// as JSON to the file `result`. The render can write to stdout.
function program(file, result) {
	return `
import 'imba/spec'
import fs from 'fs'
import { server } from ${JSON.stringify(file)}
let value = await server()
let page = value && Object.getPrototypeOf(value) === Object.prototype ? value : { body: value }
fs.writeFileSync(${JSON.stringify(result)}, JSON.stringify({ body: String(page.body ?? ''), attributes: page.attributes || {} }))
`
}

// Returns {body, attributes} for the test file `file`. `root` is the folder of
// the Imba package that the page uses.
export async function renderServerPage(file, root) {
	const require = createRequire(path.join(root, 'package.json'))
	const esbuild = require('esbuild')
	const compiler = require(path.join(root, 'dist', 'compiler.cjs'))
	const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'imba-server-page-'))
	const outfile = path.join(dir, 'server.mjs')
	const result = path.join(dir, 'result.json')
	try {
		await esbuild.build({
			stdin: { contents: program(file, result), resolveDir: root, sourcefile: 'server-page.mjs', loader: 'js' },
			outfile,
			bundle: true,
			format: 'esm',
			platform: 'node',
			plugins: [imbaPlugin(root, compiler)],
			resolveExtensions: ['.node.imba', '.imba', '.mjs', '.js', '.cjs', '.json'],
			banner: { js: "import { createRequire as __createRequire } from 'module'; const require = __createRequire(import.meta.url);" },
			logLevel: 'silent',
		})
		await new Promise((resolve, reject) => {
			execFile(process.execPath, [outfile], { maxBuffer: 64 * 1024 * 1024 }, (error, stdout, stderr) => {
				if (error) reject(new Error(stderr.trim() || error.message))
				else resolve()
			})
		})
		return JSON.parse(fs.readFileSync(result, 'utf-8'))
	} finally {
		fs.rmSync(dir, { recursive: true, force: true })
	}
}
