On node, `window` is now the window of the server DOM. `window.document` is the document of the current render, and `window.location` is the location of that document, so code for the browser that reads them also renders on node. In a request of `imba.serve`, that is the URL of the request. Before, code that Imba compiles for node read `window` from an object that nothing set: at the top level of a file `window` was `undefined`, and in a function or a tag it threw a `TypeError`. The global `imba` object is now also at `globalThis[Symbol.for('#imba')]`, where code that Imba compiles for node reads it. The window has no other fields. A program that needs more of them, for example `matchMedia`, can add them to `imba.window`.

```imba
tag app-path
	<self> window.location.pathname

# in a request of imba.serve for /docs
String(<app-path>) # '<app-path class="_ssr_">/docs</app-path>'
```
