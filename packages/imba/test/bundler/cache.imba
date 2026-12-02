# Checks how the bundler cache (src/bundler/cache.imba) reads and writes its files,
# and the source ids that it gives.
# Run via `npm run test-bundler` (also part of CI).
import assert from 'node:assert'
import nfs from 'node:fs'
import np from 'node:path'
import os from 'node:os'
import Cache from '../../src/bundler/cache'

# The cache does not read its files when CI is set.
delete process.env.CI

let failed = 0

def check name, cb
	try
		await cb!
		console.log "ok - {name}"
	catch e
		failed++
		console.error "not ok - {name}"
		console.error "    {e.message}"

def tmpdir
	nfs.mkdtempSync(np.join(os.tmpdir!,'imba-cache-'))

def keypath dir, name
	let cache = new Cache(cachedir: dir)
	cache.fullKeyPath(cache.normalizeKey(name))

# Makes a folder with a package.json, and returns the path of the folder.
def makePackage name, version
	let dir = tmpdir!
	nfs.writeFileSync(np.join(dir,'package.json'),JSON.stringify({name: name, version: version}))
	return dir

# Returns the error that cb throws, or null.
def errorOf cb
	try
		cb!
		return null
	catch e
		return e

def main
	await check "a cache file with invalid JSON is compiled again, and memo returns the compiled value" do
		let name = '/src/invalid.imba:node'
		let dir = tmpdir!
		nfs.writeFileSync(keypath(dir,name),'{"js":')
		let cache = new Cache(cachedir: dir)
		let val = await cache.memo(name,1,do Promise.resolve({js: 'compiled'}))
		assert.deepEqual val, {js: 'compiled'}

	await check "a reader that opened a cache file before a write reads the complete previous value" do
		let name = '/src/rewrite.imba:node'
		let dir = tmpdir!
		let path = keypath(dir,name)
		let cache = new Cache(cachedir: dir)
		let key = cache.normalizeKey(name)
		await cache.setKeyValue(key,{js: 'old'})
		let fd = nfs.openSync(path,'r')
		await cache.setKeyValue(key,{js: 'new'})
		assert.equal nfs.readFileSync(fd,'utf8'), '{"js":"old"}'
		assert.equal nfs.readFileSync(path,'utf8'), '{"js":"new"}'
		nfs.closeSync(fd)

	await check "a file gets the same source id in each process, also when another process adds a file first" do
		let dir = tmpdir!
		let pkg = makePackage('app','1.0.0')
		let first = new Cache(cachedir: dir)
		let other = new Cache(cachedir: dir)
		other.getSourceId(np.join(pkg,'other.imba'))
		let id = first.getSourceId(np.join(pkg,'main.imba'))
		assert.equal new Cache(cachedir: dir).getSourceId(np.join(pkg,'main.imba')), id

	await check "the source id of a file is the same in each folder of its package" do
		let cache = new Cache(cachedir: tmpdir!)
		let a = makePackage('app','1.0.0')
		let b = makePackage('app','1.0.0')
		assert.equal cache.getSourceId(np.join(a,'src','main.imba')), cache.getSourceId(np.join(b,'src','main.imba'))

	await check "the same path in another package or in another version of the package gets another source id" do
		let cache = new Cache(cachedir: tmpdir!)
		let ids = for [name,version] in [['app','1.0.0'],['other','1.0.0'],['app','2.0.0']]
			cache.getSourceId(np.join(makePackage(name,version),'main.imba'))
		assert.equal new Set(ids).size, 3

	await check "a package.json without a name does not start a package" do
		let cache = new Cache(cachedir: tmpdir!)
		let a = makePackage('app','1.0.0')
		let b = makePackage('app','1.0.0')
		nfs.mkdirSync(np.join(b,'src'))
		nfs.writeFileSync(np.join(b,'src','package.json'),'{"sideEffects": false}')
		assert.equal cache.getSourceId(np.join(a,'src','main.imba')), cache.getSourceId(np.join(b,'src','main.imba'))

	await check "a package.json that starts with a byte order mark starts a package" do
		let cache = new Cache(cachedir: tmpdir!)
		let a = makePackage('app','1.0.0')
		let b = tmpdir!
		nfs.writeFileSync(np.join(b,'package.json'),'﻿' + JSON.stringify({name: 'app', version: '1.0.0'}))
		assert.equal cache.getSourceId(np.join(b,'main.imba')), cache.getSourceId(np.join(a,'main.imba'))

	await check "two copies of one package version in node_modules get other source ids, and the same ids in each folder of the app" do
		let cache = new Cache(cachedir: tmpdir!)
		# Returns the source id of card.imba in a copy of widget@1.0.0 in node_modules/<owner>/node_modules.
		let copy = do(app,owner)
			let dir = np.join(app,'node_modules',owner,'node_modules','widget')
			nfs.mkdirSync(dir,recursive: yes)
			nfs.writeFileSync(np.join(dir,'package.json'),JSON.stringify({name: 'widget', version: '1.0.0'}))
			cache.getSourceId(np.join(dir,'card.imba'))
		let a = tmpdir!
		let b = tmpdir!
		assert.notEqual copy(a,'left'), copy(a,'right')
		assert.equal copy(a,'left'), copy(b,'left')

	await check "two files that get the same source id stop with an error that names both files" do
		let cache = new Cache(cachedir: tmpdir!)
		let pkg = makePackage('app','1.0.0')
		# The hash of getSourceId gives these two paths the same id. A search over
		# the names f0.imba, f1.imba, … finds a new pair when the hash changes.
		cache.getSourceId(np.join(pkg,'f378804.imba'))
		let error = errorOf do cache.getSourceId(np.join(pkg,'f680926.imba'))
		assert.ok error, 'no error'
		assert.match error.message, /^The source files app@1\.0\.0\/f378804\.imba and app@1\.0\.0\/f680926\.imba get the same id '[a-z]+'\. Rename one of them\.$/

	process.exit(1) if failed

main!
