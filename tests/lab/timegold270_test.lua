-- The Lab's check of the "time is gold" lines (2.7.0): lab/WuberLab/Auto270.lua, screen a270_time_gold. It reads Wuber's
-- own place page and booking screen with the flight paths the character really has (or made-up ones, put back), a made-up
-- driver (put back) and the three rates of "My time is worth". Nothing is sent. A part this Wuber lacks is "skip".
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle, clean = T.newWorld, T.settle, T.clean

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
if not H.exists(LAB_DIR .. "/Auto270.lua") then
	test("lab timegold270: Auto270.lua not found (skipped)", function() end)
	return
end
H.ADDONS.WuberLab = LAB_DIR

local ID = "a270_time_gold"

local function setup(read)
	local w = newWorld({})
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK", level = 60, money = 100000, faction = "Horde",
		addons = { "Wuber", "WuberLab" }, allowMissing = not T.HAVE_UI, screenW = 1920, screenH = 1080 })
	settle(w)
	c.env.Screenshot = function() c.env.C_Timer.After(0.2, function() c:fire("SCREENSHOT_SUCCEEDED") end) end
	if read then
		-- this character has read Kalimdor's flight map and has Orgrimmar and Thunder Bluff
		w:openTaxiMap(c, H.realTaxi("Kalimdor", "Orgrimmar", { known = { "Thunder Bluff" } }))
		w:advance(0.5)
		w:closeTaxiMap(c)
		w:advance(2)
	end
	c.W.Booking.ON = true
	c.W.UI.Toggle(true)
	w:advance(2)
	return w, c, c.ns.WuberLab
end

local function finish(w, L, limit)
	for _ = 1, limit or 4000 do
		if not L.AutoRunning() then return end
		w:advance(1)
	end
	ok(false, "the Auto check did not end")
end

local function runIt(w, L)
	ok(L.AutoStart({ words = { ID }, exact = true }), "started")
	finish(w, L)
end

local function look(c) return (c.env.WuberLabDB.look270 or {})["Anita Lift"] or {} end

local LINES = { "time_gold_own_way", "time_gold_place_page", "time_gold_rates", "time_gold_unread", "time_gold_known", "time_gold_booking" }

local function sendsNothing(w, c)
	local n, chat = #w.addonLog, 0
	c.env.SendChatMessage = function() chat = chat + 1 end
	return function()
		eq(#w.addonLog, n, "no addon message")
		eq(chat, 0, "no chat")
	end
end

test("lab timegold270: the screen is there, before the one that leaves a ride under way", function()
	local _, _, L = setup()
	local at = {}
	for i, s in ipairs(L.AUTO_SCREENS) do at[s.id] = i end
	ok(at[ID], "screen " .. ID)
	ok(at.pay_part and at[ID] < at.pay_part, ID .. " before pay_part")
end)

test("lab timegold270: with this character's own flight paths every line is judged and passes; all put back; nothing sent", function()
	local w, c, L = setup(true)
	local W = c.W
	local db = W.db
	local rate, rateSet = db.timeValue, db.timeValueSet
	local before = {}
	for k, v in pairs(W.Char().fly.known) do before[k] = v end
	local seenBefore = {}
	for k, v in pairs(W.Char().fly.seen) do seenBefore[k] = v end
	local nothing = sendsNothing(w, c)
	local drivers = {}
	for k in pairs(W.drivers) do drivers[k] = true end
	runIt(w, L)
	local r = look(c)
	for _, name in ipairs(LINES) do
		ok(r[name], "a line: " .. name)
		eq(r[name] and r[name].status, "pass", name .. ": " .. tostring(r[name] and r[name].value))
		ok(r[name] and r[name].blocked == 0, "no blocked action: " .. name)
	end
	ok(tostring(r.time_gold_own_way.value):find("own flight paths", 1, true), "says whose paths: " .. tostring(r.time_gold_own_way.value))
	eq(db.timeValue, rate, "the rate as it was")
	eq(db.timeValueSet, rateSet, "the rate's 'set' mark as it was")
	for k in pairs(W.drivers) do ok(drivers[k], "a made-up driver left behind: " .. k) end
	for k, v in pairs(before) do eq(W.Char().fly.known[k], v, "the flight path as it was: " .. k) end
	for k in pairs(W.Char().fly.known) do ok(before[k], "a flight path that was not there: " .. k) end
	for k, v in pairs(seenBefore) do eq(W.Char().fly.seen[k], v, "the continent as read before: " .. k) end
	for k in pairs(W.Char().fly.seen) do ok(seenBefore[k], "a continent marked read that was not: " .. k) end
	eq(W.TIMEGOLD_ON, true)
	nothing()
	clean(w)
end)

test("lab timegold270: a character who has read no flight map is checked with made-up paths, put back", function()
	local w, c, L = setup(false)
	local W = c.W
	eq(W.Char().fly, nil, "no flight paths to begin with")
	local nothing = sendsNothing(w, c)
	runIt(w, L)
	local r = look(c)
	for _, name in ipairs(LINES) do
		eq(r[name] and r[name].status, "pass", name .. ": " .. tostring(r[name] and r[name].value))
	end
	ok(tostring(r.time_gold_own_way.value):find("made-up", 1, true), "says the paths were made up: " .. tostring(r.time_gold_own_way.value))
	eq(W.Char().fly, nil, "the flight paths as they were: none")
	nothing()
	clean(w)
end)

test("lab timegold270: a Wuber that flies to a path the character lacks fails the check", function()
	local w, c, L = setup(true)
	local W = c.W
	local real = W.OwnWay
	-- Undercity's path is not this Horde character's (only Orgrimmar and Thunder Bluff are)
	-- stub: the real W.OwnWay returns how the character gets there alone; the fake game cannot make it name a path the character lacks
	W.OwnWay = function(dest)
		local own = real(dest)
		if type(own) == "table" and own.state == "walk" then
			local bad = {}
			for k, v in pairs(own) do bad[k] = v end
			bad.from = "Undercity"
			return bad
		end
		return own
	end
	runIt(w, L)
	local r = look(c)
	eq(r.time_gold_own_way and r.time_gold_own_way.status, "fail", tostring(r.time_gold_own_way and r.time_gold_own_way.value))
	ok(tostring(r.time_gold_own_way.value):find("Undercity", 1, true), "names the path: " .. tostring(r.time_gold_own_way.value))
	clean(w)
end)

test("lab timegold270: a rate line that does not follow the player's rate fails the check", function()
	local w, c, L = setup(true)
	local W = c.W
	local Booking = W.Mod("UI.Rider.Booking")
	-- stub: the real RateLine says the player's own rate; here it ignores the setting, which is the fault the check must catch
	Booking.RateLine = function() return "Your time: 10g an hour to start with." end
	runIt(w, L)
	local r = look(c)
	eq(r.time_gold_rates and r.time_gold_rates.status, "fail", tostring(r.time_gold_rates and r.time_gold_rates.value))
	clean(w)
end)

test("lab timegold270: switched off in the code, or not in this Wuber: skip, nothing drawn, nothing failed", function()
	local w, c, L = setup(true)
	c.W.TIMEGOLD_ON = false
	runIt(w, L)
	local r = look(c)
	local any
	for k, e in pairs(r) do
		if k:find("^time_gold") then
			any = true
			eq(e.status, "skip", k .. ": " .. tostring(e.value))
		end
	end
	ok(any, "a line saying so")
	clean(w)
	local w2, c2, L2 = setup(true)
	c2.W.OwnWay = nil
	runIt(w2, L2)
	for k, e in pairs(look(c2)) do
		if k:find("^time_gold") then eq(e.status, "skip", k .. ": " .. tostring(e.value)) end
	end
	clean(w2)
end)
