import nfs from 'fs'
import np from 'path'
import {fdir} from '../../vendor/fdir/index.js'
import {parseAsset,parseHTML} from './assets'
import Component from './component'
import ChangeLog from './changes'

import imgsize from 'image-size'
import zlib from "zlib"

const blankStat = {
	size: 0,
	blocks: 0,
	atimeMs: 0,
	mtimeMs: 0,
	ctimeMs: 0,
	birthtimeMs: 0,
	atime: "",
	mtime: "",
	ctime: "",
	birthtime: ""
}

const FLAGS = {
	CHECKED: 1
	EXISTS: 2
	REGISTERED: 4
	WATCHED: 8
	RESOLVED: 16
	REMOVED: 32
	ADDED: 64
}

const LOG_COLORS = {
	".js": "cyan"
	".mjs": "cyan"
	".css": "magenta"
}

const globRegexCache = {}

def toArray value
	if value == null
		[]
	elif value isa Array
		value
	else
		[value]

def globToRegex pattern
	globRegexCache[pattern] ||= if true
		pattern = String(pattern)
		let source = '^'
		let i = 0
		while i < pattern.length
			let chr = pattern[i]
			if chr == '*'
				if pattern[i + 1] == '*'
					i += 2
					if pattern[i] == '/'
						i++
						source += '(?:.*\\/)?'
					else
						source += '.*'
					continue
				else
					source += '[^\\/]*'
			elif chr == '?'
				source += '[^\\/]'
			elif chr == '/'
				source += '\\/'
			else
				source += chr.replace(/[-[\]{}()+?.,\\^$|#\s]/g,'\\$&')
			i++
		new RegExp(source + '$')

def globPatternMatches path, pattern
	if pattern isa RegExp
		pattern.test(path)
	else
		globToRegex(pattern).test(path)

def globFilter paths, match, ignore = null
	let patterns = toArray(match)
	let ignored = toArray(ignore)
	paths.filter do(path)
		!ignored.some(do globPatternMatches(path,$1)) and patterns.some(do globPatternMatches(path,$1))

# special list with optimizations for filtering etc
export class FSTree < Array

	def constructor ...items
		super(...items)
		#cache = {}

	def withExtension ext
		match(new RegExp("\\.({ext.replace(/,/g,'|')})$"))

	def match match
		let regex = match isa RegExp ? match : globToRegex(match)
		new FSTree(...filter(do regex.test($1.rel)))

	def add node
		let idx = indexOf(node)
		if idx == -1
			push(node)
			#cache = {}
		self

	get paths
		map do $1.rel

	def remove node
		let idx = indexOf(node)
		if idx >= 0
			splice(idx,1)
			for own key, res of #cache
				res.remove(node)
		return self

export class FSNode

	static def create root, src, abs
		let ext = src.slice(src.lastIndexOf('.'))
		let types = {
				'.json': JSONFile
				'.imba': ImbaFile
				'.imba1': Imba1File
				'.svg': SVGFile
			'.png': ImageFile
			'.apng': ImageFile
			'.jpg': ImageFile
			'.jpeg': ImageFile
			'.webp': ImageFile
			'.avif': ImageFile
			'.gif': ImageFile
			'.ico': ImageFile
			'.html': HTMLFile
			'.map': SourceMapFile
		}

		let cls = types[ext] or FileNode
		new cls(root,src,abs)

	def constructor root, rel, abs
		self.root = root
		rel = rel
		abs = abs
		flags = 0
		#watchers = new Set
		#watched = no

	get log
		self.root.log

	get program
		self.root.program

	get fs
		self.root

	get nodefs
		self.root.nodefs

	get name
		np.basename(rel)

	get ext
		np.extname(rel)

	def memo key, cb
		let cache = program.cache
		cache.memo("{abs}:{key}",mtimesync,cb)

	def watch observer
		#watchers.add(observer)
		if #watched =? yes
			program.watcher.add(abs)

	get registered?
		flags & FLAGS.REGISTERED

	def register
		if flags |=? FLAGS.REGISTERED
			root.#tree.add(self)
		self

	def deregister
		if flags ~=? FLAGS.REGISTERED
			root.#tree.remove(self)

	def touch
		#mtime = Date.now!
		#body = undefined
		self

	def existsSync
		return true if registered?
		# return false if deregistered I presume
		let real = nodefs.existsSync(abs)
		if real
			register!
			return yes
		else
			return no

	def unwatch observer
		#watchers.delete(observer)
		if #watched and #watchers.size == 0
			#watched = no
			program.watcher.unwatch(abs)
export class FSProxyNode

export class DirNode < FSNode

export class FileNode < FSNode

	def constructor root, rel, abs
		super
		cache = {}

	def [Symbol.toPrimitive] hint
		abs

	get reldir
		rel.slice(0,rel.lastIndexOf('/') + 1)

	get absdir
		abs.slice(0,abs.lastIndexOf(np.sep) + 1)

	get dir
		root.lookup(absdir,DirNode)

	# resolve path relative to file - return rich FSNode
	def lookup path
		throw "Not implemented"

		let o = {
			importer: abs
			resolveDir: absdir
			path: path
		}
		let res = root.resolver.resolve(o)
		# could be glob / multiple?
		if res and res.#abs
			return root.lookup(res.#abs)
		return null

	def write body, hash, asset = null
		if !hash or (#hash =? hash)
			await nodefs.promises.mkdir(absdir,recursive: true)
			let dir = program.outdir + '/'
			let color = LOG_COLORS[ext] or 'green'

			await nodefs.promises.writeFile(abs,body)

			if program.br and ext.match(/\.([mc]?js|css|map|txt|md|json)/) and asset..public
				await new Promise do(resolve)
					zlib.brotliCompress(body,{
						params: {
							[zlib.constants.BROTLI_PARAM_MODE]: zlib.constants.BROTLI_MODE_TEXT,
							[zlib.constants.BROTLI_PARAM_QUALITY]: (ext == '.map' or program.command == 'run') ? 3 : 10
						}
					}) do(err,res)
						log.success "%dim%{color} %kb → %kb",dir,rel,body.length,res.length
						await nodefs.promises.writeFile(abs + '.br',res)
						resolve()
			else
				log.success "%dim%{color} %kb",dir,rel,body.length

	def writeSync body, hash
		if !hash or (#hash =? hash)
			if rel.indexOf('../') != 0 or true
				log.success 'write %path %kb',rel,body.length
			nodefs.writeFileSync(abs,body)

	def read enc = 'utf8'
		#body or nodefs.promises.readFile(abs,enc)

	def readSync enc = 'utf8'
		#body ||= nodefs.readFileSync(abs,enc)

	def stat
		nodefs.promises.stat(abs).then(do $1).catch(do blankStat)

	get mtimesync
		# only cache if we have a fully watched fs
		# return #mtime ||= (existsSync! ? nodefs.statSync(abs).mtimeMs : 1)
		#mtimesync or (existsSync! ? nodefs.statSync(abs).mtimeMs : 1)

	def mtime
		unless #mtime
			let s = await stat!
			#mtime = s.mtimeMs
		return #mtime

	def unlink
		log.debug 'unlink %path',rel
		nodefs.promises.unlink(abs)

	def extractStarPattern pat
		let regex = new RegExp(pat.replace(/\*/g,'([^\/]+)'))
		return (rel.match(regex) or []).slice(1)

export class SourceMapFile < FileNode

export class JSFile < FileNode

export class TSFile < FileNode

export class ImbaFile < FileNode

	def compile o,context = program
		# The source id is in the key, so that a new name or version of the
		# package compiles the file again with its new id.
		let sourceId = program.cache.getSourceId(abs)
		let key = "{o.platform}-{o.hmr}-{o.mode}{o.stages ? '-stages' : ''}-{sourceId}"
		memo(key) do
			o = Object.assign({
				platform: o.platform,
				format: 'esm',
				mode: o.mode,
				imbaPath: 'imba'
				styles: 'extern'
				hmr: o.hmr
				stages: !!o.stages
				bundle: true
				sourcePath: rel
				sourceId: sourceId
				cwd: fs.cwd
				sourcemap: 'inline'
				config: program.config
			},{})

			o.format = 'esm' # always esm here?

			let code = await read!

			let t = Date.now!
			let out = await context.workers.exec('compile_imba', [code,o])
			log.debug 'compile %path %path in %ms',rel,o.platform,Date.now! - t,o.sourceId
			return out

export class Imba1File < FileNode

	def compile o,context = program
		memo(o.platform) do
			o = Object.assign({
				platform: 'node',
				format: 'esm',
				sourcePath: rel,
				filename: rel,
				inlineHelpers: 1,
				cwd: fs.cwd
			},o)

			o.target = o.platform

			let code = await read!

			let t = Date.now!
			let out = await context.workers.exec('compile_imba1', [code,o])
			log.success 'compile %path in %ms',rel,Date.now! - t
			return out

export class SVGFile < FileNode

	def compile o
		memo(o.format) do
			let svgbody = await read!
			let parsed = parseAsset({body: svgbody})
			# special serializer
			let js = """
			import url from './{name}';
			export default /* @__PURE__ */ Object.assign(\{
				url: url, type: 'svg',toString: function()\{ return this.url;\}
			\},{JSON.stringify(parsed)})
			"""
			#  "export default {JSON.stringify(parsed)};"
			return {js: js}

export class HTMLFile < FileNode

	def compile o
		memo(o.format) do
			let body = await read!
			let parsed = parseHTML({body: body})
			let code = []
			let refs = []

			code.push 'import {html} from "imba/src/imba/assets.imba"'

			for item,i in parsed.imports
				let path = item.path
				let kind = ""
				if item.tagType == 'img'
					kind = ""
				elif item.tagType == 'script'
					kind = "web"
				elif item.tagType == 'style'
					kind = "css"
				if kind and path.indexOf('?') == -1
					path = path + '?' + kind

				code.push "import ref{i} from '{path}';"
				refs.push("ref{i}")

			const str = JSON.stringify(parsed.contents)

			code.push "export const URLS = [{refs.join(',')}];"
			code.push "export default html({str},URLS);"

			return {js: code.join('\n'), html: parsed.contents}

const IMAGE_MIMES = {
	png: 'image/png'
	apng: 'image/apng'
	jpg: 'image/jpeg'
	jpeg: 'image/jpeg'
	gif: 'image/gif'
	webp: 'image/webp'
	avif: 'image/avif'
	ico: 'image/x-icon'
	bmp: 'image/bmp'
	svg: 'image/svg+xml'
}

export class ImageFile < FileNode

	def compile o
		memo(o.format) do
			# memo this file for later?
			let size = await Promise.resolve(imgsize(abs))
			# the probed format (magic bytes) beats the file extension
			let kind = String(size.type or (name.match(/\.(\w+)$/) or [])[1] or '').toLowerCase!
			let mime = IMAGE_MIMES[kind] or null

			let js = """
			import url from './{name}';
			export default /* @__PURE__ */ \{
				url: url,
				type: 'image',
				mime: {JSON.stringify(mime)},
				width: {size.width or 0},
				height: {size.height or 0},
				toString: function()\{ return this.url;\}
			\}
			"""
			return {
				width: size.width
				height: size.height
				js: js
			}

export class JSONFile < FileNode

	def constructor
		super

	def load
		try
			raw = readSync!
			data = JSON.parse(raw)
		catch
			data = {}
		return self

	def save
		let out = JSON.stringify(data,null,2)
		if out != raw
			raw = out
			writeSync(out)
		self

export default class FileSystem < Component
	def constructor cwd, program
		super()
		self.cwd = np.resolve(cwd)
		program = program
		nodemap = {}
		existsCache = {}
		changelog = new ChangeLog
		#files = null
		#tree = new FSTree
		#map = {}

	def toString do cwd
	def valueOf do cwd

	def existsSync src
		let entry = nodemap[src]
		if entry
			return entry.existsSync!
		else
			# return false
			# if the filesystem is live
			if existsCache[src] != undefined
				return existsCache[src]
			return existsCache[src] = nodefs.existsSync(resolve(src))

	def lookup src, typ = FileNode
		src = relative(src)
		nodemap[src] ||= typ.create(self,src,resolve(src))

	def nodes arr
		arr.map do lookup($1)

	get nodefs
		program.volume or nfs

	get files
		prescan! unless #files
		return #files

	# get resolver
	#	#resolver ||= new Resolver(config: program.config, files: files, fs: self)

	get cache
		program.cache

	def resolve ...src
		np.resolve(cwd,...src)

	def relative src
		np.relative(cwd,resolve(src)).split(np.sep).join(np.posix.sep)

	def writeFile src,body
		nodefs.promises.writeFile(resolve(src),body)

	def unlink src,body
		nodefs.promises.unlink(resolve(src))

	def readFile src,enc='utf8'
		nodefs.promises.readFile(resolve(src),enc)

	def stat src
		nodefs.promises.stat(resolve(src)).then(do $1).catch(do blankStat)

	def touchFile src
		changelog.mark(src)
		lookup(src).touch!
		emit('change')

	def addFile src
		changelog.mark(src)
		lookup(src).register!
		emit('change')

	def removeFile src
		changelog.mark(src)
		lookup(src).deregister!
		emit('change')

	def prescan items = null
		return #files if #files
		#files = items or crawl!

		for item in #files
			let li = item.lastIndexOf('.')
			let ext = li == -1 ? '.*' : item.slice(li)
			let map = #files[ext] ||= []
			map.push(item)
		# should we drop the abspart here?
		return #files

	def reset
		#files = null
		self

	def glob match = [], ignore = null, ext = null
		prescan!

		let sources = #tree
		if ext
			sources = #tree.withExtension(ext)

		if match isa RegExp and !ignore
			return sources.filter do match.test($1.rel)

		elif typeof match == 'string'
			if match.indexOf('*') >= 0
				match = [match]
			else
				# not working
				return new FSTree(existsSync(match) ? lookup(match) : null)

		if !match or match.length == 0
			return sources.slice(0) if !ignore
			match = ['*']

		let res = globFilter(sources.paths,match,ignore)

		return new FSTree(...res.map(do nodemap[$1]))

	def find regex, ext = null
		prescan!
		let sources = ext ? [] : #files

		if typeof ext == 'string'
			ext = ext.split(',')

		if ext isa Array
			for item in ext
				sources = sources.concat(#files['.' + item] or [])

		return sources.filter do regex.test($1)

	# scanning through the files that are already loaded into the filesystem
	def scan match
		prescan!
		let matched = []
		for src in #files
			let m = no
			if match isa RegExp
				m = match.test(src)
				matched.push(lookup(src)) if m
		return matched

	def fromJSON structure, base
		let paths = []
		for entry in res
			let absdir = entry.dir
			let reldir = absdir.slice(slice)
			let dir = nodemap[reldir] ||= new DirNode(self,reldir,absdir)

			for f in entry.files
				let rel = reldir + '/' + f
				let abs = absdir + '/' + f
				let file = nodemap[rel] ||= FSNode.create(self,rel,abs)
				file.register!
				paths.push(rel)
		yes

	def crawl o = {}

		# let sep = path.sep
		let slice = cwd.length + 1
		let filter = do(a) a[0] != '.'
		let grouped = yes

		if nodefs.toJSON
			# doesnt work with binary files?
			let res = nodefs.toJSON!
			let paths = []
			for own abs,body of res
				let rel = abs.slice(slice)
				let file = nodemap[rel] ||= FSNode.create(self,rel,abs)
				file.register!
				paths.push(rel)
			return paths

		else
			let api = (new fdir).crawlWithOptions(cwd,{
				includeBasePath: !grouped
				# includeDirs: true
				group: grouped
				includeDirs: false
				maxDepth: 8
				filters: [filter]
				exclude: do
					if $3 == 7
						if o.includeRoots and !o.includeRoots[$1]
							return yes
						if o.excludeRoots and o.excludeRoots[$1]
							return yes

					return (/^(\.|node_modules)/).test($1)
			})

			let res = api.sync!

			unless grouped
				return res.map do $1.slice(slice)

			let paths = []
			for entry in res
				let absdir = entry.dir
				let reldir = absdir.slice(slice)

				let dir = nodemap[reldir] ||= new DirNode(self,reldir,absdir)

				for f in entry.files
					let rel = reldir ? (reldir + '/' + f) : f
					let abs = absdir + np.sep + f
					let file = nodemap[rel] ||= FSNode.create(self,rel,abs)
					file.register!
					paths.push(rel)

			return paths
