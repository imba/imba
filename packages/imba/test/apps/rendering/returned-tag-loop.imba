# A function or block whose last statement is a loop returns the list of the
# values of the loop body. These tests use a loop body that ends with a tag.

def memoized texts
	for t in texts
		<div title=t>

def pushed texts
	let out = []
	for t in texts
		out.push <div title=t>
	out

def created texts
	for t in texts
		new <div title=t>

def created-of map
	for own key, value of map
		new <dt title=key> value

def countdown n
	while n > 0
		n--
		new <span> n

const paragraphs = do(texts)
	for t in texts
		new <p> <em> t

class Menu
	items = ['home','docs']

	def entries
		for item in items
			new <li.entry title=item> item

def titles list
	list.map do $1.title

def html list
	list.map do $1.outerHTML

test "the list holds the same values as an explicit push in the loop" do
	let texts = ['a','b','c']
	let list = memoized(texts)
	eq list.length, 3
	assert list[2] isa HTMLDivElement
	eq titles(list), titles(pushed(texts))

test "a new tag in the loop gives one element for each item" do
	let list = created(['a','b','c'])
	eq titles(list), ['a','b','c']
	assert list[0] !== list[1]
	eq html(created-of({x: 1, y: 2})), ['<dt title="x">1</dt>','<dt title="y">2</dt>']

test "a while loop returns the tag of each pass" do
	eq html(countdown(3)), ['<span>2</span>','<span>1</span>','<span>0</span>']

test "a do block returns the tag of each item with its children" do
	eq html(paragraphs(['x','y'])), ['<p><em>x</em></p>','<p><em>y</em></p>']

test "a method returns the tag of each item" do
	let list = new Menu().entries!
	eq html(list), ['<li class="entry" title="home">home</li>','<li class="entry" title="docs">docs</li>']
