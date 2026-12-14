Server elements now have `getAttributeNames`, `hasAttributes` and `toggleAttribute`, as in the browser. Before, each call threw a `TypeError`. `getAttributeNames` gives the names in the order in which code added the attributes, also for the class attribute.

Two orders can differ from Chromium. Chromium adds a style attribute that only `style` declarations give, and an SVG class attribute that `className.baseVal` sets, when code first reads the attributes. The server puts such a style attribute last, and it adds such a class attribute at once, as the DOM standard says.

The server writes no empty class attribute, and no style attribute when the style has no declarations, so `getAttributeNames` leaves out these attributes. Chromium keeps them with an empty value.
