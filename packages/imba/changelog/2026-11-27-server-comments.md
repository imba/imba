The server now writes comments as the browser writes them in HTML: `<!--data-->`. Before, it wrote `<!-- data -->`, with spaces and HTML escapes, and the comment of a slot had a counter for the whole process (`slot0`, `slot1`, ...). So the same page gave different HTML at each render, and the comment data was not the same as in the browser. The comment of a slot is now `<!--slot-->`.

When comment data starts with `>` or `->`, or has `-->` or `--!>`, the server adds a space there, so that the data cannot end the comment early.

A test or a cache that compares server HTML text sees the new comments.
