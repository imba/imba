# imba$stdlib=1

# `import {adopt} from 'imba/adopt'` gives `adopt`: the first browser render
# of a component takes the nodes of its server HTML. Apps that do not import
# this module do not load the claim code.
export {adopt} from './dom/claim'
