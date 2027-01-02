-- Version 3, UI.Driver.Reach: Mod.Data for the row, the mark and the sheet, over every state the rule knows. The rule itself is
-- tested in tests/drive/reach_test.lua. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local GOOD = {
	open = true, listed = true, bstate = "open", seats = 3, price = 10000, maxGroup = 5, groupSize = 2, canInvite = true,
	age = 600, live = "WuberRideH", speaking = "WuberRideH", joinedLive = true, joinedAny = true,
	echoLive = true, echoOn = "WuberRideH", othersLive = 60,
}
local NONE = {}
local AWAY = { joinedLive = false, echoLive = false }
local function with(more)
	local f = {}
	for k, v in pairs(GOOD) do f[k] = v end
	for k, v in pairs(more) do if v == NONE then f[k] = nil else f[k] = v end end
	return f
end
local STATES = {
	{ "nolist", "bad", { listed = false, crew = true, seats = NONE } },
	{ "paused", "warn", { bstate = "paused", auto = "away" } },
	{ "full", "bad", { seats = 0 } },
	{ "busy", "warn", { bstate = "busy", parked = true } },
	{ "pause", "warn", { paused24 = true, pauseHours = 9 } },
	{ "rest", "warn", { resting = true, restLeft = 40 } },
	{ "nolive", "check", { live = NONE } },
	{ "limit", "bad", { limit = true, joinedLive = false, echoLive = false } },
	{ "refused", "check", { refused = true, pending = true, joinedLive = false, echoLive = false, othersLive = NONE } },
	{ "found", "ok", { refused = true, joinedLive = false, echoLive = false, rider = 40 } },
	{ "fight", "check", { combat = true, joinedLive = false, echoLive = false } },
	{ "pending", "check", { pending = true, joinedLive = false, echoLive = false } },
	{ "notjoined", "bad", AWAY },
	{ "echo", "bad", { echoLive = false, doubt = true } },
	{ "ok", "ok", { most = { name = "WuberRideA", place = 2 } } }, -- (since 2.9.16 the page says nothing of the name others speak on)
	{ "joining", "check", { age = 20 } },
	{ "ok", "ok", {} },
	{ "noproof", "check", { othersLive = NONE } },
}

local function driver()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, D = a.W, a.W.Driver
	local say = { facts = GOOD }
	D.ReachFacts = function() return say.facts end
	return w, W, D, W.Mod("UI.Driver.Reach"), say, a
end

test("v3 reach data: every state has its line, its level and what to do", function()
	local w, W, _, Reach, say = driver()
	W.Drive.Sorted = function() return {} end
	for _, s in ipairs(STATES) do
		say.facts = with(s[3])
		local d = Reach.Data({ view = "row" })
		eq(d and d.key, s[1], "the rule")
		eq(d.level, s[2], s[1] .. ": the level")
		ok(d.title and d.title ~= "" and d.sub, s[1] .. ": the words")
		eq(Reach.Data({ view = "mark" }), nil, s[1] .. ": nobody waits, so no mark")
		local sheet = Reach.Data({ view = "sheet" })
		eq(#sheet.rows, 6, s[1] .. ": six checks")
		local wrong = s[2] == "bad" or s[2] == "warn"
		eq(sheet.fix, wrong and d.sub or nil, s[1] .. ": what to fix only when something is wrong")
	end
	say.facts = with({ seats = 0, joinedLive = false, echoLive = false })
	local d = Reach.Data({ view = "sheet" })
	eq(d.more, "1 more", "a second problem")
	eq(d.next, "Then: Type /join WuberRideH", "and what to do about it")
	T.clean(w)
end)

test("v3 reach data: riders come first, and nothing while closed, in a raid or in a helper's window", function()
	local w, W, D, Reach, say = driver()
	W.Drive.Sorted = function() return { { name = "Dan Rider", key = "dan rider", state = "joined" } } end
	eq(Reach.Data({ view = "row" }), nil, "riders wait: no row")
	eq(Reach.Data({ view = "mark" }).level, "ok", "but the mark")
	ok(Reach.Data({ view = "sheet" }), "and the sheet")
	local role = D.Role
	D.Role = function() return "helper" end
	for _, view in ipairs({ "row", "mark", "sheet" }) do eq(Reach.Data({ view = view }), nil, "a helper: no " .. view) end
	D.Role = role
	say.facts = { open = false }
	for _, view in ipairs({ "row", "mark", "sheet" }) do eq(Reach.Data({ view = view }), nil, "closed: no " .. view) end
	T.clean(w)
end)

test("v3 reach data: a state that changes by itself is drawn within the ticker's 5 seconds", function()
	local w, W, D, _, say, a = driver()
	T.openDrive(a)
	w:advance(1)
	W.Drive.Sorted = function() return {} end
	W.Drive.IsOpen = function() return true end
	local drawn = 0
	D.Refresh = function() drawn = drawn + 1 end
	D.DrawReach(D.ui.console, 0)
	ok(D.ReachTicking(), "it ticks while Open")
	w:advance(6)
	drawn = 0
	w:advance(11)
	eq(drawn, 0, "the same state: nothing is drawn")
	say.facts = with({ seats = 0 })
	w:advance(6)
	ok(drawn > 0, "Group full: drawn again")
	D.ReachStop()
	T.clean(w)
end)
