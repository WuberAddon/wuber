-- Wave 4 bug-hunt repro (tests/hunt-w4; NOT a *_test.lua suite file).
-- Verdict: real bug (Wuber/UI/Phone.lua:430)
-- Promise: When the tracker says the summon was sent, the status pill at the top does not say the portal is still opening.
-- Run alone from the repo root: lua5.1 tests/hunt-w4/repro_tracker_pill_says_opening.lua  [--verbose] [--addon <Wuber folder>]
-- Exit 1 and the plain line while the bug exists, 0 when it is fixed, 2 when it cannot tell.
local here = ((arg and arg[0]) or ""):gsub("\\", "/"):match("^(.*)/[^/]*$") or "tests/hunt-w4"
local initPath = here .. "/init.lua"
local f = io.open(initPath, "rb")
if f then f:close() else initPath = "tests/hunt-w4/init.lua" end
local Hunt = dofile(initPath)
os.exit(Hunt.repro({
	id = "repro_tracker_pill_says_opening",
	promise = "w4track.pill_agrees_when_sent",
	seed = 49800270,
	seen = "The tracker says \"Summon sent - accept it!\" while the status pill says \"Portal opening 0 of 2\".",
	situation = { phone = "home", ride = "summoning" },
	text = "When the tracker says the summon was sent, the status pill at the top does not say the portal is still opening.",
}))
