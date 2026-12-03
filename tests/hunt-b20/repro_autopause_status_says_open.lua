-- Crew-rule bug-hunt repro (NOT a *_test.lua suite file).
-- Verdict: real bug (Wuber/UI/Driver/Draw.lua:130, Wuber/UI/Driver/Mini.lua:606,617, Wuber/Drive/Commands.lua:604-605)
-- Promise: When your summoning service is paused — whether you clicked Pause or Wuber paused it automatically because your crew is incomplete, you are away, on a flight, or in an instance — the console status strip and minimap summary say Paused rather than Open.
-- Run alone from the repo root: lua5.1 tests/hunt-b20/repro_autopause_status_says_open.lua  [--verbose] [--addon <Wuber folder>]
-- Exit 1 and the plain line while the bug exists, 0 when it is fixed, 2 when it cannot tell.
local here = ((arg and arg[0]) or ""):gsub("\\", "/"):match("^(.*)/[^/]*$") or "tests/hunt-b20"
local initPath = here .. "/init.lua"
local f = io.open(initPath, "rb")
if f then f:close() else initPath = "tests/hunt-b20/init.lua" end
local Hunt = dofile(initPath)
os.exit(Hunt.repro({
	id = "repro_autopause_status_says_open",
	promise = "crew20.pause_status_agrees",
	seed = 1,
	seen = 'Your service is paused (crew) and the minimap summary still says "Driving: Open · 0 riders · 0g today".',
	situation = { crew_flow = "member_left", crew_setup = "plain_helpers", phone = "drive", role = "warlock" },
	text = "When your summoning service is paused — whether you clicked Pause or Wuber paused it automatically because your crew is incomplete, you are away, on a flight, or in an instance — the console status strip and minimap summary say Paused rather than Open.",
}))
