-- Crew-rule bug-hunt repro (NOT a *_test.lua suite file).
-- Verdict: real bug (Wuber/Drive/Net.lua:209-214, Wuber/Drive/Net.lua:227-228, Wuber/Drive/Net.lua:383-401)
-- Promise: If a Wuber rider is already accepted and waiting in your queue when a crew member leaves or disconnects, Wuber keeps a paused beacon for that rider (or declines the request) instead of broadcasting X offline while still keeping the rider stuck in accepted queue.
-- Run alone from the repo root: lua5.1 tests/hunt-b20/repro_crew_drop_strands_queued_app_rider.lua  [--verbose] [--addon <Wuber folder>]
-- Exit 1 and the plain line while the bug exists, 0 when it is fixed, 2 when it cannot tell.
local here = ((arg and arg[0]) or ""):gsub("\\", "/"):match("^(.*)/[^/]*$") or "tests/hunt-b20"
local initPath = here .. "/init.lua"
local f = io.open(initPath, "rb")
if f then f:close() else initPath = "tests/hunt-b20/init.lua" end
local Hunt = dofile(initPath)
os.exit(Hunt.repro({
	id = "repro_crew_drop_strands_queued_app_rider",
	promise = "crew20.queued_app_rider_when_crew_drops",
	seed = 1206524964,
	seen = 'A crew member left while Nora Bell had an accepted Wuber ride in your queue: your driver sent X (unlisted from her Wuber), yet her ride stays stuck on "accepted" (#1 in queue) with no invite possible.',
	situation = { crew_event = "app_asked", crew_flow = "group_full_party", crew_setup = "wuber_crew", opt_whisperMode = "off", role = "warlock" },
	text = "If a Wuber rider is already accepted and waiting in your queue when a crew member leaves or disconnects, Wuber keeps a paused beacon for that rider (or declines the request) instead of broadcasting X offline while still keeping the rider stuck in accepted queue.",
}))
