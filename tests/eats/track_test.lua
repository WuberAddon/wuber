-- Wuber Eats E5, positions both ways (Wuber/Eats/Track.lua), two windows: nothing before the accept; after it the buyer
-- sends w and the Mage m to the order's other party only, at most every EATS.POSITION_EVERY (15 s) and only when the
-- position changed (an unchanged one is said again at most every Eats.TUNE.trackRepeat, so the other side knows it is
-- fresh), at most EATS.POSITIONS_PER_ORDER (40) per order; they stop at once on cancel, delivery, timeout and Eats off;
-- a w or m from a third player is ignored (the game's sender, never a name in a payload); nothing about a position is
-- ever saved, also across a /reload; a nil, failing or secret position gives "Position not shared by the game here" and
-- the order still works (design U3). Loaded by tests/run.lua with its helper table T; lua tests/run.lua "eats track"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER, THIRD = T.ANA, T.BEA, T.CAL

-- the O messages of one sub-letter a player sent (field lists: f[3] the sub-letter, f[5] the order id)
local function sent(w, from, sub)
	local out = {}
	for _, e in ipairs(T.msgs(w, "O", from)) do
		local f = T.fields(e)
		if f[3] == sub then out[#out + 1] = f end
	end
	return out
end

local function has(c, name)
	local Eats = c.W.Eats
	return type(Eats) == "table" and type(Eats[name]) == "function"
end

-- a Mage delivering (40 water, 20 food) and a buyer (a Warrior) that heard it; opts.mageSpot, opts.buyerSpot, opts.prepare
local function two(opts)
	opts = opts or {}
	local w = T.newWorld()
	local m = E.mage(w, MAGE, { spot = opts.mageSpot or { mapID = 1454, x = 0.2, y = 0.8, zone = "Orgrimmar", sub = "" }, prepare = opts.magePrepare, saved = opts.mageSaved })
	local b = T.rider(w, BUYER, { class = "WARRIOR", spot = opts.buyerSpot or "Orgrimmar", prepare = opts.buyerPrepare })
	T.settle(w)
	m:setBag(5350, 40)
	m:setBag(5349, 20)
	local Em = m.W.Eats
	if type(Em) == "table" and type(Em.SignUp) == "function" then
		Em.SignUp()
		Em.SetDelivering(true)
	end
	w:advance(3)
	return w, m, b
end

-- the buyer orders, the Mage accepts: the order id (nil when that failed)
local function accepted(w, m, b)
	local id = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	if not id then return nil end
	m.W.Eats.AcceptOrder(id)
	w:advance(1)
	return id
end

-- a spot on Durotar's map (1411)
local function durotar(x, y) return { mapID = 1411, x = x, y = y, zone = "Durotar", sub = "" } end

test("eats track: contract (registered, deps, header, public names)", function()
	local W, w = T.contract("Eats.Track", "tests/eats/track_test.lua", {
		["W.Eats.TrackOf"] = "function", ["W.Eats.TrackLine"] = "function", ["W.Eats.Distance"] = "function",
		["W.Eats.EstimateText"] = "function", ["W.Eats.PinView"] = "function", ["W.Eats.TrackJoke"] = "function",
		["W.Eats.MyPos"] = "function", ["W.Eats.CAPITALS"] = "table",
	})
	eq(W.Eats.EATS.POSITION_EVERY, 15, "15 s apart")
	eq(W.Eats.EATS.POSITIONS_PER_ORDER, 40, "40 per order")
	T.clean(w)
end)

test("eats track: no w or m before the accept; both ways after it, to the other party only", function()
	local w, m, b = two()
	if not has(b, "TrackOf") then ok(false, "Eats.TrackOf is there") T.clean(w) return end
	local id = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(30)
	eq(#sent(w, BUYER, "w"), 0, "no w while the order waits")
	eq(#sent(w, MAGE, "m"), 0, "no m while the order waits")
	m.W.Eats.AcceptOrder(id)
	w:advance(3)
	local ws, ms = sent(w, BUYER, "w"), sent(w, MAGE, "m")
	eq(#ws, 1, "the buyer sent one w after the accept")
	eq(#ms, 1, "the Mage sent one m after the accept")
	eq((ws[1] or {})[5], id, "w names the order")
	eq((ws[1] or {})[6], "1454", "w carries the buyer's map")
	eq((ws[1] or {})[7], "500", "x in thousandths")
	eq((ms[1] or {})[7], "1454", "m carries the Mage's map")
	for _, e in ipairs(T.msgs(w, "O", BUYER)) do
		if T.fields(e)[3] == "w" then eq(H.key(e.target), H.key(MAGE), "w goes to the Mage only") end
	end
	local peer = (b.W.Eats.TrackOf(id) or {}).peer
	ok(peer and peer.map == 1454, "the buyer knows the Mage's map")
	local mpeer = (m.W.Eats.TrackOf(id) or {}).peer
	ok(mpeer and mpeer.map == 1454, "the Mage knows the buyer's map")
	T.clean(w)
end)

test("eats track: 15 s apart while moving, nothing new while standing still, at most 40 per order", function()
	local w, m, b = two()
	if not has(b, "TrackOf") then ok(false, "Eats.TrackOf is there") T.clean(w) return end
	local id = accepted(w, m, b)
	ok(id, "accepted")
	local base = #sent(w, MAGE, "m")
	eq(base, 1, "one m at the accept")
	-- standing still: nothing new inside the repeat time
	w:advance(20)
	eq(#sent(w, MAGE, "m"), 1, "no new m while the Mage stands still")
	-- moving every second for 60 s: one m per 15 s at most
	local y = 0.5
	for _ = 1, 60 do
		y = y + 0.001
		w:move(MAGE, durotar(0.5, y))
		w:advance(1)
	end
	local n = #sent(w, MAGE, "m")
	ok(n - 1 >= 3 and n - 1 <= 5, "3-5 m in 60 s of moving (got " .. (n - 1) .. ")")
	-- keep moving for a long time: never over 40
	for _ = 1, 900 do
		y = y + 0.0003
		w:move(MAGE, durotar(0.5, y))
		w:advance(1)
	end
	eq(#sent(w, MAGE, "m"), 40, "40 m per order at most")
	T.clean(w)
end)

-- a spot on Orgrimmar's map (1454), the buyer's own map in two()
local function orgrimmar(x, y) return { mapID = 1454, x = x, y = y, zone = "Orgrimmar", sub = "" } end

test("eats track: the 40th m is marked cap; a 12-minute trip never shows the stopped-arriving line", function()
	local w, m, b = two()
	if not has(b, "PinView") then ok(false, "Eats.PinView is there") T.clean(w) return end
	local id = accepted(w, m, b)
	ok(id, "accepted")
	local stale = b.W.Eats.TRACK_WORDS.stale
	local bad, y = nil, 0.3
	-- 12 minutes of moving (the cap of 40 at 15 s is reached at about 10), then 3 more minutes past the last m
	for s = 1, 12 * 60 do
		y = y + 0.0005
		w:move(MAGE, orgrimmar(0.2, y))
		w:advance(1)
		local v = b.W.Eats.PinView(id)
		if not bad and (v.state == "hidden" or v.line == stale) then bad = s end
	end
	local ms = sent(w, MAGE, "m")
	eq(#ms, 40, "40 m per order, the cap stays")
	eq((ms[40] or {})[10], "1", "the 40th m carries the cap flag")
	local marked = 0
	for i = 1, 39 do if ms[i] and ms[i][10] ~= nil and ms[i][10] ~= "" then marked = marked + 1 end end
	eq(marked, 0, "no earlier m carries the cap flag")
	for s = 1, 4 * 60 do
		w:advance(1)
		local v = b.W.Eats.PinView(id)
		if not bad and (v.state == "hidden" or v.line == stale) then bad = 12 * 60 + s end
	end
	eq(bad, nil, "no stopped-arriving line on a long trip (first at second " .. tostring(bad) .. ")")
	local v = b.W.Eats.PinView(id)
	eq(v.state, "faded", "the last known position stays, faded")
	ok(type(v.line) == "string" and v.line:find("^Last seen ") ~= nil, "the existing Last seen line: " .. tostring(v.line))
	eq(#sent(w, MAGE, "m"), 40, "still 40 m after the cap")
	T.clean(w)
end)

test("eats track: a real drop (no cap flag) still warns after 3 min", function()
	local w, m, b = two()
	if not has(b, "PinView") then ok(false, "Eats.PinView is there") T.clean(w) return end
	local id = accepted(w, m, b)
	ok(id, "accepted")
	local y = 0.3
	for _ = 1, 5 * 60 do
		y = y + 0.0005
		w:move(MAGE, orgrimmar(0.2, y))
		w:advance(1)
	end
	ok(#sent(w, MAGE, "m") < 40, "the cap is not reached")
	-- the Mage's messages stop (it stands still and says nothing more)
	m.W.Eats.TUNE.trackRepeat = 100000
	w:advance(b.W.Eats.EATS.PIN_HIDE + 20)
	local v = b.W.Eats.PinView(id)
	eq(v.state, "hidden", "hidden after 3 min without a position")
	eq(v.line, "Your Mage's position stopped arriving.", "the warning shows")
	T.clean(w)
end)

local function stopsOn(how)
	local w, m, b = two()
	if not has(b, "TrackOf") then ok(false, "Eats.TrackOf is there") T.clean(w) return end
	local id = accepted(w, m, b)
	ok(id, how .. ": accepted")
	w:advance(2)
	if how == "cancel" then b.W.Eats.CancelOrder(id)
	elseif how == "delivery" then m.W.Eats.MarkDelivered(id, "trade") b.W.Eats.MarkDelivered(id, "trade") -- (each side sees the trade)
	elseif how == "off" then m.W.Eats.SetOn(false)
	elseif how == "timeout" then w:advance(m.W.Eats.TUNE.orderMax + 5) end
	w:advance(2)
	local nm, nw = #sent(w, MAGE, "m"), #sent(w, BUYER, "w")
	local y = 0.5
	for _ = 1, 90 do
		y = y + 0.002
		w:move(MAGE, durotar(0.5, y))
		w:move(BUYER, { mapID = 1454, x = 0.5, y = 0.5 - (y - 0.5) / 4, zone = "Orgrimmar", sub = "" })
		w:advance(1)
	end
	eq(#sent(w, MAGE, "m"), nm, how .. ": no m after it")
	eq(#sent(w, BUYER, "w"), nw, how .. ": no w after it")
	eq(b.W.Eats.TrackOf(id), nil, how .. ": the buyer keeps no position")
	eq(m.W.Eats.TrackOf(id), nil, how .. ": the Mage keeps no position")
	T.clean(w)
end
test("eats track: stops at once on the buyer's cancel", function() stopsOn("cancel") end)
test("eats track: stops at once on delivery", function() stopsOn("delivery") end)
test("eats track: stops at once on the order's timeout", function() stopsOn("timeout") end)
test("eats track: stops at once on Eats off", function() stopsOn("off") end)

test("eats track: a w or m from a third player is ignored", function()
	local w, m, b = two()
	local c = T.rider(w, THIRD, { class = "WARRIOR", spot = "Orgrimmar" })
	T.settle(w, 3)
	if not has(b, "TrackOf") then ok(false, "Eats.TrackOf is there") T.clean(w) return end
	local id = accepted(w, m, b)
	local before = (b.W.Eats.TrackOf(id) or {}).peer or {}
	c.W.Eats.Send(BUYER, "m", { id = id, stage = "h", map = 1454, x = 500, y = 500 })
	c.W.Eats.Send(MAGE, "w", { id = id, map = 1411, x = 100, y = 100 })
	w:advance(2)
	local after = (b.W.Eats.TrackOf(id) or {}).peer or {}
	eq(after.map, before.map, "the buyer's Mage pin did not move to the third player's spot")
	eq(after.x, before.x, "x unchanged")
	local mp = (m.W.Eats.TrackOf(id) or {}).peer or {}
	eq(mp.map, 1454, "the Mage still has the buyer's own position")
	T.clean(w)
end)

-- no key in WuberDB that holds a position (a table with x and y, or a key naming a track or a pin)
local function noPosition(db, who)
	local bad = {}
	local seen = {}
	local function walk(t, path)
		if seen[t] then return end
		seen[t] = true
		if t.x ~= nil and t.y ~= nil then bad[#bad + 1] = path end
		for k, v in pairs(t) do
			local p = path .. "." .. tostring(k)
			if type(k) == "string" and (k:lower():find("track", 1, true) or k:lower():find("position", 1, true) or k == "peer" or k == "pin") then bad[#bad + 1] = p end
			if type(v) == "table" then walk(v, p) end
		end
	end
	if type(db) == "table" then walk(db, "WuberDB") end
	eq(#bad, 0, who .. ": no position saved (" .. table.concat(bad, ", ") .. ")")
end

test("eats track: no position in any saved variable after a whole order and a /reload", function()
	local w, m, b = two()
	if not has(b, "TrackOf") then ok(false, "Eats.TrackOf is there") T.clean(w) return end
	local id = accepted(w, m, b)
	for i = 1, 40 do
		w:move(MAGE, durotar(0.5, 0.5 - i * 0.005))
		w:advance(1)
	end
	noPosition(m.W.db, "the Mage (mid-order)")
	noPosition(b.W.db, "the buyer (mid-order)")
	b = w:reload(b)
	w:advance(3)
	noPosition(b.W.db, "the buyer (after the reload)")
	eq(b.W.Eats.TrackOf(id), nil, "nothing about the order came back after the reload")
	m.W.Eats.MarkDelivered(id, "trade")
	w:advance(2)
	noPosition(m.W.db, "the Mage (after the order)")
	T.clean(w)
end)

local function fallback(how)
	local w, m, b = two()
	if not has(b, "TrackOf") then ok(false, "Eats.TrackOf is there") T.clean(w) return end
	local id = accepted(w, m, b)
	if how == "nil" then b:blankMap(10000)
	elseif how == "error" then b:probeFail("C_Map.GetPlayerMapPosition", "error")
	elseif how == "secret" then b:secret("C_Map") end
	local nw = #sent(w, BUYER, "w")
	w:move(BUYER, { mapID = 1454, x = 0.4, y = 0.4, zone = "Orgrimmar", sub = "" })
	w:advance(40)
	eq(#sent(w, BUYER, "w"), nw, how .. ": no w without a plain position")
	eq(b.W.Eats.TrackLine(id), "Position not shared by the game here", how .. ": the line")
	eq(b.W.Eats.Distance(id), nil, how .. ": no distance")
	eq((b.W.Eats.Order(id) or {}).state, "accepted", how .. ": the order still works")
	if how == "error" then
		-- (the raise the test made is also met by Wuber code outside Eats, which logs it under "UI": not an Eats error)
		b:probeFail("C_Map.GetPlayerMapPosition", nil)
		ok(not tostring(b.W.lastError or ""):find("^eats"), "no Eats error: " .. tostring(b.W.lastError))
		if tostring(b.W.lastError or ""):find("probeFail", 1, true) then b.W.lastError = nil end
		local keep = {}
		for _, e in ipairs(w.errors) do if not tostring(e):find("probeFail", 1, true) then keep[#keep + 1] = e end end
		w.errors = keep
	end
	T.clean(w)
end
test("eats track: a nil position gives the fallback line, the order still works", function() fallback("nil") end)
test("eats track: a failing position call gives the fallback line", function() fallback("error") end)
test("eats track: a secret position gives the fallback line", function() fallback("secret") end)
