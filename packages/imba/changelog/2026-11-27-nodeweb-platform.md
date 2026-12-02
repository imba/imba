The new platform `nodeweb` builds code for the browser to run on node with the server DOM of Imba, for example to render the pages of a client app on a server. Use `imba build --platform nodeweb` or `imba run --platform nodeweb` (`run` now takes `--platform` too, and stops with an error for an unknown platform), or a preset with `extends: 'nodeweb'`. The output is an ES module for node, also with `--esm`. In a nodeweb build:

- The code has the flags of a browser build: `$web$` and `$browser$` are `yes`, `$node$` and `$nodeish$` are `no`.
- A file takes its `.nodeweb.imba` variant first, then `.web.imba`, then `.node.imba`, then the file itself.
- `imba` is the node runtime with the server DOM. The files of the runtime take their node variants, and `window` is the window of the server DOM.
- Env values follow the rule of a browser build, so that the server and the browser get the same values. `process.env` is an empty object, and the values from `.env` get into the bundle. A value gets `undefined` when its name starts with `private`, `key`, `secret`, `password` or `token`, or has one of these words after `_`, `api` or `access` (for example `APP_SECRET_KEY` or `APIKEY`), unless `PUBLIC` is one part of the name between `_` characters (for example `APP_PUBLIC_KEY`). `process.env.NODE_ENV` is the mode of the build, unless `.env` sets it.
- Packages are bundled. They resolve with the node conditions of `exports`, so a package with only a `browser` export does not resolve. An import with `?external` and the packages in the `external` list of the preset stay external. `imba build` also keeps the peer dependencies of the project external. To add packages to the `external` list, write `+` before each name:

```json
{"options": {"nodeweb": {"external": ["+jsdom", "+sharp"]}}}
```
