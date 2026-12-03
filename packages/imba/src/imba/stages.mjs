// Evaluation of the modules of a web build in stages (bundler option `stages`).
// The bundler adds a check at the start of each chunk and of each Imba module.
// When the current stage has run for its time budget, the check awaits a turn
// of the browser with a top-level await. Between two stages, the browser can
// handle input and paint.
//
// With top-level await, the browser can start a chunk while another chunk that
// it does not import waits in a pause. A check that runs during a pause waits
// until no chunk is in a pause. Thus the modules run in the same order as
// without stages.

const KEY = Symbol.for('imba.stages')

function create(budget) {
	// One entry for each stage that ended with a pause: the work time of the
	// stage in ms, and the path of the module after the pause (an unminified
	// build gives the path).
	const stages = []
	let start = 0
	// The number of chunks that wait in a pause
	let pausing = 0
	// Yes when the browser ran a task after the start of the stage. Then a check
	// starts a new stage, and the time before the check does not count.
	let ended = false
	let timer = false

	function begin() {
		start = performance.now()
		ended = false
		if (!timer) {
			timer = true
			setTimeout(() => { timer = false; ended = true })
		}
	}

	let next
	if (globalThis.scheduler && typeof globalThis.scheduler.yield == 'function') {
		next = () => globalThis.scheduler.yield()
	} else {
		// One channel for all pauses, so that the pauses end in the order
		// in which they started
		let port = null
		const queue = []
		next = () => new Promise((resolve) => {
			if (!port) {
				const channel = new MessageChannel()
				channel.port1.onmessage = () => queue.shift()()
				port = channel.port2
			}
			queue.push(resolve)
			port.postMessage(0)
		})
	}

	// Returns yes when the code must await `pause` before it continues.
	function mustPause() {
		if (pausing) return true
		if (ended) begin()
		return performance.now() - start >= budget
	}

	async function pause(path) {
		if (pausing) {
			while (pausing) await next()
			begin()
			if (performance.now() - start < budget) return
		}
		stages.push([performance.now() - start, path])
		pausing++
		await next()
		pausing--
		begin()
	}

	begin()
	return { mustPause, pause, stages }
}

// The bundler defines IMBA_STAGE_BUDGET. Two builds on one page share one state.
const api = globalThis[KEY] || (globalThis[KEY] = create(globalThis.IMBA_STAGE_BUDGET ?? 8))

export const mustPause = api.mustPause
export const pause = api.pause
export const stages = api.stages
