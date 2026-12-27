import * as path from 'path';
function iter$(a){ return a ? (a.toArray ? a.toArray() : a) : []; };
// imba$inlineHelpers=1
// imba$v2=0
// externs;

var VLQ_SHIFT = 5;
var VLQ_CONTINUATION_BIT = 1 << VLQ_SHIFT;
var VLQ_VALUE_MASK = VLQ_CONTINUATION_BIT - 1;
var BASE64_CHARS = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';

function SourceMap(script,options){
	this._script = script;
	this._options = options || {};
	this._sourcePath = this._options.sourcePath;
	this._sourceRoot = this._options.sourceRoot;
	this._targetPath = this._options.targetPath;
	
	this._maps = [];
	this._map = "";
	this._js = "";
};


SourceMap.prototype.result = function(v){ return this._result; }
SourceMap.prototype.setResult = function(v){ this._result = v; return this; };

SourceMap.prototype.source = function (){
	return this._source;
};

SourceMap.prototype.options = function (){
	return this._options;
};

SourceMap.prototype.sourceCode = function (){
	return this._script.sourceCode;
};

SourceMap.prototype.sourceName = function (){
	return path.basename(this._sourcePath);
};

SourceMap.prototype.targetName = function (){
	return path.basename(this._targetPath);
};

SourceMap.prototype.sourceFiles = function (){
	return [this.sourceName()];
};

SourceMap.prototype.parse = function (){
	// Collect all markers in a line in one pass. Each marker is removed
	// from the output, so its generated column excludes earlier markers.
	const self = this;
	const matcher = /\/\*%(\w*)(?:\|(\w*)(?:\|[\w|]*)?)?\$\*\//g;
	const prejs = self._script.js;
	const lines = prejs.split("\n");
	const verbose = self._options.debug;
	const sourceCode = self.sourceCode();

	// Offsets and columns are UTF-16 code units. The old location table
	// also mapped the offset one past EOF to the final source position.
	const sourceLines = sourceCode.split("\n");
	const lineAt = new Uint32Array(sourceCode.length + 1);
	const starts = [];
	let start = 0;
	for (let i = 0; i < sourceLines.length; i++) {
		starts.push(start);
		const end = start + sourceLines[i].length + 1;
		lineAt.fill(i,start,end);
		start = end;
	}

	self._locs = [];
	self._maps = [];
	self._names = [];
	const groups = {};
	const uniqueGroups = new Set();
	let jsloc = 0;

	for (let i = 0; i < lines.length; i++) {
		let line = lines[i];
		const maps = self._maps[i] = [];
		let cursor = 0;
		let clean = "";
		let caret = -1;
		let match;
		while ((match = matcher.exec(line))) {
			const part = line.slice(cursor,match.index);
			clean += part;
			const column = clean.length;
			cursor = matcher.lastIndex;

			// Removing a marker inside a string can expose an outer marker.
			// Only such partial prefixes need a rescan of the shortened line.
			if (part.includes("/") && /\/(?:\*(?:%[\w|]*(?:\$\*?)?)?)?$/.test(part)) {
				line = clean + line.slice(cursor);
				cursor = matcher.lastIndex = 0;
				clean = "";
			}

			const loc = parseInt(match[1]);
			if (!(loc >= 0 && loc <= sourceCode.length + 1)) continue;

			if (caret !== column) {
				caret = column;
				const pos = Math.min(loc,sourceCode.length);
				const row = lineAt[pos];
				maps.push([[row + 1,pos - starts[row] + 1],[i + 1,caret + 1]]);
			}
			const offset = jsloc + caret;
			self._locs.push([offset,loc]);
			const gid = match[2] && parseInt(match[2]);
			if (!gid) continue;

			const group = groups[gid];
			if (group) {
				group[1] = offset;
				group[3] = loc;
				const key = group.join("|");
				if (uniqueGroups.has(key)) {
					groups[gid] = [];
				} else {
					uniqueGroups.add(key);
				}
			} else {
				groups[gid] = [offset,null,loc,null];
			}
		}
		lines[i] = cursor ? clean + line.slice(cursor) : line;
		jsloc += lines[i].length + 1;
	}

	self._script.js = lines.join("\n");
	self._script.locs = {spans: Object.values(groups)};

	if (verbose) {
		for (let i = 0, items = iter$(self._script.locs.spans), len = items.length, pair; i < len; i++) {
			pair = items[i];
			if (pair[1] != null) {
				let jsstr = self._script.js.slice(pair[0],pair[1]).split("\n");
				let imbastr = sourceCode.slice(pair[2],pair[3]).split("\n");
				pair.push(jsstr[0]);
				pair.push(imbastr[0]);
			};
		};
		
		let superMap = {
			0: '\u2080',
			1: '\u2081',
			2: '\u2082',
			3: '\u2083',
			4: '\u2084',
			5: '\u2085',
			6: '\u2086',
			7: '\u2087',
			8: '\u2088',
			9: '\u2089',
			'|': '\u208C'
		};
		let repSuper = function(m,str) {
			return ("[" + str + "]");
			let o = '';
			let l = str.length;
			let i = 0;
			while (i < l){
				o += superMap[str[i++]];
			};
			return '\u208D' + o + '\u208E';
		};
		
		self._script.js = self._script.js + '\n/*\n' + prejs.replace(/\/\*\%([\w\|]*)?\$\*\//g,repSuper).replace(/\/\*/g,'**').replace(/\*\//g,'**') + '\n*/';
	};
	return self;
};

SourceMap.prototype.generate = function (){
	this.parse();
	
	var lastColumn = 1;
	var lastSourceLine = 1;
	var lastSourceColumn = 1;
	var buffer = "";
	
	for (let lineNumber = 0, items = iter$(this._maps), len = items.length, line; lineNumber < len; lineNumber++) {
		line = items[lineNumber];
		lastColumn = 1;
		
		for (let nr = 0, ary = iter$(line), len = ary.length, map; nr < len; nr++) {
			map = ary[nr];
			if (nr != 0) { buffer += ',' };
			var src = map[0];
			var dest = map[1];
			
			buffer += this.encodeVlq(dest[1] - lastColumn);
			lastColumn = dest[1];
			// add index
			buffer += this.encodeVlq(0);
			
			// The starting line in the original source, relative to the previous source line.
			buffer += this.encodeVlq(src[0] - lastSourceLine);
			lastSourceLine = src[0];
			// The starting column in the original source, relative to the previous column.
			buffer += this.encodeVlq(src[1] - lastSourceColumn);
			lastSourceColumn = src[1];
		};
		
		buffer += ";";
	};
	
	var rel = this._targetPath && path.relative(path.dirname(this._targetPath),this._sourcePath);
	
	var map = {
		version: 3,
		file: this.sourceName().replace(/\.imba/,'.js') || '',
		sourceRoot: this._sourceRoot || '',
		sources: [rel || this._sourcePath],
		sourcesContent: [this.sourceCode()],
		names: [],
		mappings: buffer
	// maps: @maps
	};
	
	if (this._options.sourcemap == 'inline') {
		map.file = this.sourceName();
		map.sources = [this.sourceName()];
	};
	
	this._result = map;
	return this;
};

SourceMap.prototype.inlined = function (){
	// maybe drop the sourcesContent
	try {
		var str = JSON.stringify(this._result);
		if (globalThis.Buffer) {
			str = Buffer.from(str,'utf-8').toString("base64");
		} else if (typeof btoa == 'function') {
			str = btoa(str);
		} else {
			
			return;
		};
		return ("\n//# sourceMappingURL=data:application/json;charset=utf-8;base64," + str);
	} catch (e) { };
	
	console.warn("base64 encoding not supported - skipping inline sourceMapping");
	return "";
};

// borrowed from CoffeeScript
SourceMap.prototype.encodeVlq = function (value){
	var answer = '';
	// Least significant bit represents the sign.
	var signBit = (value < 0) ? 1 : 0;
	var nextChunk;
	// The next bits are the actual value.
	var valueToEncode = (Math.abs(value) << 1) + signBit;
	// Make sure we encode at least one character, even if valueToEncode is 0.
	while (valueToEncode || !answer){
		nextChunk = valueToEncode & VLQ_VALUE_MASK;
		valueToEncode = valueToEncode >> VLQ_SHIFT;
		if (valueToEncode) {
			nextChunk |= VLQ_CONTINUATION_BIT;
		};
		
		answer += this.encodeBase64(nextChunk);
	};
	
	return answer;
};

SourceMap.prototype.toJSON = function (){
	return this._result;
};

SourceMap.prototype.encodeBase64 = function (value){
	return BASE64_CHARS[value]; // or throw Error.new("Cannot Base64 encode value: {value}")
};

export { SourceMap };
