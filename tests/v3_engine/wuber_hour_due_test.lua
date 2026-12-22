-- tests/v3_engine/wuber_hour_due_test.lua: from 4:15 realm time a driver who has not answered yet is asked whether they join WUBER HOUR
-- today. The engine says so by an event (WUBER_HOUR_DUE, Drive/Net.lua) and names no screen; the pop-up listens (UI/Driver/Decide.lua).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local SRV = 1797783600 -- 16:20 UTC

local function clock(c, h, m)
	local srv = SRV + ((h * 60 + m) - 980) * 60
	c.env.GetGameTime = function() return h, m end
	c.env.GetServerTime = function() return srv end
end

local function driver(w, name)
	local d = T.driver(w, name or "Tick Lock", { price = 10000, dest = "Undercity" })
	T.settle(w)
	local W = d.W
	W.db.coach = true
	local ch = W.Char()
	ch.frontDoor, ch.wizard = true, true
	ch.wuberHourAuto, ch.wuberHourJoinDay, ch.wuberHourSkipDay, ch.wuberHourPopDay = false, 0, 0, 0
	W.UI.Toggle(false)
	clock(d, 16, 10)
	w:advance(6)
	return d
end

-- WUBER_HOUR_DUE as it is fired from now on: "true" or "false" each
local function heard(W)
	local out = {}
	W.Listen("WUBER_HOUR_DUE", function(due) out[#out + 1] = tostring(due) end)
	return out
end

test("v3 engine: WUBER HOUR asks by an event: from 4:15 at every tick until the driver has answered, then once more", function()
	local w = T.newWorld()
	local d = driver(w)
	local W = d.W
	local said = heard(W)
	w:advance(20)
	eq(#said, 0, "4:10: nothing to ask")
	clock(d, 16, 15)
	w:advance(20)
	ok(#said >= 3 and #said <= 5, "4:15: asked at every tick of five seconds: " .. table.concat(said, " "))
	eq(W.Driver.WuberHourPopShown(), true, "and the pop-up is there, the window shut")
	local before = #said
	W.Drive.WuberHourSkipToday()
	w:advance(20)
	eq(#said, before + 1, "answered: one more")
	eq(said[#said], "false", "which says that it is over")
	eq(W.Driver.WuberHourPopShown(), false, "the pop-up is gone")
	T.clean(w)
end)

test("v3 engine: the engine's tick calls no screen: with the pop-up's check gone it goes on, and nothing goes wrong", function()
	local w = T.newWorld()
	local d = driver(w)
	local W, calls = d.W, 0
	local real = W.Driver.CheckWuberHourPop
	W.Driver.CheckWuberHourPop = function() calls = calls + 1 end
	w:advance(20)
	eq(calls, 0, "4:10: the pop-up is not even asked")
	clock(d, 16, 15)
	w:advance(11)
	ok(calls >= 2, "4:15: it is, through its own listener (" .. calls .. ")")
	W.Driver.CheckWuberHourPop = real
	T.clean(w)
	-- no engine file knows the pop-up
	local files, root = T.H.tocFiles("Wuber")
	for _, file in ipairs(files) do
		file = file:gsub("\\", "/")
		if not file:find("^UI/") then
			local f = assert(io.open(root .. "/" .. file, "rb"))
			local text = f:read("*a")
			f:close()
			ok(not text:find("WuberHourPop[^D]"), file .. " calls the pop-up")
		end
	end
end)

-- A bug report prints the last 20 events (W.eventLog). The question comes back every five seconds for up to an hour, with other
-- events in between: it is no event a report needs, and it may not push out the ones that are.
test("v3 engine: a WUBER HOUR question that waits for an answer takes no room in the bug report's events", function()
	local w = T.newWorld()
	local d = driver(w)
	local W = d.W
	local said = heard(W)
	clock(d, 16, 25)
	W.Fire("SOMETHING_HAPPENED")
	for i = 1, 12 do
		w:advance(5)
		W.Fire(i % 2 == 0 and "THIS" or "THAT")
	end
	ok(#said >= 10, "control: asked at every tick (" .. #said .. ")")
	local kept, asked = false, 0
	for _, e in ipairs(W.eventLog) do
		if e.name == "SOMETHING_HAPPENED" then kept = true end
		if e.name == "WUBER_HOUR_DUE" then asked = asked + 1 end
	end
	eq(asked, 0, "the question is not in the list")
	eq(kept, true, "what happened a minute ago still is")
	local report = W.UI.Bug.Report("")
	eq(report:find("WUBER_HOUR_DUE", 1, true), nil, "nor in the report")
	T.clean(w)
end)

-- What the engine calls due and what the Drive tab's own card and the pop-up go by must be the same, or the pop-up would never come
local STATES = {
	{ "nothing said yet", function() end, true },
	{ "the last minute", function(d) clock(d, 17, 19) end, true },
	{ "over", function(d) clock(d, 17, 20) end, false },
	{ "before 4:15", function(d) clock(d, 16, 14) end, false },
	{ "joined today", function(d) d.W.Drive.WuberHourJoinToday() end, false },
	{ "not today", function(d) d.W.Drive.WuberHourSkipToday() end, false },
	{ "every day", function(d) d.W.Drive.WuberHourSetAuto(true) end, false },
	{ "a raid", function(d) d.W.Drive.SetMode("raid") end, false },
	{ "in another driver's crew", function(d) d.W.Char().captain = "Other Captain" end, false },
	{ "another addon drives", function(d) d.W.provider = { name = "Other" } end, false },
}
for _, s in ipairs(STATES) do
	test("v3 engine: WUBER HOUR due, engine and screen say the same: " .. s[1], function()
		local w = T.newWorld()
		local d = driver(w)
		clock(d, 16, 15)
		s[2](d)
		eq(d.W.Drive.WuberHourDue(), s[3], "the engine")
		eq(d.W.Driver.ShowWuberHourCard(), s[3], "the card on the Drive tab")
		eq(d.W.Driver.CanShowWuberHourPop(), s[3], "the pop-up")
		d.W.provider = nil
		T.clean(w)
	end)
end

test("v3 engine: WUBER HOUR is not asked of a rider, and not of somebody in a crew", function()
	local w = T.newWorld()
	local m = T.rider(w, "Pop Mage", { class = "MAGE" })
	local h = T.rider(w, "Pop Helper", { class = "ROGUE" })
	T.settle(w)
	h.W.Char().captain = "Pop Lock"
	eq(h.W.Drive.Role(), "helper", "control: a helper")
	local said, said2 = heard(m.W), heard(h.W)
	clock(m, 16, 15)
	clock(h, 16, 15)
	w:advance(20)
	eq(#said + #said2, 0, "nothing said")
	T.clean(w)
end)
