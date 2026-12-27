import {tokenize} from 'imba/compiler'

test 'a keyword after a dot stays a name and nested calls keep their pairs' do
	let tokens = tokenize('obj.if(items[0])')
	eq tokens[2]._type, 'IDENTIFIER'
	eq tokens[2]._value, 'if'
	eq tokens[3]._type, 'CALL_START'
	eq tokens[3]._closer, tokens[8]
	eq tokens[5]._type, 'INDEX_START'
	eq tokens[5]._closer, tokens[7]

test 'a spaced ternary colon keeps its offset and both keyword values' do
	let tokens = tokenize('flag ? yes  : no')
	eq tokens[2]._type, 'TRUE'
	eq tokens[3]._type, ':'
	eq tokens[3]._loc, 12
	eq tokens[4]._type, 'FALSE'

test 'two outdents retain the blank line between their indentation levels' do
	let tokens = tokenize("if x\n\tif y\n\t\tfoo\n\t\nbar")
	eq tokens[5]._closer, tokens[8]
	eq tokens[9]._value, "\n\t"
	eq tokens[2]._closer, tokens[10]
	eq tokens[12]._loc, 19

test 'an indexed attribute returns to the tag before the next attribute' do
	let tokens = tokenize('<input value=foo[0] disabled=yes>')
	eq tokens[7]._closer, tokens[9]
	eq tokens[10]._type, 'VALUE_END'
	eq tokens[10]._loc, 19
	eq tokens[12]._type, 'TAG_LITERAL'
	eq tokens[15]._type, 'TRUE'
	eq tokens[17]._type, 'TAG_END'

test 'a style block returns to ordinary keyword handling on outdent' do
	let tokens = tokenize("css .a\n\tbg:red\n\tp:2px\nlet name = 1")
	eq tokens[5]._type, 'CSSIDENTIFIER'
	eq tokens[9]._type, 'DIMENSION'
	eq tokens[12]._type, 'CSS_END'
	eq tokens[14]._type, 'LET'

test 'the TypeScript caret after a dot has zero width' do
	let tokens = tokenize('obj.', platform: 'tsc')
	eq tokens[2]._value, '$CARET$'
	eq tokens[2]._loc, 4
	eq tokens[2]._len, 0

test 'prefixes, hyphens and non-ASCII letters keep their original boundaries' do
	let tokens = tokenize('[café-bar?,@abc,@@x,##key,$1,$foo$]')
	eq tokens[1]._value, 'café-bar?'
	eq tokens[3]._type, 'DECORATOR'
	eq tokens[5]._type, 'IDENTIFIER'
	eq tokens[7]._type, 'SYMBOLID'
	eq tokens[9]._type, 'ARGVAR'
	eq tokens[9]._value, '1'
	eq tokens[11]._type, 'ENV_FLAG'
	eq tokens[11]._value, '$FOO$'

test 'dots distinguish a decimal, a numeric property and optional access' do
	let tokens = tokenize('[.4,obj.1,x..y]')
	eq tokens[1]._value, '.4'
	eq tokens[4]._type, '.'
	eq tokens[5]._value, '1'
	eq tokens[8]._type, '?.'
