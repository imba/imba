# imba$stdlib=1

# The state of adoption, which the DOM functions read: `depth` is above 0
# while an adoption render runs, and `waiting` is the number of components
# and render units that wait for a later task. Without `import 'imba/adopt'`, both stay 0 and
# the DOM functions do not call the claim functions. That import adds the
# other fields and the claim functions to this object.
export const claim = {depth: 0, waiting: 0}

# The functions of the DOM module that the claim functions use, for example
# to make the nodes that the server HTML does not have. `core.web.imba` sets them.
export const claimDOM = {}
