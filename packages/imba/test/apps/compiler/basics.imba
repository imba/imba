let fs = {}

import * as imbac from 'imba/compiler'

fs.code1 = """
if $node$
	'Node'
if $browser$
	'Browser'
if $worker$
	'Worker'
"""

fs.indenterr = """
if true
	 yes
	yes
"""

fs.tagimplicitcall = """
let tag = do(v) v * 2
let value = tag 50
"""

fs.classcommentbody = """
class Foo
	# just a comment
"""

fs.tagcommentbody = """
tag foo-bar
	# just a comment
"""

def compile name, o = {}
	o.sourcePath ||= "{name}.imba"
	imbac.compile(fs[name],o)

test 'platform: node' do
	let res = String compile('code1', platform: 'node')
	ok res.indexOf('Node') >= 0
	ok res.indexOf('Browser') == -1
	ok res.indexOf('Worker') == -1

test 'platform: browser' do
	let res = String compile('code1', platform: 'browser')
	ok res.indexOf('Browser') >= 0
	ok res.indexOf('Node')  == -1
	ok res.indexOf('Worker') == -1

test 'platform: worker' do
	let res = String compile('code1', platform: 'worker')
	ok res.indexOf('Worker') >= 0
	ok res.indexOf('Node')  == -1
	ok res.indexOf('Browser') == -1

# diagnostics

test 'warning source line survives serialization' do
	let code = 'if yes\n\tdef stopped?\n\t\tyes\n'
	let res = imbac.compile(code,sourcePath: 'warning.imba')
	let warning = JSON.parse(JSON.stringify(res.warnings[0]))
	eq warning.message, 'def stopped? is not a class member and stays a plain function, so stopped? without a call is the function itself - call it as stopped?!'
	eq warning.range.start.line, 1
	eq warning.range.start.character, 5
	eq warning.range.end.character, 13
	eq warning.lineText, '\tdef stopped?'

# postfix if declarations

test 'a let in a postfix if warns at the let' do
	let code = 'def read src\n\tlet x = src.x if src\n\tlet a\n\ta = src.a if src\n\tvar b = src.b if src\n\tif src\n\t\tlet c = src.c\n\tif let d = src.d\n\t\td\n'
	let res = imbac.compile(code,sourcePath: 'postfix.imba')
	eq res.warnings.length, 1
	eq res.warnings[0].message, 'a let in a postfix if is only available inside the if, so the code after this line cannot read it - declare the variable on the line before the if'
	eq res.warnings[0].range.start.line, 1
	eq res.warnings[0].range.start.character, 1
	eq res.warnings[0].range.end.character, 4

test 'a const in a postfix unless warns' do
	let res = imbac.compile('def read src\n\tconst {x} = src unless src.skip\n',sourcePath: 'postfix.imba')
	eq res.warnings.length, 1
	assert res.warnings[0].message.indexOf('a const in a postfix unless is only available inside the unless') == 0

test 'typed if let compiles to valid typescript' do
	let res = imbac.compile('def read src\n\tif let x\\string = src.x\n\t\tx\n',sourcePath: 'iflet.imba', platform: 'tsc')
	assert res.js.indexOf('let x:string;') >= 0
	assert res.js.indexOf('if (x = src.x as string)') >= 0

# predicate defs

test 'predicate def without params compiles to a getter' do
	let code = 'class Foo\n\tdef stopped?\n\t\tyes\n\tstatic def shared-state?\n\t\tno\n'
	let res = imbac.compile(code,sourcePath: 'predicate.imba')
	eq res.warnings.length, 0
	assert res.js.indexOf('get stoppedΦ(') >= 0
	assert res.js.indexOf('static get sharedΞstateΦ(') >= 0

test 'predicate def in tsc mode is typed as a getter' do
	let code = 'class Foo\n\tdef stopped?\n\t\tyes\n'
	let res = imbac.compile(code,sourcePath: 'predicate.imba', platform: 'tsc')
	assert res.js.indexOf('get stoppedΦ(') >= 0

test 'async predicates compile to promise-returning getters' do
	let code = 'class Foo\n\tdef ready?\n\t\tawait 1\n\t\tyes\n\tget loaded?\n\t\tawait 1\n\t\tyes\n\tstatic def shared?\n\t\tawait 1\n\t\tyes\n'
	let res = imbac.compile(code,sourcePath: 'predicate.imba')
	eq res.warnings.length, 0
	assert res.js.indexOf('get readyΦ(){\n\t\treturn (async () => {') >= 0
	assert res.js.indexOf('get loadedΦ(){\n\t\treturn (async () => {') >= 0
	assert res.js.indexOf('static get sharedΦ(){\n\t\treturn (async () => {') >= 0
	assert res.js.indexOf('async get') == -1

test 'async predicate getter has no async keyword in tsc mode' do
	let code = 'class Foo\n\tdef ready?\n\t\tawait 1\n\t\tyes\n'
	let res = imbac.compile(code,sourcePath: 'predicate.imba', platform: 'tsc')
	assert res.js.indexOf('get readyΦ()') >= 0
	assert res.js.indexOf('return (async () => {') >= 0
	assert res.js.indexOf('async get') == -1

test 'predicate def with parameters is a method and does not warn' do
	let code = '''
	class Foo
		def contains? item
			yes
		static def valid? value
			yes
		def check x
			contains?(x) and contains? x
	extend class Foo
		def covers? a, b = 1, ...rest
			yes
	tag foo-bar
		def selected? item
			yes
	def Foo.known? key
		yes
	def matches? a, b
		a == b
	let obj = {
		def has? key
			yes
	}
	let foo = new Foo
	foo.contains?(1)
	foo.contains? 2
	foo..contains?(3)
	matches?(1,2)
	obj.has? 1
	'''
	let res = imbac.compile(code,sourcePath: 'predicate.imba')
	eq res.warnings.length, 0
	for part in [
		'containsΦ(item){'
		'static validΦ(value){'
		'return this.containsΦ(x) && this.containsΦ(x);'
		'coversΦ(a,b = 1,...rest){'
		'selectedΦ(item){'
		'function matchesΦ(a,b){'
		'hasΦ(key){'
		'foo.containsΦ(1);'
		'foo.containsΦ(2);'
		'foo?.containsΦ?.(3);'
		'matchesΦ(1,2);'
		'obj.hasΦ(1);'
	]
		assert res.js.indexOf(part) >= 0
	assert res.js.indexOf('knownΦ') >= 0
	assert res.js.indexOf('get containsΦ') == -1
	assert res.js.indexOf('get hasΦ') == -1

test 'predicate def with parameters is a method in tsc mode' do
	let code = 'class Foo\n\tdef contains? item\n\t\tyes\n'
	let res = imbac.compile(code,sourcePath: 'predicate.imba', platform: 'tsc')
	eq res.warnings.length, 0
	assert res.js.indexOf('containsΦ(item') >= 0
	assert res.js.indexOf('get containsΦ') == -1

test 'async predicate def with parameters stays an async method' do
	let code = 'class Foo\n\tdef bigger? n\n\t\tawait 1\n\t\tn > 1\n'
	let res = imbac.compile(code,sourcePath: 'predicate.imba')
	eq res.warnings.length, 0
	assert res.js.indexOf('async biggerΦ(n)') >= 0

test 'generator predicate def stays a method and is called when read' do
	let code = 'class Foo\n\tdef items?\n\t\tyield 1\nlet a = (new Foo).items?\n'
	let res = imbac.compile(code,sourcePath: 'predicate.imba')
	eq res.warnings.length, 0
	assert res.js.indexOf('*itemsΦ(') >= 0
	assert res.js.indexOf("let a = predkey$((new Foo),'itemsΦ');") >= 0

test 'unawaited async predicate use in its own class warns' do
	let code = 'class Foo\n\tdef ready?\n\t\tawait 1\n\t\tyes\n\tdef check\n\t\tif ready?\n\t\t\t1\n\t\tlet a = self.ready?\n\t\tlet b = await ready?\n\t\tlet c = await ready?!\n\t\tlet d = ready?.then(do 1)\n\t\tlet e = await Promise.all([ready?])\n\t\tlet f = other.ready?\n\t\tready?\n'
	let res = imbac.compile(code,sourcePath: 'predicate.imba')
	eq res.warnings.length, 2
	assert res.warnings[0].message.indexOf('ready? is an async predicate') == 0
	eq res.warnings[0].range.start.line, 5
	eq res.warnings[1].range.start.line, 7

test 'unawaited async predicate in a tag flag warns' do
	let code = 'tag foo-bar\n\tdef ready?\n\t\tawait 1\n\t\tyes\n\tdef render\n\t\t<self .on=ready? .off=(await ready?)>\n'
	let res = imbac.compile(code,sourcePath: 'predicate.imba')
	eq res.warnings.length, 1
	eq res.warnings[0].range.start.line, 5

test 'unawaited async predicate in a parameter default warns' do
	let code = 'class Foo\n\tdef ready?\n\t\tawait 1\n\t\tyes\n\tdef check value = ready?\n\t\tvalue\n\tdef unpack [value = ready?] = []\n\t\tvalue\n\tdef waited value = ready?.then(do $1)\n\t\tvalue\n'
	let res = imbac.compile(code,sourcePath: 'predicate.imba')
	eq res.warnings.length, 2
	eq res.warnings[0].range.start.line, 4
	eq res.warnings[1].range.start.line, 6

test 'predicate def outside a class stays a function and warns' do
	let code = 'def ready?\n\tyes\n'
	let res = imbac.compile(code,sourcePath: 'predicate.imba')
	eq res.warnings.length, 1
	eq res.warnings[0].message, 'def ready? is not a class member and stays a plain function, so ready? without a call is the function itself - call it as ready?!'
	assert res.js.indexOf('function readyΦ(') >= 0

test 'explicit predicate call reads once and calls only functions' do
	let code = 'let item = {}\nlet a = item.ready?!\nlet b = item.ready?\nlet c = item.ready?(1)\n'
	let res = imbac.compile(code,sourcePath: 'predicate.imba')
	assert res.js.indexOf("let a = pred$(item,item.readyΦ);") >= 0
	assert res.js.indexOf("let b = pred$(item,item.readyΦ);") >= 0
	assert res.js.indexOf("let c = item.readyΦ(1);") >= 0

test 'predicate reads call methods, writes stay plain' do
	let code = '''
	class Doc
		open? = no
		def readable? by = 1
			by
		def check
			readable?
	let doc = new Doc
	doc.open? = yes
	let changed = doc.open? =? no
	doc.count? ||= 1
	doc.count?++
	delete doc.open?
	'''
	let res = imbac.compile(code,sourcePath: 'predicate.imba')
	eq res.warnings.length, 0
	for part in [
		"return pred$(this,this.readableΦ);"
		"($$ && ($0 = $$.openΦ) !== undefined)"
		"doc.openΦ = true;"
		"let changed = (doc.openΦ != false) ? ((doc.openΦ = false,true)) : false;"
		"doc.countΦ ||= 1;"
		"doc.countΦ++;"
		"delete doc.openΦ"
	]
		assert res.js.indexOf(part) >= 0

test 'super predicate reads call the inherited member on self' do
	let code = 'class A\n\tdef ok? x = 1\n\t\tx\nclass B < A\n\tdef ok? x = 1\n\t\tsuper.ok?\n'
	let res = imbac.compile(code,sourcePath: 'predicate.imba')
	assert res.js.indexOf("return pred$(this,super.okΦ);") >= 0

test 'predicate reads keep a safe chain short-circuiting' do
	let code = '''
	let a = {}
	let x = a..b.c?
	let y = a..b?.c
	let z = a..b!.c?
	let w = a..b.c?(1)
	let v = a..c?
	'''
	let res = imbac.compile(code,sourcePath: 'predicate.imba')
	for part in [
		"let x = (a == null ? undefined : predkey$(a.b,'cΦ'));"
		"let y = (a == null ? undefined : pred$(a,a.bΦ).c);"
		"let z = (a == null || ($1 = a.b) == null ? undefined : predkey$($1.call(a),'cΦ'));"
		"let w = a?.b.cΦ(1);"
		"let v = pred$(a,a?.cΦ);"
	]
		assert res.js.indexOf(part) >= 0

test 'predicate reads are typed as their value in tsc mode' do
	let code = '''
	class Doc
		def readable? by = 1
			by
		def check
			[readable?, self.readable?, readable?!, self.readable?()]
	class Draft < Doc
		def readable? by = 1
			super.readable?
	let doc = new Doc
	let a = doc.readable?
	let b = doc.readable?!
	let c = doc.readable?()
	let d = new Doc().readable?
	'''
	let res = imbac.compile(code,sourcePath: 'predicate.imba', platform: 'tsc')
	eq res.warnings.length, 0
	for part in [
		"return [ΦREAD(this.readableΦ)(),ΦREAD(this.readableΦ)(),ΦREAD(this.readableΦ)(),ΦREAD(this.readableΦ)()];"
		"return ΦREAD(super.readableΦ)();"
		"let a = ('readableΦ' in doc && ΦREAD(doc.readableΦ)());"
		"let b = ('readableΦ' in doc && ΦREAD(doc.readableΦ)());"
		"let c = ('readableΦ' in doc && ΦREAD(doc.readableΦ)());"
		"let d = ('readableΦ' in new Doc() && ΦREAD(new Doc().readableΦ)());"
	]
		assert res.js.indexOf(part) >= 0
	assert res.js.indexOf("typeof") == -1
	# declared once, after the code, so the mappings are untouched
	eq res.js.split('declare function ΦREAD<T>').length, 2
	assert res.js.indexOf('declare function ΦREAD<T>') > res.js.indexOf('let d =')

test 'predicate calls with arguments and writes stay plain in tsc mode' do
	let code = '''
	let doc = {}
	doc.open? = yes
	let changed = doc.open? =? no
	let a = doc.ready?(1)
	let b = <input type='checkbox' bind=doc.open?>
	'''
	let res = imbac.compile(code,sourcePath: 'predicate.imba', platform: 'tsc')
	for part in [
		"('openΦ' in doc && doc).openΦ = true;"
		"(('openΦ' in doc && doc).openΦ != false)"
		"let a = ('readyΦ' in doc && doc.readyΦ instanceof Function && doc.readyΦ)(1);"
		"τT.data=('openΦ' in doc && doc).openΦ;"
	]
		assert res.js.indexOf(part) >= 0
	assert res.js.indexOf('ΦREAD') == -1

test 'class= and a name of the attribute table set an attribute in tsc mode' do
	let code = '''
	tag app-x
	let a = <td colspan=2>
	let b = <input readonly=yes>
	let c = <meta property='og:title'>
	let d = <div.a class='badge'>
	let e = <app-x class='b'>
	let f = <td colSpan=2>
	'''
	let res = imbac.compile(code,sourcePath: 'attributes.imba', platform: 'tsc')
	for part in [
		"τT.setAttribute('colspan',String(2));"
		"τT2.setAttribute('readonly',String(true));"
		"τT3.setAttribute('property',String('og:title'));"
		"τT4.setAttribute('class',String('badge'));"
		"τT5.setAttribute('class',String('b'));"
		"τT6.colSpan=2;"
	]
		assert res.js.indexOf(part) >= 0

test 'explicit predicate call evaluates a complex receiver once' do
	let code = 'def next\n\t{}\nlet a = next!.ready?!\n'
	let res = imbac.compile(code,sourcePath: 'predicate.imba')
	assert res.js.indexOf("let a = predkey$(next(),'readyΦ');") >= 0

test 'explicit predicate call after new binds new to the constructor' do
	let code = 'class Foo\n\tdef ready?\n\t\tyes\nlet a = new Foo().ready?!\nlet b = new Foo().ready?\nlet c = new Foo.ready?!\nlet d = new Foo().bar!\n'
	let res = imbac.compile(code,sourcePath: 'predicate.imba')
	assert res.js.indexOf("let a = predkey$(new Foo(),'readyΦ');") >= 0
	assert res.js.indexOf("let b = predkey$(new Foo(),'readyΦ');") >= 0
	assert res.js.indexOf("let c = new Foo.readyΦ();") >= 0
	assert res.js.indexOf("let d = new Foo().bar();") >= 0

test 'explicit predicate call inside an amperfunc needs no temporary' do
	let code = 'let items = []\nlet a = items.filter(&.ready?!)\n'
	let res = imbac.compile(code,sourcePath: 'predicate.imba')
	assert res.js.indexOf("(v$)=>predkey$(v$,'readyΦ')") >= 0

# implicit self before a later declaration

test 'closure reading self before a later let of the same name warns' do
	let code = 'class A\n\tdef run\n\t\tlet a = do b!\n\t\tlet b = do 1\n\t\ta!\n'
	let res = imbac.compile(code,sourcePath: 'later-let.imba')
	eq res.warnings.length, 1
	eq res.warnings[0].message, '`b` is declared with let further down - here it reads self.b. Declare it above (`let b`) or write self.b'
	eq res.warnings[0].range.start.line, 2
	eq res.warnings[0].range.start.character, 13
	# only a warning - b still reads self
	assert res.js.indexOf('return self.b();') >= 0

test 'closure reading a let declared above it does not warn' do
	let code = 'class A\n\tdef run\n\t\tlet b\n\t\tlet a = do b!\n\t\tb = do 1\n\t\ta!\n'
	let res = imbac.compile(code,sourcePath: 'later-let.imba')
	eq res.warnings.length, 0
	assert res.js.indexOf('return b();') >= 0

test 'explicit self before a later let of the same name does not warn' do
	let code = 'class A\n\tdef run\n\t\tlet a = do self.b!\n\t\tlet b = do 1\n\t\ta!\n'
	let res = imbac.compile(code,sourcePath: 'later-let.imba')
	eq res.warnings.length, 0

# a let in a sibling block or in another closure is not visible from the use
# wherever it is declared, so moving it would change nothing
test 'later let in a block or closure that does not enclose the use does not warn' do
	let code = 'class A\n\tdef run\n\t\tlet a = do b!\n\t\tif true\n\t\t\tlet b = 1\n\t\tlet c = do\n\t\t\tlet b = 2\n\t\ta!\n'
	let res = imbac.compile(code,sourcePath: 'later-let.imba')
	eq res.warnings.length, 0

test 'later let in a block or closure that encloses the use warns' do
	let code = 'class A\n\tdef run\n\t\tif true\n\t\t\tlet a = do b!\n\t\t\tlet b = 1\n\t\t\ta!\n\t\tlet c = do\n\t\t\tlet d = do e!\n\t\t\tlet e = 2\n\t\t\td!\n'
	let res = imbac.compile(code,sourcePath: 'later-let.imba')
	eq res.warnings.length, 2
	eq res.warnings[0].range.start.line, 3
	eq res.warnings[1].range.start.line, 7

# outside a closure the use runs before the let, while the variable has no
# value yet, so self is what it means
test 'reading self before a later let outside a closure does not warn' do
	let code = 'class A\n\tdef run\n\t\tlet x = b\n\t\tlet b = x + 1\n\t\tb\n\tdef copy\n\t\tlet b = b\n\t\tb\n'
	let res = imbac.compile(code,sourcePath: 'later-let.imba')
	eq res.warnings.length, 0

test 'calling a later local def warns' do
	let code = 'class A\n\tdef run\n\t\thelper!\n\t\tdef helper\n\t\t\t1\n'
	let res = imbac.compile(code,sourcePath: 'later-let.imba')
	eq res.warnings.length, 1
	eq res.warnings[0].message, '`helper` is defined with def further down - here it reads self.helper. Define it above or write self.helper'

# a closure default runs when the closure is called, a method default cannot
# see the body of the method
test 'closure default reading a later let warns, method default does not' do
	let code = 'class A\n\tdef run x = b\n\t\tlet a = do(y = b) y\n\t\tlet b = 1\n\t\ta!\n'
	let res = imbac.compile(code,sourcePath: 'later-let.imba')
	eq res.warnings.length, 1
	eq res.warnings[0].range.start.line, 2

test 'closure in a tag method reading self before a later let warns' do
	let code = 'tag app-root\n\tdef render\n\t\tlet a = do b!\n\t\tlet b = 1\n\t\t<self> a!\n'
	let res = imbac.compile(code,sourcePath: 'later-let.imba')
	eq res.warnings.length, 1

test 'top-level def reading a later let does not warn' do
	let code = 'def run\n\tlet a = do b!\n\tlet b = do 1\n\ta!\n'
	let res = imbac.compile(code,sourcePath: 'later-let.imba')
	eq res.warnings.length, 0
	assert res.js.indexOf('return b();') >= 0

# a closure inside the initializer of a let runs after the declaration

test 'closure inside its own let initializer reads the variable' do
	let code = 'class A\n\tdef run\n\t\tlet timer = setInterval(&,10) do clearInterval(timer)\n\t\tlet walker = make(accept: do(node) check(node,walker))\n'
	let res = imbac.compile(code,sourcePath: 'own-initializer.imba')
	eq res.warnings.length, 0
	assert res.js.indexOf('clearInterval(timer)') >= 0
	assert res.js.indexOf('self.check(node,walker)') >= 0
	assert res.js.indexOf('self.timer') == -1
	assert res.js.indexOf('self.walker') == -1

test 'own let initializer outside a closure still reads self' do
	let code = 'class A\n\tdef run\n\t\tlet title = title\n\t\tlet items = items.map do(i) i + 1\n\t\tlet n = n + 1\n\t\tn\n'
	let res = imbac.compile(code,sourcePath: 'own-initializer.imba')
	assert res.js.indexOf('let title = this.title;') >= 0
	assert res.js.indexOf('let items = this.items.map') >= 0
	assert res.js.indexOf('let n = this.n + 1;') >= 0

test 'closure inside its own let initializer in a tag method reads the variable' do
	let code = 'tag app-root\n\tdef mount\n\t\tlet poll = setInterval(&,10) do\n\t\t\tif ready\n\t\t\t\tclearInterval(poll)\n'
	let res = imbac.compile(code,sourcePath: 'own-initializer.imba')
	assert res.js.indexOf('clearInterval(poll)') >= 0
	assert res.js.indexOf('self.ready') >= 0

test 'closure that declares the same name inside its own let initializer reads its own variable' do
	let code = 'class A\n\tdef run\n\t\tlet q = setTimeout(&,10) do\n\t\t\tlet q = 2\n\t\t\tq + 1\n'
	let res = imbac.compile(code,sourcePath: 'own-initializer.imba')
	assert res.js.indexOf('let q = 2;') >= 0
	assert res.js.indexOf('return q + 1;') >= 0

class Ticker
	count = 0
	def start
		let timer = setInterval(&,1) do
			count++
			clearInterval(timer) if count == 2

test 'interval that clears itself from its own let initializer stops' do
	let ticker = new Ticker
	ticker.start!
	await new Promise do(resolve) setTimeout(resolve,50)
	eq ticker.count, 2

# a member access after rescue await reads the awaited value, not the promise

test 'member access after rescue await applies to the awaited value' do
	let code = 'def a path\n\t(rescue await load(path))..root\ndef d path\n\t(rescue await load(path)).root\n'
	let res = imbac.compile(code,sourcePath: 'rescue-await.imba')
	let call = '(await (async ()=>{ try { return await load(path) } catch(e) { return e; } })())'
	assert res.js.indexOf("return {call}?.root;") >= 0
	assert res.js.indexOf("return {call}.root;") >= 0

# a try, loop or switch in an expression runs in an arrow function, which must
# be async when an await in the expression runs in it

test 'try, loop and switch expressions with await compile to an awaited async function' do
	let code = 'def run items, load\n\t[(try await load!), (for item in items then await item), (switch await load!\n\t\twhen 1 then 2), (try do await load!)]\n'
	let res = imbac.compile(code,sourcePath: 'await-expression.imba')
	eq res.js.split('(await (async ()=>').length - 1, 3
	# the await in the closure runs in the closure
	assert res.js.indexOf('(()=>{ try') >= 0

test 'indentation error' do
	let res = compile('indenterr')
	eq res.errors.length, 1
	eq res.errors[0].range.start.line,1
	eq res.errors[0].range.start.character,1

test 'tag implicit call error' do
	let res = compile('tagimplicitcall')
	eq res.errors.length, 1
	ok res.errors[0].message.indexOf('use `tag(...)`') >= 0

test 'class body with only a comment' do
	let res = compile('classcommentbody')
	eq res.errors.length, 0
	ok String(res).indexOf('class Foo') >= 0

test 'tag body with only a comment' do
	let res = compile('tagcommentbody')
	eq res.errors.length, 0
	ok String(res).indexOf('class FooBar') >= 0

test 'raiseErrors' do
	try
		let res = compile('indenterr',raiseErrors: true)
		ok false
	catch e
		ok true

test 'an implicit call stays inside the final property of an implicit object' do
	let res = imbac.compile('let user = title: name, body: fmt value', sourcePath: 'implicit.imba')
	eq res.errors.length, 0
	ok res.js.includes('let user = {title: name,body: fmt(value)};')

test 'an empty argument list after a nested call has no leftover arguments' do
	let res = imbac.compile('let x = f(1, g(2), h())', sourcePath: 'calls.imba')
	eq res.errors.length, 0
	ok res.js.includes('let x = f(1,g(2),h());')

test 'a syntax error after nested calls points at the unexpected token' do
	let res = imbac.compile('let x = f(1, g(2), h())\nlet = 2', sourcePath: 'calls.imba')
	eq res.errors.length, 1
	let err = res.errors[0]
	eq err.source, 'imba-parser'
	eq err.message, "Unexpected '='"
	eq [err.range.start.offset, err.range.end.offset], [28, 29]

test 'parser hooks observe unary reductions with only the active stack' do
	let parser = Object.create(imbac.parser)
	let perform = parser.performAction
	let expressions = []
	parser.performAction = do |...args|
		let rule = parser.productions_[args[3]]
		if rule[0] == parser.symbols_.Expression
			expressions.push([args.length, args[4].length])
		return perform.apply(parser, args)
	for instance in [parser, Object.create(parser)]
		expressions.length = 0
		instance.parse(imbac.tokenize('f(1, g())'))
		eq expressions, [[5,5], [5,7], [5,2]]
