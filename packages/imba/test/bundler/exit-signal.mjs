// Checks how bin/imba ends: with the exit code of its program, or with the
// signal that ended the program.
// Run via `npm run test-bundler` (also part of CI).
import { spawn } from 'child_process'
import assert from 'assert'
import path from 'path'
import fs from 'fs'
import os from 'os'
import { fileURLToPath } from 'url'

const __dirname = path.dirname(fileURLToPath(import.meta.url))
const imba = path.resolve(__dirname, '..', '..', 'bin', 'imba')
const dir = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'imba-exit-')))
// The command writes the built program to a temporary folder in here.
const tmpdir = path.join(dir, 'tmp')
fs.mkdirSync(tmpdir)

const files = {
	'signal.imba': "process.kill(process.pid,process.argv[2])\nsetTimeout(&,10000) do yes\n",
	'code.imba': "process.exit Number(process.argv[2])\n",
	'wait.imba': "setTimeout(&,10000) do yes\nconsole.log 'ready'\n",
	'handler.imba': "process.on('SIGINT') do process.exit 5\nsetTimeout(&,10000) do yes\nconsole.log 'ready'\n",
}

for (const [name, text] of Object.entries(files)) fs.writeFileSync(path.join(dir, name), text)

// Runs bin/imba and returns its exit code and signal. With `interrupt`, sends
// SIGINT to the command when the program prints its first output.
function run(args, { interrupt = false } = {}) {
	return new Promise((resolve) => {
		const env = { ...process.env, TMPDIR: tmpdir, TMP: tmpdir, TEMP: tmpdir, IMBA_CACHEDIR: path.join(dir, 'cache') }
		const child = spawn(process.execPath, [imba, ...args], { cwd: dir, env, stdio: ['ignore', 'pipe', 'inherit'] })
		child.stdout.once('data', () => interrupt && child.kill('SIGINT'))
		child.on('close', (code, signal) => resolve({ code, signal }))
	})
}

let failed = 0
async function test(name, fn) {
	try {
		await fn()
		console.log('ok - ' + name)
	} catch (e) {
		failed++
		console.error('not ok - ' + name)
		console.error('    ' + e.message)
	}
}

for (const flags of [[], ['--esm']]) {
	const command = ['imba', ...flags].join(' ')

	for (const signal of ['SIGTERM', 'SIGKILL']) {
		await test(`${command}: ends with ${signal} when ${signal} ends the program`, async () => {
			assert.deepStrictEqual(await run([...flags, 'signal.imba', signal]), { code: null, signal })
		})
	}

	for (const code of [0, 3]) {
		await test(`${command}: ends with exit code ${code} of the program`, async () => {
			assert.deepStrictEqual(await run([...flags, 'code.imba', String(code)]), { code, signal: null })
		})
	}
}

await test('an interrupt ends the command with SIGINT when the program has no handler', async () => {
	assert.deepStrictEqual(await run(['wait.imba'], { interrupt: true }), { code: null, signal: 'SIGINT' })
})

await test('an interrupt ends the command with the exit code of the handler of the program', async () => {
	assert.deepStrictEqual(await run(['handler.imba'], { interrupt: true }), { code: 5, signal: null })
})

await test('the command removes its temporary folder after each run', () => {
	assert.deepStrictEqual(fs.readdirSync(tmpdir).filter((name) => name.startsWith('tmp-')), [])
})

fs.rmSync(dir, { recursive: true, force: true })

if (failed) {
	console.error(failed + ' test(s) failed')
	process.exit(1)
}
console.log('all exit signal tests passed')
