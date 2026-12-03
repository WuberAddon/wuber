-- Crew-rule bug-hunt repro (NOT a *_test.lua suite file).
-- Verdict: real bug (Wuber/Drive/Net.lua:234, Wuber/Drive/Net.lua:531)
-- Promise: While your service is paused — manually, for an incomplete crew, or automatically while away, on a flight, or in an instance — Wuber does not advertise you as open and accept a new app ride.
-- Run alone from the repo root: lua5.1 tests/hunt-b20/repro_autopause_accepts_app_ride.lua  [--verbose] [--addon <Wuber folder>]
-- Exit 1 and the plain line while the bug exists, 0 when it is fixed, 2 when it cannot tell.
local here = ((arg and arg[0]) or ""):gsub("\\", "/"):match("^(.*)/[^/]*$") or "tests/hunt-b20"
local initPath = here .. "/init.lua"
local f = io.open(initPath, "rb")
if f then f:close() else initPath = "tests/hunt-b20/init.lua" end
local Hunt = dofile(initPath)
os.exit(Hunt.repro({
	id = "repro_autopause_accepts_app_ride",
	promise = "crew20.booked_paused_app_declined",
	seed = 615322573,
	seen = 'While your service was paused (away), a Wuber rider was able to book you and got ride state "accepted" (beacon state "open").',
	situation = { crew_event = "app_asked", crew_flow = "paused_afk", crew_setup = "plain_helpers", role = "warlock" },
	text = "While your service is paused — manually, for an incomplete crew, or automatically while away, on a flight, or in an instance — Wuber does not advertise you as open and accept a new app ride.",
}))
