-- Module: Eats.Track
-- Purpose: Wuber Eats (2.6.0): the positions of an accepted order, both ways. After EATS "accepted" (E3) each side sends
--   its own W.MyPosition() (map id, x and y in thousandths) to the order's other party only: the buyer w, the Mage m
--   (stage + position), at most every EATS.POSITION_EVERY while it changes (an unchanged one is said again at most every
--   Eats.TUNE.trackRepeat, so the other side knows it is fresh), at most EATS.POSITIONS_PER_ORDER per order; the last one
--   the limit allows carries cap = 1, and the other side then keeps it, faded with "Last seen %s ago", never the
--   "stopped arriving" line (a long trip is not a lost Mage). It stops at
--   once on "ended" (cancel, delivery, timeout) and EATS "off". A w or m counts only from the order's other party (the
--   sender the game reported). Never saved: everything lives in memory for the order. A nil, failing or secret position
--   sends nothing and shows "Position not shared by the game here" (design U3); the order still works. Read here for the
--   screens: the Mage pin's view (Eats.PinView: fresh, faded after EATS.PIN_FADE, hidden after EATS.PIN_HIDE, another
--   map, no position), the honest estimate line (no joke number) and the top jokes, each from a real fact only.
-- API: Eats.TrackOf, Eats.MyPos, Eats.TrackLine, Eats.Distance, Eats.EstimateText, Eats.PinView, Eats.PinTip,
--   Eats.TrackJoke, Eats.CAPITALS, Eats.TRACK_WORDS
-- Internals: WORDS, tracks, early, clock, myPos, thousandths, worldOf, yardsBetween, onMyMap, zoneName, stageFor, start,
--   sendNow, tick, heard, heardW, heardM, viewSig
-- Uses: Eats.Core, Eats.Switch, Eats.Net, Eats.Order
-- Later: UI.Eats.Tracker (the buyer's map panel, console.track)
-- Events: listens Listen EATS, login; fires EATS ("track", id: a position arrived or the pin's view changed)
-- Standalone: no
-- Test: tests/eats/track_test.lua
-- From: new in Wuber 2.6.0
--
local _, W = ...
local Eats = W.Mod("Eats.Core")
local Mod = W.Module("Eats.Track", { "Eats.Core", "Eats.Switch", "Eats.Net", "Eats.Order" })
if not Eats.ENABLED then return end
local EATS = Eats.EATS

Eats.TUNE.trackRepeat = 30  -- an unchanged position is said again at most this often (it counts toward the 40)
Eats.TUNE.trackSpeed = 7    -- yards a second for the estimate (a guess: a running pace)
Eats.TUNE.nearYards = 30    -- the arrival line within this many yards
Eats.TUNE.stillFor = 60     -- the "stopped" line after this many seconds at one reported spot
Eats.TUNE.lostFor = 120     -- the "lost courier" line after the distance grew this many seconds
Eats.TUNE.jumpSpeed = 100   -- yards a second no mount or flight reaches: faster (or another continent) is a jump
Eats.TUNE.shortcutFor = 60  -- the shortcut line shows this long after the jump

-- the capitals' map ids (the teleport joke names the zone through C_Map.GetMapInfo)
Eats.CAPITALS = { [1453] = true, [1454] = true, [1455] = true, [1456] = true, [1457] = true, [1458] = true }

local WORDS = W.LWords(function() return {
	noPos = W.L["Position not shared by the game here"], -- drawn by a T.Para line (wraps; the card or console grows)
	stale = W.L["Your Mage's position stopped arriving."], -- drawn by the tracker's T.Para line (wraps; the card grows)
	boat = W.L["Your Mage is somewhere without a map. Probably a boat."], -- drawn by the tracker's T.Para line (wraps)
	tip = W.L["This is really where your Mage is. We checked."], -- drawn in the pin's tip card (T.TipShow wraps)
	stopped = W.L["Your Mage has stopped. Probably drinking their own stock."], -- drawn by the tracker's T.Para joke line (wraps)
	lost = W.L["Your courier is exploring new business opportunities."], -- drawn by the tracker's T.Para joke line (wraps)
	nearby = W.L["Your Mage is nearby. Try to look like the one who ordered water."], -- drawn by the tracker's T.Para joke line (wraps)
} end)
Eats.TRACK_WORDS = WORDS

local tracks = {} -- order id -> { id, role, other (name), otherKey, sent, lastAt, lastKey, peer, ... } (memory only)
local early = {}  -- order id -> an m heard just before this client saw the accept (one, memory only)

local function clock() return W.Num(GetTime and GetTime()) or 0 end

-- this client's own map id, x, y (0..1), or nil: a nil, failing or secret answer is no position (design U3, U12)
local function myPos()
	local ok, map, x, y = pcall(W.MyPosition)
	if not ok then return nil end
	map, x, y = W.Plain(map), W.Plain(x), W.Plain(y)
	if type(map) ~= "number" or type(x) ~= "number" or type(y) ~= "number" then return nil end
	if map < 1 or map > 99999 or x < 0 or x > 1 or y < 0 or y > 1 or (x == 0 and y == 0) then return nil end
	return math.floor(map), x, y
end
Eats.MyPos = myPos

local function thousandths(v) return math.max(0, math.min(1000, math.floor(v * 1000 + 0.5))) end

-- a map point in world yards: continent, wx, wy (nil when the game cannot say)
local function worldOf(map, x, y)
	if not (map and x and y) then return nil end
	local ok, c, wx, wy = pcall(W.WorldPos, map, x, y)
	if not ok or not (c and wx and wy) then return nil end
	return c, wx, wy
end

-- straight yards between two map points, nil on different continents or when unknown
local function yardsBetween(am, ax, ay, bm, bx, by)
	local ca, xa, ya = worldOf(am, ax, ay)
	local cb, xb, yb = worldOf(bm, bx, by)
	if not (ca and cb) or ca ~= cb then return nil end
	return math.sqrt((xa - xb) ^ 2 + (ya - yb) ^ 2)
end

local scratchVec = nil
-- a point of another map on this client's map (0..1 both ways), else nil
local function onMyMap(map, x, y, mine)
	if not (map and mine) then return nil end
	if map == mine then return x, y end
	local c, wx, wy = worldOf(map, x, y)
	local cm = rawget(_G, "C_Map")
	if not c or type(cm) ~= "table" or type(cm.GetMapPosFromWorldPos) ~= "function" or type(CreateVector2D) ~= "function" then return nil end
	if scratchVec and type(scratchVec.SetXY) == "function" then
		scratchVec:SetXY(wx, wy)
	else
		scratchVec = CreateVector2D(wx, wy)
	end
	local ok, a, b = pcall(cm.GetMapPosFromWorldPos, c, scratchVec, mine)
	local pos = type(b) == "table" and b or a
	if not ok or type(pos) ~= "table" or type(pos.GetXY) ~= "function" then return nil end
	local okXY, px, py = pcall(pos.GetXY, pos)
	px, py = okXY and W.Num(px) or nil, okXY and W.Num(py) or nil
	if not (px and py) or px < 0 or px > 1 or py < 0 or py > 1 then return nil end
	return px, py
end

local function zoneName(map)
	local fn = W.Mod("Eats.Order").zoneName
	return type(fn) == "function" and fn(map) or nil
end

-- the Mage's stage from the real distance to the buyer: h here, n near, r on the road (a: the accept, the first one)
local function stageFor(t, map, x, y)
	if t.sent == 0 then return "a" end
	local p = t.peer
	local yd = p and p.map and map and yardsBetween(map, x, y, p.map, p.x, p.y)
	if not yd then return "r" end
	if yd <= Eats.TUNE.nearYards then return "h" end
	if yd <= 100 then return "n" end
	return "r"
end

-- one position to the other party, when it is due (EATS.POSITION_EVERY) and changed (or due again: trackRepeat)
local function sendNow(t)
	if t.sent >= EATS.POSITIONS_PER_ORDER then return end
	local now = clock()
	if t.lastAt and now - t.lastAt < EATS.POSITION_EVERY then return end
	local map, x, y = myPos()
	t.noPos = map == nil
	local tx, ty = map and thousandths(x), map and thousandths(y)
	local key = map and (map .. ":" .. tx .. ":" .. ty) or "none"
	if key == t.lastKey and (key == "none" or (t.lastAt and now - t.lastAt < Eats.TUNE.trackRepeat)) then return end
	local sent
	local cap = t.sent + 1 >= EATS.POSITIONS_PER_ORDER and 1 or nil -- (the last one allowed says so)
	if t.role == "buyer" then
		if not map then return end -- (no position: the buyer sends nothing; the Mage finds the buyer by name and zone)
		sent = Eats.Send(t.other, "w", { id = t.id, map = map, x = tx, y = ty, cap = cap })
	else
		sent = Eats.Send(t.other, "m", { id = t.id, stage = stageFor(t, map, x, y), map = map, x = tx, y = ty, cap = cap })
	end
	if sent then
		t.sent, t.lastAt, t.lastKey = t.sent + 1, now, key
	end
end

-- what arrived from the other party (buyer: the Mage's m; Mage: the buyer's w); the joke facts are kept for the buyer
local function heard(t, map, x, y, stage, cap)
	local now = clock()
	local prev = t.peer
	local p = { map = map, x = x and x / 1000 or nil, y = y and y / 1000 or nil, at = now, stage = stage, cap = cap == 1 }
	p.key = map and (map .. ":" .. tostring(x) .. ":" .. tostring(y)) or "none"
	t.heardN = (t.heardN or 0) + 1
	if t.role == "buyer" and p.map then
		-- stopped: the same reported spot since stillSince
		if not (prev and prev.key == p.key) then t.stillSince = now end
		-- a jump into a capital: another continent, or faster than any mount since the last one
		if prev and prev.map and prev.map ~= p.map and Eats.CAPITALS[p.map] then
			local yd = yardsBetween(prev.map, prev.x, prev.y, p.map, p.x, p.y)
			local dt = math.max(1, now - prev.at)
			if not yd or yd / dt > Eats.TUNE.jumpSpeed then t.jump = { map = p.map, at = now } end
		end
		-- lost: the real distance grew at every message since growSince
		local m, mx, my = myPos()
		local yd = m and yardsBetween(m, mx, my, p.map, p.x, p.y) or nil
		if yd and t.lastYards and yd > t.lastYards + 1 then
			t.growSince = t.growSince or (prev and prev.at) or now
		else
			t.growSince = nil
		end
		t.lastYards = yd
	elseif t.role == "buyer" then
		t.stillSince, t.growSince, t.lastYards = nil, nil, nil
	end
	t.peer = p
	W.Fire("EATS", "track", t.id)
end

local function start(id)
	local o = Eats.Order(id)
	if not (o and o.state == "accepted") or tracks[id] then return end
	local buyer = o.role == "buyer"
	local t = { id = id, role = o.role, other = buyer and o.mageName or o.buyerName, otherKey = buyer and o.mage or o.buyer,
		mageName = o.mageName, sent = 0 }
	tracks[id] = t
	local e = early[id]
	early[id] = nil
	if e and e.key == t.otherKey then heard(t, e.map, e.x, e.y, e.stage, e.cap) end
	sendNow(t)
end

local function heardW(msg, sender)
	local t = tracks[msg.id]
	if not (t and t.role == "mage" and sender.key == t.otherKey) then return end
	heard(t, msg.map, msg.x, msg.y, nil, msg.cap)
end

local function heardM(msg, sender)
	local t = tracks[msg.id]
	if not t then
		-- (an m may come just before this client saw the accept: kept, one per order, for the order's own Mage only)
		local o = Eats.Order(msg.id)
		if o and o.role == "buyer" and o.state == "waiting" and o.mage == sender.key then
			early[msg.id] = { key = sender.key, map = msg.map, x = msg.x, y = msg.y, stage = msg.stage, cap = msg.cap }
		end
		return
	end
	if not (t.role == "buyer" and sender.key == t.otherKey) then return end
	heard(t, msg.map, msg.x, msg.y, msg.stage, msg.cap)
end
Eats.On("w", heardW)
Eats.On("m", heardM)
Mod.heardW, Mod.heardM = heardW, heardM

-- Eats.TrackOf(id) -> a copy of what this client knows for an accepted order, or nil (none, or ended):
-- { role, sent, heard, peer = { map, x, y (0..1), age, stage, cap (the last one the limit allows) } or nil,
--   noPos (this client's position is not readable) }
function Eats.TrackOf(id)
	local t = tracks[W.Plain(id) or ""]
	if not t then return nil end
	local p = t.peer
	return { role = t.role, sent = t.sent, heard = t.heardN or 0, noPos = t.noPos == true,
		peer = p and { map = p.map, x = p.x, y = p.y, age = math.max(0, clock() - p.at), stage = p.stage, cap = p.cap } or nil }
end

-- Eats.TrackLine(id) -> "Position not shared by the game here" while this client's own position is not readable, else nil
function Eats.TrackLine(id)
	local t = tracks[W.Plain(id) or ""]
	if not t then return nil end
	if myPos() == nil then return WORDS.noPos end
	return nil
end

-- Eats.Distance(id) -> straight yards between the two real positions, or nil
function Eats.Distance(id)
	local t = tracks[W.Plain(id) or ""]
	local p = t and t.peer
	if not (p and p.map) then return nil end
	local m, x, y = myPos()
	if not m then return nil end
	return yardsBetween(m, x, y, p.map, p.x, p.y)
end

-- Eats.EstimateText(id) -> "About %d yards. About %d min (a guess)." from the real distance (no joke number), or nil
function Eats.EstimateText(id)
	local yd = Eats.Distance(id)
	if not yd then return nil end
	local mins = math.max(1, math.ceil(yd / Eats.TUNE.trackSpeed / 60))
	return W.Lf("About %d yards. About %d min (a guess).", math.floor(yd + 0.5), mins) -- drawn by a T.Para line (wraps; the card or console grows)
end

local function ago(s)
	s = math.max(0, math.floor(s))
	if s < 60 then return W.Lf("%d sec", s) end
	return W.Lf("%d min", math.floor(s / 60 + 0.5))
end

-- Eats.PinView(id) -> how the other party's pin shows now: { state, alpha, x, y (on this client's map), map, line }.
-- state: "wait" (the order waits for the Mage), "none" (no order, or no position), "shown", "faded" (half alpha,
-- "Last seen %s ago"), "hidden" ("Your Mage's position stopped arriving."; never after a cap position: that one stays
-- faded), "zone" (on a map the panel cannot place: "Your Mage is in %s"). The lines are the buyer's; the Mage's console reads the state and the place only.
function Eats.PinView(id)
	id = W.Plain(id) or ""
	local t = tracks[id]
	if not t then
		local o = Eats.Order(id)
		if o and o.role == "buyer" and o.state == "waiting" then return { state = "wait" } end
		return { state = "none" }
	end
	local p = t.peer
	if not p then return { state = "wait" } end
	local buyer = t.role == "buyer"
	local age = clock() - p.at
	if age > EATS.PIN_HIDE and not p.cap then return { state = "hidden", line = buyer and WORDS.stale or nil } end
	if not p.map then return { state = "none", line = buyer and WORDS.boat or nil } end
	local mine = myPos()
	local x, y = onMyMap(p.map, p.x, p.y, mine)
	if not x then
		local zone = zoneName(p.map)
		return { state = "zone", zone = zone, line = buyer and (zone and W.Lf("Your Mage is in %s", zone) or WORDS.boat) or nil } -- drawn by the tracker's T.Para line (wraps)
	end
	local v = { state = "shown", alpha = 1, x = x, y = y, map = mine }
	if age > EATS.PIN_FADE then
		v.state, v.alpha = "faded", 0.5
		v.line = buyer and W.Lf("Last seen %s ago", ago(age)) or nil -- drawn by the tracker's T.Para line (wraps)
	end
	return v
end

-- Eats.PinTip(id) -> the Mage pin's tip: "Your Mage: <name>", then the honest joke; nil for no order
function Eats.PinTip(id)
	local t = tracks[W.Plain(id) or ""]
	if not (t and t.role == "buyer") then return nil end
	return W.Lf("Your Mage: %s", W.ShowName(tostring(t.mageName or "?"), "mage", "as")), WORDS.tip -- drawn in the pin's tip card (T.TipShow wraps)
end

-- Eats.TrackJoke(id) -> kind, line of the joke a real fact allows now (the buyer's), else nil. Best first: "nearby"
-- (within Eats.TUNE.nearYards), "shortcut" (a jump into a capital), "lost" (the distance grew for lostFor),
-- "stopped" (the same reported spot for stillFor). Each changes no number and asks nothing of the buyer.
function Eats.TrackJoke(id, yd)
	local t = tracks[W.Plain(id) or ""]
	local p = t and t.peer
	if not (t and t.role == "buyer" and p and p.map) then return nil end
	local now = clock()
	if now - p.at > EATS.PIN_FADE then return nil end -- (only on a fresh position)
	if yd == nil then yd = Eats.Distance(id) end
	if yd and yd <= Eats.TUNE.nearYards then return "nearby", WORDS.nearby end
	local j = t.jump
	if j and j.map == p.map and now - j.at <= Eats.TUNE.shortcutFor then
		local zone = zoneName(j.map)
		if zone then return "shortcut", W.Lf("Your Mage took a shortcut through %s.", zone) end -- drawn by the tracker's T.Para joke line (wraps)
	end
	if t.growSince and now - t.growSince >= Eats.TUNE.lostFor then return "lost", WORDS.lost end
	if t.stillSince and now - t.stillSince >= Eats.TUNE.stillFor then return "stopped", WORDS.stopped end
	return nil
end

-- the pin's view and joke as one string: a change fires EATS "track" so the screens redraw (the fade needs no message)
local function viewSig(id)
	local v = Eats.PinView(id)
	local yd = Eats.Distance(id)
	local k = Eats.TrackJoke(id, yd)
	return tostring(v.state) .. "|" .. tostring(v.line) .. "|" .. tostring(k) .. "|" .. tostring(Eats.TrackLine(id))
end

-- once a second: each live order's position when it is due; an order that is no longer accepted is dropped
local function tick()
	local now = clock()
	for id, t in pairs(tracks) do
		local o = Eats.Order(id)
		if not (o and o.state == "accepted") then
			tracks[id] = nil
		else
			sendNow(t)
			local p = t.peer
			local age = p and (now - p.at) or nil
			local faded = age ~= nil and age > EATS.PIN_FADE
			local hidden = age ~= nil and age > EATS.PIN_HIDE and not p.cap
			local m, mx, my = myPos()
			local jokeKey = 0
			if t.role == "buyer" and p and p.map and not faded then
				if t.jump and t.jump.map == p.map and now - t.jump.at <= Eats.TUNE.shortcutFor then jokeKey = jokeKey + 1 end
				if t.growSince and now - t.growSince >= Eats.TUNE.lostFor then jokeKey = jokeKey + 2 end
				if t.stillSince and now - t.stillSince >= Eats.TUNE.stillFor then jokeKey = jokeKey + 4 end
			end
			if t.sig == nil or faded or p ~= t.sigPeer or hidden ~= t.sigHidden
				or m ~= t.sigMap or mx ~= t.sigX or my ~= t.sigY or jokeKey ~= t.sigJoke then
				t.sigPeer, t.sigHidden, t.sigMap, t.sigX, t.sigY, t.sigJoke = p, hidden, m, mx, my, jokeKey
				local sig = viewSig(id)
				if sig ~= t.sig then
					t.sig = sig
					W.Fire("EATS", "track", id)
				end
			end
		end
	end
end
Mod.tick = tick

W.Listen("EATS", function(what, id)
	if what == "accepted" then
		Eats.Safe("track-start", start, id)
	elseif what == "ended" or what == "delivered" then
		if id then tracks[id], early[id] = nil, nil end
	elseif what == "off" then
		-- (Eats is off now: everything goes at once; nothing to run under Eats.Safe)
		tracks, early = {}, {}
	end
end)

W.OnLogin(function() W.Every(1, function() Eats.Safe("track", tick) end) end)
