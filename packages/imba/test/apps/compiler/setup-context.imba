import * as imbac from 'imba/compiler'

# Child tags of each kind that get a `setup` call: a component, a component in
# a loop, an element with a slot, a teleport, a dynamic tag and a keyed tag.
let code = '''
tag app-card
	<self> <div.body> <slot>

tag app-list
	prop items = []
	prop kind = 'app-card'
	<self>
		<app-card>
		<ul> for item in items
			<li> <app-card>
		<global> <app-card>
		<{kind}>
		<app-card key=kind>
'''

# Returns the variables of tag render contexts (`ρT`, `ρT2`, …) that `js`
# reads but does not set.
def unset js
	let names = Array.from(new Set(js.match(/ρT\d*/gu) or []))
	names.filter do(name) !js.includes("{name}=")

test "the code of a setup call reads only render contexts that it sets" do
	for platform in ['browser','node']
		let js = String imbac.compile(code, platform: platform, sourcePath: 'setup-context.imba')
		assert js.includes('.setup(')
		eq unset(js), []
