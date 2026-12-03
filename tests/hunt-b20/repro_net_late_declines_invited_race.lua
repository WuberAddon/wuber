-- Crew-rule bug-hunt repro (NOT a *_test.lua suite file).
-- Verdict: bad promise (under net=late, the rider's R addon message arrives after the crew member leaves, so onRequest cleanly declines N closed and drops the provisional whisper row; NetBeacon() == nil is consistent)
-- Promise: If a crew member leaves or disconnects after a rider is already invited or arrived, your beacon switches to paused so that rider keeps their active ride while new riders cannot book.
-- Run alone from the repo root: lua5.1 tests/hunt-b20/repro_net_late_declines_invited_race.lua  [--verbose] [--addon <Wuber folder>]
-- Exit 1 while this unguarded promise flags the net=late decline race, 0 when the promise treats declined rides as na, 2 when it cannot tell.
local here = ((arg and arg[0]) or ""):gsub("\\", "/"):match("^(.*)/[^/]*$") or "tests/hunt-b20"
local initPath = here .. "/init.lua"
local f = io.open(initPath, "rb")
if f then f:close() else initPath = "tests/hunt-b20/init.lua" end
local Hunt = dofile(initPath)
os.exit(Hunt.repro({
	id = "repro_net_late_declines_invited_race",
	promise = "crew20.member_leaves_mid_ride_finishes",
	seed = 1692785334,
	seen = 'A crew member dropped mid-ride (invited) and your beacon is "nil" instead of "paused".',
	situation = { crew_flow = "member_left", crew_setup = "wuber_crew", net = "late", ride = "invited", role = "warlock" },
	text = "If a crew member leaves or disconnects after a rider is already invited or arrived, your beacon switches to paused so that rider keeps their active ride while new riders cannot book.",
}))
