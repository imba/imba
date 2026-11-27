// Writes src/imba/dom/schema.mjs: the element interfaces of a current Chromium,
// with the content attribute and the type of each IDL property.
// The server DOM (src/imba/dom/core.imba) and the compiler (TagAttr) use it.
// usage: node scripts/generate-dom-schema.mjs [output file]
import fs from 'fs';
import path from 'path';
import url from 'url';
import { createRequire } from 'module';

const here = path.dirname(url.fileURLToPath(import.meta.url));
const outFile = path.resolve(process.argv[2] || path.join(here, '../src/imba/dom/schema.mjs'));
const require = createRequire(import.meta.url);
const playwright = require('playwright');

const HTML_TAGS = `a abbr address area article aside audio b base bdi bdo big blockquote body br button canvas caption
center cite code col colgroup data datalist dd del details dfn dialog dir div dl dt em embed fieldset figcaption figure
font footer form frame frameset h1 h2 h3 h4 h5 h6 head header hgroup hr html i iframe img input ins kbd keygen label
legend li link main map mark marquee menu menuitem meta meter nav noscript object ol optgroup option output p param
picture pre progress q rp rt ruby s samp script search section select slot small source span strike strong style sub
summary sup table tbody td template textarea tfoot th thead time title tr track tt u ul var video wbr`.split(/\s+/);

const SVG_TAGS = `a animate animateMotion animateTransform circle clipPath defs desc discard ellipse feBlend feColorMatrix
feComponentTransfer feComposite feConvolveMatrix feDiffuseLighting feDisplacementMap feDistantLight feDropShadow feFlood
feFuncA feFuncB feFuncG feFuncR feGaussianBlur feImage feMerge feMergeNode feMorphology feOffset fePointLight
feSpecularLighting feSpotLight feTile feTurbulence filter foreignObject g image line linearGradient marker mask metadata
mpath path pattern polygon polyline radialGradient rect script set stop style svg switch symbol text textPath title tspan
use view`.split(/\s+/);

// Properties that are not attributes: content, scroll and media state, URL parts,
// and the class and style properties, which the server DOM writes by hand.
const SKIP = `className classList style innerHTML outerHTML innerText outerText textContent nodeValue scrollTop scrollLeft
currentTime volume playbackRate defaultPlaybackRate srcObject valueAsDate valueAsNumber files selectionStart
selectionEnd selectionDirection length selectedIndex protocol username password host hostname port pathname
search hash`.split(/\s+/);

// Content attributes that no IDL property reflects (checked below).
const CONTENT_ATTRIBUTES = {
	HTMLElement: { itemscope: 'b', itemprop: 's', itemtype: 's', itemid: 's', itemref: 's', is: 's', exportparts: 's', nonce: 's', autocorrect: 's' },
	SVGElement: { nonce: 's' },
	HTMLMetaElement: { charset: 's', property: 's' },
	HTMLLinkElement: { color: 's' },
	HTMLInputElement: { form: 's', list: 's', popovertarget: 's' },
	HTMLButtonElement: { form: 's', popovertarget: 's', commandfor: 's' },
	HTMLSelectElement: { form: 's' },
	HTMLTextAreaElement: { form: 's' },
	HTMLFieldSetElement: { form: 's' },
	HTMLObjectElement: { form: 's' },
	HTMLOutputElement: { form: 's' },
};

// Runs in the page. Sets each IDL property on new elements and reads which
// content attribute changes and how.
function probeAll({ htmlTags, svgTags, skip }) {
	const SVGNS = 'http://www.w3.org/2000/svg';
	const make = (rep) => (rep.svg ? document.createElementNS(SVGNS, rep.tag) : document.createElement(rep.tag));
	const snap = (el) => {
		const o = {};
		for (const a of el.attributes) o[a.name] = a.value;
		return o;
	};
	const delta = (a, b) => {
		const d = {};
		for (const k in b) if (a[k] !== b[k]) d[k] = b[k];
		for (const k in a) if (!(k in b)) d[k] = null;
		return d;
	};
	const elements = {};
	const reps = {};
	for (const tag of htmlTags) {
		const name = document.createElement(tag).constructor.name;
		elements[tag] = name;
		reps[name] ||= { tag, svg: false };
	}
	for (const tag of svgTags) {
		const name = document.createElementNS(SVGNS, tag).constructor.name;
		elements['svg:' + tag] = name;
		reps[name] ||= { tag, svg: true };
	}
	// The interfaces that elements inherit, up to Element.
	const interfaces = {};
	const order = [];
	const base = { Element: { tag: 'div', svg: false }, HTMLElement: { tag: 'div', svg: false }, SVGElement: { tag: 'g', svg: true } };
	for (const [name, rep] of Object.entries(reps)) {
		let proto = Object.getPrototypeOf(make(rep));
		const chain = [];
		while (proto && proto !== Node.prototype) {
			chain.unshift(proto);
			proto = Object.getPrototypeOf(proto);
		}
		for (const p of chain) {
			const iname = p.constructor.name;
			if (interfaces[iname]) continue;
			const up = Object.getPrototypeOf(p);
			interfaces[iname] = { up: up === Node.prototype ? null : up.constructor.name, rep: base[iname] || rep, proto: p };
			order.push(iname);
		}
	}

	function probe(rep, prop) {
		const fresh = make(rep);
		let def;
		try {
			def = fresh[prop];
		} catch (e) {
			return null;
		}
		const kind = def === null ? 'null' : typeof def;
		const set = (values) => {
			const el = make(rep);
			const before = snap(el);
			const text = el.textContent;
			try {
				for (const v of values) el[prop] = v;
			} catch (e) {
				return { error: e.name };
			}
			let got;
			try {
				got = el[prop];
			} catch (e) {}
			return { d: delta(before, snap(el)), got, text: el.textContent !== text ? el.textContent : undefined };
		};
		const one = (r) => (r && !r.error ? Object.keys(r.d) : []);
		if (kind === 'boolean') {
			const t = set([true]);
			const f = set([true, false]);
			const keys = one(t);
			if (t.error) return null;
			if (keys.length === 0) return { type: 'v', def };
			if (keys.length !== 1) return { odd: t.d };
			const attr = keys[0];
			if (t.d[attr] === '' && !(attr in f.d)) {
				const u = set(['until-found']);
				return { attr, type: u.d && u.d[attr] === 'until-found' ? 'h' : 'b', def };
			}
			if (t.d[attr] && f.d[attr]) return { attr, type: 'k', on: t.d[attr], off: f.d[attr], def };
			return { odd: [t.d, f.d] };
		}
		if (kind === 'number') {
			let a = set([7]);
			if (a.error) a = set([1]);
			const keys = one(a);
			if (keys.length === 0) return a.error ? null : { type: 'v', def };
			if (keys.length !== 1) return { odd: a.d };
			const attr = keys[0];
			const b = set([2.5]);
			return { attr, type: b.d && b.d[attr] === '2.5' ? 'd' : 'l', def };
		}
		if (kind === 'string' || kind === 'null') {
			let a = set(['Probe-X']);
			let value = 'Probe-X';
			if (a.error === 'SyntaxError') {
				a = set(['true']);
				value = 'true';
			}
			if (a.error) return null;
			const keys = one(a);
			if (keys.length === 0) {
				if (kind === 'null') return null;
				return a.text !== undefined ? { type: 'text', def } : { type: 'v', def };
			}
			if (keys.length !== 1 || a.d[keys[0]] !== value) return { odd: a.d };
			const attr = keys[0];
			const n = set([value, null]);
			const nullable = !n.error && !(attr in n.d);
			let type;
			if (a.got === value) type = 's';
			else if (typeof a.got === 'string' && /^https?:/.test(a.got) && a.got.endsWith('/' + value)) type = 'u';
			else type = 'e';
			return { attr, type: nullable ? type + '?' : type, def };
		}
		if (kind === 'object' && def instanceof DOMTokenList) {
			const a = set(['a b']);
			const keys = one(a);
			if (keys.length === 1 && a.d[keys[0]] === 'a b') return { attr: keys[0], type: 't' };
			return null;
		}
		return null;
	}

	const out = {};
	for (const iname of order) {
		const it = interfaces[iname];
		const members = {};
		for (const [prop, desc] of Object.entries(Object.getOwnPropertyDescriptors(it.proto))) {
			if (!desc.set || prop.startsWith('on') || skip.includes(prop)) continue;
			const r = probe(it.rep, prop);
			if (r) members[prop] = r;
		}
		out[iname] = { up: it.up, members };
	}
	return { elements, interfaces: out, order };
}

const browser = await playwright.chromium.launch({ headless: true, args: ['--mute-audio'] });
const page = await browser.newPage();
// A base URL makes URL properties return absolute URLs.
await page.setContent('<!doctype html><html><head><base href="http://probe.test/dir/"></head><body></body></html>');
const result = await page.evaluate(probeAll, { htmlTags: HTML_TAGS, svgTags: SVG_TAGS, skip: SKIP });
const version = browser.version();
await browser.close();

const { elements, interfaces, order } = result;
const odd = [];
const lines = [];
for (const iname of order) {
	const { up, members } = interfaces[iname];
	const entries = [];
	for (const [prop, m] of Object.entries(members)) {
		if (m.odd) {
			odd.push(`${iname}.${prop} ${JSON.stringify(m.odd)}`);
			continue;
		}
		const state = m.type === 'v' || m.type === 'text';
		let details = [];
		if (state) {
			// The property that holds the value in HTML: checked -> defaultChecked.
			const holder = 'default' + prop[0].toUpperCase() + prop.slice(1);
			const h = members[holder];
			if (h && !h.odd && (h.attr || h.type === 'text')) details = [holder];
			// Without a holder, a new element gives the default value.
			else if (m.type === 'v') details = [null, m.def];
		} else if (m.type === 'k') {
			details = [m.on, m.off, m.def];
		} else if (m.type[0] === 'e' && m.def) {
			details = [m.def];
		} else if ((m.type === 'l' || m.type === 'd') && m.def) {
			details = [m.def];
		} else if (m.type === 'b' && m.def) {
			details = [m.def];
		}
		const attr = state ? null : m.attr;
		const simple = details.length === 0 && (state || attr === prop.toLowerCase());
		entries.push(`${JSON.stringify(prop)}: ${JSON.stringify(simple ? m.type : [m.type, attr, ...details])}`);
	}
	const extra = CONTENT_ATTRIBUTES[iname] || {};
	const content = [];
	for (const [attr, type] of Object.entries(extra)) {
		// An attribute that some IDL property of the chain reflects needs no entry.
		let reflected = false;
		for (let i = iname; i && !reflected; i = interfaces[i].up) {
			for (const m of Object.values(interfaces[i].members)) if (m.attr === attr) reflected = true;
		}
		if (reflected) console.warn(`skip ${iname} content attribute ${attr}: an IDL property reflects it`);
		else content.push(`${JSON.stringify(attr)}: ${JSON.stringify(type)}`);
	}
	lines.push(`\t${iname}: [${JSON.stringify(up)}, {${entries.join(', ')}}${content.length ? `, {${content.join(', ')}}` : ''}],`);
}
if (odd.length) console.warn('properties with an unknown shape (left out):\n  ' + odd.join('\n  '));

const header = `// Generated by scripts/generate-dom-schema.mjs from ${version}. Do not edit.
//
// ELEMENTS maps a tag name to its DOM interface. SVG tag names start with "svg:".
// INTERFACES maps an interface to [parent interface, IDL properties, content attributes].
// An IDL property maps to its type, or to [type, content attribute, ...details].
// The short form means that the content attribute is the lowercase property name.
// The content attributes are the ones that no IDL property reflects.
//
// Types:
//   s  string            s?  string, null removes the attribute
//   u  URL               u?  URL, null removes the attribute
//   e  enumerated: detail is the value when the attribute is absent
//   e? enumerated, null removes the attribute
//   b  boolean: present or absent. The detail true: the property is true while the
//      attribute is absent, so the property keeps a state of its own (async of a script)
//   h  boolean that also keeps the keyword "until-found"
//   k  boolean written as a keyword: details are the keywords for true and false,
//      and the value when the attribute is absent
//   l  integer: detail is the default
//   d  floating point number: detail is the default
//   t  token list
//   v  state that no attribute shows: the first detail is the property that holds the value
//      in HTML. Without that property, the second detail is the value of a new element.
//   text  the property sets the text content of the element
`;
const body = `export const ELEMENTS = ${JSON.stringify(elements, null, '\t')};

export const INTERFACES = {
${lines.join('\n')}
};
`;
fs.writeFileSync(outFile, header + '\n' + body);
console.log(`wrote ${path.relative(process.cwd(), outFile)}: ${Object.keys(elements).length} tags, ${order.length} interfaces, ${version}`);
