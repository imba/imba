`imba.unit(fn)` calls `fn`, which renders a view and returns its root element, and returns that root. Use it in a function that a dynamic tag calls (`<viewOf(item,'page') .c>`) to render a view method, so that an adoption with a `budget` can split a large page into tasks. When an adoption is past its budget and the server node at the place of the view root is a plain element (not a component), the unit returns that server element at once and calls `fn` in a later task. Until that task, the element keeps its server classes and content. Then `fn` takes the server element and its children, and the classes that the call site set on the element stay. Without an adoption, `unit(fn)` only calls `fn`.

- When the parent renders again before the task, the unit calls the new `fn` at once.
- When the server element is not in the document at the task, the unit does not call `fn`.
- When `fn` returns another element (another tag, or `null`), the parent renders again and puts that result in the place of the server element. With `dev`, the report of the adoption gets an entry of kind `unit`.
- A unit that the run of a unit calls at the same place (a view that returns another view) runs at once.
- After a wait, the call site sets the attributes, properties and handlers of the root before `fn` does. Do not set one property both at the call site and in the view.

```imba
def viewOf item, kind
	imba.unit do item.view(kind)

tag app-list
	<self> for item in items
		<viewOf(item,'row') key=item.id>
```
