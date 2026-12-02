
import np from 'path'
import nfs from 'fs'
import {createHash} from 'crypto'
import {idGenerator,slash} from './utils'

const hashedKeyCache = {

}

const keyPathCache  = {

}
import log from '../utils/logger'

# Makes the temporary file names of one process unique.
let tmpcount = 0

# The number of source ids. Each id has at most 8 letters (see idGenerator).
const SOURCE_ID_COUNT = 25 ** 8

export default class Cache
	def constructor options
		#key = Symbol!
		o = options
		dir = o.cachedir # or np.resolve(program.cwd,'.cache') # file.absdir # np.dirname()
		nodefs = o.volume or nfs
		packages = new Map
		sourceIds = new Map
		sourceKeys = new Map

		data = {
			cache: {}
		}

		mintime = o.mtime or 0
		persistToDisk = !!dir
		idFaucet = idGenerator!
		preload!

	def preload
		return unless persistToDisk
		unless nodefs.existsSync(dir)
			nodefs.mkdirSync(dir)

		let entries = nodefs.readdirSync(dir)
		for entry in entries
			cache[entry] = {exists: 1}

		log.ts "cache loaded"
		self

	def setup
		yes

	def save
		self

	def deserialize
		self

	def serialize
		self

	get cache
		data.cache ||= {}

	def normalizeKey key
		if hashedKeyCache[key]
			return hashedKeyCache[key]

		let hash = createHash('sha1')
		hash.update(key)
		hashedKeyCache[key] = hash.digest('hex') # '_' + hash.digest('hex').slice(0,-1)

	def fullKeyPath key
		keyPathCache[key] ||= np.resolve(dir,key)

	def getKeyTime key
		key = normalizeKey(key)
		let cached = cache[key]

		if cached and cached.time
			return cached.time

		if cached and cached.exists and persistToDisk
			let path = fullKeyPath(key)
			nodefs.statSync(path).mtimeMs
		else
			0

	# Returns the folder and the key of the package of the folder `dir`. The
	# package is the nearest package.json at or above `dir` that has a name. A
	# package.json without a name, for example one that only sets `sideEffects`,
	# does not start a package. Returns null when no package.json above `dir` has
	# a name. The key is the name and version of the package. For a package in
	# node_modules, the key starts with the folder of the package from the first
	# node_modules folder: npm can install one version of a package in two
	# folders, and the two copies are different modules.
	def packageOf dir
		return packages.get(dir) if packages.has(dir)
		let pkg = null
		let file = np.join(dir,'package.json')
		if nodefs.existsSync(file)
			let text = nodefs.readFileSync(file,'utf8')
			# Node accepts a byte order mark at the start of package.json.
			text = text.slice(1) if text.charCodeAt(0) == 0xFEFF
			let body = JSON.parse(text)
			if body.name
				let at = slash(dir).indexOf('/node_modules/')
				let place = at >= 0 ? slash(dir).slice(at + 1) + ':' : ''
				pkg = {dir: dir, key: "{place}{body.name}@{body.version or ''}"}
		let up = np.dirname(dir)
		if !pkg and up != dir
			pkg = packageOf(up)
		packages.set(dir,pkg)
		return pkg

	# Returns the id of the source file at `path`. The compiler makes the CSS
	# class names of the file from it. The id comes from the key of the package
	# and the path of the file in the package. So each build of the same source
	# gives the same ids, in each process and in each folder, and the files of
	# other packages get other ids. A file outside a package gets its id from
	# its full path, so it gets the same id only in the same folder.
	def getSourceId path
		return sourceIds.get(path) if sourceIds.has(path)
		let pkg = packageOf(np.dirname(path))
		let key = pkg ? "{pkg.key}/{slash(np.relative(pkg.dir,path))}" : slash(path)
		let hash = createHash('sha1').update(key).digest('hex')
		let id = idFaucet(parseInt(hash.slice(0,12),16) % SOURCE_ID_COUNT)
		let other = sourceKeys.get(id)
		if other and other != key
			throw new Error("The source files {other} and {key} get the same id '{id}'. Rename one of them.")
		sourceKeys.set(id,key)
		sourceIds.set(path,id)
		return id

	def getKeyValue key
		let path = fullKeyPath(key)
		let val = await nodefs.promises.readFile(path,'utf8')
		JSON.parse(val)

	# Writes the value to a temporary file and renames that file to the key
	# path. Other processes that share the cache dir then read either the old
	# value or the new value, never a partly written file.
	def setKeyValue key, value
		return unless persistToDisk # dont use if in-memory
		let path = fullKeyPath(key)
		let tmp = "{path}.{process.pid}.{tmpcount++}.tmp"
		try
			await nodefs.promises.writeFile(tmp,JSON.stringify(value))
			await nodefs.promises.rename(tmp,path)
		catch error
			console.warn "Could not write the cache file {path}: {error.message}"
			nodefs.promises.unlink(tmp).catch(do null)

	def memo name, time, cb
		let key = normalizeKey(name)
		time = mintime if mintime > time

		let cached = cache[key]

		if cached and cached.time >= time
			return cached.promise

		let keytime = getKeyTime(name)

		# check for file on disk
		# let file = program.fs.lookup(np.resolve(dir,key))
		# let mtime = file.mtimesync

		if (keytime > time) and !process.env.CI
			let promise = getKeyValue(key).catch do(error)
				console.warn "Could not read the cache file for {name}, compiling it again: {error.message}"
				let val = await cb!
				setKeyValue(key,val)
				val

			cached = cache[key] = {
				time: Date.now!
				promise: promise
			}
			return cached.promise
		else
			cached = cache[key] = {
				time: Date.now!
				promise: cb!
			}

			cached.promise.then do(val)
				setKeyValue(key,val)

			return cached.promise