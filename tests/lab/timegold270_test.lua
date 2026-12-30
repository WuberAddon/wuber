-- The Lab's check of the "time is gold" lines (2.7.0): lab/WuberLab/Auto270.lua, screen a270_time_gold. It reads Wuber's
-- own place page and booking screen with the flight paths the character really has (or made-up ones, put back), a made-up
-- driver (put back) and three saved numbers of the old "My time is worth", which change nothing. Nothing is sent. A part this Wuber lacks is "skip".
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

local function setup(read, spot)
	local w = newWorld({})
	local c = w:addClient("Anita Lift", { spot = spot or "Orgrimmar", class = "WARLOCK", level = 60, money = 100000, faction = "Horde",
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

test("lab timegold270: a card that changes with what an older Wuber saved as the worth of time fails the check", function()
	local w, c, L = setup(true)
	local W = c.W
	local Booking = W.Mod("UI.Rider.Booking")
	local real = Booking.Gold
	-- stub: the real card never reads the saved number; here one line of it does, which is the fault the check must catch
	Booking.Gold = function(...)
		local model = real(...)
		if model then model.rows[#model.rows + 1] = { text = "An hour: " .. tostring(W.db.timeValue), style = "muted" } end
		return model
	end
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

-- (review of the first version: four ways the check could fail a real character that is right)

-- stub: the real W.OwnWay with the numbers the way the addon rounds them: a flight of 90 s that was timed, a ride of 60 s
-- whole minutes, in all 180 s (the ride before rounding was 119 s, so the total is more than flight + ride)
local function roundedOwnWay(W)
	local real = W.OwnWay
	-- stub: the real W.OwnWay returns the way on your own from the map; the fake game's map cannot be made to give a flight of 90 s and a ride of 119 s
	W.OwnWay = function(dest)
		local own = real(dest)
		if type(own) == "table" and own.state == "walk" then
			local o = {}
			for k, v in pairs(own) do o[k] = v end
			o.flight, o.ride, o.total, o.about = 90, 60, 180, false
			return o
		end
		return own
	end
end

test("lab timegold270: a total that is a minute more than flight plus ride, as the addon rounds it, passes", function()
	local w, c, L = setup(true)
	roundedOwnWay(c.W)
	runIt(w, L)
	local r = look(c)
	eq(r.time_gold_own_way and r.time_gold_own_way.status, "pass", tostring(r.time_gold_own_way and r.time_gold_own_way.value))
	clean(w)
end)

test("lab timegold270: a total two minutes more than flight plus ride still fails the check", function()
	local w, c, L = setup(true)
	local W = c.W
	roundedOwnWay(W)
	local rounded = W.OwnWay
	-- stub: the same numbers with the total a whole minute too high, which the real W.OwnWay never returns
	W.OwnWay = function(dest)
		local own = rounded(dest)
		if type(own) == "table" and own.state == "walk" then own.total = 240 end
		return own
	end
	runIt(w, L)
	local r = look(c)
	eq(r.time_gold_own_way and r.time_gold_own_way.status, "fail", tostring(r.time_gold_own_way and r.time_gold_own_way.value))
	clean(w)
end)

test("lab timegold270: a real driver at the place who asks more than the made-up one: the verdict is judged at the price the page uses", function()
	local w, c, L = setup(true)
	local W = c.W
	-- a stub that makes every way there 30 minutes, so the saving does not depend on the map
	local real = W.OwnWay
	-- stub: the real W.OwnWay returns the way from the map; here it is a flight of 10 min and a ride of 20 min wherever that is
	W.OwnWay = function(dest)
		local own = real(dest)
		if type(own) == "table" and own.state == "walk" then
			local o = {}
			for k, v in pairs(own) do o[k] = v end
			o.flight, o.ride, o.total, o.about = 600, 1200, 1800, false
			return o
		end
		return own
	end
	-- a real driver at every town asks 10g: at 10g an hour the half hour is worth less than that, at 100g an hour more
	local n = 0
	for _, p in ipairs(W.PLACES) do
		if type(p) == "table" and (p.kind == "town" or p.kind == "city") then
			n = n + 1
			local key = W.Key("Realdriver" .. n)
			W.drivers[key] = { key = key, name = "Realdriver" .. n, short = "Realdriver" .. n, addr = "Realdriver" .. n, dest = p.name,
				state = "open", price = 100000, heard = W.Now() }
		end
	end
	runIt(w, L)
	local r = look(c)
	for _, name in ipairs({ "time_gold_place_page", "time_gold_rates", "time_gold_booking" }) do
		ok(r[name] and r[name].status ~= "fail", name .. ": " .. tostring(r[name] and r[name].value))
	end
	eq(r.time_gold_rates and r.time_gold_rates.status, "pass", tostring(r.time_gold_rates and r.time_gold_rates.value))
	clean(w)
end)

test("lab timegold270: a limit of 1g on one-tap rides does not hide the made-up driver; the limit is put back", function()
	local w, c, L = setup(true)
	local W = c.W
	W.db.bookMaxGold = 1
	runIt(w, L)
	local r = look(c)
	for _, name in ipairs(LINES) do
		eq(r[name] and r[name].status, "pass", name .. ": " .. tostring(r[name] and r[name].value))
	end
	eq(W.db.bookMaxGold, 1, "the limit as it was")
	clean(w)
end)

test("lab timegold270: in a group the lines are skipped with the reason named, none fail", function()
	local w, c, L = setup(true)
	c.env.IsInGroup = function() return true end
	runIt(w, L)
	local r = look(c)
	for _, name in ipairs(LINES) do
		eq(r[name] and r[name].status, "skip", name .. ": " .. tostring(r[name] and r[name].value))
		ok(tostring(r[name] and r[name].value):find("group", 1, true), "names the group: " .. tostring(r[name] and r[name].value))
	end
	clean(w)
end)

test("lab timegold270: a Horde character on Eastern Kingdoms with no flight map read gets made-up paths there, not skipped lines", function()
	local w, c, L = setup(false, "Undercity")
	local W = c.W
	eq(W.Char().fly, nil, "no flight paths to begin with")
	runIt(w, L)
	local r = look(c)
	eq(r.time_gold_own_way and r.time_gold_own_way.status, "pass", tostring(r.time_gold_own_way and r.time_gold_own_way.value))
	ok(tostring(r.time_gold_own_way.value):find("made-up", 1, true), "says the paths were made up: " .. tostring(r.time_gold_own_way.value))
	eq(W.Char().fly, nil, "the flight paths as they were: none")
	clean(w)
end)
