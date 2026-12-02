On node, the server DOM sets its classes as globals: `Node`, `Text`, `Comment`, `Element`, `DocumentFragment`, `ShadowRoot`, the event classes, the class of each element interface in the tag schema (`HTMLElement`, `HTMLAnchorElement`, `HTMLImageElement`, `SVGElement`, `SVGGraphicsElement`, `SVGSVGElement` and the others), and the new classes `DOMPoint` and `DOMRect`. So code for the browser that extends these classes when it loads (`extend class HTMLElement`) also loads on node, and its extensions apply to the elements of a server render. A global that exists stays as it is: `Event` and `CustomEvent` of Node do not change. The globals exist after the module `imba` loads. As in browsers, `<a>` elements are `HTMLAnchorElement` instances, and `SVGSVGElement` and the shape elements extend `SVGGraphicsElement`.

```imba
extend class HTMLAnchorElement
	set newtab value
		target = '_blank' if value

String(<a newtab=yes href='/x'> "x") # '<a target="_blank" href="/x">x</a>'
```
