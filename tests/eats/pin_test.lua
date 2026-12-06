-- Wuber Eats E5, the Mage pin on the buyer's tracker map (Wuber/UI/Eats/Tracker.lua over Eats.PinView of
-- Wuber/Eats/Track.lua; the panel from UI.Rider.HomeMap's new Mod.NewPanel): the pin only after the accept and only from
-- the order's Mage; hidden on cancel, delivery and timeout; half alpha after EATS.PIN_FADE (45 s) with "Last seen %s ago",
-- hidden after EATS.PIN_HIDE (3 min) with "Your Mage's position stopped arriving."; a Mage on a map the panel cannot
-- place gives "Your Mage is in %s"; the honest estimate line has no joke number; no Scale on a frame that holds text;
-- the ride screens' map panel is unchanged (tests/ui/rider/homemap_test.lua stays green).
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "eats pin"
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

test("eats pin: contract (registered, deps, header, public names)", function()
	local W, w = T.contract("UI.Eats.Tracker", "tests/eats/pin_test.lua", {
		["W.Eats.TrackerDraw"] = "function", ["W.Eats.DrawTrack"] = "function", ["W.Eats.TRACK_WORDS"] = "table",
	})
	local HM = W.Mod("UI.Rider.HomeMap")
	eq(type(HM.NewPanel), "function", "HomeMap's panel API (Mod.NewPanel)")
	eq(type(HM.UpdatePanel), "function", "HomeMap's panel API (Mod.UpdatePanel)")
	T.clean(w)
end)

test("eats pin: only after the accept, only from the order's Mage; hidden on cancel", function()
	local w, m, b = two()
	if not has(b, "PinView") then ok(false, "Eats.PinView is there") T.clean(w) return end
	local Eb = b.W.Eats
	local id = Eb.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(3)
	eq(Eb.PinView(id).state, "wait", "no pin while the order waits")
	m.W.Eats.AcceptOrder(id)
	w:advance(3)
	local v = Eb.PinView(id)
	eq(v.state, "shown", "the pin shows after the accept")
	eq(v.alpha, 1, "full alpha")
	-- a holder with the tracker drawn: the pin frame is shown
	local holder = b.env.CreateFrame("Frame", nil, b.env.UIParent)
	holder:SetSize(320, 400)
	holder:SetPoint("CENTER")
	local y = Eb.TrackerDraw(holder, 300, 0)
	ok(y > 0, "the tracker takes room in the buyer's status")
	local tr = holder.wuberEatsTracker
	ok(tr and tr.pin and H.visible(tr.pin), "the Mage pin frame shows")
	Eb.CancelOrder(id)
	w:advance(2)
	eq(Eb.PinView(id).state, "none", "no pin after the cancel")
	eq(Eb.TrackerDraw(holder, 300, 0), 0, "the tracker hides after the cancel")
	ok(not H.visible(tr.pin), "the pin frame is hidden")
	T.clean(w)
end)

test("eats pin: hidden on delivery and timeout", function()
	for _, how in ipairs({ "delivery", "timeout" }) do
		local w, m, b = two()
		if not has(b, "PinView") then ok(false, "Eats.PinView is there") T.clean(w) return end
		local id = accepted(w, m, b)
		eq(b.W.Eats.PinView(id).state, "shown", how .. ": shown")
		if how == "delivery" then m.W.Eats.MarkDelivered(id, "trade") b.W.Eats.MarkDelivered(id, "trade") else w:advance(m.W.Eats.TUNE.orderMax + 5) end
		w:advance(2)
		eq(b.W.Eats.PinView(id).state, "none", how .. ": hidden")
		T.clean(w)
	end
end)

test("eats pin: half alpha after 45 s, hidden after 3 min, each with its line", function()
	local w, m, b = two()
	if not has(b, "PinView") then ok(false, "Eats.PinView is there") T.clean(w) return end
	m.W.Eats.TUNE.trackRepeat = 100000 -- (the Mage stands still and says nothing more: its messages stop arriving)
	local id = accepted(w, m, b)
	w:advance(30)
	eq(b.W.Eats.PinView(id).state, "shown", "fresh at 30 s")
	w:advance(20)
	local v = b.W.Eats.PinView(id)
	eq(v.state, "faded", "faded after 45 s")
	eq(v.alpha, 0.5, "half alpha")
	ok(type(v.line) == "string" and v.line:find("^Last seen ") ~= nil and v.line:find(" ago$") ~= nil, "Last seen ... ago: " .. tostring(v.line))
	w:advance(140)
	v = b.W.Eats.PinView(id)
	eq(v.state, "hidden", "hidden after 3 min")
	eq(v.line, "Your Mage's position stopped arriving.", "its line")
	T.clean(w)
end)

test("eats pin: a Mage on a map the panel cannot place gives the zone line; no position gives the boat line", function()
	local w, m, b = two({ mageSpot = "Undercity" })
	if not has(b, "PinView") then ok(false, "Eats.PinView is there") T.clean(w) return end
	local id = accepted(w, m, b)
	local v = b.W.Eats.PinView(id)
	eq(v.state, "zone", "another continent: no pin")
	eq(v.line, "Your Mage is in Undercity", "the zone line (the game's zone name)")
	-- the Mage goes into an instance: the m carries no position
	w:player(MAGE).inInstance = true
	w:move(MAGE, "Durotar")
	w:advance(40)
	v = b.W.Eats.PinView(id)
	eq(v.state, "none", "no position: no pin")
	eq(v.line, "Your Mage is somewhere without a map. Probably a boat.", "the boat line")
	T.clean(w)
end)

test("eats pin: the estimate line is honest (real yards, a guess in minutes, no joke number)", function()
	local w, m, b = two()
	if not has(b, "EstimateText") then ok(false, "Eats.EstimateText is there") T.clean(w) return end
	local id = accepted(w, m, b)
	local yards = b.W.Eats.Distance(id)
	ok(type(yards) == "number" and yards > 100, "a real distance: " .. tostring(yards))
	local line = b.W.Eats.EstimateText(id) or ""
	local yd, mins = line:match("^About (%d+) yards%. About (%d+) min %(a guess%)%.$")
	ok(yd ~= nil, "the line's form: " .. line)
	eq(tonumber(yd), math.floor(yards + 0.5), "the yards are the real distance")
	ok(tonumber(mins) and tonumber(mins) >= 1, "minutes from the distance")
	ok(not line:find("Spiritually", 1, true) and not line:find("3 min", 1, true), "no joke number")
	T.clean(w)
end)

test("eats pin: no Scale on any frame that holds text (Tracker.lua and the panel API)", function()
	local src = T.readFile(T.dir .. "/../Wuber/UI/Eats/Tracker.lua") or ""
	ok(src ~= "", "Tracker.lua is there")
	ok(not src:find("SetScale", 1, true), "no SetScale in the tracker")
	ok(not src:find("Scale(", 1, true) and not src:find("ScaleTo", 1, true), "no Scale animation in the tracker")
	ok(src:find("TrackerDraw", 1, true) ~= nil, "the tracker draws (not an empty stub)")
end)
