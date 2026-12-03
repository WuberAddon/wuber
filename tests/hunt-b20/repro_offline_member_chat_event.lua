-- Crew-rule bug-hunt repro (NOT a *_test.lua suite file).
-- Verdict: fake-game gap (tests/harness.lua keeps an offline player's client receiving CHAT_MSG_CHANNEL when player.online = false)
-- Promise: While you are auto-paused for an incomplete crew, AFK, flight or an instance, a buyer asking in public chat gets no invite, no auto-reply whisper, and no lead row.
-- Run alone from the repo root: lua5.1 tests/hunt-b20/repro_offline_member_chat_event.lua  [--verbose] [--addon <Wuber folder>]
-- Exit 1 while the fake-game gap reproduces, 0 if harness stops delivering channel chat to offline clients, 2 when it cannot tell.
local here = ((arg and arg[0]) or ""):gsub("\\", "/"):match("^(.*)/[^/]*$") or "tests/hunt-b20"
local initPath = here .. "/init.lua"
local f = io.open(initPath, "rb")
if f then f:close() else initPath = "tests/hunt-b20/init.lua" end
local Hunt = dofile(initPath)
os.exit(Hunt.repro({
	id = "repro_offline_member_chat_event",
	promise = "crew20.booked_paused_public_ignored",
	seed = 1266491573,
	seen = "While auto-paused (crew), Wuber listed a public chat buyer on your console (queued).",
	situation = { crew_event = "public_asked", crew_flow = "member_offline", crew_setup = "wuber_crew", opt_autoPublic = "on", opt_watchPublic = "on", role = "warlock" },
	text = "While you are auto-paused for an incomplete crew, AFK, flight or an instance, a buyer asking in public chat gets no invite, no auto-reply whisper, and no lead row.",
}))
