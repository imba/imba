// Runs the test files of each folder in the arguments, one file at a time:
// an .imba file with bin/imba, an .mjs file with node. Each .imba or .mjs file
// directly in a folder is a test file, so a new test needs no change of
// package.json. Put helpers and fixtures of tests in a subfolder.
// Exits with 1 when a file fails, after it runs all files.
// usage: node scripts/run-node-tests.mjs test/server test/bundler
import { spawnSync } from 'child_process'
import fs from 'fs'
import path from 'path'
import { fileURLToPath } from 'url'

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..')
const imba = path.join('bin', 'imba')
const folders = process.argv.slice(2)

if (!folders.length) {
	console.error('usage: node scripts/run-node-tests.mjs <folder>...')
	process.exit(1)
}

const failed = []
for (const folder of folders) {
	const names = fs.readdirSync(path.resolve(root, folder)).filter((name) => /\.(imba|mjs)$/.test(name)).sort()
	for (const name of names) {
		const file = path.join(folder, name)
		console.log('# ' + file)
		const args = name.endsWith('.imba') ? [imba, file] : [file]
		const res = spawnSync(process.execPath, args, { cwd: root, stdio: 'inherit' })
		if (res.status !== 0) failed.push(file)
	}
}

if (failed.length) {
	console.error(failed.length + ' test file(s) failed: ' + failed.join(', '))
	process.exit(1)
}
