# Server Rendering

> [tip box yellow] The adoption of server HTML (`adopt` of `imba/adopt`, and the `adoptable` option of `writeHTML`) is an [experimental](/experimental) feature. Its API can change.

Imba can render your components on the server. The browser then shows the content before the script loads. When the script loads, `adopt` from `imba/adopt` takes the server HTML: the first browser render of each component uses the server nodes and makes no new nodes. Later renders work as usual.

This page shows a server render with a plain Node server and no framework. The example has three files:

- `app.imba`: the tags. The server and the browser both import this file.
- `server.imba`: the HTTP server. It renders the page.
- `client.imba`: the browser entry. It adopts the server HTML.

## The tags

```imba app.imba
tag like-box
	likes = 0
	added = no

	<self>
		<button @click=(added = !added)> "Like"
		<span.count> likes + (added ? 1 : 0)

tag app-root
	data

	<self>
		<h1> data.title
		<like-box likes=data.likes>
```

## Render on the server

```imba server.imba
import http from 'http'
import './app.imba'

# The stylesheet and the browser entry, with the URLs of the build
const ASSETS = String(<style src='./app.imba'>) + String(<script type='module' src='./client.imba'>)

# JSON for a script element: a `<` in the data cannot end the element
def scriptJSON value
	JSON.stringify(value).replace(/</g,'\\u003c')

def page data
	let app = imba.writeHTML(<app-root data=data>, adoptable: yes)
	return [
		'<!doctype html>'
		'<html data-imba-adopt>'
		'<head><meta charset="utf-8"><script>' + imba.adoptScript! + '</script>' + ASSETS + '</head>'
		'<body>' + app.html
		'<script type="application/json" id="app-data">' + scriptJSON(data) + '</script>'
		'</body></html>'
	].join('\n')

const server = http.createServer do(req,res)
	let data = {title: 'Hello', likes: 41}
	res.writeHead(200,{'Content-Type': 'text/html; charset=utf-8'})
	res.end(page(data))

imba.serve server.listen(3000)
```

`imba.writeHTML(node)` gives an object `{html, names}`. For an element, the HTML is the same text as `String(node)`. `names` has the names that the CSS rules of the page can need (see [Page CSS](#page-css)). With `adoptable: yes`, the HTML also has the marks that `adopt` reads in the browser, such as `data-ssr` on components with slot content, the start of each slot, and a comment between two texts. Use the option only for HTML that the browser adopts.

The server writes the HTML document itself:

- The `<style src>` and `<script src>` elements give the URLs of the build. Write their HTML into the head. The script is a module, so it does not stop the HTML.
- `imba.adoptScript!` gives the code of the click recorder (see [Events before the adoption](#events-before-the-adoption)). Write it into the head, before the server HTML.
- Imba does not send data to the browser. Write the data of the render into the page, for example as JSON in a script element. Replace each `<` in the JSON, so that the data cannot end the script element.

## Adopt in the browser

```imba client.imba
import {adopt} from 'imba/adopt'
import './app.imba'

let data = JSON.parse(document.getElementById('app-data').textContent)
adopt(document.querySelector('app-root'), props: {data: data})
```

`adopt(el, options)` sets the props on `el`, then renders `el` the first time. Each element, text and component of the render takes the server node at the same place. When a server node does not agree with the render, for example because the data changed after the server render, the adoption repairs the DOM: it makes a new node in place of the server node.

The browser render must give the same result as the server render:

- Give `adopt` the same data as the server render, as `props`.
- A component starts with the default values of its properties in the browser, for example `added = no` above. The server render must use the same values.

An app that does not import `imba/adopt` does not load the adoption code. After the import, the global `imba` object also has `adopt`. An import that names nothing (`import 'imba/adopt'`) also loads the code and sets `imba.adopt`.

### The `data-imba-adopt` attribute

Put the `data-imba-adopt` attribute on the `<html>` element of each page that the browser adopts. Imba reads only whether the attribute is there, not its value.

- With the attribute, Imba keeps each server component as it is until `adopt` takes it. A server component has no event handlers before that.
- Without the attribute, Imba renders each server component again when its tag loads. This render removes the server content and has no props, so the component starts from its default values.

### Options

| Option | Value |
|--------|-------|
| `props` | Values to set on `el` before the render. |
| `dev` | `yes`: describe each repair in the `report` of the result. |
| `schedule` | The default `yes` makes `el` render again after events and `imba.commit`, as `imba.mount` does. `no` stops that. |
| `done` | A function that the adoption calls one time, at its end. |

`done` gets the result of the adoption: `{claimed, created, repaired, report}`. These are the counts since the `adopt` call:

- `claimed`: the server nodes that the render took.
- `created`: the nodes that the render made new.
- `repaired`: the repairs.
- `report`: with `dev`, a description of each repair.

`done` runs before `adopt` returns.

```imba client.imba
def adopted result
	console.log "{result.created} new nodes, {result.repaired} repairs", result.report

adopt(root, props: {data: data}, dev: yes, done: adopted)
```

## Versions

The server HTML and the browser bundle must come from the same build, because the adoption expects the same tags. Write a version into the `data-imba-adopt` attribute, and compare it in the browser. `imba build` sets `process.env.IMBA_GIT_HASH` to the git commit of the build, in the server bundle and in the browser bundle.

```imba server.imba
'<html data-imba-adopt="' + process.env.IMBA_GIT_HASH + '">'
```

```imba client.imba
let root = document.querySelector('app-root')
if document.documentElement.getAttribute('data-imba-adopt') == process.env.IMBA_GIT_HASH
	adopt(root, props: {data: data})
else
	# another build wrote the HTML: render a new root in its place
	root.remove!
	imba.mount(<app-root data=data>)
```

## Styles

The browser runs the module script only after the stylesheet of the `<style src>` element loads. So each part that renders, during or after the adoption, has its CSS.

If your app loads the full stylesheet in another way, start the adoption only after the stylesheet loads. A part that renders before that has no CSS.

Imba makes the CSS class names of a file from the name and version of its package and the path of the file in that package. So each build of the same source gives the same class names. A server bundle and a browser bundle agree also when two `imba` processes build them. A file outside a package with a name gets its class names from its full path, so they are the same only in the same folder.

## Page CSS

A stylesheet link in the head stops the first paint until the stylesheet loads. The server can instead write the CSS rules that the HTML of the page needs into a `<style>` element of the page. The page then shows with its styles before the full stylesheet loads.

The stylesheet `*` has all the styles of the build. Import it as `'*?css'`, or write it as `<style src='*'>`. For this stylesheet, the bundler writes a rule index: the file `index.<hash>.rules.json` in the output folder, not in the public folder. On the server, `sheet.rulesFor(names)` reads the rule index and gives the CSS text of the rules that an HTML with these names can match, in the order of the stylesheet.

```imba server.imba
import sheet from '*?css'

def page data
	let app = imba.writeHTML(<app-root data=data>, adoptable: yes)
	let styles = sheet.rulesFor(app.names)
	# write styles into a <style> element of the head, before app.html
```

`names` is `{classes, tags, vars}`, as `writeHTML` gives it:

- `classes`: the class names of the elements.
- `tags`: the tag names with a dash.
- `vars`: the custom properties that a style attribute of the HTML uses in `var()`.

The names include the elements that an `innerHTML` value adds, but not the text of scripts and comments. Add to `names` the classes that a script sets before the first paint, because they are not in the HTML.

A rule is in the result when the HTML has all the class names and tag names of one of its selectors. The arguments of `:not()`, `:is()`, `:where()` and `:has()`, attribute selectors and pseudo-elements add no names. Thus the result can have rules that do not match, but it has each rule that matches. A rule comes inside its `@media`, `@supports`, `@container` and `@layer` blocks, with only the selectors that the HTML can match. The result also has:

- the rules that need no class name and no tag name with a dash, such as `:root` and `html`, and the rules with CSS nesting
- the `@keyframes`, `@font-face` and `@property` rules that its rules or the HTML use, and the other at-rules, such as `@import` and `@page`
- only the custom properties that its rules, their at-rule conditions, or the HTML use

For a part of the page that comes later, `sheet.rulesFor(names, page: pageNames)` gives only the rules, selectors and custom properties that `names` and `pageNames` need together and that `pageNames` alone does not need.

The page must also load the full stylesheet after its `<style>` elements. Until the full stylesheet loads, an element of a later part can show a different style when a new rule and a rule of the page set the same property with the same specificity. Start the adoption only after the full stylesheet loads (see [Styles](#styles)).

## Events before the adoption

The server HTML has no event handlers. The event handlers of a component do not run before `adopt` takes the component.

`imba.adoptScript(options)` gives the code of a click recorder (about 1 KB) for the head of the page. Before the adoption, the recorder keeps each click and each Enter key on a server component, and stops its default action. When `adopt` takes the component, it sends each kept event again to the same element, after the components mount and after `done`. So the event handlers of the component get the click of a person who did not wait for the script. The adoption drops an event whose element it removed. A click on the element of the last kept click replaces that click: a person who gets no answer taps again, and the second click on a toggle closes it again.

The recorder keeps no click on which the browser acts: a click on a link, a `<summary>`, a `<label>` or a form field, on a button that opens a popover or a dialog, and on a button that sends a form that has an `action`. It keeps the Enter key only on an element that is not a link, a button or a form field: for a link or a button, the browser makes a click from the Enter key.

- `keep`: a CSS selector of more elements whose clicks the recorder keeps, for example the links that the app opens without a page load. The selector does not apply to a click with a modifier key (Ctrl, Shift, Alt or Meta), so that the browser can open such a link in a new tab.

A sent event is a copy of the kept event: it has the same type, element, keys and position, and `isTrusted` is false.

Text that a person types into a form field before the adoption stays in the field, also when the component writes the field in `mount`. An option or a box that the person chooses, and the open state of a `<details>` element that the person opens or closes, also stay. After the components mount, the adoption sends an `input` event to each changed field, a `change` event to a changed checkbox, radio button or select, and a `toggle` event to a changed `<details>` element. So the `bind` and the handlers of the control get the change.

The recorder keeps the events in the list `imba.taps`. A script of the page can read the list, for example to load the browser entry at the first kept click, or to show that the control of a kept click waits. It can empty the list, so that `adopt` sends no event that the script cannot use any more.

- Keep the browser entry small, so that the adoption starts soon. The recorder stops the default action of a kept click until the adoption.
- Write the recorder only into a page that calls `adopt`. A page without an adoption does not send the kept events.
- The recorder keeps events only while the `<html>` element has `data-imba-adopt`. When the browser entry cannot load, remove the attribute: the browser then acts on the clicks as on a page with no script.

## Routes

The server chooses the root component for each URL. The browser must render the same component for that URL, with the same data.

In a server process, the router keeps its states in memory. `router.state`, `router.states`, `router.go(url)` and `router.replace(url)` work as in the browser. `router.go` with a number (back and forward) needs the history of a browser.

## Code on the server

On node, Imba renders into a server DOM. The server DOM makes elements and writes their HTML. It does not parse HTML, query elements, compute styles or make a layout. The code of a component must work with these limits when it renders on the server.

### Globals

- In Imba code compiled for `node` or [`nodeweb`](#render-a-browser-app-on-node), `window` is the window of the server DOM, and `document` is the document of the current render. `window.location` is the location of that document. In a request of `imba.serve`, that is the URL of the request. Node has no global `location`, and Imba does not rewrite bare `location`, so read it as `window.location`.
- The window has no other fields. If your code needs more of them, for example `matchMedia`, add them to `imba.window`.
- After the module `imba` loads, the DOM classes are globals: `Node`, `Text`, `Comment`, `Element`, `DocumentFragment`, `ShadowRoot`, the event classes, `DOMPoint`, `DOMRect`, and the class of each element interface, such as `HTMLElement`, `HTMLAnchorElement` and `SVGSVGElement`. Code that extends these classes (`extend class HTMLElement`) also loads on node, and its extensions apply to the server elements. A global that exists already does not change: `Event` and `CustomEvent` stay the classes of Node.
- The global `imba` object exists on the server too.

### Lifecycle

- `build`, `setup` and `render` run on the server. `awaken`, `mount`, `unmount` and `rendered` run only in the browser. Code that reads the layout, measures elements or sets the focus goes in `mount` or `rendered`. Code that changes the server HTML of a component goes in `render`.
- `dehydrate` runs on the server, before the server writes the HTML of a component.
- The server writes the class `_ssr_` on each component. The browser removes this class when the component renders the first time.

### Events

The server DOM sends no events. The event handlers of `@selection`, `@mutate`, `@resize`, `@touch` and `@intersect` set up no listener and no observer on the server. `@hotkey` writes the `data-hotkey` attribute, as in the browser, but the server registers no hotkey.

### Transitions and teleports

- An element with `ease` inserts and removes at once on the server, and keeps only the `_ease_` class. The server HTML has the state at the end of the transition. The transition hooks, such as `transition-in` and `transition-out`, do not run on the server.
- `<teleport>` and `<global>` write their element with its style and classes, and no content. The browser renders the content into the target when the element mounts. `adopt` keeps the server element and mounts it at the end of the adoption.

### Queries

The server DOM has no selector engine. The element queries of the document and of elements throw an error that names the call: `getElementById`, `getElementsByClassName`, `getElementsByName`, `getElementsByTagName`, `querySelector`, `querySelectorAll`, `matches` and `closest`. For example:

```
document.getElementById("app"): the server DOM does not query elements, so a server render cannot call it
```

Use element references (`<div$name>`) or the data of the component in place of a query.

### Elements and attributes

- The compiler looks up each attribute of a native element in the DOM attribute table. A name of the table sets its content attribute, in the browser and on the server, for example `<td colspan=2>`. A name outside the table is a property. Use `html:name=` to write a raw attribute.
- In a tag, `null` and `undefined` remove an attribute.
- A property assignment reflects into the same attribute as in the browser, for example `disabled = yes` writes the `disabled` attribute. For form state such as the `value` and `checked` properties of an `<input>`, the server also writes the matching attribute (`value`, `checked`) so that the HTML parser starts the control with the same state.
- A select keeps its selection, as in the browser. The server writes the `selected` attribute on the options that make the HTML parser select the same options.
- A DOM property whose state no attribute shows has the value of a new browser element. For example, a `<video>` or `<audio>` element starts with `paused` set to `yes`.
- `isConnected` gives `false` for a server node, because the server document holds no nodes.
- The server has no HTML parser. The tree members, such as `children`, do not see the nodes of an `innerHTML` value.

### Script and style text

The server escapes the text of a `script` or `style` element, so that the text cannot end the element early:

- In script text, the `<` of `</script` and `<!--` becomes `\u003C`. In a JavaScript or JSON string, `\u003C` is `<`, so the value that the script reads does not change.
- In style text, `</style` becomes `<\/style`. In CSS, `\/` is `/`.

A value that you set with `innerHTML` is written with no change. Make sure that it cannot end the element.

### Tag order

Load the code that defines a parent tag before the code of the tags that extend it, also on node. On node, a tag whose parent tag is not defined still loads. Code that makes an element of the tag throws an error that names the two tags.

## Render in slices

`imba.writeHTML` renders and writes the full page in one task. On the server, `imba.renderStream(create, write, options)` renders the HTML in time slices, so that one large page does not stop other work on the event loop for a long time.

```imba server.imba
let stats = await imba.renderStream((do <app-root data=data>), (do(chunk) res.write(chunk)), budget: 5)
```

- `renderStream` calls `create` to make the tree. It calls `write` with the HTML in document order.
- When a slice is longer than `budget` ms (default 5), each component that did not render yet renders in a later slice.
- After a slice that is longer than `budget`, it awaits the function `pause`. The default `pause` waits for `setImmediate`.
- When `write` returns a promise, the next slice waits for it.
- With `adoptable: yes`, the HTML has the adoption marks, as with `writeHTML`.

The chunks together are the HTML that `writeHTML` gives with the same option, when no render uses state that a later render changes. The result is `{slices, longest, first, total, names}`. `slices` is the number of slices. `longest`, `first` and `total` are times in ms: the longest slice, the time to the first chunk, and the full render. `names` is the same as in the result of `writeHTML`.

`renderStream` does not support an `<html>` element, because that element adds its scripts and styles to the head after all of the page is written.

## HTML from a source

`el.renderHTML(source, render, id)` sets the content of `el` to the HTML that `render(source)` returns, for example the HTML of a markdown text. `id` (optional, default `''`) names the render function and its options.

```imba
import {markdownToHTML} from './markdown'

extend class Element
	set markdown value
		if #markdown =? value
			renderHTML(value,markdownToHTML,'markdown')

tag doc-page
	<self>
		<article markdown=data.body>
```

When the page can be adopted, the server writes the hash of `source` and `id` in the `data-ssr-s` attribute. When `adopt` takes the element with the same source and `id`, the server nodes stay and `render` does not run. In that case `renderHTML` returns `no`. In all other cases, it sets the content and returns `yes`.

- The server and the browser must give the same HTML for the same source and `id`.
- To change the nodes of the content, for example the `target` of the links, do it after the call. Then the change also applies to the server nodes.
- When the page can be adopted, content that `innerHTML=` sets gets the hash of its HTML in `data-ssr-h`. When `adopt` sees the same hash, the server nodes stay.

## Render a browser app on node

The `nodeweb` platform builds browser code that runs on node with the server DOM of Imba. Use it to render the pages of a browser app on a server, with the same source files as the browser build.

```sh
imba build --platform nodeweb app.imba
imba run --platform nodeweb app.imba
```

You can also import a nodeweb bundle from a server bundle: `import render from './render.imba?nodeweb'`. The import gives an asset object whose `path` is the built ES module on disk. A preset with `extends: 'nodeweb'` in `imbaconfig.json` also gives a nodeweb build. The output is an ES module for node.

In a nodeweb build:

- The code has the flags of a browser build: `$web$` and `$browser$` are `yes`, `$node$` and `$nodeish$` are `no`.
- A file takes its `.nodeweb.imba` variant first, then `.web.imba`, then `.node.imba`, then the file itself.
- `imba` is the node runtime with the server DOM. `window` is the window of the server DOM, and `document` is the document of the current render.
- Env values follow the rule of a browser build, so that the server and the browser get the same values. `process.env` is an empty object, and the values from `.env` get into the bundle. A value with a secret name, such as `APP_SECRET_KEY`, gets `undefined`, as in a browser build.
- Packages are bundled. They resolve with the node conditions of `exports`, so a package with only a `browser` export does not resolve. An import with `?external` and the packages in the `external` list of the preset stay external. `imba build` also keeps the peer dependencies of the project external. To add packages to the `external` list, write `+` before each name:

```json imbaconfig.json
{"options": {"nodeweb": {"external": ["+jsdom", "+sharp"]}}}
```

The bundle is one file by default, so its modules run in the order of their imports. Set `splitting: true` in the options of a nodeweb bundle to load each dynamic import as a chunk, as in a browser. With chunks, a module of the entry can run after the modules of a shared chunk, even when the entry imports it first. So if the first import of an entry sets globals that other modules read when they load, import only that module in the entry, and load the other modules with `await import(…)`. Then the modules run in the same order with chunks and in one file.

A dotted flag of the `imba` command overrides a preset option from `imbaconfig.json`, and parses `true`, `false`, `null` and `undefined` as those values. For example, `--nodeweb.splitting false` turns off the chunks that `imbaconfig.json` turns on.

A build stops with an error when two bundles write one file with different contents. The error gives the path and the entry points of the two bundles.

## Development warnings

A development build warns one time in each of these cases:

- The `<html>` element has `data-imba-adopt`, and a `click`, `keydown` or `input` event reaches a server component that no `adopt` call took. Make sure that the app calls `adopt` with the server root, also when an earlier part of the script fails. An event that the click recorder keeps does not warn, because `adopt` sends it again.
- The page loads `imba/adopt`, but the `<html>` element has no `data-imba-adopt` attribute. Add the attribute to the server HTML.

A development build also warns on the server for each element that the HTML parser of the browser puts in another place, because its nesting is not valid HTML. Examples are a `<div>` inside a `<p>`, a `<tr>` directly inside a `<table>`, and an `<a>` inside an `<a>`. For such an element, the browser makes another tree from the server HTML than the render made, and the adoption makes new nodes there. The warning gives the place of the element and what the parser does, one time for each place.
