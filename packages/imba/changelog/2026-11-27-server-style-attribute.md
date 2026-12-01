The server now writes one `style` attribute for an element that has a `style` attribute and style properties that code sets, for example with a dynamic inline style such as `[w:{x}px]`. Before, it wrote two `style` attributes. The HTML parser keeps only the first one, so the style properties were lost.

The server also writes the CSS name of each style property that code sets, as the browser does. Before, `el.style.backgroundImage = v` gave `backgroundImage: v` in the HTML, and the browser ignores that declaration. Now it gives `background-image: v`. `webkitLineClamp` becomes `-webkit-line-clamp`, `cssFloat` becomes `float`, and a custom property such as `--size` keeps its name.

A test that compares the server HTML of an element with styles sees the new `style` attribute.
