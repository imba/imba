A function or `do` block whose last statement is a `for` or `while` loop with a tag as the last statement of its body now compiles. Before, the compiler wrote `$1 push (…)`, which is not JavaScript, and the build stopped (esbuild: `Expected ";" but found "push"`). The function now returns the list of the tags, as an explicit `out.push <div>` in the loop gives.

```imba
def rows texts
	for t in texts
		new <li> t
```

Outside a `render` method, a tag literal without `new` is memoized for its call, so each pass of the loop gives the same element. Use `new <li>` to get one element for each item.
