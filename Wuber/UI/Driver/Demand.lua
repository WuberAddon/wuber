-- Module: UI.Driver.Demand
-- Purpose: where riders are asking, for the driver: the page "Places right now", the sheet "What riders want" (bounties, with
--   "Serve it"), and on the Drive tab: the line "3 riders want Gadgetzan" and under it "Where to drive now" (a Warlock who is not
--   open: the place most riders want where Wuber hears nobody summoning) or the riders looking (Net.BusyZones), the places under
--   the riders, or with two panes the card beside them.
--   It also tells a driver whose window is closed: the closed crew's wish notice, and "riders are looking" (minimap dot and hover,
--   Drive tab mark, a quiet notice now and then).
--   Three parts (3.0): plain data (Mod.Data and the other ...Data functions), the drawing, the named actions (Mod.Acts).
-- API: D.screens.demand, D.screens.places, D.DemandCard, D.EnsurePlacesPill, D.DrawPlacesPill, D.HidePlacesPill, D.PlacesBusinessSub
-- Internals: List, Range, Here, IsEligible, PlaceList, drawLine, hideLine, serve, Busy, busyText, drawBusy, hideBusy, maybeCrewWishToast, ridersLooking, ridersLookingTipLine, ridersLookingToastText, maybeRidersLookingToast, whereToDrive,
--   Data, SheetData, LineData, HintData, PillData, CardData, BusinessData, WantedData, WishToastData, LookingToastData, Acts, page
-- Uses: UI.Driver.Screens
-- Later: UI.Window (UI.Page), UI.Driver.State (RidersHere, run time), Net.Slots (W.ChannelNote, run time), Net.BusyZones (W.BusyZones.Summary, run time), Net.DriverList (W.DriverList.PlaceSummary, run time), UI.Driver.Mini (W.UI.ShowDrive, run time), UI.Minimap (W.UI.RefreshMinimap, run time), UI.Window (syncDriveTabMark, run time)
-- Events: listens BOUNTY, BUSYZONES, DRIVERS, DRIVE, SETTINGS, On PLAYER_REGEN_DISABLED, On PLAYER_REGEN_ENABLED, On ZONE_CHANGED, On ZONE_CHANGED_INDOORS, On ZONE_CHANGED_NEW_AREA, On PLAYER_ENTERING_WORLD; fires (none)
-- Standalone: no
-- Test: tests/ui/driver/demand_test.lua
-- From: new in Wuber 2.3.0
--
-- (the data on its own: tests/v3_places/data_test.lua; what is drawn of it: tests/v3_places/screen_test.lua)
-- The data is Net.Bounty's W.Bounty.Demand() -> { { place, riders, low, high, newest }, ... }
-- (newest: seconds since the latest bounty for that place)
-- (riders who pinned a bounty for a place no open driver serves; anti-abuse, faction and the
-- range are Net.Bounty's). Shown only to the character running a selling service, and only
-- while the Driving setting "Show what riders want" (opts.watchBounty) is on. A bounty is a wish,
-- not a payment: nothing here moves gold. "Serve it" opens the price and place sheet with that
-- place chosen, only when the driver stands there (else its tip says "Go there to serve them").
-- Closed-crew wish toast caps (local UI only, nothing is sent): once per place per hour (WISH_HOUR = 3600)
-- and at most three notes per hour total (WISH_MAX_HOUR = 3), saved with time() in W.db.drive.wishToast;
-- never while open, short of crew in group, in combat or in an instance, and off when opts.watchBounty is off.
-- Nothing is made until there is something to show (an idle console keeps its 2.2 widgets).

local _, W = ...
local Mod = W.Module("UI.Driver.Demand", { "UI.Driver.Screens" })
local ScreensMod = W.Mod("UI.Driver.Screens")
local PAD, INNER = ScreensMod.PAD, ScreensMod.INNER
local call, dr, inCombat, money = ScreensMod.call, ScreensMod.dr, ScreensMod.inCombat, ScreensMod.money
local opts, safeScript, setShown = ScreensMod.opts, ScreensMod.safeScript, ScreensMod.setShown
local st = ScreensMod.st
local T, UI = W.Theme, W.UI

local DR = W.Drive
local D = W.Driver

local S, N = W.Str, W.Num

-- [data]
local MAX_PLACES = 5
local SIDE_MAX_PLACES = 2 -- on the card of the side pane; "See all" opens the page
local P = { MAX_SCREEN_ROWS = 12 } -- the helpers of this file in one table (keeps chunk locals low)

-- Warlock summon drivers only: never Mages / Wuber Eats, never helpers, never raid mode.
function P.isEligible()
	local K = D.kit or {}
	if (K.RaidMode and K.RaidMode()) or dr("Mode") == "raid" then return false end
	if D.Role and D.Role() ~= "driver" then return false end
	local Eats = W.Eats
	if type(Eats) == "table" and type(Eats.IsMage) == "function" and Eats.IsMage() == true then return false end
	if type(W.IsWarlock) == "function" and W.IsWarlock() ~= true then return false end
	local cls = S(dr("Class"))
	if cls and cls:upper() == "MAGE" then return false end
	if dr("IsWarlock") == false then return false end
	return true
end

local function rawSummary()
	local DL = W.DriverList
	if type(DL) ~= "table" or type(DL.PlaceSummary) ~= "function" then return {} end
	local list = DL.PlaceSummary()
	return type(list) == "table" and list or {}
end

function P.summary()
	if not P.isEligible() then return {} end
	return rawSummary()
end

---------------------------------------------------------------------------
-- The data
---------------------------------------------------------------------------

-- the places riders want, most riders first (then the newest), at most `max`; {} when the
-- setting is off, in raid summons, or for a helper
local function List(max)
	if opts().watchBounty == false then return {} end
	local K = D.kit or {}
	if K.RaidMode and K.RaidMode() then return {} end
	if D.Role and D.Role() ~= "driver" then return {} end
	local B = W.Bounty
	local raw = type(B) == "table" and call(B.Demand) or nil
	if type(raw) ~= "table" then return {} end
	local out = {}
	for _, e in ipairs(raw) do
		local place, riders = type(e) == "table" and S(e.place), type(e) == "table" and N(e.riders)
		if place and place ~= "" and riders and riders >= 1 then
			out[#out + 1] = { place = W.Clean(place, 32), riders = math.floor(riders), low = N(e.low), high = N(e.high), newest = N(e.newest) }
		end
	end
	-- (newest is an age in seconds: the smaller, the newer; none known sorts last)
	local huge = math.huge
	table.sort(out, function(a, b)
		if a.riders ~= b.riders then return a.riders > b.riders end
		if (a.newest or huge) ~= (b.newest or huge) then return (a.newest or huge) < (b.newest or huge) end
		return a.place < b.place
	end)
	for i = #out, (max or MAX_PLACES) + 1, -1 do out[i] = nil end
	return out
end

-- a client's own font (Russian, Korean, Chinese) has no long dash. It is chosen at load (Locale.font) and stays when the player
-- chose English, so the language shown now (Locale.Font) is only half the question
local function dash()
	local L = W.Locale
	return (L.font or L.Font()) and "-" or "–"
end


-- "50s–1g" (one price when low = high), or nil when no pledge is known
local function Range(e, sep)
	local lo, hi = N(e.low), N(e.high)
	if not lo and not hi then return nil end
	lo, hi = lo or hi, hi or lo
	if lo > hi then lo, hi = hi, lo end
	if lo == hi then return money(lo) end
	return money(lo) .. (sep or dash()) .. money(hi)
end

-- how long ago the newest rider pinned it ("newest": W.Bounty.Demand's age in seconds; a time()
-- stamp, from an older caller, still reads right)
local function age(e)
	local at = N(e.newest)
	if not at then return nil end
	if at > 1e8 then return W.Ago(math.max(0, (N(call(time)) or at) - at)) end
	return W.Ago(math.max(0, at))
end

-- (2.8.2) where the driver stands, asked once for a whole refresh (false: nowhere known)
local function hereName()
	local here = type(W.DestHere) == "function" and call(W.DestHere) or nil
	if type(here) == "table" then here = here.name end
	return S(here) or false
end

-- at: the answer of hereName() when the caller already has it (every row of one refresh), else asked here
local function Here(place, at)
	local here = at
	if here == nil then here = hereName() end
	if not here or not place then return false end
	if type(W.SamePlace) == "function" then return call(W.SamePlace, here, place) == true end
	return here:lower() == place:lower()
end

-- what is known of a bounty beside how many riders: "50s–1g · newest 2 min ago", or nil
local function bountyRest(e, sep)
	local range, ago = Range(e, sep), age(e)
	ago = ago and W.Lf("newest %s", ago)
	return range and ago and (range .. " · " .. ago) or range or ago
end

function P.statusInfo(e)
	local stKey = type(e) == "table" and e.status or "open"
	if stKey == "nodriver" then return W.L["No driver"], "glow" end
	if stKey == "busy" then return W.L["Busy"], "amber" end
	if stKey == "crowded" then return W.L["Crowded"], "muted" end
	return W.L["Open"], "teal"
end

function P.priceText(e, sep)
	if type(e) ~= "table" then return nil end
	sep = sep or dash()
	if N(e.lo) and N(e.hi) then
		if e.lo == e.hi then return money(e.lo) end
		return money(e.lo) .. sep .. money(e.hi)
	end
	if (N(e.bountyRiders) or 0) > 0 and (N(e.bountyLow) or N(e.bountyHigh)) then
		local lo, hi = N(e.bountyLow), N(e.bountyHigh)
		lo, hi = lo or hi, hi or lo
		if lo > hi then lo, hi = hi, lo end
		local r = lo == hi and money(lo) or (money(lo) .. sep .. money(hi))
		if r then return W.Lf("wish %s", r) end
	end
	return nil
end

-- all of it on one line, for the tooltip
function P.subText(e, sep)
	local bits = {}
	local drv = N(e.drivers) or 0
	local wait = N(e.waiting) or 0
	local asked = N(e.askedHour) or 0
	local bty = N(e.bountyRiders) or 0
	local pr = P.priceText(e, sep)
	if drv > 0 then
		bits[#bits + 1] = W.Plural(drv, "%d driver", "%d drivers")
		if wait > 0 then
			bits[#bits + 1] = W.Lf("%d waiting", wait)
		elseif asked > 0 then
			bits[#bits + 1] = W.Lf("%d asked this hour", asked)
		else
			bits[#bits + 1] = W.L["0 waiting"]
		end
		if pr then bits[#bits + 1] = pr end
	elseif bty > 0 then
		bits[#bits + 1] = W.L["0 drivers"]
		bits[#bits + 1] = W.Plural(bty, "%d rider wishes", "%d riders wish")
		if pr then bits[#bits + 1] = pr end
		local ago = e.bountyNewest and age({ newest = e.bountyNewest }) or nil
		if ago then bits[#bits + 1] = W.Lf("newest %s", ago) end
	else
		bits[#bits + 1] = W.L["0 drivers"]
		if asked > 0 then bits[#bits + 1] = W.Lf("%d asked this hour", asked) end
	end
	return table.concat(bits, " · ")
end

-- the same in its parts: how many riders and in what words ("3 riders wish"), and what stands beside the status word
function P.partsOf(e, sep)
	local drv, wait, asked, bty = N(e.drivers) or 0, N(e.waiting) or 0, N(e.askedHour) or 0, N(e.bountyRiders) or 0
	local price = P.priceText(e, sep)
	if drv == 0 and bty > 0 then
		local ago = e.bountyNewest and age({ newest = e.bountyNewest }) or nil
		ago = ago and W.Lf("newest %s", ago)
		return bty, W.Plural(bty, "%d rider wishes", "%d riders wish"), price and ago and (price .. " · " .. ago) or price or ago
	end
	local rest = drv > 0 and W.Plural(drv, "%d driver", "%d drivers") or nil
	if rest and price then rest = rest .. " · " .. price end
	if drv > 0 and wait > 0 then return wait, W.Lf("%d waiting", wait), rest end
	if asked > 0 then return asked, W.Lf("%d asked this hour", asked), rest end
	return 0, W.L["0 waiting"], rest
end

-- the first place on one line: "Thunder Bluff · 5 waiting · 2 drivers"
function P.shortText(e)
	local drv = N(e.drivers) or 0
	local riders, asks = P.partsOf(e)
	local out = W.PlaceLabel(e.place)
	if riders > 0 then out = out .. " · " .. asks end
	if drv > 0 then out = out .. " · " .. W.Plural(drv, "%d driver", "%d drivers") end
	return out
end

-- Quiet subtitle (and calm tone) for the "Places" row in "Your business" (e.g. "2 busy" or "1 wanted" or "")
local subListRef, subTxt, subTone
function D.PlacesBusinessSub(elig)
	if elig == false or (elig == nil and not P.isEligible()) then return "", "muted" end
	local list = rawSummary()
	if list == subListRef then return subTxt, subTone end
	local busy, wanted = 0, 0
	for _, e in ipairs(list) do
		if e.status == "busy" then busy = busy + 1
		elseif e.status == "nodriver" then wanted = wanted + 1 end
	end
	subListRef = list
	if busy > 0 then subTxt, subTone = W.Lf("%d busy", busy), "amber"
	elseif wanted > 0 then subTxt, subTone = W.Lf("%d wanted", wanted), "glow"
	else subTxt, subTone = "", "muted" end
	return subTxt, subTone
end

local function sortPlacesForScreen(raw, mode)
	local out = {}
	for _, e in ipairs(raw) do
		if mode ~= "nodriver" or (N(e.drivers) or 0) == 0 then
			out[#out + 1] = e
		end
	end
	if mode == "waiting" then
		table.sort(out, function(a, b)
			local wa, wb = (N(a.waiting) or 0) + (N(a.bountyRiders) or 0), (N(b.waiting) or 0) + (N(b.bountyRiders) or 0)
			if wa ~= wb then return wa > wb end
			if (N(a.askedHour) or 0) ~= (N(b.askedHour) or 0) then return (N(a.askedHour) or 0) > (N(b.askedHour) or 0) end
			if (N(a.drivers) or 0) ~= (N(b.drivers) or 0) then return (N(a.drivers) or 0) < (N(b.drivers) or 0) end
			return a.place < b.place
		end)
	elseif mode == "nodriver" then
		table.sort(out, function(a, b)
			if (N(a.bountyRiders) or 0) ~= (N(b.bountyRiders) or 0) then return (N(a.bountyRiders) or 0) > (N(b.bountyRiders) or 0) end
			if (N(a.askedHour) or 0) ~= (N(b.askedHour) or 0) then return (N(a.askedHour) or 0) > (N(b.askedHour) or 0) end
			return a.place < b.place
		end)
	end
	while #out > P.MAX_SCREEN_ROWS do out[#out] = nil end
	return out
end


---------------------------------------------------------------------------
-- (2.6.0) The busy-zone hint: a quiet line above the riders (and the busiest zone under it), folded or unfolded, from the riders Wuber heard
-- asking for a driver in the last 10 minutes (Net.BusyZones: each rider once). A zone shows only when a rider's own
-- request named a place in it: an ask never says where the rider stands, so none is guessed. Hidden when nobody
-- asked, for a helper and in raid summons. Nothing is sent.
---------------------------------------------------------------------------

local function Busy()
	local K = D.kit or {}
	if K.RaidMode and K.RaidMode() then return nil end
	if D.Role and D.Role() ~= "driver" then return nil end
	local q = dr("Sorted")
	if type(q) == "table" and #q > 0 then return nil end
	local BZ = W.BusyZones
	local s = type(BZ) == "table" and call(BZ.Summary) or nil
	if type(s) ~= "table" or not N(s.riders) or s.riders < 1 then return nil end
	return s
end

local function askingText(n, capped)
	if capped then
		return W.Plural(n, "%d+ riders asked for a summon in the last 10 minutes", "%d+ riders asked for a summon in the last 10 minutes")
	end
	return W.Plural(n, "%d rider asked for a summon in the last 10 minutes", "%d riders asked for a summon in the last 10 minutes")
end

local function checkingText(n, capped)
	if capped then
		return W.Plural(n, "%d+ Wuber players checked for drivers", "%d+ Wuber players checked for drivers")
	end
	return W.Plural(n, "%d Wuber player checked for drivers", "%d Wuber players checked for drivers")
end

-- the line's parts: asking count, busiest zone ("2 of them to Orgrimmar"), and quieter checking count
local function busyText(s)
	local asking = N(s.asking) or 0
	local checking = N(s.checking) or 0
	local cap = s.capped == true and W.BusyZones and W.BusyZones.MAX or nil
	local text, zone, quiet
	if asking > 0 then
		text = askingText(asking, cap ~= nil and asking >= cap)
		local top = type(s.zones) == "table" and s.zones[1] or nil
		if type(top) == "table" and S(top.zone) and N(top.riders) then
			zone = W.Lf("%d of them to %s", top.riders, W.PlaceLabel(top.zone))
		end
		if checking > 0 then
			quiet = checkingText(checking, cap ~= nil and checking >= cap)
		end
	elseif checking > 0 then
		text = checkingText(checking, cap ~= nil and checking >= cap)
	end
	return text, zone, quiet
end


---------------------------------------------------------------------------
-- (2.6.5) Closed-crew wish note: for a Warlock online with a full crew in group (265-D14), not open, not in
-- combat or an instance, when BOUNTY "demand" fires and a place has 2+ riders: "2 riders want Gadgetzan  [Open my shift]"
---------------------------------------------------------------------------

local WISH_HOUR = 3600
local WISH_MAX_HOUR = 3
local WISH_QUIET_GAP, LOOKING_GAP, LOOKING_DAY, LOOKING_MAX_DAY, LOOKING_SILENCE = 600, 7200, 86400, 2, 7 * 86400
local LOOKING_HOVER_PLACES, LOOKING_TOAST_PLACES = 5, 3

local function wishStamp()
	return N(call(time))
end

-- (2.6.5 05b) Riders are looking: Warlock online and not driving, outside combat/instances, 2+ unserved asks or wishes
local function canonWantedPlace(place)
	place = S(place)
	if not place or place == "" then return nil end
	local cleaned = type(W.CleanDest) == "function" and W.CleanDest(place) or place
	if type(W.ValidDest) == "function" and cleaned ~= "" then
		local name, valid = W.ValidDest(cleaned)
		if valid and S(name) then return name end
	end
	return W.Clean(place, 32)
end
local function isPlaceServedByOpen(place, openDests)
	if type(W.SamePlace) ~= "function" then error("W.SamePlace missing") end
	local isZone = false
	for _, p in ipairs(type(W.PLACES) == "table" and W.PLACES or {}) do
		if p.name == place then isZone = (p.kind == "zone") break end
	end
	local BZ = W.BusyZones
	for _, dest in ipairs(openDests) do
		if call(W.SamePlace, dest, place) == true then return true end
		if isZone and type(BZ) == "table" and type(BZ.ZoneOf) == "function" and call(BZ.ZoneOf, dest) == place then return true end
	end
	return false
end

-- list: the drivers as UI.Drivers() has just given them, when the caller has them to hand (else they are read here)
local function ridersLooking(list)
	if W.db and W.db.ridersWaiting == false then return nil end
	if type(W.IsWarlock) ~= "function" then error("W.IsWarlock missing") end
	if call(W.IsWarlock) ~= true or DR.on == false or dr("IsOpen") == true or dr("IsCaptain") == false then return nil end
	if dr("Lock") or W.provider or inCombat() then return nil end
	local K = D.kit or {}
	if (K.RaidMode and K.RaidMode()) or dr("Mode") == "raid" then return nil end
	if type(W.NewsHeldInside) ~= "function" then error("W.NewsHeldInside missing") end
	if W.NewsHeldInside() == true then return nil end -- (2.8.2) a battleground lets it through with "Alerts in battlegrounds" on
	local src = list ~= nil and list or (type(W.drivers) == "table" and W.drivers or {})
	local openDests, anyOpen, manned = {}, false, {} -- manned: where any driver heard is open or busy, hearsay too (whereToDrive)
	for k, drv in pairs(type(src) == "table" and src or {}) do
		local st = type(drv) == "table" and drv.state or nil
		if (st == "open" or st == "busy") and (list ~= nil or (drv.name ~= nil and (drv.key ~= nil or k ~= nil))) then
			local dest = S(drv.dest)
			if dest then manned[#manned + 1] = dest end
			if st == "open" and not (drv.told or (type(drv.raw) == "table" and drv.raw.told)) then
				anyOpen = true
				if dest and dest ~= "" and dest ~= "Unknown" then openDests[#openDests + 1] = dest end
			end
		end
	end
	local byPlace, seenKeys, unplaced = {}, {}, 0
	local newest = {} -- place -> seconds since the latest rider asked for it
	local function heardAt(place, age)
		if age and (not newest[place] or age < newest[place]) then newest[place] = age end
	end
	local rawB
	if opts().watchBounty ~= false then
		local B = W.Bounty
		rawB = type(B) == "table" and call(B.Demand) or nil
	end
	if type(rawB) == "table" then
		local live = type(W.bounties) == "table" and W.bounties or nil
		for _, e in ipairs(rawB) do
			local p, r = type(e) == "table" and S(e.place) or nil, type(e) == "table" and N(e.riders) or nil
			local cp = (p and p ~= "" and r and r >= 1) and canonWantedPlace(p) or nil
			if cp then
				heardAt(cp, N(e.newest))
				local senders = live and type(live[p]) == "table" and live[p] or nil
				if senders and next(senders) ~= nil then
					for k in pairs(senders) do
						if not seenKeys[k] then seenKeys[k] = true; byPlace[cp] = (byPlace[cp] or 0) + 1 end
					end
				else
					byPlace[cp] = (byPlace[cp] or 0) + math.floor(r)
				end
			end
		end
	end
	local BZ = W.BusyZones
	local s = type(BZ) == "table" and call(BZ.Summary) or nil
	if type(s) == "table" and N(s.riders) and s.riders >= 1 then
		if type(s.byKey) == "table" then
			for k, dest in pairs(s.byKey) do
				if not seenKeys[k] then
					seenKeys[k] = true
					local cp = (type(dest) == "string" and dest ~= "") and canonWantedPlace(dest) or nil
					if cp then
						byPlace[cp] = (byPlace[cp] or 0) + 1
						heardAt(cp, type(s.ageByKey) == "table" and N(s.ageByKey[k]) or nil)
					else
						unplaced = unplaced + 1
					end
				end
			end
		else
			local placedSum = 0
			for _, z in ipairs(type(s.zones) == "table" and s.zones or {}) do
				local zp, zr = type(z) == "table" and S(z.zone) or nil, type(z) == "table" and N(z.riders) or nil
				local cp = (zp and zp ~= "" and zr and zr >= 1) and canonWantedPlace(zp) or nil
				if cp then local c = math.floor(zr); byPlace[cp] = (byPlace[cp] or 0) + c; placedSum = placedSum + c end
			end
			unplaced = unplaced + math.max(0, math.floor(s.riders) - placedSum)
		end
	end
	local places, placedTotal = {}, 0
	for place, cnt in pairs(byPlace) do
		if cnt >= 1 and not isPlaceServedByOpen(place, openDests) then
			places[#places + 1] = { place = place, riders = cnt, newest = newest[place] }
			placedTotal = placedTotal + cnt
		end
	end
	table.sort(places, function(a, b)
		if a.riders ~= b.riders then return a.riders > b.riders end
		return a.place < b.place
	end)
	local total = placedTotal
	if not anyOpen then total = total + unplaced end
	if total < 2 then return nil end
	return { total = total, places = places, manned = manned }
end

---------------------------------------------------------------------------
-- (2.8) "Where to drive now": for a Warlock who is not open, the one place most riders want where Wuber hears nobody
-- summoning: "3 riders want Gadgetzan · newest 4 min ago" and under it "No driver heard there right now". Only from
-- what this Wuber already heard (ridersLooking: pinned bounties and asks, each rider once). One rider is never enough,
-- and a place with a driver heard open or busy is left out. Silent while Wuber is off its channel (it hears nobody anywhere
-- then) and while anything about a rider is on the page. It informs: nothing is sent, opened or promised.
---------------------------------------------------------------------------
local WHERE_MIN = 2 -- riders for the same place
local function whereToDrive()
	if D.Role and D.Role() ~= "driver" then return nil end
	if W.Mod("UI.Driver.State").RidersHere() or (W.ChannelNote and W.ChannelNote()) then return nil end
	local info = ridersLooking()
	for _, e in ipairs(info and info.places or {}) do -- (most riders first)
		if e.riders >= WHERE_MIN and e.newest and not isPlaceServedByOpen(e.place, info.manned) then return e end
	end
	return nil
end

local function formatWantedPlaces(places, limit)
	local parts = {}
	for i = 1, math.min(#places, limit) do parts[i] = string.format("%s (%d)", W.PlaceLabel(places[i].place), places[i].riders) end
	local listText = table.concat(parts, ", ")
	if #places > limit then listText = listText .. " " .. W.Lf("and %d more", #places - limit) end
	return W.Lf("Drivers wanted: %s. Nobody is open there.", listText)
end

local function ridersLookingTipLine(info)
	info = info or ridersLooking()
	if not info then return nil end
	if #info.places > 0 then return formatWantedPlaces(info.places, LOOKING_HOVER_PLACES) end
	return W.Plural(info.total, "Drivers wanted: %d riders asked, nobody is open.", "Drivers wanted: %d riders asked, nobody is open.") -- Tip line
end
local function ridersLookingToastText(info)
	info = info or ridersLooking()
	if not info then return nil end
	if #info.places > 0 then return formatWantedPlaces(info.places, LOOKING_TOAST_PLACES) end
	return W.Plural(info.total, "%d riders are looking for a ride. Nobody is open.", "%d riders are looking for a ride. Nobody is open.") -- Toast line
end
local function driverIsSetUp()
	local c = type(W.Char) == "function" and call(W.Char) or nil
	if type(c) == "table" and (c.wizard == true or c.welcomed == true or c.drive == true or (type(c.rank) == "table" and (N(c.rank.n) or 0) > 0)) then return true end
	if type(D.CrewCount) == "function" and (N(D.CrewCount()) or 0) > 0 then return true end
	local life = dr("Stats")
	return type(life) == "table" and (N(life.rides) or 0) > 0
end

---------------------------------------------------------------------------
-- (3.0) What is drawn, as plain data. One function per view, each (arg, out) -> out, or nil when there is nothing to show; arg.wide:
-- the window's two panes. A place's id is its English name, and every button carries it.
--   Data               the page "Places right now" (arg: Mod.page = { sort, note }, made by Acts.enter)
--   SheetData          the sheet "What riders want"
--   LineData, HintData the console above the riders: the bounty line; riders looking, or where to drive now
--   PillData, CardData the console: the places under the riders (one pane), the card in the side pane (two panes)
--   BusinessData       the "Places" row of "Your business"
--   WantedData         the minimap's dot and line, the Drive tab's mark
--   WishToastData, LookingToastData  the two notices of a closed window (Acts.tellWish, Acts.tellLooking say them)
---------------------------------------------------------------------------

do
	local NO_ARG = {}
	local SORTS = { "pressure", "waiting", "nodriver" }

	-- one button; its table is used again. None here has an `off`: where the driver stands is asked in the click (Acts.serve),
	-- because a reason written when the button was drawn would still refuse a driver who has arrived since. style: "primary" where
	-- the driver stands
	local function offer(t, field, label, act, arg, tip, style)
		local o = t[field]
		if not o then o = {} t[field] = o end
		o.label, o.act, o.arg, o.tip, o.style = label, act, arg, tip, style
		return o
	end

	local function serveHint(place)
		return W.Lf("Opens your price and place with %s chosen. Riders who wanted it hear you serve it.", W.PlaceLabel(place)) -- Tip
	end
	local function travelHint(place)
		return W.Lf("Travel to %s first. Wuber summons riders to where you stand.", W.PlaceLabel(place))
	end
	local function boardHint()
		return W.L["Open and busy summon drivers Wuber hears right now, plus riders waiting in their lines and asks heard in the last hour. Prices are what other open drivers list — your price is always yours."] -- Tip
	end

	-- what a place of the summary says, on the page and on the card
	local function placeItem(it, e, at, sep)
		it.place = e.place
		it.title = W.PlaceLabel(e.place)
		it.status = S(e.status) or "open"
		it.word, it.tone = P.statusInfo(e)
		it.mine = e.mine == true
		it.here = Here(e.place, at)
		it.riders, it.asks, it.rest = P.partsOf(e, sep)
		it.full = P.subText(e, sep) -- (the tooltip's first line; under it comes tipText)
		it.tipText = boardHint()
		return it
	end
	-- share: the riders of each beside the place with the most of them, 0 .. 1
	local function compare(items)
		local most = 1
		for _, it in ipairs(items) do most = math.max(most, it.riders) end
		for _, it in ipairs(items) do it.share = it.riders / most end
	end

	function Mod.Data(arg, out)
		arg, out = arg or NO_ARG, out or {}
		out.title = W.L["Places right now"] -- row
		out.sub = W.L["Where riders are waiting or asking"]
		out.foot = W.L["Shows places your Wuber heard right now and in the last hour. Prices are what other open drivers list — your price is always yours."] -- Para
		local sort = arg.sort or SORTS[1]
		out.sort = sort
		out.sorts = out.sorts or {}
		for i, id in ipairs(SORTS) do
			local ch = out.sorts[i]
			if not ch then ch = { id = id } out.sorts[i] = ch end
			ch.on = id == sort
			offer(ch, "offer", id == "waiting" and W.L["Most waiting"] or id == "nodriver" and W.L["No driver yet"] or W.L["Busy & few drivers"],
				"sort", id, W.L["Sort places by this view."], id == sort and "violet" or "dark") -- Tip
		end
		local note = S(arg.note)
		out.note = note and note ~= "" and travelHint(note) or nil
		local all = P.summary()
		local list = sortPlacesForScreen(all, sort)
		local at, sep = hereName(), dash()
		out.items = out.items or {}
		for i, e in ipairs(list) do
			local it = placeItem(UI.ItemAt(out.items, i, e.place), e, at, sep)
			it.picked = e.place == note
			it.mark = it.here and W.L["(you are here)"] or nil
			if it.mine then
				it.offer = nil -- (2.9.5) a place I summon at already: nothing to serve, nowhere to travel
			elseif it.here then
				offer(it, "offer", W.L["Serve it"], "serve", e.place, W.Lf("Opens your price and place with %s chosen. Your price stays yours.", W.PlaceLabel(e.place)), "primary") -- Tip
			else
				offer(it, "offer", W.L["Go there"], "travel", e.place, travelHint(e.place), "dark")
			end
		end
		out.count = #list
		compare(UI.CutAfter(out.items, out.count))
		if out.count > 0 then
			out.empty = nil
		elseif sort == "nodriver" and #all > 0 then
			out.empty = W.L["Every active place has a driver right now."] -- Para
		else
			out.empty = W.L["No busy places heard in the last hour. Leave Wuber open while you play and active spots will show here."] -- Para
		end
		return out
	end

	function Mod.SheetData(_, out)
		out = out or {}
		out.title = W.L["What riders want"] -- Tip
		out.sub = W.L["Places nobody summons to right now"]
		out.foot = W.L["A bounty is a wish, not a payment: riders still pay your fare. Wuber never moves gold."]
		local list = List(MAX_PLACES)
		local at, sep = hereName(), dash()
		out.items = out.items or {}
		for i, e in ipairs(list) do
			local it = UI.ItemAt(out.items, i, e.place)
			it.place = e.place
			it.title = W.PlaceLabel(e.place)
			it.riders, it.asks, it.rest, it.tone = e.riders, W.Plural(e.riders, "%d rider", "%d riders"), bountyRest(e, sep), "glow"
			it.full = it.asks .. (it.rest and " · " .. it.rest or "")
			it.tipText = W.L["Riders pinned a bounty for this place: nobody summons there right now. A bounty is a wish, not a payment: they still pay your fare."] -- Tip
			it.here = Here(e.place, at)
			offer(it, "offer", W.L["Serve it"], "serve", e.place,
				it.here and serveHint(e.place) or W.L["Go there to serve them. Wuber summons riders to where you stand."], it.here and "primary" or "dark") -- Tip
		end
		out.count = #list
		compare(UI.CutAfter(out.items, out.count))
		out.empty = out.count == 0 and W.L["Nobody is asking for a place right now."] or nil
		return out
	end

	-- the bounties the line over the riders is about: Advanced and one pane only (two panes: the card says it)
	local function lineList(arg)
		if arg.wide or not W.Advanced() then return nil end
		local list = List(MAX_PLACES)
		return #list > 0 and list or nil
	end

	-- where to drive now, or nil; true with it when the bounty line above is about that place already (one pane), so that line has it
	-- all. On two panes the bounties beside it say it
	local function whereNow(arg)
		local e = whereToDrive()
		if not e then return nil end
		local line = arg.wide and List(MAX_PLACES) or lineList(arg)
		for i = 1, line and (arg.wide and #line or 1) or 0 do
			if W.SamePlace(line[i].place, e.place) == true and line[i].riders >= e.riders then
				if arg.wide then return nil end
				return e, true
			end
		end
		return e, false
	end
	local function newest(e) return W.Lf("newest %s", W.Ago(e.newest)) end

	function Mod.LineData(arg, out)
		arg = arg or NO_ARG
		local list = lineList(arg)
		if not list then return nil end
		out = out or {}
		local top = list[1]
		local e, same = whereNow(arg)
		local more = #list > 1 and (" · " .. W.Lf("+%d more", #list - 1)) or ""
		out.place, out.riders = top.place, top.riders
		out.title = W.L["What riders want"] -- Tip
		offer(out, "offer", W.Plural(top.riders, "%d rider wants %s", "%d riders want %s", W.PlaceLabel(top.place)) .. more, "openWanted", nil,
			W.L["Riders pinned bounties for places nobody summons to right now. Tap to see them all and serve one."]) -- Tip
		out.offer.tipTitle = out.title
		out.offer.foot = same and (newest(e) .. "\n" .. W.L["No driver heard there right now"]) or nil
		out.where = same or false
		return out
	end

	-- "where": a closed Warlock and a place worth naming; else "looking": riders heard asking. Never both, and neither when the
	-- bounty line has the place already.
	-- text, then second, then third (nil: no such line); tone is text's, the others are always quiet
	function Mod.HintData(arg, out)
		arg = arg or NO_ARG
		local e, same = whereNow(arg)
		if same then return nil end
		if e then
			out = out or {}
			out.kind, out.tone, out.place, out.riders = "where", "white", e.place, e.riders
			out.text = W.Plural(e.riders, "%d rider wants %s", "%d riders want %s", W.PlaceLabel(e.place))
			out.second, out.third = newest(e), W.L["No driver heard there right now"]
			out.title = W.L["Where to drive now"] -- Tip
			out.tipText = W.L["Two or more riders asked for this place, and your Wuber hears no driver there. It only knows what it heard in the last 30 minutes: riders may have left since."] -- Tip
			return out
		end
		local s = Busy()
		local text, zone, quiet
		if s then text, zone, quiet = busyText(s) end
		if not text then return nil end
		out = out or {}
		out.kind, out.tone, out.place, out.riders = "looking", "muted", nil, nil
		out.text, out.second, out.third = text, zone or quiet, zone and quiet or nil
		out.title = W.L["Riders looking"] -- Tip
		out.tipText = W.L["Wuber players who asked for a driver in the last 10 minutes, each counted once. Wuber does not know where riders stand: a zone shows only when a rider asked you for a summon to a place in it."] -- Tip
		return out
	end

	function Mod.PillData(arg, out)
		if (arg or NO_ARG).wide then return nil end
		local top = P.summary()[1]
		if not top then return nil end
		out = out or {}
		local _, tone = P.statusInfo(top)
		out.place, out.tone = top.place, tone
		out.title = W.L["Places right now"] -- row
		offer(out, "offer", out.title, "openPlaces", nil, boardHint())
		out.offer.foot = P.shortText(top)
		out.offer.tipTitle = out.title
		return out
	end

	function Mod.CardData(arg, out)
		if not (arg or NO_ARG).wide then return nil end
		local list = P.summary()
		if #list == 0 then return nil end
		out = out or {}
		out.title = W.L["Places right now"] -- row
		out.tipText = boardHint()
		local all = W.L["See all places Wuber hears right now and in the last hour."] -- Tip
		offer(out, "all", W.L["See all"], "openPlaces", nil, all) -- row
		local at, sep = hereName(), dash()
		out.items = out.items or {}
		out.count = math.min(#list, SIDE_MAX_PLACES)
		for i = 1, out.count do
			local e = list[i]
			local it = placeItem(UI.ItemAt(out.items, i, e.place), e, at, sep)
			it.picked = false
			if it.mine then
				it.offer = nil -- (as on the page: nothing to serve, nowhere to travel)
			elseif it.here then
				offer(it, "offer", W.L["Serve it"], "serve", e.place, serveHint(e.place), "primary")
			else
				offer(it, "offer", W.L["Go there"], "see", e.place, travelHint(e.place), "dark")
			end
		end
		compare(UI.CutAfter(out.items, out.count))
		return out
	end

	function Mod.BusinessData(_, out)
		if not P.isEligible() then return nil end
		out = out or {}
		local value, tone = D.PlacesBusinessSub(true)
		out.value, out.tone = value ~= "" and value or nil, tone
		offer(out, "offer", W.L["Places"], "openPlaces", nil, -- row
			W.L["Where riders are waiting or asking right now, how many drivers are open, and going prices."]) -- Tip
		return out
	end

	-- arg.drivers: UI.Drivers()'s answer, when the caller has it to hand
	function Mod.WantedData(arg, out)
		local info = ridersLooking((arg or NO_ARG).drivers)
		if not info then return nil end
		out = out or {}
		out.riders, out.line = info.total, ridersLookingTipLine(info)
		return out
	end

	-- a saved list of times without the ones that no longer count (or lie ahead: the clock was put back)
	function P.recent(list, t, secs)
		local kept = {}
		for _, ts in ipairs(type(list) == "table" and list or {}) do
			if type(ts) == "number" and t - ts < secs and ts <= t + 60 then kept[#kept + 1] = ts end
		end
		return kept
	end
	function P.saved(name)
		local d = W.db and W.db.drive
		local t = type(d) == "table" and d[name] or nil
		return type(t) == "table" and t or NO_ARG
	end
	function P.placeHushed(t, place)
		local by = P.saved("wishToast").byPlace
		local ts = type(by) == "table" and by[place:lower()] or nil
		return type(ts) == "number" and t - ts < WISH_HOUR and ts <= t + 60
	end

	-- a closed crew, all in the group, and 2 riders for one place. nil too while a cap holds it back
	function Mod.WishToastData(_, out)
		if dr("IsOpen") == true then return nil end
		if not DR.on or dr("Mode") ~= "sell" or dr("CrewShort") ~= false then return nil end
		if dr("IsWarlock") ~= true or dr("IsCaptain") == false or dr("Lock") or W.provider then return nil end
		if inCombat() or W.NewsHeldInside() == true then return nil end
		local t = wishStamp()
		if not t or #P.recent(P.saved("wishToast").at, t, WISH_HOUR) >= WISH_MAX_HOUR then return nil end
		local pick
		for _, e in ipairs(List(MAX_PLACES)) do
			if e.riders >= 2 and not P.placeHushed(t, e.place) then pick = e break end
		end
		if not pick then return nil end
		out = out or {}
		out.kind, out.place, out.riders = "ask", pick.place, pick.riders
		out.text = W.Plural(pick.riders, "%d rider wants %s", "%d riders want %s", W.PlaceLabel(pick.place))
		out.act, out.tipText = "openConsole", W.L["Click to open your driver console."] -- Tip
		offer(out, "first", W.L["Open my shift"], "openShift", nil, -- Toast
			W.L["Start taking riders: Wuber shows you on riders' maps, answers whispers and invites people who ask."]) -- Tip
		return out
	end

	-- 2 riders nobody open serves. nil too while a cap, a wish note just shown or two "Not now" hold it back
	function Mod.LookingToastData(_, out)
		local info, t = ridersLooking(), wishStamp()
		if not info or not t then return nil end
		if #P.recent(P.saved("wishToast").at, t, WISH_QUIET_GAP) > 0 then return nil end
		local lt = P.saved("lookingToast")
		local quiet = N(lt.quietUntil)
		if quiet and t < quiet and quiet <= t + LOOKING_SILENCE + 60 then return nil end
		if #P.recent(lt.at, t, LOOKING_DAY) >= LOOKING_MAX_DAY or #P.recent(lt.at, t, LOOKING_GAP) > 0 then return nil end
		out = out or {}
		local known = driverIsSetUp()
		out.kind, out.riders, out.known = "offer", info.total, known
		out.text = ridersLookingToastText(info)
		if known then
			out.act, out.tipText = "lookingConsole", W.L["Click to open your driver console."] -- Tip
			offer(out, "first", W.L["Open up"], "openUp", nil, -- Toast
				W.L["Start taking riders: Wuber shows you on riders' maps, answers whispers and invites people who ask."]) -- Tip
		else
			out.act, out.tipText = "seeHow", W.L["Click to open Wuber."] -- Tip
			offer(out, "first", W.L["See how"], "seeHow", nil, -- Toast
				W.L["Sell summons: your driver console, crew, messages and earnings (Warlocks and their crews)."]) -- Tip
		end
		offer(out, "second", W.L["Not now"], "notNow", nil, W.L["Hide this card."]) -- Tip
		return out
	end
end

-- [acts]
do
	-- "Serve it": the price and place sheet with that place chosen (only where the driver stands)
	function Mod.serve(place)
		if not Here(place) then
			ScreensMod.toast(W.Lf("Go to %s to serve them: Wuber summons riders to where you stand", W.PlaceLabel(place)), "info")
			return false
		end
		return D.ShowSheet("sheet", { dest = place }) == true
	end

	local function openFromWishToast()
		if inCombat() and dr("IsOpen") ~= true then
			local K = D.kit or {}
			if (K.RaidMode and K.RaidMode()) or dr("Mode") == "raid" then
				ScreensMod.toast(W.L["Starting works after the fight"], "warn")
			else
				ScreensMod.toast(W.L["Opening works after the fight"], "warn")
			end
			return false
		end
		if dr("IsOpen") == true then return true end
		if type(D.SetOnline) ~= "function" then error("D.SetOnline missing") end
		return D.SetOnline(true)
	end

	local function showDriveConsole()
		local UI = W.UI
		if not UI then return end
		if type(UI.Toggle) ~= "function" then error("UI.Toggle missing") end
		if type(UI.ShowDrive) ~= "function" then error("UI.ShowDrive missing") end
		UI.Toggle(true)
		UI.ShowDrive("console")
	end

	local function seeHowToDrive()
		local UI = W.UI
		if not UI then return end
		if type(UI.Show) ~= "function" then error("UI.Show missing") end
		if type(UI.ShowDrive) ~= "function" then error("UI.ShowDrive missing") end
		local c = type(W.Char) == "function" and call(W.Char) or nil
		if type(c) == "table" then c.frontDoor = true end
		UI.Show("drive")
		if UI.state and UI.state.splashing and type(UI.EndSplash) == "function" then UI.EndSplash() end
		UI.ShowDrive("console")
	end
	function P.forgetNotNow()
		local d = W.db and W.db.drive
		if type(d) == "table" and type(d.lookingToast) == "table" then d.lookingToast.notNow = 0 end
	end
	local function noteLookingNotNow()
		local d = W.db and W.db.drive
		if type(d) ~= "table" then return end
		local lt = type(d.lookingToast) == "table" and d.lookingToast or {}
		local n = (N(lt.notNow) or 0) + 1
		if n >= 2 then
			local t = wishStamp()
			if t then lt.quietUntil = t + LOOKING_SILENCE end
			lt.notNow = 0
		else
			lt.notNow = n
		end
		d.lookingToast = lt
	end

	Mod.page = { sort = "pressure", note = nil } -- what the page remembers: the sort stays, the note goes with each opening
	local KNOWN_SORT = { pressure = true, waiting = true, nodriver = true }
	local Acts = {}
	Mod.Acts = Acts

	local function redraw()
		if type(D.Refresh) == "function" then D.Refresh(true) end
		return true
	end
	local function priceSheet(place) -- (it only chooses the place: the price is never filled in for the driver)
		if D.ShowSheet("sheet", { dest = place }) == true then return true end
		return false, "closed"
	end
	local function places(note)
		if D.ShowScreen("places", note and { notePlace = note } or nil) == true then return true end
		return false, "closed"
	end
	local function openShift()
		if openFromWishToast() ~= false then return true end
		return false, inCombat() and "fight" or "closed"
	end

	-- the page is opened: arg.notePlace, the place the card was clicked for
	function Acts.enter(arg)
		Mod.page.note = type(arg) == "table" and S(arg.notePlace) or nil
		return true
	end
	function Acts.sort(id)
		if not KNOWN_SORT[id] then return false, "unknown" end
		Mod.page.sort = id
		return redraw()
	end
	-- Each button's words have an act of their own, so a click does what was read, also when the driver has walked since.
	-- "Serve it", on the page, the sheet and the card: the price and place sheet where the driver stands, else it says so
	function Acts.serve(place)
		if not Here(place) then
			Mod.serve(place) -- (the words why not)
			redraw()
			return false, "elsewhere"
		end
		if Mod.page.note then
			Mod.page.note = nil
			redraw()
		end
		return priceSheet(place)
	end
	-- "Go there", on the page: only the note "Travel to %s first" (none once the driver stands there). Moves and sends nothing
	function Acts.travel(place)
		Mod.page.note = not Here(place) and place or nil
		return redraw()
	end
	-- "Go there" on the card: the page, with that note
	function Acts.see(place) return places(not Here(place) and place or nil) end
	function Acts.openPlaces() return places() end
	function Acts.back() return D.ShowScreen("console") end
	function Acts.openWanted()
		if D.ShowSheet("demand") == true then return true end
		return false, "closed"
	end

	-- the notices' buttons
	function Acts.openConsole() showDriveConsole() return true end
	function Acts.openShift() return openShift() end
	function Acts.openUp() P.forgetNotNow() return openShift() end
	function Acts.lookingConsole() P.forgetNotNow() showDriveConsole() return true end
	function Acts.seeHow() P.forgetNotNow() seeHowToDrive() return true end
	function Acts.notNow() noteLookingNotNow() return true end

	-- says a notice, and only then counts it. nil data: "nothing"; the screen is busy or the toast was held back: "held"
	local function press(name)
		return function()
			local U = W.UI
			if type(U.Act) == "function" then return U.Act(Mod, name) end
			return Acts[name]()
		end
	end
	local function button(o) return { label = o.label, tip = o.tip, fn = press(o.act) } end
	local function say(d)
		if not d then return false, "nothing" end
		local U = W.UI
		if type(W.db) ~= "table" or U.MayOpen("toast") ~= true then return false, "held" end
		local shown = U.Toast(d.text, d.kind, press(d.act), nil, d.second and { button(d.first), button(d.second) } or button(d.first))
		if not shown then return false, "held" end
		if type(shown) == "table" then shown.tip = d.tipText end
		if type(W.db.drive) ~= "table" then DR.InitDB() end
		return true
	end
	function Acts.tellWish()
		local d = Mod.WishToastData()
		local okSaid, why = say(d)
		if not okSaid then return false, why end
		local t, was, by = wishStamp(), P.saved("wishToast"), {}
		for pk, ts in pairs(type(was.byPlace) == "table" and was.byPlace or {}) do
			if type(pk) == "string" and P.placeHushed(t, pk) then by[pk] = ts end
		end
		by[d.place:lower()] = t
		local at = P.recent(was.at, t, WISH_HOUR)
		at[#at + 1] = t
		W.db.drive.wishToast = { at = at, byPlace = by }
		return true
	end
	function Acts.tellLooking()
		local okSaid, why = say(Mod.LookingToastData())
		if not okSaid then return false, why end
		local t, was = wishStamp(), P.saved("lookingToast")
		local at, notNow = P.recent(was.at, t, LOOKING_DAY), N(was.notNow) or 0
		at[#at + 1] = t
		if N(was.quietUntil) and notNow >= 2 then notNow = 0 end -- (a silence that is over)
		W.db.drive.lookingToast = { at = at, notNow = notNow }
		return true
	end
end
-- [draw]
-- A place is one thing everywhere: the first of the page stands large beside the portal (buildFirst), every other one is a row
-- (buildPlace): on the page, on the sheet and on the card of the side pane. The bar at a row's foot is its riders beside the place
-- with the most of them (it.share), so the eye finds where they are asking before it reads a number.
local TONE = { glow = "good", amber = "vig", teal = "coupon", muted = "quiet" } -- (the words lie on glass)
local ROW = { side = 12, air = 10, under = 3, gap = 10, pill = 32, bar = 3, over = 7 }
local FIRST = { portal = 84, gap = 14, none = 120 }
local PLACE_FIELDS = { "place", "title", "mark", "asks", "riders", "word", "tone", "rest", "share", "picked", "offer", "full", "tipText" }
local shape = W.Mod("Theme.Flow")
local function tone(name) return T.RGB(TONE[name] or name or "quiet") end

-- What the rows are clicked through: after a row went, came or moved, none of them takes a click for half a second, so the second
-- half of a double click never does the same to another place. (UI.Still of the part "crew", as soon as it is there.)
local function stillFor(mod)
	if UI.Still then return UI.Still(mod) end
	local s, seen, n, at = { Acts = {} }, {}, 0, nil
	setmetatable(s.Acts, { __index = function(_, name)
		local act = mod.Acts[name]
		return act and function(arg)
			if at and GetTime() - at < 0.5 then return false, "soon" end
			return act(arg)
		end
	end })
	function s.Moved() at = GetTime() end
	function s.Drawn(_, items)
		local k = 0
		for _, it in ipairs(items or {}) do
			for _, v in ipairs({ it.id, it.offer and it.offer.label or "" }) do
				k = k + 1
				if seen[k] ~= v then seen[k], at = v, GetTime() end
			end
		end
		if k ~= n then at = GetTime() end
		for i = k + 1, n do seen[i] = nil end
		n = k
	end
	return s
end

local function placeTip(f)
	f:EnableMouse(true)
	T.Tip(f, function(self) return self.wuberShown and self.wuberShown.title end, function(self)
		local it = self.wuberShown
		return it.full .. "\n" .. it.tipText
	end)
end
-- its words, the same on the row and on the large one
local function saysPlace(f, it, still)
	f.asks:SetText(it.asks or "")
	f.asks:SetTextColor(T.RGB(it.riders > 0 and "white" or "quiet"))
	f.word:SetText(it.word or "")
	f.word:SetTextColor(tone(it.tone))
	f.rest:SetText(it.rest or "")
	f.serve:SetShown(it.offer ~= nil)
	f.serve:Offer(it.offer, still)
end
-- the status in its colour, and beside it the rest, or under it where it is not whole beside it -> how tall they are
local function fitState(f, width)
	local w = math.ceil(T.FlowNeed(f.word))
	local at, down = w > 0 and w + 6 or 0, 0
	local wordH = w > 0 and T.FitPart(f.word, math.min(w, width)) or 0
	if at > 0 and at + T.FlowNeed(f.rest) > width then at, down = 0, wordH + 1 end
	local restH = T.FitPart(f.rest, width - at)
	f.restAt, f.restDown, f.restRoom = at, down, width - at
	f.restLines = restH > 0 and T.FlowNeed(f.rest) <= f.restRoom and 1 or nil
	return math.max(wordH, restH > 0 and down + restH or 0)
end
local function placeState(f, on, x, y)
	T.PlaceOnce(f.word, "TOPLEFT", on, "TOPLEFT", x, -y)
	T.PlaceOnce(f.rest, "TOPLEFT", on, "TOPLEFT", x + f.restAt, -(y + f.restDown))
end

-- how many ask, beside the place with the most of them: a thin line, two plain pictures (T.Bar's round ends take twelve, for each row)
local function buildBar(parent)
	local b = CreateFrame("Frame", nil, parent)
	b:SetHeight(ROW.bar)
	b.track, b.fill = T.Line(b, "white", 0.12, "ARTWORK"), T.Line(b, "accent", 1, "OVERLAY")
	b.track:SetAllPoints(b)
	b.fill:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
	b.fill:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
	b.share = 0
	function b.SetValue(self, share)
		self.share = share
		self.fill:SetShown(share > 0)
		self.fill:SetWidth(math.max(ROW.bar, share * (self.wide or 0)))
	end
	function b.Fit(self, width)
		if self.wide ~= width then
			self.wide = width
			self:SetWidth(width)
			self:SetValue(self.share)
		end
		return ROW.bar
	end
	return b
end

-- list: { high = } the height every row of it takes
local function buildPlace(parent, still, list)
	local row = CreateFrame("Frame", nil, parent)
	T.Surface(row, "plain")
	row.place, row.asks = T.Text(row, "body", "white", "LEFT", "bold"), T.Text(row, "sub", "white", "LEFT", "medium")
	row.word, row.rest = T.Text(row, "caption", "quiet", "LEFT", "medium"), T.Text(row, "caption", "quiet", "LEFT", "regular")
	row.bar = buildBar(row)
	row.bar:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", ROW.side, ROW.air)
	row.serve = T.Pill(row, "", "dark", 76, ROW.pill)
	row.serve:Stands()
	placeTip(row)
	-- how tall its words are at this width
	function row.Natural(self, width)
		if self.natural and self.naturalAt == width and self.naturalMark == shape.mark then return self.natural end
		local at, inner = self.at or {}, width - 2 * ROW.side
		self.at = at
		at.btn = self.serve:IsShown() and math.min(math.ceil(T.FlowNeed(self.serve)), math.floor(inner / 2)) or 0
		local btnH = at.btn > 0 and self.serve:Fit(at.btn) or 0
		local room = inner - (at.btn > 0 and at.btn + ROW.gap or 0)
		-- (a long place is written one step smaller before it takes a second line)
		T.SetFont(self.place, "body", "bold")
		if T.FlowNeed(self.place) > room then T.SetFont(self.place, "sub", "bold") end
		at.asks = T.FitPart(self.place, room)
		local asksH = T.FitPart(self.asks, room)
		local words = at.asks + (asksH > 0 and ROW.under + asksH or 0)
		at.head = math.max(words, btnH)
		at.top = math.floor((at.head - words) / 2)
		at.foot = fitState(self, inner)
		self.natural = math.ceil(at.head + (at.foot > 0 and ROW.under + 1 + at.foot or 0) + ROW.over + ROW.bar + 2 * ROW.air)
		self.naturalAt, self.naturalMark, self.laidHigh = width, shape.mark, nil
		return self.natural
	end
	-- other words at its end -> true when they stand where the last ones did
	function row.Rest(self, text)
		self.rest:SetText(text or "")
		if self.natural and self.restLines == 1 and text and T.FlowNeed(self.rest) <= self.restRoom then return true end
		self.natural = nil
		return false
	end
	function row.Fit(self, width)
		local high = math.max(self:Natural(width), list.high or 0)
		if self.laidHigh == high and self.laidWide == width then return high end -- (it stands as it did: every redraw asks every row)
		self.laidHigh, self.laidWide = high, width
		local at, y = self.at, ROW.air
		T.PlaceOnce(self.place, "TOPLEFT", self, "TOPLEFT", ROW.side, -(y + at.top))
		T.PlaceOnce(self.asks, "TOPLEFT", self, "TOPLEFT", ROW.side, -(y + at.top + at.asks + ROW.under))
		if at.btn > 0 then T.PlaceOnce(self.serve, "TOPRIGHT", self, "TOPRIGHT", -ROW.side, -(y + math.floor((at.head - self.serve:GetHeight()) / 2))) end
		placeState(self, self, ROW.side, y + at.head + ROW.under + 1)
		self:SetSize(width, high)
		self.bar:Fit(width - 2 * ROW.side)
		return high
	end
	return row
end
local function paintPlace(still)
	return function(row, it)
		T.Surface(row, it.picked and "picked" or "plain")
		row.place:SetText(it.mark and it.title .. " " .. it.mark or it.title)
		saysPlace(row, it, still)
		row.bar:SetValue(it.share)
		row.natural = nil
	end
end
-- the rows of one list, all as tall as the tallest
-- l:Say(items) -> true when a row may stand elsewhere now. Most redraws change nothing, or only how long ago the newest rider
-- asked: then those words are written, and nothing is measured or placed again as long as they find room where they stood.
local SHAPE_FIELDS = { "place", "title", "mark", "asks", "riders", "word", "tone", "share", "picked", "offer", "tipText" }
local function sayPlaces(l, items)
	local kept = l.kept
	local moved = kept.n ~= #items
	kept.n = #items
	for i, it in ipairs(items) do
		kept[i] = kept[i] or {}
		if T.Changed(kept[i], it, SHAPE_FIELDS) then moved = true end
	end
	for i, row in ipairs(l.order) do
		if moved then break end
		if T.Changed(row, items[i], PLACE_FIELDS) then moved = not row:Rest(items[i].rest) end
	end
	if moved then l:Set(items) end
	return moved
end
local function buildPlaces(parent, still)
	local list = {}
	local l = T.List(parent, { scroll = false, gap = "gap.usual", fields = PLACE_FIELDS, paint = paintPlace(still),
		build = function(host) return buildPlace(host, still, list) end })
	local fit = l.Fit
	function l.Fit(self, width)
		local high = 0
		for _, row in ipairs(self.order) do high = math.max(high, row:Natural(width)) end
		list.high = high
		return fit(self, width)
	end
	l.kept, l.Say = {}, sayPlaces
	return l
end

-- the first place of the page: the more riders ask, the wider its portal stands open
local function buildFirst(parent, still)
	local f = CreateFrame("Frame", nil, parent)
	T.Surface(f, "raised")
	local c = T.Column(f, { pad = "pad.card", gap = "gap.big" })
	local head = CreateFrame("Frame", nil, c.body)
	f.portal = W.FX.Portal(head, FIRST.portal, { ring = true })
	f.place, f.asks = T.Text(head, "title", "white", "LEFT", "bold"), T.Text(head, "body", "white", "LEFT", "medium")
	f.word, f.rest = T.Text(head, "sub", "quiet", "LEFT", "medium"), T.Text(head, "sub", "quiet", "LEFT", "regular")
	f.mark = T.Text(head, "sub", "quiet", "LEFT", "regular") -- "(you are here)"
	placeTip(f)
	function head.Fit(self, width)
		local x = FIRST.portal + FIRST.gap
		local room = math.max(1, width - x)
		local words = fitState(f, room)
		for _, fs in ipairs({ f.place, f.mark, f.asks }) do
			local h = T.FitPart(fs, room)
			fs.tall = h > 0 and h + ROW.under or 0
			words = words + fs.tall
		end
		local high = math.max(FIRST.portal, words)
		local y = math.floor((high - words) / 2)
		for _, fs in ipairs({ f.place, f.mark, f.asks }) do
			T.PlaceOnce(fs, "TOPLEFT", self, "TOPLEFT", x, -y)
			y = y + fs.tall
		end
		placeState(f, self, x, y)
		if f.portal then T.PlaceOnce(f.portal, "LEFT", self, "LEFT", 0, 0) end
		self:SetSize(width, high)
		return high
	end
	c:Add(head)
	f.bar = c:Add(buildBar(c.body))
	f.serve = c:Add(T.Pill(c.body, "", "dark"))
	function f.Paint(self, it)
		self:SetShown(it ~= nil)
		if not it or not T.Changed(self, it, PLACE_FIELDS) then return end
		T.Surface(self, it.picked and "picked" or "raised")
		self.place:SetText(it.title)
		self.mark:SetText(it.mark or "")
		self.bar:SetValue(it.share)
		saysPlace(self, it, still)
		if self.portal then self.portal:Set({ open = it.riders > 0 and math.min(1, 0.4 + it.riders * 0.12) or 0.15 }) end
	end
	return f
end

---------------------------------------------------------------------------
-- The page "Places right now"
---------------------------------------------------------------------------

local function words(c, size, colour, justify, gap)
	return c:Add(T.Text(c.body, size, colour, justify, "regular"), { gap = gap })
end
local function say(fs, text)
	fs:SetText(text or "")
	fs:SetShown(text ~= nil)
end

local CHIP_FIELDS = { "offer" }
local function paintPage(v)
	local d = Mod.Data(Mod.page, v.data)
	v.data = d
	for i, sort in ipairs(d.sorts) do
		if T.Changed(v.chips[i], sort, CHIP_FIELDS) then v.chips[i]:Offer(sort.offer, Mod) end
	end
	v.first:Paint(d.items[1])
	for i = 2, d.count do v.others[i - 1] = d.items[i] end
	UI.CutAfter(v.others, math.max(0, d.count - 1))
	v.list:Say(v.others)
	v.list:SetShown(d.count > 1)
	v.rows[1] = d.count > 0 and v.first or nil -- (what is on the page now, from the top down)
	for i, row in ipairs(v.list.order) do v.rows[i + 1] = row end
	UI.CutAfter(v.rows, d.count)
	v.none:SetShown(d.empty ~= nil)
	say(v.empty, d.empty)
	say(v.foot, d.foot)
	v.travelNote:SetShown(d.note ~= nil)
	v.travelNote.text:SetText(d.note or "")
	v.still:Drawn(d.items)
	v.column:Layout()
end

local function buildPage(parent)
	local v = UI.Page(parent, { title = W.L["Places right now"], small = W.L["Where riders are waiting or asking"], foot = true,
		tip = { W.L["Back"], W.L["Back to your driver console."] },
		onBack = function()
			UI.Act(Mod, "back")
			return true -- (D.ShowScreen puts the page away)
		end })
	st.screens.places = v
	local c = v.column
	c.cue = true
	v.still, v.rows, v.others, v.chips = stillFor(Mod), {}, {}, {}
	for i = 1, 3 do
		v.chips[i] = T.Pill(c.body, "", "dark", 64, 32)
		v.chips[i]:Stands()
	end
	c:Add(c:Row(v.chips, { breaks = true, gap = "gap.usual" }))
	v.first = c:Add(buildFirst(c.body, v.still), { gap = "gap.big" })
	v.list = c:Add(buildPlaces(c.body, v.still), { gap = "gap.usual" })
	-- nothing to show: a portal that sleeps
	v.none = c:Add(CreateFrame("Frame", nil, c.body), { gap = 28 })
	v.none:SetHeight(FIRST.none)
	local portal = W.FX.Portal(v.none, FIRST.none, { ring = true })
	if portal then
		portal:SetPoint("CENTER", v.none, "CENTER", 0, 0)
		portal:Set({ open = 0 })
	end
	v.empty = words(c, "body", "white", "CENTER", 18)
	v.foot = words(c, "caption", "quiet", "LEFT", 18)
	-- where to go first: in the page's foot, so it is in sight wherever the list stands, and nothing moves under the mouse
	local note = CreateFrame("Frame", nil, c.foot)
	T.Surface(note, "picked")
	note.icon = T.Icon(note, "ms_pin", 30, "white", "ARTWORK")
	note.text = T.Text(note, "sub", "white", "LEFT", "medium")
	function note.Fit(self, width)
		local h = T.FitPart(self.text, width - 2 * ROW.side - 18 - ROW.gap)
		local high = math.max(18, h) + 2 * ROW.air
		T.PlaceOnce(self.icon, "CENTER", self, "LEFT", ROW.side + 9, 0)
		T.PlaceOnce(self.text, "TOPLEFT", self, "TOPLEFT", ROW.side + 18 + ROW.gap, -math.floor((high - h) / 2))
		self:SetSize(width, high)
		return high
	end
	v.travelNote = c:Foot(note)
	v.enter = function(arg)
		UI.Act(Mod, "enter", arg)
		v.still:Moved()
	end
	v.update = function() paintPage(v) end
	return v
end

---------------------------------------------------------------------------
-- The sheet "What riders want"
---------------------------------------------------------------------------

local function buildSheet(parent)
	local sh = T.Sheet(parent, nil, W.L["What riders want"])
	local c = sh.column
	c.cue = true
	local s = { frame = sh, rows = {}, still = stillFor(Mod) }
	st.screens.demand = s
	-- what a bounty is and is not: in the foot, in sight however many rows there are
	s.note = c:Foot(T.Text(c.body, "caption", "quiet", "LEFT", "regular"), { gap = 14 })
	-- (the rows and the line "nobody asks" are each made when they are first needed)
	s.update = function()
		local d = Mod.SheetData(nil, s.data)
		s.data = d
		sh:SetTitle(d.title, d.sub)
		if d.count > 0 and not s.list then
			s.list = c:Add(buildPlaces(c.body, s.still))
			s.rows = s.list.order
		end
		if s.list then
			s.list:Say(d.items)
			s.list:SetShown(d.count > 0)
		end
		if d.empty and not s.empty then s.empty = words(c, "body", "white", "LEFT") end
		if s.empty then say(s.empty, d.empty) end
		say(s.note, d.foot)
		s.still:Drawn(d.items)
		sh.FitColumn()
	end
	s.enter = function()
		s.still:Moved()
		s.update()
	end
	return s
end

---------------------------------------------------------------------------
-- The Drive tab: lines above the riders and under them, and the card of the side pane
---------------------------------------------------------------------------

-- One line: a picture in a disc, what it says, and quiet words under it. opens: it is a button, with an arrow. strong: larger
-- words. Those two stand on glass; a line that only tells something lies on the page itself.
local LINE = { disc = 28, icon = 14, pin = 26, chev = 9, least = 44, after = 10 } -- (the pin is small in its picture)
local LINE_OFFER = {
	words = function(b, text, foot)
		b.text:SetText(text)
		b.sub:SetText(foot)
		b.laid = nil
	end,
	off = function() end, -- (none of them ever is)
}
local function buildLine(parent, glyph, opens, strong)
	local b = CreateFrame(opens and "Button" or "Frame", nil, parent)
	local surface = (opens or strong) and T.Surface(b, "plain")
	b.disc = surface and T.Circle(b, LINE.disc, "accent", "ARTWORK")
	b.icon = T.Icon(b, glyph, glyph == "ms_pin" and LINE.pin or LINE.icon, "accent", "OVERLAY")
	b.icon:SetPoint("CENTER", b, "LEFT", ROW.side + (surface and LINE.disc or LINE.icon) / 2, 0)
	b.text = T.Text(b, strong and "body" or "sub", "white", "LEFT", strong and "bold" or "medium")
	b.sub = T.Text(b, "caption", "quiet", "LEFT", "regular")
	if opens then
		b.chev = T.Icon(b, "back", LINE.chev, "quiet", "OVERLAY")
		b.chev:SetRotation(math.pi)
		b.chev:SetPoint("RIGHT", b, "RIGHT", -ROW.side, 0)
		b:RegisterForClicks("LeftButtonUp")
		local function paint(self)
			local how = self.wuberPressed and "ghost.press" or self.wuberOver and "ghost.hover"
			if how then surface.fill:SetColor(T.Look(how)) else surface:SetKind("plain") end
		end
		b:SetScript("OnEnter", function(self) self.wuberOver = true paint(self) end)
		b:SetScript("OnLeave", function(self) self.wuberOver = nil paint(self) end)
		T.Press(b, { paint = paint })
		T.TakesOffers(b, LINE_OFFER)
	else
		b:EnableMouse(true)
		T.Tip(b, function(self) return self.wuberShown.title end, function(self) return self.wuberShown.tipText end)
	end
	function b.SetTone(self, name)
		self.icon:SetVertexColor(tone(name))
		if not self.disc then return end
		self.disc:SetVertexColor(tone(name))
		self.disc:SetAlpha(0.2)
	end
	function b.Fit(self, width)
		if self.laid == shape.mark and self.laidWide == width then return self.high end
		self.laid, self.laidWide = shape.mark, width
		local x = ROW.side + (self.disc and LINE.disc or LINE.icon) + ROW.gap
		local room = width - x - ROW.side - (opens and LINE.chev + ROW.gap or 0)
		local textH, subH = T.FitPart(self.text, room), T.FitPart(self.sub, room)
		local all = textH + (subH > 0 and ROW.under + subH or 0)
		self.high = math.max(LINE.least, all + 2 * ROW.air)
		local y = math.floor((self.high - all) / 2)
		if self.disc then T.PlaceOnce(self.disc, "LEFT", self, "LEFT", ROW.side, 0) end
		T.PlaceOnce(self.text, "TOPLEFT", self, "TOPLEFT", x, -y)
		if subH > 0 then T.PlaceOnce(self.sub, "TOPLEFT", self, "TOPLEFT", x, -(y + textH + ROW.under)) end
		self:SetSize(width, self.high)
		return self.high
	end
	b:Hide()
	return b
end
-- puts one in the Drive tab's page at y -> where the next thing starts
local function stand(b, v, y)
	T.PlaceOnce(b, "TOPLEFT", v.scroll.content, "TOPLEFT", PAD, -y)
	setShown(b, true)
	return y + b:Fit(INNER) + LINE.after
end
-- each of these draws what the data says at y (d nil: nothing, and it goes) -> where the next thing starts

-- the bounties: "3 riders want Gadgetzan"; a click opens the sheet
local LINE_FIELDS = { "offer" }
local function hideLine(v) if v and v.demand then v.demand:Hide() end end
local function lineAt(v, y, d)
	if not d then
		hideLine(v)
		return y
	end
	local b = v.demand
	if not b then
		b = buildLine(v.scroll.content, "coin", true, true)
		v.demand = b
	end
	if T.Changed(b, d, LINE_FIELDS) then
		b:SetTone("glow")
		b:Offer(d.offer, Mod)
	end
	if d.where then v.where = b end
	return stand(b, v, y)
end

-- v.where: where to drive now; v.busy: riders looking. Never both; v.where is the bounty line itself while that one says it
local HINT_FIELDS = { "text", "second", "third", "title", "tipText" }
local function hideBusy(v)
	for _, name in ipairs({ "where", "busy" }) do
		local b = v and v[name]
		if b and b ~= v.demand then b:Hide() end
	end
end
local function hintAt(v, y, d)
	hideBusy(v)
	if not d then return y end
	local where = d.kind == "where"
	local name = where and "whereLine" or "busy"
	if not v[name] then v[name] = buildLine(v.scroll.content, where and "ms_pin" or "search", false, where) end
	local b = v[name]
	if where then v.where = b end
	if T.Changed(b, d, HINT_FIELDS) then
		b:SetTone(where and "glow" or "muted")
		LINE_OFFER.words(b, d.text, d.third and d.second .. "\n" .. d.third or d.second or "")
	end
	return stand(b, v, y)
end

-- the places under the riders, one pane: the first of them; a click opens the page
local PILL_FIELDS = { "offer", "tone" }
local function pillOf(v)
	if not v.placesPill then v.placesPill = buildLine(v.scroll.content, "ms_pin", true) end
	return v.placesPill
end
local function hidePill(v) if v and v.placesPill then v.placesPill:Hide() end end
local function pillAt(v, y, d)
	if not d then
		hidePill(v)
		return y
	end
	local b = pillOf(v)
	if T.Changed(b, d, PILL_FIELDS) then
		b:SetTone(d.tone)
		b:Offer(d.offer, Mod)
	end
	return stand(b, v, y)
end

-- the card of the side pane; card:Update() -> its height (0 and hidden when there is nothing)
local TWO_PANES = { wide = true }
local CARD_FIELDS = { "title", "all" }
local function buildCard(parent, w)
	local card = CreateFrame("Frame", nil, parent)
	card:SetSize(w or INNER, 40)
	local c, still = T.Column(card, { pad = 0, gap = "gap.usual" }), stillFor(Mod)
	card.head = T.Text(c.body, "body", "white", "LEFT", "bold")
	card.seeAll = T.Pill(c.body, "", "ghost", 64, 24)
	card.seeAll:Stands()
	c:Add(c:Row({ card.head, card.seeAll }, { fill = card.head }))
	card.list = c:Add(buildPlaces(c.body, still))
	card.rows = card.list.order
	card:EnableMouse(true)
	T.Tip(card, function(self) return self.wuberShown and self.wuberShown.title end, function(self) return self.data.tipText end)
	function card.Update(self)
		local d = Mod.CardData(TWO_PANES, self.data)
		setShown(self, d ~= nil)
		if not d then return 0 end
		self.data = d
		local moved = T.Changed(self, d, CARD_FIELDS)
		if moved then
			self.head:SetText(d.title)
			self.seeAll:Offer(d.all, still)
		end
		if self.list:Say(d.items) or moved then self.high = T.FitPart(self, w or INNER) end
		still:Drawn(d.items)
		return self.high
	end
	card:Hide()
	return card
end

-- [end]

D.screens.places, D.screens.demand = buildPage, buildSheet
D.DemandCard = buildCard -- (parent, w) -> card; card:Update() -> its height

-- the Drive tab's own page (UI.Driver.Draw) places these from the top down: each is given y, and answers where the next thing starts
local PANES = {}
local function panes()
	PANES.wide = D.Wide ~= nil and D.Wide("console") == true
	return PANES
end
local KEPT = {}
local function says(view) -- (into the table it filled before)
	local d = Mod[view](panes(), KEPT[view])
	KEPT[view] = d or KEPT[view]
	return d
end
local function drawLine(v, y) return lineAt(v, y, says("LineData")) end
local function drawBusy(v, y) return hintAt(v, y, says("HintData")) end
function D.DrawPlacesPill(v, y) return pillAt(v, y, says("PillData")) end
D.EnsurePlacesPill, D.HidePlacesPill = pillOf, hidePill -- (made with the tab, so its first redraw does less at once)

---------------------------------------------------------------------------
-- What happens with the window never opened: made at login, never later
---------------------------------------------------------------------------

function Mod.maybeCrewWishToast() return (Mod.Acts.tellWish()) end
function Mod.maybeRidersLookingToast() return (Mod.Acts.tellLooking()) end

local function syncRidersLooking(mayToast)
	if mayToast then Mod.maybeRidersLookingToast() end
	if type(UI.RefreshMinimap) == "function" then UI.RefreshMinimap() end
	local wm = W.Mod("UI.Window")
	if type(wm) == "table" and type(wm.syncDriveTabMark) == "function" then pcall(wm.syncDriveTabMark) end
end

-- the Drive tab again, and the page and the sheet that are open over it (only while it is on screen)
local function refreshPlacesUI()
	if D.ui and D.ui.root and D.ui.root:IsVisible() then D.Refresh() end
end

W.Listen("BOUNTY", function(kind)
	if kind == "demand" then
		-- (each notice once, and never both: the riders looking only when the wish said nothing)
		syncRidersLooking(not Mod.maybeCrewWishToast())
		refreshPlacesUI()
	end
end)
W.Listen("BUSYZONES", function() syncRidersLooking(true) refreshPlacesUI() end)
W.Listen("DRIVERS", function() syncRidersLooking(true) refreshPlacesUI() end)
W.Listen("DRIVE", function()
	if dr("IsOpen") == true then P.forgetNotNow() end
	syncRidersLooking(false)
end)
W.Listen("SETTINGS", function(key)
	if key ~= "ridersWaiting" and key ~= "drive.watchBounty" then return end
	syncRidersLooking(key == "ridersWaiting")
	refreshPlacesUI()
end)
for _, ev in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD" }) do
	W.On(ev, function() syncRidersLooking(false) end)
end
-- where the driver stands decides which button says "Serve it": it follows each step into another part of a zone
for _, ev in ipairs({ "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA" }) do W.On(ev, refreshPlacesUI) end
-- for other modules (REFACTOR-MAP section 2): set at the end, when every local holds its final value
Mod.List = List
Mod.Range = Range
Mod.Here = Here
Mod.IsEligible = P.isEligible
Mod.PlaceList = P.summary
Mod.drawLine = drawLine
Mod.hideLine = hideLine
Mod.Busy = Busy
Mod.busyText = busyText
Mod.drawBusy = drawBusy
Mod.hideBusy = hideBusy
Mod.ridersLooking = ridersLooking
Mod.whereToDrive = whereToDrive
Mod.drawWhere = drawBusy
Mod.ridersLookingTipLine = ridersLookingTipLine
Mod.ridersLookingToastText = ridersLookingToastText
