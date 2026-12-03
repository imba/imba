# DOM is not available in workers
# Should we not include the node based dom?
export def createElement name, parent, flags, text
	return

export def getReference owner, name, up, place
	owner[name]

export def getReferencePlace owner, name
	null

export def unit fn
	fn!
