# An autorun observes the values that its last run read. Each run can read them
# in another order than the run before it.

test 'an autorun reacts to a value that it reads earlier than in its last run' do
	class Values
		@observable flip = no
		@observable a = 1
		@observable b = 1
		@observable c = 1

	let values = new Values
	let runs = 0
	imba.autorun do
		runs++
		values.flip ? values.c + values.a + values.b : values.a + values.b + values.c

	eq runs, 1
	values.flip = yes
	eq runs, 2
	values.c = 2
	eq runs, 3

test 'an autorun reacts to the values that come after the values that it no longer reads' do
	class Values
		@observable short = no
		@observable a = 1
		@observable b = 1
		@observable c = 1
		@observable d = 1

	let values = new Values
	let runs = 0
	imba.autorun do
		runs++
		values.short ? values.c + values.d : values.a + values.b + values.c + values.d

	eq runs, 1
	values.short = yes
	eq runs, 2
	values.c = 2
	eq runs, 3
	values.d = 2
	eq runs, 4
	values.a = 2
	eq runs, 4
