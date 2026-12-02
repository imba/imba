# imba$stdlib=1

# Returns a short hash of the string `str`: the 32-bit FNV-1a hash of its
# UTF-16 code units, in base 36.
export def hashString str
	let h = 0x811c9dc5
	let i = 0
	let l = str.length
	while i < l
		h = Math.imul(h ^ str.charCodeAt(i++),0x01000193)
	return (h >>> 0).toString(36)
