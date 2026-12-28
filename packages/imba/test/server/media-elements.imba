# Checks the media elements of the server DOM (src/imba/dom/core.imba). The
# server plays no media, so a media element is paused, as in the browser before
# it plays. Run via `npm run test-server` (also part of CI).
import assert from 'node:assert'

let failed = 0

def check name, cb
	try
		cb!
		console.log "ok - {name}"
	catch e
		failed++
		console.error "not ok - {name}"
		console.error "    {e.message}"

tag media-player
	get playing? do $video and !$video.paused

	<self>
		<video$video controls>
		<i .playing=playing?> "play"

check "a video and an audio element are paused" do
	let video = <video>
	assert.strictEqual video.paused, yes
	assert.ok video isa HTMLVideoElement
	assert.ok video isa HTMLMediaElement
	assert.strictEqual (<audio>).paused, yes

check "a view that reads paused renders as in the browser" do
	assert.equal String(<media-player>), '<media-player class="_ssr_"><video class="$video" controls=""></video><i>play</i></media-player>'

process.exit(1) if failed
