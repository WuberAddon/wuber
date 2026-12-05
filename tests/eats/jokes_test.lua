-- Wuber Eats E5, the top six jokes (approved, E6 A), each from a real fact only and never from a made-up value: the
-- promotion toasts (titles_test.lua), the pin tooltip's second line, the Mage standing still for 60 s, a jump into a
-- capital (a teleport), the distance growing for 2 minutes, and arriving within about 30 yards. None changes a number;
-- none asks the buyer to move. Loaded by tests/run.lua with its helper table T; lua tests/run.lua "eats jokes"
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

local LINES = {
	stopped = "Your Mage has stopped. Probably drinking their own stock.",
	lost = "Your courier is exploring new business opportunities.",
	nearby = "Your Mage is nearby. Try to look like the one who ordered water.",
	tip = "This is really where your Mage is. We checked.",
}

local function joke(b, id)
	local Eb = b.W.Eats
	if type(Eb.TrackJoke) ~= "function" then return nil end
	return Eb.TrackJoke(id)
end

test("eats jokes: the pin tooltip names the Mage, then the honest joke", function()
	local w, m, b = two()
	if not has(b, "PinTip") then ok(false, "Eats.PinTip is there") T.clean(w) return end
	local id = accepted(w, m, b)
	local first, second = b.W.Eats.PinTip(id)
	eq(first, "Your Mage: " .. MAGE, "the first line")
	eq(second, LINES.tip, "the second line")
	T.clean(w)
end)

test("eats jokes: arrival within about 30 yards, from the real distance only", function()
	local w, m, b = two()
	if not has(b, "TrackJoke") then ok(false, "Eats.TrackJoke is there") T.clean(w) return end
	local id = accepted(w, m, b)
	ok(joke(b, id) ~= "nearby", "far away: no arrival line")
	-- a third player claims to be right here: not the order's Mage, no arrival
	local c = T.rider(w, THIRD, { class = "WARRIOR", spot = "Orgrimmar" })
	T.settle(w, 3)
	c.W.Eats.Send(BUYER, "m", { id = id, stage = "h", map = 1454, x = 500, y = 500 })
	w:advance(2)
	ok(select(1, joke(b, id)) ~= "nearby", "a made-up position from someone else: no arrival line")
	w:move(MAGE, { mapID = 1454, x = 0.501, y = 0.5, zone = "Orgrimmar", sub = "" })
	w:advance(16)
	local kind, text = joke(b, id)
	eq(kind, "nearby", "the Mage is within 30 yards")
	eq(text, LINES.nearby, "the arrival line")
	T.clean(w)
end)

test("eats jokes: the Mage standing still for 60 s (the reported position did not change)", function()
	local w, m, b = two()
	if not has(b, "TrackJoke") then ok(false, "Eats.TrackJoke is there") T.clean(w) return end
	local id = accepted(w, m, b)
	w:advance(45)
	ok(joke(b, id) ~= "stopped", "45 s still: not yet")
	w:advance(20)
	local kind, text = joke(b, id)
	eq(kind, "stopped", "60 s at the same reported spot")
	eq(text, LINES.stopped, "the line")
	-- moving again ends it
	w:move(MAGE, durotar(0.5, 0.45))
	w:advance(16)
	ok(joke(b, id) ~= "stopped", "moving again: gone")
	T.clean(w)
end)

test("eats jokes: a jump into a capital names it; a walk or a jump elsewhere does not", function()
	local w, m, b = two()
	if not has(b, "TrackJoke") then ok(false, "Eats.TrackJoke is there") T.clean(w) return end
	local id = accepted(w, m, b)
	-- a far jump, but not into a capital: no line
	w:move(MAGE, "Barrens")
	w:advance(16)
	ok(joke(b, id) ~= "shortcut", "a jump to the Barrens is no shortcut line")
	w:move(MAGE, "Undercity")
	w:advance(16)
	local kind, text = joke(b, id)
	eq(kind, "shortcut", "a jump into a capital")
	eq(text, "Your Mage took a shortcut through Undercity.", "the zone name from the game")
	T.clean(w)
	-- walking into a capital from next door is no teleport
	w, m, b = two({ mageSpot = { mapID = 1411, x = 0.42, y = 0.10, zone = "Durotar", sub = "" } })
	id = accepted(w, m, b)
	w:move(MAGE, { mapID = 1454, x = 0.5, y = 0.95, zone = "Orgrimmar", sub = "" })
	w:advance(16)
	ok(joke(b, id) ~= "shortcut", "walking in through the gate: no shortcut line")
	T.clean(w)
end)

test("eats jokes: the distance growing for 2 minutes, never sooner", function()
	local w, m, b = two()
	if not has(b, "TrackJoke") then ok(false, "Eats.TrackJoke is there") T.clean(w) return end
	local id = accepted(w, m, b)
	local y = 0.5
	for i = 1, 100 do
		y = y + 0.0015
		w:move(MAGE, durotar(0.5, y))
		w:advance(1)
	end
	ok(joke(b, id) ~= "lost", "100 s of growing: not yet")
	for i = 1, 40 do
		y = y + 0.0015
		w:move(MAGE, durotar(0.5, y))
		w:advance(1)
	end
	local kind, text = joke(b, id)
	eq(kind, "lost", "2 minutes of growing distance")
	eq(text, LINES.lost, "the line")
	-- coming back ends it
	for i = 1, 20 do
		y = y - 0.004
		w:move(MAGE, durotar(0.5, y))
		w:advance(1)
	end
	ok(joke(b, id) ~= "lost", "closer again: gone")
	T.clean(w)
end)

test("eats jokes: no line asks the buyer to move; none carries a number of its own", function()
	local w = T.newWorld()
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	T.settle(w)
	local words = b.W.Eats and b.W.Eats.TRACK_WORDS
	ok(type(words) == "table", "the tracker's words are listed")
	for k, v in pairs(words or {}) do
		local low = tostring(v):lower()
		ok(not low:find("come to") and not low:find("go to") and not low:find("meet") and not low:find("walk"), k .. ": never asks the buyer to move")
	end
	for _, line in pairs(LINES) do ok(not line:find("%d"), "no number in: " .. line) end
	T.clean(w)
end)
