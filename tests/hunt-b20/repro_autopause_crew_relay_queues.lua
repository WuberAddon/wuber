-- Crew-rule bug-hunt repro (NOT a *_test.lua suite file).
-- Verdict: real bug (Wuber/Drive/Queue.lua:1553-1580)
-- Promise: While you are auto-paused for an incomplete crew, AFK, flight or an instance, a buyer asking in public chat gets no invite, no auto-reply whisper, and no lead row.
-- Run alone from the repo root: lua5.1 tests/hunt-b20/repro_autopause_crew_relay_queues.lua  [--verbose] [--addon <Wuber folder>]
-- Exit 1 and the plain line while the bug exists, 0 when it is fixed, 2 when it cannot tell.
local here = ((arg and arg[0]) or ""):gsub("\\", "/"):match("^(.*)/[^/]*$") or "tests/hunt-b20"
local initPath = here .. "/init.lua"
local f = io.open(initPath, "rb")
if f then f:close() else initPath = "tests/hunt-b20/init.lua" end
local Hunt = dofile(initPath)
os.exit(Hunt.repro({
	id = "repro_autopause_crew_relay_queues",
	promise = "crew20.booked_paused_public_ignored",
	seed = 364224840,
	seen = "While auto-paused (away), Wuber listed a public chat buyer on your console (queued).",
	situation = { crew_event = "public_asked", crew_flow = "paused_afk", crew_setup = "wuber_crew", opt_autoPublic = "on", opt_watchPublic = "on", role = "warlock" },
	text = "While you are auto-paused for an incomplete crew, AFK, flight or an instance, a buyer asking in public chat gets no invite, no auto-reply whisper, and no lead row.",
}))
