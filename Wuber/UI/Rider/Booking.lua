-- Module: UI.Rider.Booking
-- Purpose: the shared pieces of a rider's pages: the "Fly or summon" card, "time is gold", the "Brill > Undercity" route, the
--   rider's level, "Leave group" and the bell (watch a place).
-- API: Booking.Data, Booking.Acts, Booking.Dial, Booking.GoldCard, Booking.RouteHeader, Booking.tierChip (UI.TierChip),
--   Booking.Score, Booking.DialInfo, Booking.Verdict, Booking.Gold, Booking.OwnLines, Booking.CrossWord,
--   Booking.Via, Booking.RouteFrom, Booking.Evenly, Booking.leaveGroup, Booking.isWatching, Booking.toggleWatch, Booking.bellTip, UI.IsWatching,
--   UI.ToggleWatch, UI.AlertOffer, UI.AlertsOff (3.0.0: the switch of every alert that is on)
-- Internals: tanh, dialLay, sideLay, placeKnob
-- Uses: UI.Kit
-- Later: (none)
-- Events: listens On ZONE_CHANGED, ZONE_CHANGED_INDOORS, ZONE_CHANGED_NEW_AREA and PLAYER_ENTERING_WORLD (a shown route header follows the rider); fires SETTINGS (watch)
-- Standalone: no
-- Test: tests/ui/rider/booking_test.lua
-- From: new in Wuber 2.3.0, drawn anew in 3.0.0 (tests/v3_riderparts/)
--
-- The parts for a page (each has Fit(width) -> height, so T.Column holds it; none is ever cut):
--   Booking.Dial(parent, w, h): "Fly or summon". dial:Set(info) (nil hides it). In a column it takes its full form. A page that keeps
--     a height for it calls dial:SetSize(w, h) and adds dial.extra; from 88 down it takes a shorter form without the scale.
--   Booking.GoldCard(parent, w): card:Set(Booking.Gold(info, opts)[, room]) -> height, the lowest line left out.
--   Booking.RouteHeader(parent, w): header:Update(dest) (from where you stand, and it follows) or header:Set(from, to, via);
--     header:SetMaxWidth(w); header:SetBare(true): plain words without the pill, for a page's own header row.
--   Booking.tierChip(parent): chip:Update() (hidden in Simple and before Bronze).
-- Their words without a drawing: Booking.Data({ view = ... }) further down.
-- The numbers:
--   Booking.Score(info) -> knob position p (0 = fly, 1 = summon), benefit (copper). Pure:
--     benefit = timeSaved / 3600 * RATE - (fare - flightCost); p = 0.5 + 0.5 * tanh(benefit / 5000)
--     (RATE: 10g an hour, the same for everybody; flightCost unknown counts as 0).
--   Booking.DialInfo(d, total, opts) -> the numbers for one driver (a driver view; total = fare + tip; opts.wait = seconds the
--     summon takes when known, e.g. the ride's eta; else W.SUMMON_SECS for a ready driver) or nil when nothing
--     about flying is known (then there is nothing to compare).
-- The knob moves by SetPoint along the scale: no rotation, no scale (H5).

local _, W = ...
local Mod = W.Module("UI.Rider.Booking", { "UI.Kit" })
local KitMod = W.Mod("UI.Kit")
local N = KitMod.N
local S = KitMod.S
local call = KitMod.call
local clamp = KitMod.clamp
local duration = KitMod.duration
local money = KitMod.money
local ui = KitMod.ui
local T = W.Theme
local UI = W.UI
local FlowMod = W.Mod("Theme.Flow")

-- [data]
-- the crossing's word ("zeppelin" / "boat" stay English in the data, they are compared) as the rider reads it
local function crossNoun(word)
	if word == "zeppelin" then return W.L["zeppelin"] end
	if word == "boat" then return W.L["boat"] end
	return word
end

local SCALE = 5000 -- copper: 50s of benefit moves the knob most of the way
local RATE = 100000 -- (3.0.0) copper: what an hour saved weighs against the fare. No page speaks of it, and no setting changes it.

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
	local benefit = saved / 3600 * RATE - (fare - cost)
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
-- usually about 2 min." for a trip whose flight path the character lacks (info.own). A summon whose wait nobody knows has no time
-- there either: "Summon: 12g · 2 ahead of you."
-- (a time may end in a shortened word with its own full stop, "30 Sek.": the sentence does not add a second one)
local function sentence(words) return (words:gsub("([^.])%.%.$", "%1.")) end
function Mod.OwnLines(info)
	local own = info and info.own
	if not own or own.state ~= "walk" then return nil end
	local from = W.PlaceLabel(own.from)
	local mine = own.about and W.Lf("On your own: fly to %s, about %s, then ride at least %s.", from, duration(own.flight), duration(own.ride))
		or W.Lf("On your own: fly to %s, %s, then ride at least %s.", from, duration(own.flight), duration(own.ride))
	if info.wait then return sentence(mine), sentence(W.Lf("By summon: %s, usually about %s.", money(info.fare), waitText(info.wait))) end
	return sentence(mine), W.L["Summon"] .. ": " .. money(info.fare) .. (info.ahead and " · " .. W.Lf("%d ahead of you", info.ahead) or "") .. "."
end

local function smallPrint()
	return W.L['"About" times are worked out from the flight paths, not timed. Rides are a straight line at mount speed: the real road is longer.']
end

-- What the "time is gold" card says under a comparison, or nil. info = Mod.DialInfo's numbers;
-- opts.place: the place page (no dial above, so the card says the saving itself).
-- Returns { rows = { { text =, style =, drop = n|nil } }, tip = text|nil }; a row with a drop
-- number is left out, highest first, when the screen has no room. (3.0.0) On a driver's page the comparison above says it all: nil.
function Mod.Gold(info, opts)
	local own = info and info.own
	if not own or not W.TIMEGOLD_ON or not (opts and opts.place) then return nil end
	if own.state == "unchecked" then
		return { rows = { { text = W.L["Open a flight map here once and Wuber can compare flying with a summon."], style = "muted" } } }
	end
	local saved = atLeast(info.timeSaved)
	if saved < MIN_SAVED or (info.crossing and own.state == "known") then return nil end
	local rows, tip = {}, nil
	if own.state == "walk" then
		local mine, theirs = Mod.OwnLines(info)
		rows[1] = { text = mine, style = "muted", drop = 1 }
		rows[2] = { text = theirs, style = "muted", drop = 2 }
		rows[3] = { text = W.Lf("Saves at least %s", duration(saved)), style = "head" }
		local after = own.next and " " .. W.Lf("Next time, fly here: about %s from %s.", duration(own.next), W.PlaceLabel(own.nextFrom)) or ""
		tip = mine .. " " .. theirs .. after .. " " .. smallPrint()
	else
		rows[1] = { text = info.flyAbout and W.Lf("Summon is about %s faster", duration(info.timeSaved)) or W.Lf("Summon is %s faster", duration(info.timeSaved)), style = "head" }
	end
	return { rows = rows, tip = tip }
end

-- The numbers for one driver, or nil when nothing about flying is known.
function Mod.DialInfo(d, total, opts)
	if type(d) ~= "table" or not S(d.dest) then return nil end
	opts = opts or {}
	-- (2.7.0) the destination's flight path is not this character's: fly to the nearest one, then ride
	local own = type(W.OwnWay) == "function" and call(W.OwnWay, d.dest) or nil
	local ready = call(UI.SummonWait)
	local wait, waitKnown = N(opts.wait), false
	local open = d.state == nil or d.state == "open" -- (numbers made by hand have no state)
	local before = N(d.ahead) or 0
	if wait then
		waitKnown = true
	elseif open and N(d.queue) == 0 and before == 0 then
		wait, waitKnown = ready, true
	end
	local ahead = open and before >= 1 and before or nil
	local takes = wait or (before + 1) * ready -- (the riders before you are summoned first)
	if type(own) == "table" and own.state == "walk" then
		local saved = atLeast(own.total - takes)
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
	local info = {
		own = own, ready = ready,
		dest = d.dest, flySecs = flySecs, flyAbout = flyAbout, flightCost = flyCost, fare = N(total) or N(d.price) or 0,
		crossing = crossing, flyHead = crossing and ((flyCost or 0) > 0 and (crossing == "zeppelin" and W.L["Fly + zeppelin"] or W.L["Fly + boat"]) or (crossing == "zeppelin" and W.L["Zeppelin"] or W.L["Boat"])) or nil,
		wait = wait, waitKnown = waitKnown, ahead = ahead,
		timeSaved = flySecs and math.max(0, flySecs - takes) or 0,
		line = opts.line,
	}
	return info
end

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

-- (3.0.0) Every bell that is on: { place, ... }, W.WATCH_ANY first (the others by name).
local function alertsOn()
	local out, any = {}, isWatching(W.WATCH_ANY)
	for k in pairs(W.db and type(W.db.watch) == "table" and W.db.watch or {}) do
		if k ~= W.WATCH_ANY and isWatching(k) then
			local p = call(W.ExactPlace, k)
			out[#out + 1] = type(p) == "table" and S(p.name) or k
		end
	end
	table.sort(out)
	if any then table.insert(out, 1, W.WATCH_ANY) end
	return out
end

local function bellTip(self)
	local place = (type(self) == "table" and self.place) or (ui.filter and ui.filter.place)
	if not place then return W.L["Search for a place first."] end
	if place == W.WATCH_ANY then return isWatching(place) and W.L["We'll tell you when one's online"] or nil end -- (any driver: no place to name)
	if isWatching(place) then return W.Lf("You'll get a note when a driver to %s comes online. Click to stop.", W.PlaceLabel(place)) end
	return W.Lf("Get a note the moment a driver to %s comes online.", W.PlaceLabel(place))
end

---------------------------------------------------------------------------
-- What the pages ask for
---------------------------------------------------------------------------

-- Mod.Data({ view = name, ... }, out) -> out, or nil when there is nothing to show. The views, what each is asked with, and what it says:
--   compare  driver (a driver view), total, line, wait, or info (Mod.DialInfo's numbers): share (0 fly .. 1 summon), better
--            ("fly" "summon" "same"), flyHead flyTime flyCost, sumHead sumTime sumCost sumCostShort (without its net), verdict, line,
--            again (the line says only what the verdict says: a small card leaves it out, the tooltip has it)
--   gold     info, or driver and total and wait, and place = true (the place page): rows ({ id, text, style, drop })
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
	if cost then out.flyCost = both and W.Lf("costing %s", money(cost)) or cost > 0 and money(cost) or W.LC("price", "free") end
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
	-- ("Flying is 3g 77s cheaper, 3 min slower" and "Summon is 3 min faster · Net 3g 77s vs flying" are one thing said twice)
	out.again = out.line ~= nil and out.better == "fly" and info.flightCost ~= nil and (N(info.fare) or 0) > info.flightCost
	local headTip = W.L["Fly or summon?"]
	out.tipTitle = headTip
	local mine, theirs = Mod.OwnLines(info)
	if mine then out.tip = mine .. " " .. theirs .. " " .. smallPrint()
	elseif info.flyAbout then out.tip = W.L["Where the knob sits weighs the time a summon saves against what it costs more than flying. A flight time with about in front is worked out from the flight paths, not timed."]
	else out.tip = W.L["Where the knob sits weighs the time a summon saves against what it costs more than flying."] end
	if out.line then out.tip = out.line .. "\n" .. out.tip end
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
	local headTip = W.L["Fly or summon?"]
	out.tipTitle, out.tip = headTip, model.tip or smallPrint()
	return out
end

function Views.route(arg, out)
	local to = S(arg.to)
	if not to then return nil end
	-- (3.0.0) the crossing is said only when it is asked for (h:Set): beside a summon "zeppelin" reads as what the player gets
	local from, via = W.PlaceLabel(S(arg.from) or Mod.RouteFrom()), arg.via
	to = W.PlaceLabel(to)
	out.from, out.to, out.via, out.viaWord = from, to, S(via), S(via) and crossNoun(via) or nil
	local headTip = W.L["Your trip"]
	out.tipTitle = headTip
	if out.via == "zeppelin" then out.tip = W.Lf("%s to %s. Flying there takes a zeppelin on the way.", from, to)
	elseif out.via then out.tip = W.Lf("%s to %s. Flying there takes a boat on the way.", from, to)
	else out.tip = W.Lf("%s to %s. From where you stand to where the driver summons you.", from, to) end
	return out
end

local LEVEL_MEDAL = { "tier_bronze", "tier_silver", "tier_gold" }
function Views.level(_, out)
	if not W.Advanced() then return nil end
	local level = N(call(W.Tier)) or 0
	local tier = math.floor(clamp(level, 0, #LEVEL_MEDAL))
	if tier < 1 then return nil end
	out.tier, out.medal, out.text = tier, LEVEL_MEDAL[tier], W.Lf("%s rider", W.TierName(tier))
	local rides, nextAt
	if level == tier and tier < #LEVEL_MEDAL then
		local _, n, _, at = call(W.TierProgress)
		rides, nextAt = N(n), N(at)
	end
	local headTip = W.L["Your rider level"]
	out.tipTitle = headTip
	out.tip = nextAt and rides
		and W.L["Bronze from 3 rides, Silver from 10, Gold from 25."] .. " " .. W.Plural(nextAt - rides, "%d more ride to the next level.", "%d more rides to the next level.")
		or W.L["Bronze from 3 rides, Silver from 10, Gold from 25. Drivers see your level."]
	return out
end

function Views.watch(arg, out)
	local place = S(arg.place)
	local headTip = W.L["Tell me when a driver comes online"] -- (the bell is a picture: these words are its tooltip's head)
	out.label, out.act, out.arg, out.on = headTip, "watch", place, isWatching(place)
	out.off = not place and W.L["Search for a place first."] or nil
	out.tipTitle, out.tip = out.label, out.off or bellTip(arg)
	return out
end

function Views.leave(_, out)
	out.label, out.act = W.L["Leave group"], "leave"
	local leaveTip = W.L["Leave your group so the driver can invite you to theirs."]
	out.tipTitle, out.tip = out.label, leaveTip
	return out
end

function Mod.Data(arg, out) return Views[arg.view](arg, out or {}) end

-- [acts]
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
	local said
	if place == W.WATCH_ANY then -- (3.0.0) any driver: no place to name
		said = on and W.L["We'll tell you when one's online"] or W.L["Tell me when a driver opens"] .. " \194\183 " .. W.L["off"]
	else
		said = on and W.Lf("We'll tell you when a driver to %s comes online", W.PlaceLabel(place)) or W.Lf("No more alerts for %s", W.PlaceLabel(place))
	end
	UI.Toast(said, on and "watch" or "info", nil, true) -- the answer to the rider's own click: never held behind a card
	UI.Refresh(true)
	return on
end

-- (3.0.0) UI.AlertOffer(old) -> the offer "Turn alert off" (act "alertsOff"), nil while no bell is on. For a page that has no bell of its own
-- on it: drivers are listed, and the alert would have no switch.
function UI.AlertOffer(old)
	local on = alertsOn()
	if #on == 0 then return nil end
	local o = old or {}
	local headTip = W.L["Tell me when a driver comes online"]
	o.label, o.act, o.arg, o.icon = W.L["Turn alert off"], "alertsOff", nil, "bell"
	o.tipTitle, o.tip = headTip, bellTip({ place = on[1] })
	return o
end

-- The bells of these places go off (nil: every one that is on). Says so, as the answer to the player's click. -> true: one was on
function UI.AlertsOff(places)
	local gone = {}
	for _, place in ipairs(places or alertsOn()) do
		if isWatching(place) then
			W.ToggleWatch(place)
			gone[#gone + 1] = place
		end
	end
	if #gone == 0 then return false end
	UI.Toast(#gone == 1 and gone[1] ~= W.WATCH_ANY and W.Lf("No more alerts for %s", W.PlaceLabel(gone[1]))
		or W.L["Tell me when a driver opens"] .. " \194\183 " .. W.L["off"], "info", nil, true)
	UI.Refresh(true)
	return true
end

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
}

-- [draw]
-- a part that lies on a map, a bar or bare glass brings a ground of its own: a small floating pill of the look's glass
local function floating(frame)
	frame.surface = T.Surface(frame, "float")
	if frame.surface.shadow then frame.surface.shadow:SetShown(false) end
	return frame.surface
end
-- widths: what the words of the two sides ask for, while they are tried on one, two or four lines (dialLay forgets them when words or
-- letters change)
local widths = {}
local function forget() for fs in pairs(widths) do widths[fs] = nil end end
local function widthOf(fs)
	local w = widths[fs]
	if not w then
		w = FlowMod.Need(fs)
		widths[fs] = w
	end
	return w
end
local function set(fs, words) -- words, or nil: out of the way
	fs:SetText(words or "")
	fs:SetShown(words ~= nil)
end

---------------------------------------------------------------------------
-- Fly or summon: two sides, a scale between them, and what it comes to
---------------------------------------------------------------------------

-- beside: the least room between the sides; short: a page that keeps this height for it or less gets the short form (no scale,
-- smaller times, each price beside its time where both go on one line, no quiet line that only repeats the verdict), and at flat or
-- less all a side says is one line where that fits; join: between the words of such a line
local SCALE_LOOK = { flat = 64, h = 4, knob = 14, mark = 10, beside = 16, up = 3, scale = 10, verdict = 9, line = 3, short = 88, join = 6 }
local COMPARE_FIELDS = { "again", "share", "better", "flyHead", "flyTime", "flyCost", "sumHead", "sumTime", "sumCost", "sumCostShort", "verdict", "line" }

local function placeKnob(dial, p)
	dial.p = p
	local wide = N(dial.scale:GetWidth()) or 0
	if wide <= 0 then return end
	local half = SCALE_LOOK.knob / 2
	local x, middle = half + p * (wide - 2 * half), wide / 2
	dial.knob:SetPoint("CENTER", dial.scale, "LEFT", x, 0)
	-- the scale fills from its middle ("about the same") to the knob
	local far = math.abs(x - middle)
	dial.fill:SetShown(far > half)
	dial.fill:SetWidth(math.max(SCALE_LOOK.h, far))
	T.PlaceOnce(dial.fill, x < middle and "RIGHT" or "LEFT", dial.scale, "CENTER", 0, 0)
end

-- One side's words from the top. first: the first of its words that stand together on one line, the last one of the side (4: each has
-- a line of its own).
local function sideLay(dial, side, edge, x, width, first)
	local rows, y = dial.rows, 0
	for i, fs in ipairs(side) do
		if i >= first then
			fs:SetWidth(widthOf(fs))
		elseif rows[i] > 0 then
			T.FitPart(fs, width)
			T.PlaceOnce(fs, "TOP" .. edge, dial, "TOP" .. edge, x, -(rows.top + y))
			y = y + rows[i] + SCALE_LOOK.up
		end
	end
	local from, to, step = first, 3, 1
	if edge == "RIGHT" then from, to, step = 3, first, -1 end
	for i = from, to, step do -- (they read from left to right on both sides, and stand on one line however tall each is)
		local fs = side[i]
		if widthOf(fs) > 0 then
			T.PlaceOnce(fs, "BOTTOM" .. edge, dial, "TOP" .. edge, x, -(rows.top + y + rows[first] - (i == 2 and 0 or 1)))
			x = x + step * (widthOf(fs) + SCALE_LOOK.join)
		end
	end
end

-- how wide a side's words are, with those from first on one line
local function sideNeed(side, first)
	local need, line = 0, -SCALE_LOOK.join
	for i, fs in ipairs(side) do
		local wide = widthOf(fs)
		if i < first then need = math.max(need, wide)
		elseif wide > 0 then line = line + SCALE_LOOK.join + wide end
	end
	return math.max(need, line)
end

-- Mod.Evenly(fs, width) -> height: words in the middle. More than one line are about as long as each other, never one word alone, and
-- never a line more for it.
local EVEN = 1.16
function Mod.Evenly(fs, width)
	local high, need = T.FitPart(fs, width), T.FitWidth(fs, fs.wuberText or "")
	if need <= width then return high end
	if T.FitPart(fs, math.min(width, math.ceil(need / math.ceil(need / width) * EVEN))) <= high then return high end
	return T.FitPart(fs, width)
end

-- lays the words out at this width (least: the height the page has kept for it) -> how tall it is
local function dialLay(dial, width, least)
	local d, tight = dial.data, dial.tight
	if not d then return 0 end
	local pad = T.Look("pad.card")
	local flat = tight and least and least <= SCALE_LOOK.flat
	local inner = math.max(1, width - 2 * pad)
	local fly, sum = dial.sides[1], dial.sides[2]
	local costAt = d.sumTime and sum[3] or sum[2]
	local function holds(n) return sideNeed(fly, n) + SCALE_LOOK.beside + sideNeed(sum, n) <= inner end
	local want = tight and (least and least <= SCALE_LOOK.flat and 1 or 2) or 4
	-- the net amount steps aside where the price would need another line for it
	costAt:SetText(d.sumCost)
	forget()
	if d.sumCost ~= d.sumCostShort and not holds(want) then
		costAt:SetText(d.sumCostShort)
		widths[costAt] = nil
	end
	local first = want
	while first < 4 and not holds(first) do first = first == 1 and 2 or 4 end
	local wide = T.FlowShare({ sideNeed(fly, first), sideNeed(sum, first) }, inner, { gap = SCALE_LOOK.beside })
	local rows = dial.rows
	for i = 1, 3 do rows[i] = math.max(T.FitPart(fly[i], wide[1]), T.FitPart(sum[i], wide[2])) end
	forget() -- (a long word may have been drawn smaller)
	for i = first + 1, 3 do rows[first], rows[i] = math.max(rows[first], rows[i]), 0 end
	-- (the verdict stands in the middle: it may come a little nearer to the card's sides than the words at the sides)
	local verdictH, under = Mod.Evenly(dial.verdict, width - 2 * T.Look("gap.usual")), SCALE_LOOK.line
	local lineH = d.line and not (tight and d.again) and Mod.Evenly(dial.line, inner) + under or 0
	local sidesH = rows[1] + (rows[2] > 0 and SCALE_LOOK.up + rows[2] or 0) + (rows[3] > 0 and SCALE_LOOK.up + rows[3] or 0)
	local scaleH = tight and 0 or SCALE_LOOK.scale + SCALE_LOOK.knob
	local gap = tight and T.Look("gap.usual") or SCALE_LOOK.verdict
	local high = 2 * pad + sidesH + scaleH + gap + verdictH + lineH
	-- (a flat card too tall for its quiet line does without: the two prices above say what it says)
	if flat and lineH > 0 and high > least then high, lineH = high - lineH, 0 end
	dial.line:SetShown(lineH > 0)
	rows.top = pad + math.max(0, math.floor(((least or 0) - high) / 2))
	sideLay(dial, fly, "LEFT", pad, wide[1], first)
	sideLay(dial, sum, "RIGHT", -pad, wide[2], first)
	local y = rows.top + sidesH
	dial.scale:SetShown(not tight)
	if not tight then
		T.PlaceOnce(dial.scale, "TOPLEFT", dial, "TOPLEFT", pad, -(y + SCALE_LOOK.scale + (SCALE_LOOK.knob - SCALE_LOOK.h) / 2))
		dial.scale:Fit(inner)
		y = y + scaleH
	end
	T.PlaceOnce(dial.verdict, "TOP", dial, "TOP", 0, -(y + gap))
	T.PlaceOnce(dial.line, "TOP", dial, "TOP", 0, -(y + gap + verdictH + under))
	if dial.p then placeKnob(dial, dial.p) end
	return math.ceil(high)
end

-- Mod.Dial(parent, w, h) -> dial. dial:Set(info) (Mod.DialInfo's numbers; nil hides it). In a column it is as tall as its words
-- (dial:Fit). dial:SetSize(w, h) for a page that keeps a height for it: dial.extra is what its words need beyond that, and a
-- page that keeps no more than SCALE_LOOK.short gets the short form. dial.brief = true: the short form in a column too.
function Mod.Dial(parent, w, h)
	local dial = CreateFrame("Frame", nil, parent)
	T.Surface(dial, "plain")
	local function side(justify)
		return { T.Text(dial, "sub", "quiet", justify, "medium"), T.Text(dial, "heading", "white", justify, "bold"), T.Text(dial, "sub", "fare", justify, "medium") }
	end
	local fly, sum = side("LEFT"), side("RIGHT")
	dial.sides, dial.rows = { fly, sum }, {}
	dial.flyHead, dial.flyText, dial.flyCost = fly[1], fly[2], fly[3]
	dial.sumHead, dial.summonText, dial.sumCost = sum[1], sum[2], sum[3]
	dial.scale = T.Bar(dial, 100, SCALE_LOOK.h, "accent")
	dial.top = CreateFrame("Frame", nil, dial.scale) -- (over the bar and its fill)
	dial.top:SetAllPoints(dial.scale)
	dial.mark = T.Line(dial.scale, "quiet", 0.5)
	dial.mark:SetSize(1, SCALE_LOOK.mark)
	dial.mark:SetPoint("CENTER", dial.scale, "CENTER")
	dial.fill = CreateFrame("Frame", nil, dial.scale)
	dial.fill:SetHeight(SCALE_LOOK.h)
	T.PillFill(dial.fill, "accent", SCALE_LOOK.h, "ARTWORK", 0)
	dial.top:SetFrameLevel((N(dial.fill:GetFrameLevel()) or 0) + 1)
	dial.knob = T.Circle(dial.top, SCALE_LOOK.knob, "white", "OVERLAY")
	local function paintKnob() dial.knob:SetVertexColor(T.RGB(T.IsLight() and "accent" or "white")) end -- ("white" is the ink there)
	paintKnob()
	T.OnTheme(dial.knob, paintKnob)
	dial.verdict, dial.line = T.Text(dial, "body", "white", "CENTER", "bold"), T.Text(dial, "sub", "quiet", "CENTER", "regular")
	dial:EnableMouse(true)
	T.Tip(dial, function() return dial.data and dial.data.tipTitle end, function() return dial.data and dial.data.tip end)

	local size = dial.SetSize
	local function form(self, tight)
		if self.tight == tight then return end
		self.tight = tight
		T.SetFont(self.flyText, tight and "body" or "heading", "bold")
		T.SetFont(self.summonText, tight and "body" or "heading", "bold")
	end
	function dial.SetSize(self, ww, hh)
		self.baseW, self.baseH = ww, hh
		form(self, hh <= SCALE_LOOK.short)
		self.extra = math.max(0, dialLay(self, ww, hh) - hh)
		size(self, ww, hh + self.extra)
		-- (what the in-game check's row confirm_dial_zeppelin reads until it knows the new pages: drop, the room that is no line of the verdict)
		local lines = N(self.verdict:GetNumLines()) or 1
		self.verdict.wuberWrapped = lines > 1
		self.drop = self.extra - (lines > 1 and T.TextHeight(self.verdict, lines) - T.TextHeight(self.verdict, 1) or 0)
	end
	function dial.Fit(self, ww)
		self.baseH, self.extra = nil, nil
		form(self, self.brief == true)
		local high = dialLay(self, ww)
		size(self, ww, high)
		self.baseW = ww
		return high
	end
	function dial.Set(self, info)
		self.info = info
		self.data = info and Mod.Data({ view = "compare", info = info }, self.kept) or nil
		local d = self.data
		if not d then
			self:Hide()
			return
		end
		self.kept = d
		if T.Changed(self, d, COMPARE_FIELDS) then
			self.brief = nil -- (how much the short form saves is asked again)
			for i, words in ipairs({ { d.flyHead, d.flyTime, d.flyCost }, { d.sumHead, d.sumTime, d.sumCost } }) do
				local fs, mine = self.sides[i], i == 1 and "fly" or "summon"
				-- (a price without a time stands in the time's place)
				set(fs[1], words[1])
				set(fs[2], words[2] or words[3])
				set(fs[3], words[2] and words[3] or nil)
				fs[2]:SetTextColor(T.RGB(not words[2] and "fare" or (d.better == mine or d.better == "same") and "white" or "quiet"))
			end
			set(self.verdict, d.verdict)
			set(self.line, d.line)
		end
		if self.baseH then self:SetSize(self.baseW, self.baseH) else self:Fit(self.baseW) end
		self:Show()
		local was = self.p
		self.target = d.share
		-- (never a slide left behind: it would drag the knob to where the last driver had it)
		local from = was and T.MayMove(self) ~= "off" and was or d.share
		T.Tween(self.knob, from, d.share, function(_, v) placeKnob(self, v) end)
	end
	dial:Hide()
	dial:SetSize(w or 324, h or 88)
	return dial
end

---------------------------------------------------------------------------
-- "Time is gold": the lines under a comparison
---------------------------------------------------------------------------

local GOLD_STYLE = {
	head = { size = "heading", colour = "white", weight = "bold" },
	muted = { size = "sub", colour = "quiet", weight = "regular" },
}
local GOLD_GAP = 5
local GOLD_NEAR, GOLD_NEW = 3, 7 -- (the lines stand in groups: more room over the saving after quiet lines, less inside a group)

-- Mod.GoldCard(parent, width) -> card. card:Set(model, room) (Mod.Gold's model) shows what fits in room: less air, then the rows
-- with a drop number, highest first. Returns its height and the lowest drop number left out; nil and
-- hidden without a model, or when not even its short form fits. In a column (card:Fit) nothing is left out.
function Mod.GoldCard(parent, width)
	local f = CreateFrame("Frame", nil, parent)
	T.Surface(f, "plain")
	f.lines = {}
	f:EnableMouse(true)
	T.Tip(f, function() return f.tipTitle end, function() return f.tip end)

	local function lay(self, wide, room)
		local model, pad = self.model, T.Look("pad.card")
		local inner, shown, side = wide - 2 * pad, {}, pad
		for i, r in ipairs(model.rows) do
			shown[i] = { fs = self.lines[i], drop = r.drop, h = r.style == "muted" and T.FitPart(self.lines[i], inner) or Mod.Evenly(self.lines[i], inner), over = r.style ~= "muted" and GOLD_NEW or GOLD_NEAR }
		end
		local function total()
			local h = 2 * pad - GOLD_GAP
			for i, r in ipairs(shown) do h = h + r.h + (i > 1 and r.over or GOLD_GAP) end
			return h
		end
		local lost -- (the lowest drop number left out: the most wanted line the room did not hold)
		while N(room) and total() > room do
			local worst
			for i, r in ipairs(shown) do
				if r.drop and (not worst or r.drop > shown[worst].drop) then worst = i end
			end
			if pad > T.Look("gap.usual") then
				pad = T.Look("gap.usual") -- (air goes before words)
			elseif worst then
				lost = shown[worst].drop
				table.remove(shown, worst)
			else
				return nil
			end
		end
		for i = 1, #self.lines do self.lines[i]:Hide() end
		local y = pad
		for i, r in ipairs(shown) do
			if i > 1 then y = y + r.over end
			T.PlaceOnce(r.fs, "TOPLEFT", self, "TOPLEFT", side, -y)
			r.fs:Show()
			y = y + r.h
		end
		self:SetSize(wide, total())
		return total(), lost
	end
	function f.Set(self, model, room)
		self.model = model
		if not model then
			self:Hide()
			return nil
		end
		for i, r in ipairs(model.rows) do
			local fs, st = self.lines[i], GOLD_STYLE[r.style]
			if not fs then
				fs = T.Text(self, st.size, st.colour, "LEFT", st.weight)
				self.lines[i] = fs
			elseif fs.style ~= r.style then
				T.SetFont(fs, st.size, st.weight)
				fs:SetTextColor(T.RGB(st.colour))
			end
			fs.style = r.style
			fs:SetText(r.text)
		end
		for i = #model.rows + 1, #self.lines do self.lines[i]:Hide() end
		local headTip = W.L["Fly or summon?"]
		self.tipTitle, self.tip = model.tipTitle or headTip, model.tip or smallPrint()
		local h, lost = lay(self, width, room)
		self:SetShown(h ~= nil)
		return h, lost
	end
	function f.Fit(self, wide)
		width = wide
		return self.model and lay(self, wide) or 0
	end
	f:SetSize(width, 40)
	f:Hide()
	return f
end

---------------------------------------------------------------------------
-- The route: "Brill > Undercity  zeppelin"
---------------------------------------------------------------------------

local live = setmetatable({}, { __mode = "k" }) -- headers that follow the rider

local ROUTE = { h = 32, pad = 14, sign = 9, gap = 7, air = 5, tag = 2 }
-- (prep-242 r3 b) from the window's right edge: 16 edge + the x and the cog (32 + 8 each) + the fold button (48 + 8) + 6 clear
local HEAD_REACH = 16 + 2 * (32 + 8) + 48 + 8 + 6
local ROUTE_FIELDS = { "from", "to", "via", "viaWord" }

-- Mod.RouteHeader(parent, w) -> h, as wide as its words, at most w. h:Update(dest): from where the rider stands, and it follows;
-- h:Set(from, to, via); h:SetMaxWidth(w); h:SetBare(on): without its ground, for a page's own header row (else it is a pill
-- that can lie on a map). Nothing is ever cut: the first name wraps, then the crossing goes under the route,
-- then the second name wraps, and in a very narrow place it goes under the first.
function Mod.RouteHeader(parent, w)
	local h = CreateFrame("Frame", nil, parent)
	h:SetSize(w or 324, ROUTE.h)
	h.maxW = w or 324
	floating(h)
	h.from, h.to = T.Text(h, "sub", "quiet", "LEFT", "medium"), T.Text(h, "body", "white", "LEFT", "bold")
	h.arrow = T.Icon(h, "chevron", ROUTE.sign * 1.5, "accent", "ARTWORK") -- (the picture has air round the sign)
	h.via = CreateFrame("Frame", nil, h)
	h.via.label = T.Text(h.via, "sub", "crossing", "LEFT", "medium")
	h.via.label:SetPoint("LEFT", h.via, "LEFT")
	h.via:Hide()
	h:EnableMouse(true)
	T.Tip(h, W.L["Your trip"], function() return h.data and h.data.tip end)

	local function lay(self)
		local d = self.data
		if not d then return end
		local maxW, pad = self.maxW, self.bare and 0 or ROUTE.pad
		-- a header whose top lies in the window's header row stops short of the round buttons there
		local host = self:GetParent()
		local pw, pt, rel, _, px, py = N(host and host:GetWidth()), self:GetPoint(1)
		if pw and pt == "TOPLEFT" and rel == host and N(px) and N(py) and -py < (N(UI.HEAD_ROW) or 44) then
			maxW = math.max(120, math.min(maxW, pw - px - HEAD_REACH))
		end
		local sign = ROUTE.sign + 2 * ROUTE.gap
		local fromW, fromMin = FlowMod.Need(self.from)
		local toW, toMin = FlowMod.Need(self.to)
		local viaW = d.via and (FlowMod.Need(self.via.label)) or 0
		local room = maxW - 2 * pad - sign
		-- no row holds the longest word of each name: the place the ride goes to stands under where it starts
		local stacked = fromMin + toMin > room
		local start = pad + (stacked and ROUTE.sign + ROUTE.gap or fromW + sign) -- (where its name begins)
		local below
		if stacked then
			fromW, toW = math.min(fromW, maxW - 2 * pad), math.min(toW, maxW - pad - start)
			below = start + toW + ROUTE.gap + viaW > maxW - pad
		else
			local beside = d.via and room - ROUTE.gap - viaW or room -- (what the names have with the crossing beside them)
			below = fromMin + toW > beside
			if not below then
				fromW = math.min(fromW, beside - toW)
				start = pad + fromW + sign
			elseif fromW + toW > room then
				-- the names share the room: each keeps its longest word, then the place the ride goes to keeps its line
				toW = math.min(toW, math.max(toMin, room - fromMin))
				fromW = room - toW
				start = pad + fromW + sign
			end
		end
		below = d.via ~= nil and below
		local fromH, toH = T.FitPart(self.from, fromW), T.FitPart(self.to, toW)
		local viaH = d.via and T.FitPart(self.via.label, viaW) or 0
		local rowH, mid, fromMid
		local toMid, pairTop -- (beside a first name of two lines the crossing goes under the second, not under both)
		local pairH = below and not stacked and fromH > toH and start + viaW <= maxW - pad and toH + ROUTE.tag + viaH or nil
		-- (and beside a second name of two lines under the first, where it is no wider than that: the arrow comes next)
		local pairF = below and not stacked and toH > fromH * 1.5 and pad + viaW <= start - sign and fromH + ROUTE.tag + viaH or nil
		if stacked then
			fromMid = -(ROUTE.air + fromH / 2)
			mid = -(ROUTE.air + fromH + ROUTE.tag + toH / 2)
			rowH = ROUTE.air * 2 + fromH + ROUTE.tag + toH
		else
			rowH = math.max(self.bare and 0 or ROUTE.h, math.max(pairF or fromH, pairH or toH) + 2 * ROUTE.air)
			mid = -rowH / 2
			fromMid = mid
			if pairH then
				pairTop = (rowH - pairH) / 2
				toMid = -(pairTop + toH / 2)
			elseif pairF then
				pairTop = (rowH - pairF) / 2
				fromMid = -(pairTop + fromH / 2)
			end
		end
		local high = rowH + (below and not (pairH or pairF) and viaH + ROUTE.tag or 0)
		T.PlaceOnce(self.from, "LEFT", self, "TOPLEFT", pad, fromMid)
		T.PlaceOnce(self.arrow, "CENTER", self, "TOPLEFT", stacked and pad + ROUTE.sign / 2 or start - sign / 2 - 2, mid)
		T.PlaceOnce(self.to, "LEFT", self, "TOPLEFT", start, toMid or mid)
		local used = math.max(pad + fromW, start + toW) - pad
		self.via:SetShown(d.via ~= nil)
		if d.via then
			self.via:SetSize(viaW, viaH)
			if pairH then
				T.PlaceOnce(self.via, "TOPLEFT", self, "TOPLEFT", start, -(pairTop + toH + ROUTE.tag))
				used = math.max(used, start - pad + viaW)
			elseif pairF then
				T.PlaceOnce(self.via, "TOPLEFT", self, "TOPLEFT", pad, -(pairTop + fromH + ROUTE.tag))
			elseif below then
				T.PlaceOnce(self.via, "TOPLEFT", self, "TOPLEFT", stacked and start or pad, -(rowH - ROUTE.air))
				used = math.max(used, (stacked and start - pad or 0) + viaW)
			else
				T.PlaceOnce(self.via, "LEFT", self, "TOPLEFT", start + toW + ROUTE.gap, mid)
				used = math.max(used, start - pad + toW + ROUTE.gap + viaW)
			end
		end
		self.stacked = stacked -- (a page may say it another way: UI.Rider.Confirm)
		self.viaBelow, self.natural = below, math.ceil(used + 2 * pad)
		self:SetSize(math.min(maxW, self.natural), high)
	end
	local function show(self, arg)
		arg.view = "route"
		self.data = Mod.Data(arg, self.data)
		local d = self.data
		self.fromText, self.toText, self.viaText = d.from, d.to, d.via
		if T.Changed(self, d, ROUTE_FIELDS) then
			self.from:SetText(d.from)
			self.to:SetText(d.to)
			self.via.label:SetText(d.viaWord or "")
		end
		lay(self)
	end
	function h.SetMaxWidth(self, mw) self.maxW = mw end
	function h.SetBare(self, on)
		self.bare = on and true or false
		self.surface:SetShown(not self.bare)
		lay(self)
	end
	function h.Fit(self, width)
		self.maxW = width
		lay(self)
		return self:GetHeight()
	end
	function h.flowNeed(self) return self.natural or 0 end
	function h.Set(self, from, to, via)
		self.dest, live[self] = nil, nil -- (it follows nobody now)
		show(self, { from = S(from) or W.L["Here"], to = S(to) or "?", via = via or false })
	end
	function h.Update(self, dest)
		self.dest = dest
		live[self] = true
		show(self, { to = S(dest) or "?" })
	end
	return h
end

---------------------------------------------------------------------------
-- The rider's level: its medal and "Silver rider"
---------------------------------------------------------------------------

local LEVEL = { h = 24, medal = 16, pad = 5, gap = 5, tail = 10 }
local LEVEL_FIELDS = { "text", "medal" }
local function tierChip(parent)
	local c = CreateFrame("Frame", nil, parent)
	c:SetSize(60, LEVEL.h)
	floating(c)
	c.medal = T.Icon(c, "tier_bronze", LEVEL.medal, { 1, 1, 1 }, "ARTWORK")
	c.medal:SetPoint("LEFT", c, "LEFT", LEVEL.pad, 0)
	c.label = T.Text(c, "sub", "white", "LEFT", "medium")
	c.label:SetPoint("LEFT", c.medal, "RIGHT", LEVEL.gap, 0)
	c:EnableMouse(true)
	T.Tip(c, W.L["Your rider level"], function() return c.data and c.data.tip end)
	-- other words in it ("Silver" where "Silver rider" has no room), until the next Update
	function c.SetChip(self, words)
		self.other = words ~= (self.data and self.data.text)
		self.label:SetText(words)
		self:SetWidth(math.ceil(LEVEL.pad + LEVEL.medal + LEVEL.gap + (FlowMod.Need(self.label)) + LEVEL.tail))
	end
	function c.Update(self)
		self.data = Mod.Data({ view = "level" }, self.data)
		if not self.data then
			self:Hide()
			return
		end
		if T.Changed(self, self.data, LEVEL_FIELDS) or self.other then
			T.SetIcon(self.medal, self.data.medal)
			self:SetChip(self.data.text)
		end
		self:Show()
	end
	c:Hide()
	return c
end
-- [end]
UI.TierChip, UI.IsWatching, UI.ToggleWatch = tierChip, isWatching, toggleWatch
Mod.leaveGroup, Mod.tierChip = leaveGroup, tierChip
Mod.isWatching, Mod.toggleWatch, Mod.bellTip = isWatching, toggleWatch, bellTip

-- the rider moved: shown headers say where from now
local function refreshHeaders()
	for h in pairs(live) do
		if h.dest and h:IsVisible() then h:Update(h.dest) end
	end
end
W.On("ZONE_CHANGED", refreshHeaders)
W.On("ZONE_CHANGED_INDOORS", refreshHeaders)
W.On("ZONE_CHANGED_NEW_AREA", refreshHeaders)
W.On("PLAYER_ENTERING_WORLD", refreshHeaders) -- (a loading screen ends in another place)
