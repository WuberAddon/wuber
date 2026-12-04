-- Wave 4 bug-hunt repro (tests/hunt-w4; NOT a *_test.lua suite file).
-- Verdict: real bug (Wuber/Drive/Commands.lua:128)
-- Promise: Closing with /wuber drive off after a shift with a paid ride also gives the shift summary (the card, or a Shift closed toast).
-- Run alone from the repo root: lua5.1 tests/hunt-w4/repro_slash_close_no_shift_card.lua  [--verbose] [--addon <Wuber folder>]
-- Exit 1 and the plain line while the bug exists, 0 when it is fixed, 2 when it cannot tell.
local here = ((arg and arg[0]) or ""):gsub("\\", "/"):match("^(.*)/[^/]*$") or "tests/hunt-w4"
local initPath = here .. "/init.lua"
local f = io.open(initPath, "rb")
if f then f:close() else initPath = "tests/hunt-w4/init.lua" end
local Hunt = dofile(initPath)
os.exit(Hunt.repro({
	id = "repro_slash_close_no_shift_card",
	promise = "w4shift.slash_close_summary",
	seed = 1419417397,
	seen = "You close with /wuber drive off after a paid ride and no shift summary shows.",
	situation = { phone = "drive_direct", ride = "ended", role = "warlock" },
	text = "Closing with /wuber drive off after a shift with a paid ride also gives the shift summary (the card, or a Shift closed toast).",
}))
