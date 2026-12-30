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
--   (2.9.2) Finding each other: the Mage's Wuber invites the buyer once on Accept (W.Invite through W.Try "invite", the
--   only invite in Eats), the buyer's Wuber accepts only its own order's Mage and leaves after the order, live party unit
--   position when grouped (fresher than 15 s w, zero wire change), and the Mage's buyer line (zone, place, compass and
--   yards) in PinView and FindLines when the pin cannot be placed (see the section at the end).
-- API: Eats.TrackOf, Eats.MyPos, Eats.TrackLine, Eats.Distance, Eats.EstimateText, Eats.PinView, Eats.PinTip,
--   Eats.TrackJoke, Eats.CAPITALS, Eats.TRACK_WORDS, Eats.InviteOn, Eats.SetInviteOn, Eats.InviteBlock, Eats.InviteBuyer,
--   Eats.Invited, Eats.InvitedForOrder, Eats.Joined, Eats.IsOrderMage, Eats.FindLines
-- Internals: WORDS, PARTY_UNITS, tracks, early, clock, isRaidNow, myPos, partyPos, peerCoords, thousandths, worldOf,
--   yardsBetween, onMapRaw, onMyMap, zoneName, stageFor, currentScrollWire, start, sendNow, scrollChangedCheck, tick, heard, heardW, heardM, viewSig, arrival, invited,
--   preGrouped, joined, origGroups, dirText, plainCall, inInstanceOrBG, groupRoom, inviteOnAccept, liveOrderOf,
--   noteOrigGroup, inviteHeard, leave, leaveLater, headingFor, findLinesFor, rosterChanged
-- Uses: Eats.Core, Eats.Switch, Eats.Net, Eats.Order
-- Later: UI.Eats.Tracker (the buyer's map panel, console.track)
-- Events: listens Listen EATS, login, On PARTY_INVITE_REQUEST, On GROUP_ROSTER_UPDATE, On PLAYER_UPDATE_RESTING, On PLAYER_CONTROL_GAINED, On PLAYER_CONTROL_LOST; fires EATS ("track", id: a position arrived, the pin's view
--   changed, an invite went out or was accepted; "order": the invite setting changed; "resting": this player went to an inn or left it)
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
local PARTY_UNITS = { "party1", "party2", "party3", "party4" }

local function clock() return W.Num(GetTime and GetTime()) or 0 end

-- fail-safe raid check: returns true on pcall error or WoW 1.60.1 secret value
local function isRaidNow()
	local fn = rawget(_G, "IsInRaid")
	if type(fn) ~= "function" then return false end
	local ok, v = pcall(fn)
	if not ok then return true end
	if v ~= nil and W.Plain(v) == nil then return true end
	return W.Plain(v) == true
end

-- live map position of a party member (party1..party4) by key (nil when not grouped, in a raid, or unreadable/secret); allocates nothing
local function partyPos(key)
	if not (key and W.InGroup()) or isRaidNow() then return nil end
	local cm = rawget(_G, "C_Map")
	if type(cm) ~= "table" or type(cm.GetBestMapForUnit) ~= "function" or type(cm.GetPlayerMapPosition) ~= "function" then return nil end
	for i = 1, #PARTY_UNITS do
		local u = PARTY_UNITS[i]
		local name = W.UnitName(u)
		if name and W.Key(name) == key then
			local okM, map = pcall(cm.GetBestMapForUnit, u)
			map = okM and W.Plain(map) or nil
			if type(map) ~= "number" or map < 1 or map > 99999 then return nil end
			map = math.floor(map)
			local okP, pos = pcall(cm.GetPlayerMapPosition, map, u)
			pos = okP and W.Plain(pos) or nil
			if (type(pos) ~= "table" and type(pos) ~= "userdata") or type(pos.GetXY) ~= "function" then return nil end
			local okXY, x, y = pcall(pos.GetXY, pos)
			x, y = okXY and W.Plain(x) or nil, okXY and W.Plain(y) or nil
			if type(x) ~= "number" or type(y) ~= "number" or x < 0 or x > 1 or y < 0 or y > 1 or (x == 0 and y == 0) then return nil end
			return map, x, y
		end
	end
	return nil
end

-- the peer's best known coordinates as scalars (map, x, y, at, cap, stage, live): for the Mage, live party unit position when
-- grouped and fresher than w (after a real w proved the game shares the buyer's position; zero wire change), else the last w;
-- for the buyer, always the Mage's m
local function peerCoords(t)
	if not t then return nil end
	local p = t.peer
	if t.role == "mage" and p and p.map then
		local pm, px, py = partyPos(t.otherKey)
		if pm then
			return pm, px, py, clock(), p.cap == true, p.stage, true
		end
	end
	if not p then return nil end
	return p.map, p.x, p.y, p.at, p.cap == true, p.stage, false
end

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
-- a point of another map on this client's map, in that map's 0..1 units but not limited to the map (a point off the map
-- gives values under 0 or over 1), else nil
local function onMapRaw(map, x, y, mine)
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
	if not (px and py) then return nil end
	return px, py
end

-- a point of another map on this client's map (0..1 both ways), else nil
local function onMyMap(map, x, y, mine)
	local px, py = onMapRaw(map, x, y, mine)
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
	local pm, px, py = peerCoords(t)
	local yd = pm and map and yardsBetween(map, x, y, pm, px, py)
	if not yd then return "r" end
	if yd <= Eats.TUNE.nearYards then return "h" end
	if yd <= 100 then return "n" end
	return "r"
end

local function currentScrollWire()
	if type(Eats.ScrollState) == "function" then
		local wire = Eats.ScrollState()
		return wire
	end
	if type(Eats.HasScrollReady) == "function" and Eats.HasScrollReady() == true then return 1 end
	if type(Eats.HasScrollAfterLanding) == "function" and Eats.HasScrollAfterLanding() == true then return 2 end
	return 0
end

-- one position to the other party, when it is due (EATS.POSITION_EVERY) and changed (or due again: trackRepeat);
-- force=true (Mage scroll/flight state change) bypasses POSITION_EVERY while still respecting POSITIONS_PER_ORDER
local function sendNow(t, force)
	local scrollVal = t.role == "mage" and currentScrollWire() or nil
	if t.role == "mage" and type(Eats.SetMageScroll) == "function" then Eats.SetMageScroll(t.id, scrollVal) end
	if t.sent >= EATS.POSITIONS_PER_ORDER then return end
	local now = clock()
	if not force and t.lastAt and now - t.lastAt < EATS.POSITION_EVERY then return end
	local map, x, y = myPos()
	t.noPos = map == nil
	local tx, ty = map and thousandths(x), map and thousandths(y)
	local rest = t.role == "buyer" and ((type(Eats.IsResting) == "function" and Eats.IsResting()) and 1 or 0) or nil
	local key
	if map then
		key = map .. ":" .. tx .. ":" .. ty .. (rest ~= nil and (":" .. rest) or "") .. (scrollVal ~= nil and (":" .. scrollVal) or "")
	else
		key = "none" .. (scrollVal ~= nil and (":" .. scrollVal) or "")
	end
	if not force and key == t.lastKey and (map == nil or (t.lastAt and now - t.lastAt < Eats.TUNE.trackRepeat)) then return end
	local sent
	local cap = t.sent + 1 >= EATS.POSITIONS_PER_ORDER and 1 or nil -- (the last one allowed says so)
	if t.role == "buyer" then
		if not map then return end -- (no position: the buyer sends nothing; the Mage finds the buyer by name and zone)
		sent = Eats.Send(t.other, "w", { id = t.id, map = map, x = tx, y = ty, cap = cap, rest = rest })
	else
		sent = Eats.Send(t.other, "m", { id = t.id, stage = stageFor(t, map, x, y), map = map, x = tx, y = ty, cap = cap, scroll = scrollVal })
	end
	if sent then
		t.sent, t.lastAt, t.lastKey, t.lastScroll = t.sent + 1, now, key, scrollVal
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

local ensureControlGained
local function start(id)
	local o = Eats.Order(id)
	if not (o and o.state == "accepted") or tracks[id] then return end
	local buyer = o.role == "buyer"
	local t = { id = id, role = o.role, other = buyer and o.mageName or o.buyerName, otherKey = buyer and o.mage or o.buyer,
		mageName = o.mageName, sent = 0 }
	tracks[id] = t
	if o.role == "mage" and currentScrollWire() == 2 then ensureControlGained() end
	local e = early[id]
	early[id] = nil
	if e and e.key == t.otherKey then
		if e.scroll ~= nil and type(Eats.SetMageScroll) == "function" then Eats.SetMageScroll(id, e.scroll) end
		heard(t, e.map, e.x, e.y, e.stage, e.cap)
	end
	sendNow(t)
end

local function heardW(msg, sender)
	local t = tracks[msg.id]
	if not (t and t.role == "mage" and sender.key == t.otherKey) then return end
	if msg.rest ~= nil and type(Eats.SetBuyerResting) == "function" then Eats.SetBuyerResting(msg.id, msg.rest) end
	heard(t, msg.map, msg.x, msg.y, nil, msg.cap)
end

local function heardM(msg, sender)
	local t = tracks[msg.id]
	if not t then
		-- (an m may come just before this client saw the accept: kept, one per order, for the order's own Mage only)
		local o = Eats.Order(msg.id)
		if o and o.role == "buyer" and o.state == "waiting" and o.mage == sender.key then
			early[msg.id] = { key = sender.key, map = msg.map, x = msg.x, y = msg.y, stage = msg.stage, cap = msg.cap, scroll = msg.scroll }
		end
		return
	end
	if not (t.role == "buyer" and sender.key == t.otherKey) then return end
	if msg.scroll ~= nil and type(Eats.SetMageScroll) == "function" then Eats.SetMageScroll(msg.id, msg.scroll) end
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
	local pm, px, py, pat, pcap, pstage = peerCoords(t)
	return { role = t.role, sent = t.sent, heard = t.heardN or 0, noPos = t.noPos == true,
		peer = pat and { map = pm, x = px, y = py, age = math.max(0, clock() - pat), stage = pstage, cap = pcap } or nil }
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
	local pm, px, py = peerCoords(t)
	if not pm then return nil end
	local m, x, y = myPos()
	if not m then return nil end
	return yardsBetween(m, x, y, pm, px, py)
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

local findLinesFor -- defined in the "Finding each other" section below

-- Eats.PinView(id) -> how the other party's pin shows now: { state, alpha, x, y (on this client's map), map, line, zone, place, heading }.
-- state: "wait" (the order waits for the Mage), "none" (no order, or no position), "shown", "faded" (half alpha,
-- "Last seen %s ago"), "hidden" ("Your Mage's position stopped arriving."; never after a cap position: that one stays
-- faded), "zone" (on a map the panel cannot place: buyer gets "Your Mage is in %s"; Mage gets "<buyer> is [near <place> ]in <zone>"
-- plus compass heading).
function Eats.PinView(id)
	id = W.Plain(id) or ""
	local t = tracks[id]
	if not t then
		local o = Eats.Order(id)
		if o and o.role == "buyer" and o.state == "waiting" then return { state = "wait" } end
		return { state = "none" }
	end
	local pm, px, py, pat, pcap = peerCoords(t)
	if not pat then return { state = "wait" } end
	local buyer = t.role == "buyer"
	local age = clock() - pat
	if age > EATS.PIN_HIDE and not pcap then return { state = "hidden", line = buyer and WORDS.stale or nil } end
	if not pm then return { state = "none", line = buyer and WORDS.boat or nil } end
	local mine = myPos()
	local x, y = onMyMap(pm, px, py, mine)
	if not x then
		local zone = zoneName(pm)
		if buyer then
			return { state = "zone", zone = zone, line = zone and W.Lf("Your Mage is in %s", zone) or WORDS.boat } -- drawn by the tracker's T.Para line (wraps)
		end
		local where, heading, placeLabel = findLinesFor(t, pm, px, py)
		return { state = "zone", zone = zone, place = placeLabel, line = where, heading = heading }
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

-- the pin's view and joke as one string: a change fires EATS "track" so the screens redraw (the fade needs no message). So does a step of
-- the player's own while the other one is on the map: their dot, and the way between the two, go with them.
local function viewSig(id)
	local v = Eats.PinView(id)
	local yd = Eats.Distance(id)
	local k = Eats.TrackJoke(id, yd)
	return tostring(v.state) .. "|" .. tostring(v.line) .. "|" .. tostring(v.heading) .. "|" .. tostring(k) .. "|" .. tostring(Eats.TrackLine(id)), k
end

-- the buyer: the Mage, who was further off, is near: one note in an order (one who is near from the start has just said yes)
local function arrival(t, joke)
	if joke ~= "nearby" then
		t.arrives = t.arrives or "away"
	elseif t.arrives == "away" then
		t.arrives = "here"
		local ui = W.UI
		if type(ui) == "table" and type(ui.Toast) == "function" then ui.Toast(WORDS.nearby, "meal") end
	end
end

-- once a second: each live order's position when it is due; an order that is no longer accepted is dropped
local function tick()
	local now = clock()
	for id, t in pairs(tracks) do
		local o = Eats.Order(id)
		if not (o and o.state == "accepted") then
			tracks[id] = nil
		else
			local forceSend = t.role == "mage" and currentScrollWire() ~= t.lastScroll
			sendNow(t, forceSend)
			local p = t.peer
			local age = p and (now - p.at) or nil
			local faded = age ~= nil and age > EATS.PIN_FADE
			local hidden = age ~= nil and age > EATS.PIN_HIDE and not p.cap
			local m, mx, my = myPos()
			if m then mx, my = thousandths(mx), thousandths(my) end
			local pm, pxQ, pyQ, partyMoved = nil, nil, nil, false
			if t.role == "mage" and p and p.map then
				local lm, lx, ly = partyPos(t.otherKey)
				if lm then
					pm, pxQ, pyQ = lm, thousandths(lx), thousandths(ly)
				end
				partyMoved = pm ~= t.sigPM or pxQ ~= t.sigPX or pyQ ~= t.sigPY
			end
			local jokeKey = 0
			if t.role == "buyer" and p and p.map and not faded then
				if t.jump and t.jump.map == p.map and now - t.jump.at <= Eats.TUNE.shortcutFor then jokeKey = jokeKey + 1 end
				if t.growSince and now - t.growSince >= Eats.TUNE.lostFor then jokeKey = jokeKey + 2 end
				if t.stillSince and now - t.stillSince >= Eats.TUNE.stillFor then jokeKey = jokeKey + 4 end
			end
			if t.sig == nil or faded or p ~= t.sigPeer or hidden ~= t.sigHidden
				or m ~= t.sigMap or mx ~= t.sigX or my ~= t.sigY or jokeKey ~= t.sigJoke or partyMoved then
				local walked = p ~= nil and p.map ~= nil and t.sigMap ~= nil and (m ~= t.sigMap or mx ~= t.sigX or my ~= t.sigY)
				t.sigPeer, t.sigHidden, t.sigMap, t.sigX, t.sigY, t.sigJoke = p, hidden, m, mx, my, jokeKey
				t.sigPM, t.sigPX, t.sigPY = pm, pxQ, pyQ
				local sig, joke = viewSig(id)
				if t.role == "buyer" and p and p.map and not faded then arrival(t, joke) end
				if sig ~= t.sig or partyMoved or walked and not hidden then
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

W.On("PLAYER_UPDATE_RESTING", function()
	if not Eats.IsOn() then return end
	W.Fire("EATS", "resting")
	for _, t in pairs(tracks) do
		if t.role == "buyer" then Eats.Safe("track-resting-send", sendNow, t) end
	end
end)

local controlGainedWired = false
local function scrollChangedCheck()
	if not (Eats.IsOn() and next(tracks)) then return end
	local scrollVal = currentScrollWire()
	for _, t in pairs(tracks) do
		if t.role == "mage" and scrollVal ~= t.lastScroll then
			Eats.Safe("track-scroll-send", sendNow, t, true)
		end
	end
end
ensureControlGained = function()
	if controlGainedWired then return end
	controlGainedWired = true
	W.On("PLAYER_CONTROL_GAINED", scrollChangedCheck)
end
W.On("PLAYER_CONTROL_LOST", function()
	ensureControlGained()
	scrollChangedCheck()
end)

W.OnLogin(function() W.Every(1, function() Eats.Safe("track", tick) end) end)

---------------------------------------------------------------------------
-- (2.9.2) Finding each other: the group invite, and where the buyer is
---------------------------------------------------------------------------
-- The Mage's Wuber invites the buyer once, on Accept (setting W.db.eatsInvite, "Invite my buyers so we can find each other",
-- on unless false), the way a driver invites a rider: W.Invite through W.Try("invite"). Only when the Mage is solo or leads a
-- party (not a raid) with room, the buyer is not in the group already, and the Mage is not in an instance/BG or in combat. A
-- group gives both the game's own party dot and portrait (right-click, Trade). The game's own "already in a group" answer is
-- no failure: the order goes on, and the buyer line below does the work. The Mage never calls UninviteUnit, so the buyer's
-- Wuber leaves by itself after the order.
-- The buyer's Wuber accepts that invite only from the Mage of its own live order (waiting or accepted), never while grouped,
-- in combat, in an instance, on a ride or while open as a driver (W.db.autoAccept ~= false, "Auto-accept my driver's invite"; AcceptGroup through
-- Net.Rides' acceptInvite, W.Try("accept")). Anyone else's invite leaves the game's popup. It leaves the group
-- Eats.TUNE.leaveAfter s after the order ends (delivered, cancelled, timed out), never in combat (defers via W.AfterCombat),
-- only when it joined for this order, no pre-existing groupmate is present, W.db.autoLeave ~= false, and no newer order of
-- the same Mage is live. Memory only. Zero protocol change.
Eats.TUNE.leaveAfter = 3   -- the buyer leaves the Mage's group this many seconds after the order ended
Eats.TUNE.partyMax = 5     -- a party with this many members has no room (the Mage never makes a raid for an order)

local invited = {}    -- order id -> true/false: this order's buyer was auto-invited (tried once per order)
local preGrouped = {} -- order id -> true: buyer was already in the Mage's group when the order was accepted
local joined = {}     -- order id -> { mage = key, origGroup = set, leaving = bool }: buyer accepted this Mage's invite
local origGroups = {} -- order id -> { members = set }: buyer's group members when the order was placed

-- the compass line, one whole sentence for each of the 8 ways (i: 1 east, 2 northeast ... 8 southeast)
local function dirText(i, yd, mins)
	if i == 1 then return W.Lf("About %d yards east. About %d min (a guess).", yd, mins) end -- drawn by the Mage's tracker T.Para line (wraps; the console grows)
	if i == 2 then return W.Lf("About %d yards northeast. About %d min (a guess).", yd, mins) end -- drawn by the Mage's tracker T.Para line (wraps; the console grows)
	if i == 3 then return W.Lf("About %d yards north. About %d min (a guess).", yd, mins) end -- drawn by the Mage's tracker T.Para line (wraps; the console grows)
	if i == 4 then return W.Lf("About %d yards northwest. About %d min (a guess).", yd, mins) end -- drawn by the Mage's tracker T.Para line (wraps; the console grows)
	if i == 5 then return W.Lf("About %d yards west. About %d min (a guess).", yd, mins) end -- drawn by the Mage's tracker T.Para line (wraps; the console grows)
	if i == 6 then return W.Lf("About %d yards southwest. About %d min (a guess).", yd, mins) end -- drawn by the Mage's tracker T.Para line (wraps; the console grows)
	if i == 7 then return W.Lf("About %d yards south. About %d min (a guess).", yd, mins) end -- drawn by the Mage's tracker T.Para line (wraps; the console grows)
	return W.Lf("About %d yards southeast. About %d min (a guess).", yd, mins) -- drawn by the Mage's tracker T.Para line (wraps; the console grows)
end

local function plainCall(name, ...)
	local fn = rawget(_G, name)
	if type(fn) ~= "function" then return nil end
	local ok, v = pcall(fn, ...)
	if not ok then return nil end
	return W.Plain(v)
end

local function inInstanceOrBG()
	return W.InInstance() or (type(W.InBattleground) == "function" and W.InBattleground())
end

-- Eats.InviteOn() -> the Mage's setting "Invite my buyers so we can find each other" (on unless W.db.eatsInvite is false)
function Eats.InviteOn() return not (type(W.db) == "table" and W.db.eatsInvite == false) end

-- Eats.SetInviteOn(on): the setting (only "off" is saved)
function Eats.SetInviteOn(on)
	if type(W.db) ~= "table" then return end
	if on then W.db.eatsInvite = nil else W.db.eatsInvite = false end
	W.Fire("EATS", "order")
end

-- the Mage's group has room for one more: solo, or the leader of a party (not a raid) under Eats.TUNE.partyMax
local function groupRoom()
	if not W.InGroup() then return true end
	if isRaidNow() then return false end
	if plainCall("UnitIsGroupLeader", "player") ~= true then return false end
	local n = W.Num(plainCall("GetNumGroupMembers")) or Eats.TUNE.partyMax
	return n < Eats.TUNE.partyMax
end

-- Eats.InviteBlock(id) -> nil when the Mage may invite this order's buyer now, else why: "order", "grouped", "combat",
-- "instance" (dungeon, raid, arena or BG), "ride" (3.0.0: the Mage waits for their own driver's group), "blocked" (the game refused invites on this build), "group" (raid/full/not leader)
function Eats.InviteBlock(id)
	local o = Eats.Order(id)
	if not (o and o.role == "mage" and o.state == "accepted" and type(o.buyerName) == "string" and o.buyerName ~= "") then return "order" end
	if W.InGroupWith(o.buyer) then return "grouped" end
	if W.InCombat() then return "combat" end
	if inInstanceOrBG() then return "instance" end
	if W.RideActive() and (W.RIDE_RANK[W.ride.state] or 0) < W.RIDE_RANK.ingroup then return "ride" end -- (in a group of their own no driver could invite them)
	if W.IsBlocked("invite") then return "blocked" end
	if not groupRoom() then return "group" end
	return nil
end

-- Eats.InviteBuyer(id) -> true when the invite to this order's buyer went out (the Mage's Invite button; on Accept by itself)
function Eats.InviteBuyer(id)
	id = W.Plain(id) or ""
	local o, no = Eats.Order(id), Eats.InviteBlock(id)
	if no then
		W.Log("eats.invite-not-sent", no, o and o.buyer)
		return false
	end
	local ok, sent = W.Try("invite", W.Invite, o.buyerName)
	W.Log(ok and sent and "eats.invite-sent" or "eats.invite-not-sent", ok and sent and "to-the-buyer" or "game-refused", o.buyer)
	if not (ok and sent) then return false end
	invited[id] = true
	W.Fire("EATS", "track", id)
	return true
end

-- Eats.Invited(id) -> whether this client invited the order's buyer
function Eats.Invited(id) return invited[W.Plain(id) or ""] == true end

-- Eats.InvitedForOrder(id) -> true when this order's buyer was NOT in the Mage's group before Accept and was invited for it
function Eats.InvitedForOrder(id)
	local k = W.Plain(id) or ""
	return invited[k] == true and not preGrouped[k]
end

-- Eats.Joined(id) -> whether this buyer's Wuber accepted the order's Mage's invite
function Eats.Joined(id) return joined[W.Plain(id) or ""] ~= nil end

-- the Mage accepted: one automatic invite per order, when the setting is on
local function inviteOnAccept(id)
	local o = Eats.Order(id)
	if not (o and o.role == "mage") then return end
	if preGrouped[id] == nil and W.InGroupWith(o.buyer) then preGrouped[id] = true end
	if invited[id] ~= nil or not Eats.InviteOn() then return end
	if not Eats.InviteBuyer(id) then invited[id] = false end
end

-- the buyer's live order (waiting or accepted) from this Mage, else nil
local function liveOrderOf(mageKey)
	local o = type(Eats.MyOrder) == "function" and Eats.MyOrder() or nil
	if o and o.role == "buyer" and (o.state == "waiting" or o.state == "accepted") and o.mage == mageKey then return o end
	return nil
end

-- Eats.IsOrderMage(key) -> whether this player waits for food from this Mage now (Net.Rides asks: such a Mage's invite is not the ride's)
function Eats.IsOrderMage(key) return Eats.IsOn() and type(key) == "string" and liveOrderOf(key) ~= nil end

-- record the buyer's pre-existing groupmates once when a live buyer order appears
local function noteOrigGroup()
	local o = type(Eats.MyOrder) == "function" and Eats.MyOrder() or nil
	if not (o and o.role == "buyer" and (o.state == "waiting" or o.state == "accepted")) then return end
	if origGroups[o.id] then return end
	origGroups[o.id] = { members = type(W.GroupKeys) == "function" and W.GroupKeys() or {} }
end

-- the buyer: an invite (only its own order's Mage's is accepted, by Wuber)
local function inviteHeard(inviter)
	if not (type(W.db) == "table" and W.db.autoAccept ~= false) then return end
	local key = W.Key(W.CleanName(inviter))
	local o = key and liveOrderOf(key)
	if not o or joined[o.id] then return end
	-- (3.0.0) an open driver stays free to invite riders: the food comes without a group
	local driving = type(W.Drive) == "table" and type(W.Drive.IsOpen) == "function" and W.Drive.IsOpen() == true
	if W.InGroup() or W.InCombat() or inInstanceOrBG() or W.RideActive() or driving then
		W.Log("eats.invite-not-taken", W.InGroup() and "i-am-in-a-group" or W.InCombat() and "in-a-fight" or W.RideActive() and "a-ride-is-on"
			or driving and "i-am-driving" or "in-an-instance", key)
		return
	end
	local Rides = W.Mod("Net.Rides")
	if type(Rides) ~= "table" or type(Rides.acceptInvite) ~= "function" then error("Eats.Track requires Net.Rides.acceptInvite") end
	if Rides.acceptInvite() then
		local og = origGroups[o.id]
		joined[o.id] = { mage = key, origGroup = og and og.members or nil }
		W.Fire("EATS", "track", o.id)
	end
end
W.On("PARTY_INVITE_REQUEST", function(inviter)
	if Eats.IsOn() then Eats.Safe("invite-accept", inviteHeard, inviter) end
end)

-- the buyer leaves the Mage's group after the order (only one it joined for the order; never in combat; never if a
-- pre-existing groupmate is present)
local function leave(id, j)
	if W.InCombat() then
		W.AfterCombat(function() W.Safe("eats-invite-leave", leave, id, j) end)
		return
	end
	joined[id] = nil
	origGroups[id] = nil
	if not (type(W.db) == "table" and W.db.autoLeave ~= false) then return end
	if not (W.InGroup() and W.InGroupWith(j.mage)) or W.RideActive() then return end
	local nextO = liveOrderOf(j.mage)
	if nextO then -- (a new order of the same Mage: the group stays for it)
		if not joined[nextO.id] then joined[nextO.id] = { mage = j.mage, origGroup = j.origGroup } end
		return
	end
	if type(j.origGroup) == "table" and type(W.GroupKeys) == "function" then
		for k in pairs(W.GroupKeys()) do
			if j.origGroup[k] then return end
		end
	end
	local cp = rawget(_G, "C_PartyInfo")
	local fn = type(cp) == "table" and cp.LeaveParty or nil
	if type(fn) ~= "function" then fn = rawget(_G, "LeaveParty") end
	W.Log("eats.group-left", "order-is-over", j.mage)
	if type(fn) == "function" then W.Try("leave", fn) end
end

local function leaveLater(id)
	local j = joined[id]
	if not j or j.leaving then
		if not j then origGroups[id] = nil end
		return
	end
	if not (type(W.db) == "table" and W.db.autoLeave ~= false) then
		joined[id] = nil
		origGroups[id] = nil
		return
	end
	j.leaving = true
	W.After(Eats.TUNE.leaveAfter, function()
		W.AfterCombat(function() W.Safe("eats-invite-leave", leave, id, j) end)
	end)
end

-- the compass sentence from the Mage to (pm, px, py) (8 ways), with the yards and minutes, else nil
local function headingFor(pm, px, py)
	local mm, mx, my = myPos()
	if not (pm and mm) then return nil end
	local bx, by = onMapRaw(pm, px, py, mm)
	if not (bx and by) then return nil end
	local wide = yardsBetween(mm, 0, 0.5, mm, 1, 0.5)
	local tall = yardsBetween(mm, 0.5, 0, mm, 0.5, 1)
	local yd = yardsBetween(mm, mx, my, pm, px, py)
	if not (wide and tall and yd) or yd < 1 then return nil end
	local east, north = (bx - mx) * wide, (my - by) * tall
	if math.abs(east) + math.abs(north) < 0.001 then return nil end
	local angle = math.deg(math.atan2(north, east)) -- 0 east, 90 north
	local i = math.floor(((angle + 22.5) % 360) / 45) + 1
	local mins = math.max(1, math.ceil(yd / Eats.TUNE.trackSpeed / 60))
	return dirText(i, math.floor(yd + 0.5), mins)
end

findLinesFor = function(t, pm, px, py)
	local zone = zoneName(pm)
	local place = type(W.PlaceAt) == "function" and W.PlaceAt(pm, px, py) or nil
	local label = place and type(W.PlaceLabel) == "function" and W.PlaceLabel(place) or nil
	if type(label) ~= "string" or label == "" or label == zone then label = nil end
	local who = W.ShowName(tostring(t.other or "?"), "rider", "as")
	local where
	if zone and label then
		where = W.Lf("%s is near %s in %s", who, label, zone) -- drawn by the Mage's tracker T.Para line (wraps; the console grows)
	elseif zone or label then
		where = W.Lf("%s is in %s", who, zone or label) -- drawn by the Mage's tracker T.Para line (wraps; the console grows)
	end
	return where, headingFor(pm, px, py), label
end

-- Eats.FindLines(id) -> for the Mage, where the buyer is: "<buyer> is in <zone>" or "<buyer> is near <place> in <zone>"
-- (W.PlaceAt at the buyer's position), and the compass line with yards (or nil, nil: no position, stale hidden position,
-- or not the Mage's order).
function Eats.FindLines(id)
	local t = tracks[W.Plain(id) or ""]
	if not (t and t.role == "mage") then return nil, nil end
	local pm, px, py, pat, pcap, _, live = peerCoords(t)
	if not pm then return nil, nil end
	if not live and (clock() - pat) > EATS.PIN_HIDE and not pcap then return nil, nil end
	local where, heading = findLinesFor(t, pm, px, py)
	return where, heading
end

-- the group changed (the buyer joined or left): the Mage's screens redraw (Invite <buyer> hides once the buyer is in)
local function rosterChanged()
	for _, o in ipairs(type(Eats.Offers) == "function" and Eats.Offers() or {}) do
		if o.state == "accepted" then W.Fire("EATS", "track", o.id) end
	end
end
W.On("GROUP_ROSTER_UPDATE", function()
	if Eats.IsOn() then Eats.Safe("invite-roster", rosterChanged) end
end)

W.Listen("EATS", function(what, id)
	if what == "order" then
		Eats.Safe("invite-orig-group", noteOrigGroup)
	elseif what == "accepted" then
		Eats.Safe("invite-orig-group", noteOrigGroup)
		Eats.Safe("invite-on-accept", inviteOnAccept, id)
	elseif what == "ended" then
		if id then W.Safe("eats-invite-leave", leaveLater, id) end
	elseif what == "off" then
		invited = {}
		preGrouped = {}
		origGroups = {}
	end
end)
