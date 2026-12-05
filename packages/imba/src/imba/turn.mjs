// Calls functions in later tasks of the browser, for work in steps. The tasks
// start with the messages of one MessageChannel: they have no minimum wait,
// and the browser can handle input, timers and paint between two tasks.

let port = null
const queue = []

// Calls `fn` in a later task. The functions run in the order of the calls.
export function later(fn) {
	if (!port) {
		const channel = new MessageChannel()
		channel.port1.onmessage = () => queue.shift()()
		port = channel.port2
	}
	queue.push(fn)
	port.postMessage(0)
}
