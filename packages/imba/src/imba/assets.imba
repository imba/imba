# imba$stdlib=1

def injectStringBefore target, toInject, patterns = ['']
	for patt in patterns
		let idx = target.indexOf(patt)
		if idx >= 0
			return target.slice(0,idx) + toInject + target.slice(idx)
	return target

import fs from 'fs'
$node$ import {RuleIndex} from './rule-index'

# The rule index that rulesFor read last for each stylesheet, by asset name
const ruleIndexes = {}

class ImbaAsset
	def constructor src
		src = src

	get entry
		global.IMBA_MANIFEST..[src]

	get url
		entry ? entry.url : src

	get path
		entry ? entry.path : null

	get body
		if $node$
			if path
				return fs.readFileSync(path,'utf-8')
		return null

	###
	Gives the CSS text of the rules of this stylesheet that an HTML with
	`names` can match, in the order of the stylesheet. `names` is
	{classes, tags, vars}, as writeHTML gives it. With `page: names2` it gives
	only the rules that `names` and `names2` need together and that `names2`
	alone does not need: the rules for a part that a page with the rules of
	`names2` gets later. The stylesheet of `<style src='*'>` has the rule
	index that this needs.
	###
	$node$ def rulesFor names, options = {}
		let index = ruleIndexes[src]
		# A rebuild in development gives a new manifest with a new stylesheet.
		unless index and index.path == entry..rules
			index = ruleIndexes[src] = RuleIndex.load(entry,src)
		index.select(names,options.page)

	def toString
		url

export def asset src
	if let asset = global.IMBA_MANIFEST..[src]
		return new ImbaAsset(src)
		# return asset.url or asset
	return src

class HtmlAsset
	def constructor text,refs
		text = text
		refs = refs

	get body
		let res = text.replace(/ASSET_REF_(\d+)/g) do(m,nr)
			let ref = refs[nr]
			if ref isa ImbaAsset
				return String(ref)
			if let asset = global.IMBA_MANIFEST..[String(ref)]
				return asset.url
			return ref

		if global.IMBA_HMR_PATH
			res = injectStringBefore(res,"<script src='/__hmr__.js'></script>",['<!--$head$-->','<!--$body$-->','<html',''])
		return res

	def toString
		body

export def html text, refs
	return new HtmlAsset(text,refs)