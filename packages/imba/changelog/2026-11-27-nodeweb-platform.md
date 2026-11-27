The new platform `nodeweb` builds code for the browser to run on node with the server DOM of Imba, for example to render the pages of a client app on a server. Use `imba build --platform nodeweb` or `imba run --platform nodeweb` (`run` now takes `--platform` too), or a preset with `extends: 'nodeweb'`. The output is an ES module for node. In a nodeweb build:

- The code has the flags of a browser build: `$web$` and `$browser$` are `yes`, `$node$` and `$nodeish$` are `no`.
- A file takes its `.nodeweb.imba` variant first, then `.web.imba`, then `.node.imba`, then the file itself.
- `imba` is the node runtime with the server DOM. The files of the runtime take their node variants, and `window` is the window of the server DOM.
- Env values follow the rule of a browser build. A name with `key`, `secret`, `token`, `password` or `private` in it does not get into the bundle unless the name has `PUBLIC` in it. `process.env` is an empty object, and `process.env.NODE_ENV` is the mode of the build.
- Packages are bundled. An import with `?external` and the packages in the `external` list of the preset stay external. A list in the config replaces the default list.

```json
{"options": {"nodeweb": {"external": ["jsdom", "sharp"]}}}
```
