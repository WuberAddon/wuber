-- Tests of K.BUSY_NO_LIST (rings 2.6.5): a driver whose own state is busy or paused turns a NEW list asker away like a full
-- lighthouse (her D, a K with ring names, no M, no subscription); an open driver subscribes; with the switch off it is as before.
-- Same helpers as rings_fix_protocol_test.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)

local SPOT = "Ratchet"
local SEED = tonumber(os.getenv("WUBER_LIST_SEED")) or 5

local function dname(i) return "Dr" .. string.char(96 + i) .. " Test" end

local function lighthouse(w)
	local c = R.driver(w, T.BOB, { netOnly = true, rewrite = R.onLists, spot = SPOT })
	w:splitChannel(c, "copy " .. c.player.name)
	if c.W.RINGS_ON then c.W.Mod("Net.Rings").K.MIN_VER = c.W.VERSION end
	T.settle(w)
	T.goOnline(c)
	return c, c.W.Mod("Net.RingList")
end

local function member(w, c, name, price)
	if not w:player(name) then w:addBot(name, { spot = SPOT }) end
	w:inject(name, "D~1~" .. SPOT .. "~1413~500~500~" .. price .. "~~open~1~0~~" .. c.W.VERSION, "WHISPER", c)
end

local function ask(w, c, from)
	if not w:player(from) then w:addBot(from, { spot = "Orgrimmar" }) end
	w:inject(from, c.W.Encode("Q", "1", "", "", "", "l", ""), "WHISPER", c)
end

local function countTo(w, c, kind, to, names)
	local n = 0
	for _, e in ipairs(w:messages(kind, c.player.name, "WHISPER")) do
		if e.target and e.target:lower() == to:lower() then
			local _, _, fl = c.W.Decode(e.text)
			if not names or (fl and #fl == names) then n = n + 1 end
		end
	end
	return n
end

-- the turned-away K: three ring names (K.NAMES_MAX; the ring here has four members, so another K lists all four)
local function turnedAway(w, c, to) return countTo(w, c, "K", to, 3) end

-- the driver's own state, as her beacon says it
local function setState(c, state)
	local was = c.W.DriverBeacon
	c.W.DriverBeacon = function()
		local b = was()
		if b then b.state = state end
		return b
	end
end

local function scene(state, switch)
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	for i = 1, 4 do member(w, c, dname(i), 6000 + i * 100) w:advance(1) end
	w:advance(3)
	RL.K.BUSY_NO_LIST = switch
	if state then setState(c, state) end
	ask(w, c, "Ri Newa")
	w:advance(10)
	return w, c, RL
end

for _, st in ipairs({ "busy", "paused" }) do
	test("rings c busy: a " .. st .. " driver turns a new asker away with a K, no M, no subscription", function()
		local w, c, RL = scene(st, true)
		eq(RL.subscribers(), 0, "no subscriber")
		eq(countTo(w, c, "M", "Ri Newa"), 0, "no M")
		eq(turnedAway(w, c, "Ri Newa"), 1, "a K with three names")
		T.clean(w)
	end)
end

test("rings c busy: an open driver still subscribes the new asker and sends her a list", function()
	local w, c, RL = scene(nil, true)
	eq(RL.subscribers(), 1, "subscribed")
	ok(countTo(w, c, "M", "Ri Newa") >= 1, "an M")
	eq(turnedAway(w, c, "Ri Newa"), 0, "no turned-away K")
	T.clean(w)
end)

test("rings c busy: with K.BUSY_NO_LIST off a busy driver subscribes as today", function()
	local w, c, RL = scene("busy", false)
	eq(RL.subscribers(), 1, "subscribed")
	ok(countTo(w, c, "M", "Ri Newa") >= 1, "an M")
	T.clean(w)
end)

test("rings c busy: a rider already subscribed is still served when the driver turns busy", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	for i = 1, 4 do member(w, c, dname(i), 6000 + i * 100) w:advance(1) end
	w:advance(3)
	ask(w, c, "Ri Newa")
	w:advance(10)
	eq(RL.subscribers(), 1, "subscribed while open")
	setState(c, "busy")
	w:advance(20)
	ask(w, c, "Ri Newa")
	w:advance(10)
	eq(RL.subscribers(), 1, "still subscribed after a renewal")
	eq(turnedAway(w, c, "Ri Newa"), 0, "no turned-away K")
	T.clean(w)
end)
