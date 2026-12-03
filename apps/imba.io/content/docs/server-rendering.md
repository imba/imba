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
		'<head><meta charset="utf-8">' + ASSETS + '</head>'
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

`imba.writeHTML(node)` gives an object `{html}`. The HTML is the same text as `String(node)`. With `adoptable: yes`, the HTML also has the marks that `adopt` reads in the browser: the number of each component that has slot content (`data-ssr`), the start of each slot, and a comment between two texts. Use the option only for HTML that the browser adopts.

The server writes the HTML document itself:

- The `<style src>` and `<script src>` elements give the URLs of the build. Write their HTML into the head. The script is a module, so it does not stop the HTML.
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

An app that does not import `imba/adopt` does not load the adoption code.

### The `data-imba-adopt` attribute

Put the `data-imba-adopt` attribute on the `<html>` element of each page that the browser adopts. Imba reads only whether the attribute is there, not its value.

- With the attribute, Imba keeps each server component as it is until `adopt` takes it. A server component has no event handlers before that.
- Without the attribute, Imba renders each server component again when its tag loads. This render removes the server content and has no props, so the component starts from its default values.

### Options

| Option | Value |
|--------|-------|
| `props` | Values to set on `el` before the render. |
| `budget` | Milliseconds of work in one task. Child components that do not fit wait for a later task. Their server nodes stay as they are until then. Each later task renders at least one of them. |
| `dev` | `yes`: describe each repair in the `report` of the result. |
| `schedule` | The default `yes` makes `el` render again after events and `imba.commit`, as `imba.mount` does. `no` stops that. |
| `done` | A function that the adoption calls one time, when no part waits. |

`done` gets the result of the adoption: `{claimed, created, repaired, report}`. These are the counts since the `adopt` call:

- `claimed`: the server nodes that the render took.
- `created`: the nodes that the render made new.
- `repaired`: the repairs.
- `report`: with `dev`, a description of each repair.

When no part waits after the first render, `done` runs before `adopt` returns. With a `budget`, it runs after the last part renders.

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

## Events before the adoption

The server HTML has no event handlers. A click before `adopt` takes its component does nothing. Text that a person types into a form field before the adoption stays in the field, also when the component writes the field in `mount`. An option or a box that the person chooses also stays. After the components mount, the adoption sends an `input` event to each changed field, and also a `change` event to a checkbox, a radio button or a select. So the `bind` and the handlers of the field get the change.

- Keep the browser entry small, so that the adoption starts soon.
- With a `budget`, a part that waits for a later task has no event handlers until it renders.
- An app that must keep early clicks can record them with a small inline script, and send them again after the adoption.

## Routes

The server chooses the root component for each URL. The browser must render the same component for that URL, with the same data.

## Development warnings

A development build warns one time in each of these cases:

- The `<html>` element has `data-imba-adopt`, and a `click`, `keydown` or `input` event reaches a server component that no `adopt` call took. Make sure that the app calls `adopt` with the server root, also when an earlier part of the script fails.
- The page loads `imba/adopt`, but the `<html>` element has no `data-imba-adopt` attribute. Add the attribute to the server HTML.
