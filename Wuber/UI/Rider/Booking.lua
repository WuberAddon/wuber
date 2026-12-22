-- Module: UI.Rider.Booking
-- Purpose: the booking widgets Confirm, Finding and the Found screen share: the Fly-vs-Summon dial
--   (and its pure score), the "Brill -> Undercity" route header, "Leave group", the rider's level chip and the bell
--   (watch a place).
-- API: Booking.CrossWord, Booking.Dial, Booking.RouteHeader, Booking.Score, Booking.DialInfo, Booking.Verdict,
--   Booking.RouteFrom, Booking.Via, Booking.leaveGroup, Booking.tierChip, UI.TierChip,
--   Booking.isWatching, Booking.toggleWatch, Booking.bellTip, UI.IsWatching, UI.ToggleWatch
-- Internals: tanh, arcPoint, fitOrigin
-- Uses: UI.Kit
-- Later: (none)
-- Events: listens On ZONE_CHANGED and ZONE_CHANGED_INDOORS (a shown route header follows the rider); fires SETTINGS (watch)
-- Standalone: no
-- Test: tests/ui/rider/booking_test.lua
-- From: new in Wuber 2.3.0
--
-- Through the handle:
--   local Booking = W.Mod("UI.Rider.Booking")
--   Booking.Score(info) -> knob position p (0 = fly, 1 = summon), benefit (copper). Pure:
--     benefit = timeSaved / 3600 * rate - (fare - flightCost); p = 0.5 + 0.5 * tanh(benefit / 5000)
--     (info.rate: copper an hour, default "My time is worth"; flightCost unknown counts as 0).
--   Booking.DialInfo(d, total, opts) -> the numbers for one driver (a driver view; total = fare +
--     tip; opts.wait = seconds the summon takes when known, e.g. the ride's eta; else a ready driver's
--     d.avgSummon, their average from D field 21, else W.SUMMON_SECS) or nil when nothing about
--     flying is known (the dial then stays hidden: H10).
--   Booking.Gold(info, opts), Booking.GoldCard(parent, w), Booking.OwnLines(info), Booking.RateLine()
--     -> "time is gold" (2.7.0): the lines under a comparison, their card and the rate link.
--   Booking.Dial(parent, w, h) -> dial frame; dial:Set(info) (nil hides it), dial:SetSize(w, h)
--     (88 folded, 96 unfolded: from 96 the bigger arc); dial.verdict / dial.line / dial.flyText / dial.summonText.
--   Booking.RouteHeader(parent, w) -> header frame (w x 32); header:Set(from, to, via),
--     header:Update(dest) (from = where you stand), header:SetMaxWidth(w). A header too narrow for the route and its
--     tag on one row puts the tag on a row of its own and grows by it (header.viaBelow).
-- The knob moves by SetPoint along the arc (cos/sin): no rotation, no scale (H5).

local _, W = ...
local Mod = W.Module("UI.Rider.Booking", { "UI.Kit" })
local KitMod = W.Mod("UI.Kit")
local N = KitMod.N
local S = KitMod.S
local call = KitMod.call
local clamp = KitMod.clamp
local duration = KitMod.duration
local money = KitMod.money
local setShown = KitMod.setShown
local safeScript = KitMod.safeScript
local ui = KitMod.ui
local T = W.Theme
local function wrapH(n, size) return n * T.DrawnSize(size) + (n - 1) * T.Spacing(size) end -- n wrapped lines, spacing between them
local Try = T.Try
local UI = W.UI

-- the crossing's word ("zeppelin" / "boat" stay English in the data, they are compared) as the rider reads it
local function crossNoun(word)
	if word == "zeppelin" then return W.L["zeppelin"] end
	if word == "boat" then return W.L["boat"] end
	return word
end

local SCALE = 5000 -- copper: 50s of benefit moves the knob most of the way

local function tanh(x)
	if x > 20 then return 1 elseif x < -20 then return -1 end
	local e = math.exp(2 * x)
	return (e - 1) / (e + 1)
end

---------------------------------------------------------------------------
-- The maths (pure)
---------------------------------------------------------------------------

function Mod.Score(info)
	if type(info) ~= "table" then return nil end
	local saved = N(info.timeSaved) or 0
	local fare = N(info.fare) or 0
	local cost = N(info.flightCost) or 0
	local rate = N(info.rate) or N(W.db and W.db.timeValue) or 100000
	local benefit = saved / 3600 * rate - (fare - cost)
	local p = 0.5 + 0.5 * tanh(benefit / SCALE)
	if p < 0 then p = 0 elseif p > 1 then p = 1 end
	return p, benefit
end

-- "Summon wins by 7 min" / "Flying is 27s cheaper, 7 min slower" / "About the same"
function Mod.Verdict(info, benefit)
	local saved = N(info.timeSaved) or 0
	if info.own and info.own.state == "walk" then return W.Lf("Saves at least %s", duration(saved)) end
	if math.abs(benefit or 0) < 1000 then return W.L["About the same"] end
	if benefit > 0 then
		if saved >= 60 then
			if info.flyAbout then return W.Lf("Summon wins by about %s", duration(saved)) end
			return W.Lf("Summon wins by %s", duration(saved))
		end
		return W.L["Summon wins"]
	end
	local cost, fare = N(info.flightCost), N(info.fare) or 0
	-- (round 13, I14) by boat or zeppelin: named so, never "Flying"
	local viaCross = info.crossing and not ((cost or 0) > 0)
	-- (the crossing is "zeppelin" or "boat", nothing else: a whole sentence for each, so a language can put its own article on it)
	local zep = info.crossing == "zeppelin"
	if cost and cost <= 0 and fare > 0 and info.crossing then
		if saved >= 60 then
			if info.flyAbout then return zep and W.Lf("The zeppelin costs nothing, about %s slower", duration(saved)) or W.Lf("The boat costs nothing, about %s slower", duration(saved)) end
			return zep and W.Lf("The zeppelin costs nothing, %s slower", duration(saved)) or W.Lf("The boat costs nothing, %s slower", duration(saved))
		end
		return zep and W.L["The zeppelin costs nothing"] or W.L["The boat costs nothing"]
	end
	if cost and fare > cost then
		-- (round 9, S18) next to a time: the amount with the game's coin icon
		-- (round 22, C1) plain "49s 50c": the coin icons made "49c 50c" and measured wide, so the line was cut
		local m = money(fare - cost)
		if viaCross then
			if saved >= 60 then
				if info.flyAbout then return zep and W.Lf("The zeppelin is %s cheaper, about %s slower", m, duration(saved)) or W.Lf("The boat is %s cheaper, about %s slower", m, duration(saved)) end
				return zep and W.Lf("The zeppelin is %s cheaper, %s slower", m, duration(saved)) or W.Lf("The boat is %s cheaper, %s slower", m, duration(saved))
			end
			return zep and W.Lf("The zeppelin is %s cheaper", m) or W.Lf("The boat is %s cheaper", m)
		end
		if saved >= 60 then
			if info.flyAbout then return W.Lf("Flying is %s cheaper, about %s slower", m, duration(saved)) end
			return W.Lf("Flying is %s cheaper, %s slower", m, duration(saved))
		end
		return W.Lf("Flying is %s cheaper", m)
	end
	if viaCross then return zep and W.L["The zeppelin wins"] or W.L["The boat wins"] end
	return W.L["Flying wins"]
end

-- The flight route's two ends (W.TAXI.nodes ids) on different continents: a crossing even
-- before any flight price is known. nil, nil when the route isn't known.
local function crossesSea(dest)
	local a, b
	if type(W.FlightRoute) == "function" then
		local path = call(W.FlightRoute, nil, dest)
		if type(path) == "table" and #path >= 2 then a, b = path[1], path[#path] end
	end
	if not a and type(W.FLY) == "table" and type(W.FLY.Pair) == "function" then
		local tp, fp = call(W.FLY.Pair, nil, dest)
		a, b = fp, tp
	end
	local nodes = type(W.TAXI) == "table" and type(W.TAXI.nodes) == "table" and W.TAXI.nodes or nil
	local na, nb = nodes and a and nodes[a] or nil, nodes and b and nodes[b] or nil
	if type(na) ~= "table" or type(nb) ~= "table" or N(na[2]) == nil or N(nb[2]) == nil then return false end
	return na[2] ~= nb[2], na
end

-- the zeppelin towers (W.TAXI node ids), as the world map's arrow has them: a crossing between two of them is
-- a zeppelin, any other a boat
local ZEPPELIN = { [11] = true, [20] = true, [23] = true }

-- The crossing word the world map's arrow uses, read from the same route (W.FlightRoute):
-- the first hop between two continents is "zeppelin" (both ends towers) or "boat"; nil when the route
-- stays on one continent or isn't known. from nil: where the player stands.
function Mod.CrossWord(dest, from)
	if type(W.FlightRoute) ~= "function" or type(W.TAXI) ~= "table" or type(W.TAXI.nodes) ~= "table" then return nil end
	local ids = call(W.FlightRoute, from, dest)
	if type(ids) ~= "table" then return nil end
	for i = 1, #ids - 1 do
		local a, b = ids[i], ids[i + 1]
		local na, nb = W.TAXI.nodes[a], W.TAXI.nodes[b]
		-- (AUD-174) two zeppelin towers are a zeppelin hop even on one continent (Undercity to Grom'gol)
		if type(na) == "table" and type(nb) == "table" and (na[2] ~= nb[2] or (ZEPPELIN[a] and ZEPPELIN[b])) then
			return (ZEPPELIN[a] and ZEPPELIN[b]) and "zeppelin" or "boat"
		end
	end
	return nil
end

-- How you'd cross the sea: "zeppelin", "boat" or nil. A known flight price says so (via "boat");
-- without one, a route whose ends are on two continents is a crossing too.
function Mod.Via(dest)
	local via
	if type(W.FlightCost) == "function" then
		local _, _, _, v = call(W.FlightCost, nil, dest)
		via = v
	end
	local start
	if via ~= "boat" then
		local crosses, na = crossesSea(dest)
		if not crosses then return nil end
		start = na
	end
	local word = Mod.CrossWord(dest)
	if word then return word end
	local _, how = nil, nil
	if type(W.TravelSaved) == "function" then _, how = call(W.TravelSaved, dest) end
	if S(how) == "by zeppelin" then return "zeppelin" end
	if S(how) == "by boat" then return "boat" end
	-- (no word on how: Horde flight masters cross by zeppelin)
	if start and start[5] == "H" then return "zeppelin" end
	return "boat"
end

-- A time that is a floor, in whole minutes (never rounded up).
local function atLeast(sec) return math.max(0, math.floor((N(sec) or 0) / 60) * 60) end
local MIN_SAVED = 120 -- under 2 minutes a saving is not mentioned

local function waitText(sec)
	if sec >= 60 then return duration(sec) end
	return W.Lf("%d sec", math.floor(sec + 0.5))
end

-- (2.7.0 time is gold) "On your own: fly to X, about 7 min, then ride at least 11 min." / "By summon: 12g,
-- usually about 2 min." for a trip whose flight path the character lacks (info.own).
function Mod.OwnLines(info)
	local own = info and info.own
	if not own or own.state ~= "walk" then return nil end
	local from = W.PlaceLabel(own.from)
	local mine = own.about and W.Lf("On your own: fly to %s, about %s, then ride at least %s.", from, duration(own.flight), duration(own.ride))
		or W.Lf("On your own: fly to %s, %s, then ride at least %s.", from, duration(own.flight), duration(own.ride))
	return mine, W.Lf("By summon: %s, usually about %s.", money(info.fare), waitText(info.wait or info.ready))
end

local function smallPrint()
	return W.L['"About" times are worked out from the flight paths, not timed. Rides are a straight line at mount speed: the real road is longer.']
end

-- "Your time: 10g an hour ..." with the words for a slider the player has not moved yet.
function Mod.RateLine()
	local db = type(W.db) == "table" and W.db or {}
	local rate = N(db.timeValue) or 100000
	if db.timeValueSet or rate ~= 100000 then return W.Lf("Your time: %s an hour. Change it in Settings.", money(rate)) end
	return W.Lf('Your time: %s an hour to start with. Set "My time is worth" in Settings.', money(rate))
end

-- What the "time is gold" card says under a comparison, or nil. info = Mod.DialInfo's numbers;
-- opts.place: the place page (no dial above, so the card says the saving itself).
-- Returns { rows = { { text =, style =, drop = n|nil } }, rate = text|nil, tip = text|nil }; a row with a drop
-- number is left out, highest first, when the screen has no room.
function Mod.Gold(info, opts)
	local own = info and info.own
	if not own or not W.TIMEGOLD_ON then return nil end
	if own.state == "unchecked" then
		if not (opts and opts.place) then return nil end
		return { rows = { { text = W.L["Open a flight map here once and Wuber can compare flying with a summon."], style = "muted" } } }
	end
	local saved = atLeast(info.timeSaved)
	if saved < MIN_SAVED or (info.crossing and own.state == "known") then return nil end
	local place, walk = opts and opts.place, own.state == "walk"
	local fare = math.max(0, N(info.fare) or 0)
	local value = N(call(W.TimeValue, saved)) or 0
	-- what the summon costs over flying there, when that price is known
	local extra = fare - (walk and 0 or math.max(0, N(info.flightCost) or 0))
	local rows = {}
	local function add(text, style, drop) rows[#rows + 1] = { text = text, style = style, drop = drop } end
	if walk and place then
		local mine, theirs = Mod.OwnLines(info)
		add(mine, "muted", 2)
		add(theirs, "muted", 4)
		add(W.Lf("Saves at least %s", duration(saved)), "head")
	elseif place then
		add(info.flyAbout and W.Lf("Summon is about %s faster", duration(info.timeSaved)) or W.Lf("Summon is %s faster", duration(info.timeSaved)), "head")
	end
	if walk then
		add(W.Lf("Worth at least %s of your time", money(value)), "muted", 1)
		if fare > 0 then add(W.Lf("At most %s for each minute saved", money(math.ceil(fare / (saved / 60)))), "muted", 3) end
	end
	add(value >= extra and W.L["Worth it at your rate"] or W.L["Costs more than the time it saves, at your rate"], "verdict")
	local tip
	if walk then
		local mine, theirs = Mod.OwnLines(info)
		local after = own.next and " " .. W.Lf("Next time, fly here: about %s from %s.", duration(own.next), W.PlaceLabel(own.nextFrom)) or ""
		tip = mine .. " " .. theirs .. after .. " " .. smallPrint()
	end
	return { rows = rows, rate = Mod.RateLine(), tip = tip }
end

-- The card itself. card:Set(model, room) shows what fits in `room` and returns its height, or hides
-- and returns nil (no model, or not even the short form fits).
function Mod.GoldCard(parent, width)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(width, 40)
	f.bg = T.Rounded(f, "card", 14, "BACKGROUND", 0)
	local inner = width - 24
	local styles = { head = { "sub", "white", "bold" }, muted = { "caption", "muted", "regular" }, verdict = { "caption", "white", "bold" } }
	local pool = {}
	f:EnableMouse(true)
	T.Tip(f, W.L["My time is worth"], function() return f.tip end)
	local link = CreateFrame("Button", nil, f)
	link:RegisterForClicks("LeftButtonUp")
	link.text = T.Para(link, "caption", "glow", inner, "medium")
	link.text:SetPoint("TOPLEFT", link, "TOPLEFT", 0, 0)
	safeScript(link, "OnClick", function() if UI.OpenSettings then UI.OpenSettings("worth") end end)
	f.link = link

	function f.Set(self, model, room)
		for _, fs in ipairs(pool) do fs:Hide() end
		link:Hide()
		if not model then self:Hide() return nil end
		local used, rows = {}, {}
		for i, r in ipairs(model.rows) do
			local key = i .. r.style
			local fs = used[key]
			for _, p in ipairs(pool) do
				if not fs and p.style == r.style and not p.taken then fs = p end
			end
			if not fs then
				local st = styles[r.style]
				fs = T.Para(self, st[1], st[2], inner, st[3])
				fs.style = r.style
				pool[#pool + 1] = fs
			end
			fs.taken = true
			fs:Show()
			rows[#rows + 1] = { fs = fs, drop = r.drop, h = math.ceil(N(fs:SetPara(r.text)) or 0) }
		end
		for _, p in ipairs(pool) do p.taken = nil end
		local linkH = 0
		if model.rate then
			linkH = math.ceil(N(link.text:SetPara(model.rate)) or 0)
			link:SetSize(inner, linkH)
		end
		local function total()
			local h = 16
			for _, r in ipairs(rows) do h = h + r.h + 3 end
			return h + (model.rate and linkH + 3 or 0) - 3
		end
		local lost -- (the lowest drop number left out: the most wanted line the room did not hold)
		while N(room) and total() > room do
			local worst
			for i, r in ipairs(rows) do
				if r.drop and (not worst or r.drop > rows[worst].drop) then worst = i end
			end
			if not worst then break end
			rows[worst].fs:Hide()
			lost = rows[worst].drop
			table.remove(rows, worst)
		end
		local h = total()
		if N(room) and h > room then self:Hide() return nil end
		local y = 8
		for _, r in ipairs(rows) do
			r.fs:ClearAllPoints()
			r.fs:SetPoint("TOPLEFT", self, "TOPLEFT", 12, -y)
			y = y + r.h + 3
		end
		if model.rate then
			link:ClearAllPoints()
			link:SetPoint("TOPLEFT", self, "TOPLEFT", 12, -y)
			link:Show()
		end
		self.tip = model.tip or smallPrint()
		self.model = model
		self:SetHeight(h)
		self:Show()
		return h, lost
	end
	f:Hide()
	return f
end

-- The numbers for one driver, or nil when nothing about flying is known.
function Mod.DialInfo(d, total, opts)
	if type(d) ~= "table" or not S(d.dest) then return nil end
	opts = opts or {}
	-- (2.7.0) the destination's flight path is not this character's: fly to the nearest one, then ride
	local own = type(W.OwnWay) == "function" and call(W.OwnWay, d.dest) or nil
	local ready = UI.SummonWait(d)
	local wait, waitKnown = N(opts.wait), false
	if wait then
		waitKnown = true
	elseif N(d.queue) == 0 and (N(d.ahead) or 0) == 0 then
		wait, waitKnown = ready, true
	end
	local ahead = (d.state == "open" and N(d.ahead) and N(d.ahead) >= 1) and N(d.ahead) or nil
	if type(own) == "table" and own.state == "walk" then
		local saved = atLeast(own.total - (wait or ready))
		if saved >= MIN_SAVED then
			return {
				dest = d.dest, own = own, flySecs = own.total, flyAbout = false, fare = N(total) or N(d.price) or 0,
				flyHead = W.L["On your own"], wait = wait, ready = ready, waitKnown = waitKnown, timeSaved = saved, ahead = ahead,
			}
		end
		own = nil -- (too little to mention: the lines as they were)
	end
	local flySecs, how, measured
	if type(W.TravelSaved) == "function" then flySecs, how, measured = call(W.TravelSaved, d.dest) end
	flySecs = N(flySecs)
	local src
	if type(W.FlightTime) == "function" then
		local _, s2 = call(W.FlightTime, nil, d.dest)
		src = S(s2)
	end
	local flyAbout = not (measured == true and src ~= "est") or how == "est"
	local flyCost = UI.FlightCostTo and UI.FlightCostTo(d.dest) or nil
	-- (round 13, I14) a trip that goes by boat or zeppelin from here is compared against that
	-- (free), not a flight: a price counts only for a priced route with the crossing on it
	-- (flights to the port, W.FlightCost's "boat")
	local crossing = (S(how) == "by zeppelin" and "zeppelin") or (S(how) == "by boat" and "boat") or nil
	-- the map's own word wins, once there is something to show
	-- (AUD-216) also when the game gave no travel answer at all (no map position: an instance, a boat) but a flight
	-- price is known: the route's own word still says boat or zeppelin
	if (flySecs or flyCost) and how ~= "same continent" and (S(how) or not flySecs) then crossing = Mod.CrossWord(d.dest) or crossing end
	if crossing then
		local via
		if type(W.FlightCost) == "function" then via = select(4, call(W.FlightCost, nil, d.dest)) end
		if via ~= "boat" then flyCost = 0 end
	end
	if not flySecs and not flyCost then return nil end
	-- FEAT-01: a ready driver's summon is their own average when they send one (10..900 s), else the default
	local info = {
		own = own, ready = ready,
		dest = d.dest, flySecs = flySecs, flyAbout = flyAbout, flightCost = flyCost, fare = N(total) or N(d.price) or 0,
		crossing = crossing, flyHead = crossing and ((flyCost or 0) > 0 and (crossing == "zeppelin" and W.L["Fly + zeppelin"] or W.L["Fly + boat"]) or (crossing == "zeppelin" and W.L["Zeppelin"] or W.L["Boat"])) or nil,
		wait = wait, waitKnown = waitKnown, ahead = ahead,
		timeSaved = flySecs and math.max(0, flySecs - (wait or ready)) or 0,
		line = opts.line,
	}
	return info
end

---------------------------------------------------------------------------
-- The dial
---------------------------------------------------------------------------

local DOTS = 15

-- A point on the arc: angle from p (0 = left end, 1 = right end), in the dial's TOPLEFT space.
local function arcPoint(dial, p)
	local a = math.pi * (1 - p)
	return dial.cx + dial.r * math.cos(a), -(dial.top + dial.r - dial.r * math.sin(a))
end

local function placeKnob(dial, p)
	local x, y = arcPoint(dial, p)
	dial.knob:ClearAllPoints()
	dial.knob:SetPoint("CENTER", dial, "TOPLEFT", x, y)
	dial.p = p
end

local function layoutDial(dial)
	local w, h = N(dial:GetWidth()) or 324, (N(dial:GetHeight()) or 88) - (dial.extra or 0) -- (C1) the verdict's second line is not part of the shape
	local wide = h >= 96 -- (the unfolded Confirm's dial is 96 high; folded 88)
	local short = h <= 64 -- (r19, F3) folded Confirm squeezed by a PvP card: a flatter arc, 62 high
	dial.r = wide and 50 or (short and 20 or 38) -- (design 3) the short arc is 2 less: the body-size verdict and the small line must end inside 62
	dial.top = wide and 5 or (short and 3 or 6)
	dial.cx = w / 2
	for i, dot in ipairs(dial.dots) do
		local x, y = arcPoint(dial, (i - 1) / (DOTS - 1))
		dot:ClearAllPoints()
		dot:SetPoint("CENTER", dial, "TOPLEFT", x, y)
	end
	local side = (w - 2 * dial.r - 24) / 2
	for _, k in ipairs({ "flyHead", "flyText" }) do dial[k]:SetWidth(side) end
	for _, k in ipairs({ "sumHead", "summonText" }) do dial[k]:SetWidth(side) end
	-- (r46, HUNT-39) a new width shrinks the words again but drops a wrap: wrap the side lines again
	T.FitOrWrap(dial.flyText)
	T.FitOrWrap(dial.summonText)
	-- (2.8.2) the heads ("Auf eigene Faust", "Flug + Zeppelin") shrink first and wrap whole when the smallest size is still too wide
	T.FitOrWrap(dial.flyHead)
	T.FitOrWrap(dial.sumHead)
	-- (r33, HUNT-98) a side line too long for its side wraps onto a second line (never cut with "..."); the
	-- unfolded dial's heads then start a line higher so the second line stays clear of the verdict
	local lift = (wide and (dial.flyText.wuberWrapped or dial.summonText.wuberWrapped or dial.flyHead.wuberWrapped or dial.sumHead.wuberWrapped)) and 12 or 0
	dial.flyHead:ClearAllPoints()
	dial.flyHead:SetPoint("TOPLEFT", dial, "TOPLEFT", 0, wide and -(dial.top + dial.r - 24 - lift) or -4)
	dial.flyText:ClearAllPoints()
	dial.flyText:SetPoint("TOPLEFT", dial.flyHead, "BOTTOMLEFT", 0, -3)
	dial.sumHead:ClearAllPoints()
	dial.sumHead:SetPoint("TOPRIGHT", dial, "TOPRIGHT", 0, wide and -(dial.top + dial.r - 24 - lift) or -4)
	dial.summonText:ClearAllPoints()
	dial.summonText:SetPoint("TOPRIGHT", dial.sumHead, "BOTTOMRIGHT", 0, -3)
	-- (text fit) the verdict starts under the side lines' real bottoms when they come lower than the arc (a side that
	-- wrapped, or the client's own taller font): it moves down by dial.drop and the dial grows by it (refit's extra)
	local function tall(fs) return math.max(N(T.TextHeight(fs)) or 0, N(Try(fs, "GetStringHeight")) or 0) end
	local headY = wide and (dial.top + dial.r - 24 - lift) or 4
	local sides = 0
	for _, pair in ipairs({ { dial.flyHead, dial.flyText }, { dial.sumHead, dial.summonText } }) do
		if (pair[2].wuberText or "") ~= "" then sides = math.max(sides, headY + tall(pair[1]) + 3 + tall(pair[2])) end
	end
	local arcY = dial.top + dial.r + 9
	-- (the side lines sit beside the arc, not under the verdict: only a wrapped line, or the client's taller font, comes down to it)
	if not (T.poppins == false or dial.flyText.wuberWrapped or dial.summonText.wuberWrapped or dial.flyHead.wuberWrapped or dial.sumHead.wuberWrapped) then sides = 0 end
	dial.drop = math.max(0, math.ceil(sides + 2 - arcY))
	dial.verdict:ClearAllPoints()
	dial.verdict:SetPoint("TOP", dial, "TOP", 0, -(arcY + dial.drop)) -- (r30) 9 = the knob's radius at the arc's lowest point, so it never covers the verdict
	dial.line:ClearAllPoints()
	-- (2.4 fix round, HUNT-133) the short dial's line sits right under the verdict, never a unit into it: at a large
	-- Wuber scale that unit is two pixels of one text on the other (the line still ends inside the 62)
	dial.line:SetPoint("TOP", dial.verdict, "BOTTOM", 0, (wide or short) and 0 or -3)
	T.SetFont(dial.verdict, "body", "bold")
	-- (r47, AUD-155) fitted again at the new size, so its wrap (and the room refit gives it) is the one drawn
	T.Fit(dial.verdict)
	if dial.p then placeKnob(dial, dial.p) end
end

function Mod.Dial(parent, w, h)
	local dial = CreateFrame("Frame", nil, parent)
	dial:SetSize(w or 324, h or 88)
	dial.bg = T.Rounded(dial, "card", 14, "BACKGROUND", 0)
	dial.dots = {}
	for i = 1, DOTS do
		local k = (i - 1) / (DOTS - 1)
		local dot = T.Circle(dial, 6, "glow", "ARTWORK")
		dot:SetVertexColor(0.75 + 0.23 * k, 0.65 + 0.12 * k, 1 - 0.76 * k, 0.55)
		dial.dots[i] = dot
	end
	-- the knob: a flat gold disc (moved by SetPoint only)
	local knob = CreateFrame("Frame", nil, dial)
	knob:SetSize(18, 18)
	knob:SetFrameLevel((N(dial:GetFrameLevel()) or 0) + 3)
	knob.disc = T.Circle(knob, 14, "glow", "ARTWORK")
	knob.disc:SetPoint("CENTER", knob, "CENTER")
	dial.knob = knob
	dial.flyHead = T.Text(dial, "sub", "white", "LEFT", "bold")
	dial.flyHead:SetText(W.L["Fly"])
	dial.flyText = T.Text(dial, "caption", "muted", "LEFT", "regular")
	dial.sumHead = T.Text(dial, "sub", "white", "RIGHT", "bold")
	dial.sumHead:SetText(W.L["Summon"])
	dial.summonText = T.Text(dial, "caption", "muted", "RIGHT", "regular")
	dial.verdict = T.Text(dial, "body", "white", "CENTER", "bold")
	dial.verdict:SetWidth((w or 324) - 16)
	-- (round 22, C1) a verdict too long for one line wraps onto a second at its own size (the dial grows by a
	-- line: dial.extra); only if two lines still fall short does it shrink, never below 11
	T.Lines(dial.verdict, 2)
	dial.verdict.wuberMin = T.SIZE.caption
	dial.line = T.Text(dial, "caption", "muted", "CENTER", "regular")
	dial.line:SetWidth((w or 324) - 16)
	dial:EnableMouse(true)
	T.Tip(dial, W.L["Fly or summon?"], function()
		local i = dial.info
		if not i then return nil end
		local mine, theirs = Mod.OwnLines(i)
		if mine then return mine .. " " .. theirs .. " " .. smallPrint() end
		if i.flyAbout then return W.L["Where the knob sits weighs the time a summon saves (at what your time is worth, in Settings) against what it costs more than flying. A flight time with about in front is worked out from the flight paths, not timed."] end
		return W.L["Where the knob sits weighs the time a summon saves (at what your time is worth, in Settings) against what it costs more than flying."]
	end)
	local baseSize = dial.SetSize
	-- hh is the dial's own height (88 / 96 / 62); a wrapped verdict adds dial.extra under it (Confirm reads it)
	local function refit(self)
		local fs = self.verdict
		-- (design 3) the second line is one more line of the verdict's own size: drawn size plus its line spacing
		local px = N(fs.wuberPx) or T.SIZE.body
		local e = (fs.wuberWrapped and (T.DrawnSize(px) + T.Spacing(px)) or 0) + (self.drop or 0)
		-- (2.4 fix round, HUNT-139) the small line under it wraps too, never cut with "...": one more line of its size
		local ln = self.line
		if ln and ln.wuberWrapped and S(ln.wuberText) then
			local lp = N(ln.wuberPx) or T.SIZE.caption
			e = e + T.DrawnSize(lp) + T.Spacing(lp)
		end
		if e ~= (self.extra or 0) then
			self.extra = e
			baseSize(self, N(self:GetWidth()) or 324, self.baseH + e)
			layoutDial(self)
		end
	end
	function dial.SetSize(self, ww, hh)
		self.baseH = hh
		baseSize(self, ww, hh + (self.extra or 0))
		self.verdict:SetWidth(ww - 16)
		self.line:SetWidth(ww - 16)
		T.FitOrWrap(self.line)
		layoutDial(self)
		refit(self)
	end
	function dial.Set(self, info)
		self.info = info
		if not info then
			self:Hide()
			return
		end
		local fly = {}
		-- (decisions H, the author's words) a price directly beside a time on one line: the time first with no "about",
		-- then "costing" and the gold price ("2 min · costing 23s"). A time alone keeps "about"; a price alone is bare.
		local flyBoth = info.flySecs and info.flightCost and info.flightCost > 0
		if info.flySecs then fly[#fly + 1] = (info.flyAbout and not flyBoth) and W.Lf("about %s", duration(info.flySecs)) or duration(info.flySecs) end
		-- (design 1 H) amounts are letters, like W.Money writes them (nothing is "0g", never "free")
		-- (design 1 P) in gold, so "23s" beside a time is never read as seconds
		local function coins(c) return T.Code("gold") .. (c > 0 and money(c) or "0g") .. "|r" end
		if info.flightCost then fly[#fly + 1] = info.flightCost > 0 and (flyBoth and W.Lf("costing %s", coins(info.flightCost)) or coins(info.flightCost)) or "free" end
		if info.own and info.own.state == "walk" then fly = { W.Lf("In all: at least %s", duration(info.flySecs)) } end
		self.flyText:SetText(table.concat(fly, " · "))
		T.FitOrWrap(self.flyText) -- (r33, HUNT-98) shrink first; a line still too long wraps
		self.flyHead:SetText(S(info.flyHead) or W.L["Fly"])
		local sum = {}
		-- (26b) a summon under a minute says its seconds ("about 30 sec", not "about under a minute": that is wider than a side)
		-- (r46, HUNT-39) "about", never a tilde, like the fly side
		-- (decisions H) beside its price: "30 sec · costing 50s", no "about" (a fare of nothing keeps the old line)
		local fare = N(info.fare) or 0
		-- (localisation) each form is one whole key: with or without "about", "costing", "(net ...)" and "(saves ...)"
		local costing = false
		if info.waitKnown and info.wait then
			costing = fare > 0
			if info.wait >= 60 then sum[#sum + 1] = fare > 0 and duration(info.wait) or W.Lf("about %s", duration(info.wait))
			elseif fare > 0 then sum[#sum + 1] = W.Lf("%d sec", math.floor(info.wait + 0.5))
			else sum[#sum + 1] = W.Lf("about %d sec", math.floor(info.wait + 0.5)) end
		elseif info.ahead then
			sum[#sum + 1] = W.Lf("%d ahead of you", info.ahead)
		end
		local bare = costing and W.Lf("costing %s", coins(fare)) or coins(fare) -- (the line without its net, when that is too wide)
		local net, full = "", bare
		if not S(info.line) and info.flightCost and info.flightCost > 0 then
			if fare > info.flightCost then
				net = "net"
				if costing then full = W.Lf("costing %s (net %s)", coins(fare), coins(fare - info.flightCost))
				else full = W.Lf("%s (net %s)", coins(fare), coins(fare - info.flightCost)) end
			elseif fare < info.flightCost then
				net = "saves"
				if costing then full = W.Lf("costing %s (saves %s)", coins(fare), coins(info.flightCost - fare))
				else full = W.Lf("%s (saves %s)", coins(fare), coins(info.flightCost - fare)) end
			end
		end
		sum[#sum + 1] = full
		-- (r46 lead) back to one line before the new words: a side that wrapped for the last driver would be
		-- measured at its full size below, and "(net 27s)" would step aside where it fits once shrunk (a ready
		-- driver's card first, then a busy one's)
		self.summonText.wuberLines = nil
		Try(self.summonText, "SetWordWrap", false)
		self.summonText.wuberWrapped = false
		self.summonText:SetText(table.concat(sum, " · "))
		-- (2.3.2, I29's page check) "~2 min · 50s (net 27s)" is wider than a side (the unfolded dial's
		-- most of all, and folded too once shrunk to its smallest): "(net 27s)" steps aside rather than
		-- the game cutting the line with "..." (the line under the verdict says the net)
		local fs = self.summonText
		local room = N(fs.wuberRoom)
		if net ~= "" and room and (N(T.MeasureText(fs.wuberText or "", fs.wuberPx or "caption", fs.wuberWeight)) or 0) > room then
			sum[#sum] = bare
			fs:SetText(table.concat(sum, " · "))
		end
		T.FitOrWrap(fs) -- (r46, HUNT-39) "about 59 sec" is wider than "~59 sec": shrink first, then wrap
		local p, benefit = Mod.Score(info)
		self.benefit = benefit
		self.verdict:SetText(Mod.Verdict(info, benefit))
		self.line:SetText(S(info.line) or "")
		T.FitOrWrap(self.line) -- (HUNT-139) shrink first, then wrap onto a second line (refit counts it in dial.extra)
		setShown(self.line, S(info.line) ~= nil)
		self.baseH = self.baseH or ((N(self:GetHeight()) or 88) - (self.extra or 0))
		layoutDial(self) -- (the side lines' new heights: dial.drop, which refit counts)
		refit(self)
		layoutDial(self) -- (r33) the side lines may have wrapped
		local was = self.p
		if not self:IsShown() then self:Show() end
		if was and was ~= p and T.FxLevel() ~= "off" and self:IsVisible() then
			T.Tween(self.knob, was, p, function(_, v) placeKnob(self, v) end)
			self.p = p -- the target (the tween moves the knob there)
		else
			-- (r47, AUD-214) a tween still easing toward the last driver's spot would drag the knob back
			T.Tween(self.knob, p, p, function(_, v) placeKnob(self, v) end)
		end
		self.target = p
	end
	layoutDial(dial)
	dial:Hide()
	return dial
end

---------------------------------------------------------------------------
-- The route header: "Brill  ->  Undercity" [zeppelin]
---------------------------------------------------------------------------

-- Where the rider stands, as the header's origin: the place (subzone) else the zone, else "Here".
function Mod.RouteFrom()
	if type(W.DestHere) == "function" then
		local _, p = call(W.DestHere)
		if type(p) == "table" and S(p.name) and p.kind ~= "zone" then return p.name end
	end
	local zone = type(W.ZoneHere) == "function" and S(call(W.ZoneHere)) or nil
	if zone and zone ~= "Unknown" then return zone end
	return W.L["Here"]
end

local live = setmetatable({}, { __mode = "k" }) -- headers that follow the rider

local PILL_H = 32 -- the route pill's height; it grows only when the origin needs more than two lines
local ORIGIN_LINE = 15 -- one line of the 12 px origin, in the pill
local VIA_ROW = 24 -- the tag's own row under the route, when the row cannot hold it (HUNT-132)
-- (prep-242 r3 b) from the window's right edge: 16 edge + the x and the cog (32 + 8 each) + the fold button (48 + 8) + 6 clear
local HEAD_REACH = 16 + 2 * (32 + 8) + 48 + 8 + 6

function Mod.RouteHeader(parent, w)
	local h = CreateFrame("Frame", nil, parent)
	h:SetSize(w or 324, 32)
	h.maxW = w or 324
	h.fill = T.PillFill(h, { 0.13, 0.11, 0.22, 0.94 }, 32, "BACKGROUND", 0)
	h.from = T.Text(h, "sub", "muted", "LEFT", "medium")
	h.from:SetPoint("LEFT", h, "LEFT", 14, 0)
	h.arrow = T.Icon(h, "back", 12, "glow", "ARTWORK")
	T.SetIcon(h.arrow, "back", true) -- mirrored: points right (no rotation)
	h.to = T.Text(h, "body", "white", "LEFT", "bold")
	h.via = T.Tag(h, "", { fill = "raised", text = "muted", h = 20, size = "caption", pad = 8 })
	h.via:Hide()
	h:EnableMouse(true)
	T.Tip(h, W.L["Your trip"], function()
		local from, to = h.fromText or W.L["Here"], h.toText or "?"
		if h.viaText then return h.viaText == "zeppelin" and W.Lf("%s to %s. Flying there takes a zeppelin on the way.", from, to) or W.Lf("%s to %s. Flying there takes a boat on the way.", from, to) end
		return W.Lf("%s to %s. From where you stand to where the driver summons you.", from, to)
	end)
	function h.SetMaxWidth(self, mw) self.maxW = mw end
	function h.Set(self, from, to, via)
		from, to = S(from) or W.L["Here"], S(to) or "?"
		from, to = W.PlaceLabel(from), W.PlaceLabel(to) -- (shown only: the places in the client's language, English as before on an English client)
		self.fromText, self.toText, self.viaText = from, to, S(via)
		-- (prep-242 r3 b) a header whose top lies in the window's header row (the Waiting-for-the-driver screen) stops short of
		-- the header's round buttons, so its via tag never lies in their place; the tag then takes its own row (below)
		local maxW = self.maxW
		local pw = N(self:GetParent() and self:GetParent():GetWidth())
		local pt, rel, _, px, py = self:GetPoint(1)
		if pw and pt == "TOPLEFT" and rel == self:GetParent() and N(px) and N(py) and -py < (N(UI.HEAD_ROW) or 44) then
			maxW = math.max(120, math.min(maxW, pw - px - HEAD_REACH))
		end
		local viaW = 0
		if self.viaText then
			self.via:SetTag(crossNoun(self.viaText))
			viaW = (N(self.via:GetWidth()) or 60) + 8
		end
		-- the origin always keeps room for its longest word (a word cannot wrap); the destination gives that back
		local longest, longestTo = 0, 0
		-- (widths from the game's own font, the larger of it and Inter's table: in Chinese, Korean and Russian the
		-- client's font draws "Undercity" wider than the table says)
		local function wide(t, size, weight) return (N(T.FitWidth(nil, t, size, weight)) or 0) / T.FIT.margin end
		for word in from:gmatch("%S+") do longest = math.max(longest, wide(word, "sub", "medium")) end
		for word in to:gmatch("%S+") do longestTo = math.max(longestTo, wide(word, "caption", "bold")) end
		local toW, room
		local function share(tagW)
			-- the destination gives way to the tag: origin minimum, arrow and padding stay
			toW = math.min(wide(to, "body", "bold"), maxW - 120, math.max(30, maxW - 96 - tagW))
			room = maxW - 14 - 14 - 12 - 16 - toW - tagW
			if room < longest + 2 and toW > 30 then
				local give = math.min(longest + 2 - room, toW - 30)
				toW, room = toW - give, room + give
			end
		end
		share(viaW)
		-- (2.4 fix round, HUNT-132) a narrow header (the finding screen's, 204) cannot hold "Undercity", the arrow, the
		-- destination and the tag on one row: a word of the origin or (at its smallest size) of the destination would
		-- be cut. The tag then takes a row of its own under the route and the pill grows by that row; nothing is cut.
		local drop = self.viaText ~= nil and (room < longest + 2 or toW + 2 < longestTo)
		if drop then share(0) end
		-- (2.4 fix round 3) a long origin wraps onto a second line, whole ("Stranglethorn Vale"), never "..."
		room = math.max(30, room)
		local shown = from
		local lines = 1
		if wide(shown, "sub", "medium") > room then lines = T.ParaLines(shown, "sub", "medium", room) end
		self.from:SetWordWrap(lines > 1)
		if lines > 1 then
			self.from:SetWidth(room)
			self.from:SetHeight(math.max(lines * ORIGIN_LINE, wrapH(lines, "sub")))
		else
			self.from:SetWidth(math.max(30, math.min(room, wide(shown, "sub", "medium") + 2)))
			self.from:SetHeight(PILL_H)
		end
		-- (2.8.2) the destination is set and fitted first: when it wraps onto a second line the pill is as tall as those lines
		self.to:SetWidth(toW + 2)
		self.to:SetText(to)
		T.FitOrWrap(self.to) -- shrink first; a name still too long for what the tag leaves wraps
		local toH = self.to.wuberWrapped and math.max(N(T.TextHeight(self.to)) or 0, N(Try(self.to, "GetStringHeight")) or 0) or 0
		local rowH = math.max(PILL_H, math.max(lines * ORIGIN_LINE, wrapH(lines, "sub")) + 4, math.ceil(toH) + 4)
		local pillH = rowH + (drop and VIA_ROW or 0)
		self.from:ClearAllPoints()
		self.from:SetPoint("LEFT", self, "TOPLEFT", 14, -rowH / 2) -- (the route's row is the pill's top part when the tag has its own row)
		if self:GetHeight() ~= pillH then
			self:SetHeight(pillH)
			self.fill:SetHeight(pillH)
		end
		self.from:SetText(shown)
		self.fromShown = shown
		self.viaBelow = drop
		self.arrow:ClearAllPoints()
		self.arrow:SetPoint("LEFT", self.from, "RIGHT", 6, 0)
		self.to:ClearAllPoints()
		self.to:SetPoint("LEFT", self.arrow, "RIGHT", 6, 0)
		local used = 14 + (N(self.from:GetWidth()) or 0) + 6 + 12 + 6 + toW + 2 + 14
		if drop then
			self.via:ClearAllPoints()
			self.via:SetPoint("TOPLEFT", self, "TOPLEFT", 14, -(rowH - 2))
			self.via:Show()
			used = math.max(used, 14 + viaW - 8 + 14)
		elseif self.viaText then
			self.via:ClearAllPoints()
			self.via:SetPoint("LEFT", self.to, "RIGHT", 6, 0)
			self.via:Show()
			used = used + viaW
		else
			self.via:Hide()
		end
		self:SetWidth(math.min(maxW, math.floor(used + 0.5)))
	end
	-- from where the rider stands to `dest`
	function h.Update(self, dest)
		self.dest = dest
		live[self] = true
		self:Set(Mod.RouteFrom(), dest, Mod.Via(dest))
	end
	return h
end

---------------------------------------------------------------------------
-- Leaving a group and the rider's level chip (Confirm, Finding, the Found screen and Done share them)
---------------------------------------------------------------------------

local function leaveGroup()
	local ok
	if type(W.LeaveGroup) == "function" then
		ok = call(W.LeaveGroup)
	else
		local fn = type(C_PartyInfo) == "table" and C_PartyInfo.LeaveParty or nil
		if type(fn) ~= "function" then fn = LeaveParty end
		ok = type(fn) == "function" and pcall(fn)
	end
	if ok then UI.Toast(W.L["You left your group"], "info") else UI.Toast(W.L["Leave your group from your portrait menu"], "warn") end
	W.After(0.5, function() UI.Refresh(true) end)
	return ok and true or false
end

-- The rider's level chip ("Silver rider"); hidden before the first level.
local function tierChip(parent)
	local c = T.Chip(parent, "", "white")
	c:EnableMouse(true)
	T.Tip(c, W.L["Your rider level"], function()
		local tier, rides, _, nextAt = nil, nil, nil, nil
		if type(W.TierProgress) == "function" then tier, rides, _, nextAt = call(W.TierProgress) end
		rides = N(rides)
		if nextAt and rides then
			local n = nextAt - rides
			return W.L["Bronze from 3 rides, Silver from 10, Gold from 25."] .. " " .. W.Plural(n, "%d more ride to the next level.", "%d more rides to the next level.")
		end
		return W.L["Bronze from 3 rides, Silver from 10, Gold from 25. Drivers see your level."]
	end)
	function c.Update(self)
		if not W.Advanced() then
			self:Hide()
			return
		end
		local tier = type(W.Tier) == "function" and N(call(W.Tier)) or 0
		tier = clamp(math.floor(tier or 0), 0, 3)
		if tier < 1 then
			self:Hide()
			return
		end
		local name = type(W.TierName) == "function" and S(call(W.TierName, tier)) or T.TIER[tier].name
		self:SetChip(W.Lf("%s rider", name), T.TIER[tier].colour)
		self:Show()
	end
	c:Hide()
	return c
end
UI.TierChip = tierChip

Mod.leaveGroup, Mod.tierChip = leaveGroup, tierChip

---------------------------------------------------------------------------
-- The bell: watch a place (Home, the drivers' list, Where to? and Done)
---------------------------------------------------------------------------

-- "Tell me when a driver to X comes online" (W.ToggleWatch from Net; W.db.watch by place key).
local function watchKey(place)
	local fn = W.WatchKey or W.PlaceKey
	if type(fn) == "function" then
		local k = call(fn, place)
		if type(k) == "string" and k ~= "" then return k end
	end
	return place and place:lower() or nil
end

local function isWatching(place)
	if not place then return false end
	if type(W.IsWatched) == "function" then return call(W.IsWatched, place) == true end
	local w = W.db and W.db.watch
	if type(w) ~= "table" then return false end
	return w[watchKey(place)] ~= nil or w[place] ~= nil
end
UI.IsWatching = isWatching

local function toggleWatch(place)
	if not place then return end
	local on
	if type(W.ToggleWatch) == "function" then
		on = call(W.ToggleWatch, place)
		if type(on) ~= "boolean" then on = isWatching(place) end
	elseif W.db then
		if type(W.db.watch) ~= "table" then W.db.watch = {} end
		local k = watchKey(place)
		on = not W.db.watch[k]
		W.db.watch[k] = on or nil
		W.Fire("SETTINGS", "watch")
	end
	UI.Toast(on and W.Lf("We'll tell you when a driver to %s comes online", W.PlaceLabel(place)) or W.Lf("No more alerts for %s", W.PlaceLabel(place)), on and "watch" or "info", nil, true) -- the answer to the rider's own click: never held behind a card
	UI.Refresh(true)
	return on
end
UI.ToggleWatch = toggleWatch

local function bellTip(self)
	local place = (type(self) == "table" and self.place) or (ui.filter and ui.filter.place)
	if not place then return W.L["Search for a place first."] end
	if isWatching(place) then return W.Lf("You'll get a note when a driver to %s comes online. Click to stop.", W.PlaceLabel(place)) end
	return W.Lf("Get a note the moment a driver to %s comes online.", W.PlaceLabel(place))
end

Mod.isWatching, Mod.toggleWatch, Mod.bellTip = isWatching, toggleWatch, bellTip

-- the rider moved: shown headers say where from now
local function refreshHeaders()
	for h in pairs(live) do
		if h.dest and h:IsVisible() then h:Update(h.dest) end
	end
end
W.On("ZONE_CHANGED", refreshHeaders)
W.On("ZONE_CHANGED_INDOORS", refreshHeaders)

-- [data]
-- Mod.Data({ view = name, ... }, out) -> out, or nil when there is nothing to show. The views, what each is asked with, and what it says:
--   compare  driver (a driver view), total, line, wait, or info (Mod.DialInfo's numbers): share (0 fly .. 1 summon), better
--            ("fly" "summon" "same"), flyHead flyTime flyCost, sumHead sumTime sumCost sumCostShort (without its net), verdict, line
--   gold     info, or driver and total and wait; place = true on the place page: rows ({ id, text, style, drop }), rate (an offer)
--   route    to, from (none: where the rider stands): from, to, via ("zeppelin" "boat"), viaWord
--   level    the rider's level, none in Simple or before Bronze: tier, text, medal
--   watch    place: the bell as an offer with `on`
--   leave    "Leave group" as an offer
-- All but the offers have tipTitle and tip.
local Views = {}

local function compareInfo(arg)
	if arg.info then return arg.info end
	return arg.driver and Mod.DialInfo(arg.driver, arg.total, arg) or nil
end
local function costWord(copper) return copper > 0 and money(copper) or "0g" end

-- A price beside a time: the time bare, the price "costing 23s". A time alone says "about" when it was worked out.
local function flySide(out, info)
	local secs, cost = info.flySecs, info.flightCost
	out.flyHead, out.flyTime, out.flyCost = S(info.flyHead) or W.L["Fly"], nil, nil
	if info.own and info.own.state == "walk" then
		out.flyTime = W.Lf("In all: at least %s", duration(secs))
		return
	end
	local both = secs and cost and cost > 0
	if secs then out.flyTime = (info.flyAbout and not both) and W.Lf("about %s", duration(secs)) or duration(secs) end
	if cost then out.flyCost = both and W.Lf("costing %s", money(cost)) or money(cost) end
end
local function summonSide(out, info)
	local fare, cost, wait = N(info.fare) or 0, info.flightCost, info.waitKnown and info.wait or nil
	out.sumHead, out.sumTime = W.L["Summon"], nil
	if wait then
		-- (under a minute it says its seconds: "about under a minute" says less and is wider)
		if fare > 0 then out.sumTime = wait >= 60 and duration(wait) or W.Lf("%d sec", math.floor(wait + 0.5))
		else out.sumTime = wait >= 60 and W.Lf("about %s", duration(wait)) or W.Lf("about %d sec", math.floor(wait + 0.5)) end
	elseif info.ahead then
		out.sumTime = W.Lf("%d ahead of you", info.ahead)
	end
	local price, costing = costWord(fare), wait ~= nil and fare > 0
	out.sumCostShort = costing and W.Lf("costing %s", price) or price
	out.sumCost = out.sumCostShort
	if S(info.line) or not (cost and cost > 0) or fare == cost then return end -- (the line under it says the net already)
	local apart = money(math.abs(fare - cost))
	if fare > cost then
		out.sumCost = costing and W.Lf("costing %s (net %s)", price, apart) or W.Lf("%s (net %s)", price, apart)
	else
		out.sumCost = costing and W.Lf("costing %s (saves %s)", price, apart) or W.Lf("%s (saves %s)", price, apart)
	end
end
function Views.compare(arg, out)
	local info = compareInfo(arg)
	if not info then return nil end
	local share, benefit = Mod.Score(info)
	out.share, out.benefit = share, benefit
	out.better = math.abs(benefit) < 1000 and "same" or benefit > 0 and "summon" or "fly"
	flySide(out, info)
	summonSide(out, info)
	out.verdict, out.line = Mod.Verdict(info, benefit), S(info.line)
	out.tipTitle = W.L["Fly or summon?"]
	local mine, theirs = Mod.OwnLines(info)
	if mine then out.tip = mine .. " " .. theirs .. " " .. smallPrint()
	elseif info.flyAbout then out.tip = W.L["Where the knob sits weighs the time a summon saves (at what your time is worth, in Settings) against what it costs more than flying. A flight time with about in front is worked out from the flight paths, not timed."]
	else out.tip = W.L["Where the knob sits weighs the time a summon saves (at what your time is worth, in Settings) against what it costs more than flying."] end
	return out
end

function Views.gold(arg, out)
	local info = compareInfo(arg)
	local model = info and Mod.Gold(info, arg) or nil
	if not model then return nil end
	local rows = out.rows or {}
	out.rows = rows
	for i, r in ipairs(model.rows) do
		local it = rows[i] or {}
		rows[i] = it
		it.id, it.text, it.style, it.drop = i, r.text, r.style, r.drop
	end
	for i = #rows, #model.rows + 1, -1 do rows[i] = nil end
	if model.rate then
		out.rate = out.rate or {}
		out.rate.label, out.rate.act = model.rate, "worth"
	else out.rate = nil end
	out.tipTitle, out.tip = W.L["My time is worth"], model.tip or smallPrint()
	return out
end

function Views.route(arg, out)
	local to = S(arg.to)
	if not to then return nil end
	local from, via = W.PlaceLabel(S(arg.from) or Mod.RouteFrom()), arg.via
	if via == nil then via = Mod.Via(to) end
	to = W.PlaceLabel(to)
	out.from, out.to, out.via, out.viaWord = from, to, S(via), S(via) and crossNoun(via) or nil
	out.tipTitle = W.L["Your trip"]
	if out.via == "zeppelin" then out.tip = W.Lf("%s to %s. Flying there takes a zeppelin on the way.", from, to)
	elseif out.via then out.tip = W.Lf("%s to %s. Flying there takes a boat on the way.", from, to)
	else out.tip = W.Lf("%s to %s. From where you stand to where the driver summons you.", from, to) end
	return out
end

local LEVEL_MEDAL = { "tier_bronze", "tier_silver", "tier_gold" }
function Views.level(_, out)
	if not W.Advanced() then return nil end
	local tier = math.floor(clamp(N(call(W.Tier)) or 0, 0, #LEVEL_MEDAL))
	if tier < 1 then return nil end
	out.tier, out.medal, out.text = tier, LEVEL_MEDAL[tier], W.Lf("%s rider", W.TierName(tier))
	local _, rides, _, nextAt = call(W.TierProgress)
	rides, nextAt = N(rides), N(nextAt)
	out.tipTitle = W.L["Your rider level"]
	out.tip = nextAt and rides
		and W.L["Bronze from 3 rides, Silver from 10, Gold from 25."] .. " " .. W.Plural(nextAt - rides, "%d more ride to the next level.", "%d more rides to the next level.")
		or W.L["Bronze from 3 rides, Silver from 10, Gold from 25. Drivers see your level."]
	return out
end

function Views.watch(arg, out)
	local place = S(arg.place)
	out.label, out.act, out.arg, out.on = W.L["Tell me when a driver comes online"], "watch", place, isWatching(place)
	out.off = not place and W.L["Search for a place first."] or nil
	out.tipTitle, out.tip = out.label, out.off or bellTip(arg)
	return out
end

function Views.leave(_, out)
	out.label, out.act = W.L["Leave group"], "leave"
	out.tipTitle, out.tip = out.label, W.L["Leave your group so the driver can invite you to theirs."]
	return out
end

function Mod.Data(arg, out) return Views[arg.view](arg, out or {}) end

-- [acts]
Mod.Acts = {
	-- leaves the group; toasts what happened. false, "game": only the game's own menu can do it now
	leave = function()
		if leaveGroup() then return true end
		return false, "game"
	end,
	-- the bell of a place, on or off
	watch = function(place)
		if not S(place) then return false, "place" end
		toggleWatch(place)
		return true
	end,
	-- Settings, at "My time is worth"
	worth = function()
		UI.OpenSettings("worth")
		return true
	end,
}
-- [end]
