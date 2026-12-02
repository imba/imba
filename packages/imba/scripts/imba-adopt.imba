# The browser module of the test pages that import `imba/adopt`. It has the
# exports of `imba` and of `imba/adopt`, so that the claim code and the DOM
# functions use one copy of the adoption state.
export * from '../index.imba'
export * from '../src/imba/adopt.imba'
