-- Crew-rule bug-hunt repro (NOT a *_test.lua suite file).
-- Verdict: duplicate (pre-existing folded Confirm map-box overlap family, HUNT-116 in tests/hunt/KNOWN.md:80, unrelated to the crew rule)
-- Promise: universal.layout
-- Run alone from the repo root: lua5.1 tests/hunt-b20/repro_confirm_folded_mappin_overlap.lua  [--verbose] [--addon <Wuber folder>]
-- Exit 1 while the layout overlap exists, 0 when it is fixed, 2 when it cannot tell.
local here = ((arg and arg[0]) or ""):gsub("\\", "/"):match("^(.*)/[^/]*$") or "tests/hunt-b20"
local initPath = here .. "/init.lua"
local f = io.open(initPath, "rb")
if f then f:close() else initPath = "tests/hunt-b20/init.lua" end
local Hunt = dofile(initPath)
os.exit(Hunt.repro({
	after = "crew20.nonwarlock_runner_crew_rule",
	id = "repro_confirm_folded_mappin_overlap",
	promise = "universal.layout",
	seed = 1510539989,
	seen = "A layout problem (boxes): HomeMap.lua:172 Button.",
	situation = { crew_flow = "member_left", crew_setup = "wuber_crew", fold = "folded_saved", net = "many", phone = "confirm", role = "friend" },
	text = "No two visible controls or boxes overlap on the phone.",
}))
