# Checks which adoption code `imba build` puts in the browser bundle of an app:
# the claim functions only when the app imports `imba/adopt`.
# Run via `npm run test-bundler` (also part of CI, after `npm run build`),
# from the package folder.
import assert from 'node:assert'
import nfs from 'node:fs'
import np from 'node:path'
import os from 'node:os'
import {spawnSync} from 'node:child_process'

const IMBA = np.resolve('bin/imba')
const CLAIM = np.resolve('src/imba/dom/claim.imba')
const STATE = np.resolve('src/imba/dom/claim-state.imba')
const COMPONENT = np.resolve('src/imba/dom/component.imba')

let failed = 0

def check name, cb
	try
		await cb!
		console.log "ok - {name}"
	catch e
		failed++
		console.error "not ok - {name}"
		console.error "    {e.message}"

# The modules in the browser bundle that `imba build` makes for an app with
# the code `code`. A bundle that is not minified has a comment with the path
# of each module, relative to the real path of the build folder (on macOS,
# `os.tmpdir()` is a symbolic link).
def bundledFiles code
	let dir = nfs.realpathSync(nfs.mkdtempSync(np.join(os.tmpdir!,'imba-adopt-')))
	try
		nfs.writeFileSync(np.join(dir,'app.imba'),code)
		let env = Object.assign({},process.env,{IMBA_CACHEDIR: np.join(dir,'cache')})
		let args = [IMBA,'build','--web','--no-minify','--force','-o','out','app.imba']
		let res = spawnSync(process.execPath,args,{cwd: dir, env: env, encoding: 'utf8'})
		assert.equal res.status, 0, "imba build failed: {res.stdout}{res.stderr}"
		let files = []
		let assets = np.join(dir,'out','assets')
		for name in nfs.readdirSync(assets)
			continue unless name.endsWith('.js')
			for line in nfs.readFileSync(np.join(assets,name),'utf8').split('\n')
				files.push(np.resolve(dir,line.slice(3))) if line.startsWith('// ')
		return files
	finally
		nfs.rmSync(dir,recursive: yes, force: yes)

def main
	assert nfs.existsSync(CLAIM), "run from the package folder: {CLAIM} not found"

	await check "an app that does not import imba/adopt has no claim functions" do
		let files = bundledFiles("tag app-root\n\t<self> <p> 'hello'\n\nimba.mount <app-root>\n")
		assert files.includes(COMPONENT), 'the bundle has no component code'
		assert !files.includes(CLAIM), 'the bundle has the claim functions'

	await check "imba/adopt gives adopt and the claim functions of the same Imba" do
		let files = bundledFiles("import \{adopt\} from 'imba/adopt'\n\ntag app-root\n\t<self> <p> 'hello'\n\nwindow.adopt = adopt\nimba.mount <app-root>\n")
		assert files.includes(CLAIM), 'the bundle has no claim functions of this Imba'
		let states = files.filter(do $1.endsWith(np.join('src','imba','dom','claim-state.imba')))
		assert.deepEqual states, [STATE]

	await check "an import of imba/adopt without names gives the claim functions" do
		let files = bundledFiles("import 'imba/adopt'\n\ntag app-root\n\t<self> <p> 'hello'\n\nimba.mount <app-root>\n")
		assert files.includes(CLAIM), 'the bundle has no claim functions'

	process.exit(1) if failed

main!
