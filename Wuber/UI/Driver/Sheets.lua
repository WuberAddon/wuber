-- Module: UI.Driver.Sheets
-- Purpose: Price and place sheet (with what open drivers ask now, 2.6.0), raid "pick summoners", the row menu, the Group Finder
--   note, the end-of-shift cards (the fair split and "Post to party"), the old addon's card.
-- API: D.screens.sheet, D.screens.gflist, D.screens.raidpick, D.screens.menu, D.screens.retire, D.screens.shift,
--   D.screens.helpershift, D.SplitText, D.PaintSplit, D.MarketText, D.ShiftBestNight
-- Internals: Mod.Data (its views: see "Version 3" below), Mod.Acts, Mod.Kept, Mod.ShiftLine
-- Uses: UI.Driver.Screens, UI.Driver.Wizard
-- Later: UI.Driver.Rows (Rider), UI.Driver.Customers (its row menu items), UI.Share (the split's
--   pill), run time
-- Events: listens SETTINGS, Listen DRIVE_EARNINGS_RESET; fires SETTINGS
-- Standalone: no
-- Test: tests/ui/driver/sheets_test.lua
-- From: UI_Drive.lua 2111-2668 (Wuber 2.2.1); the shift card: UI.Driver.Earnings (2.2.3)
--
local _, W = ...
local Mod = W.Module("UI.Driver.Sheets", { "UI.Driver.Screens", "UI.Driver.Wizard" })

local ScreensMod = W.Mod("UI.Driver.Screens")
local WizardMod = W.Mod("UI.Driver.Wizard")
local Char, INNER, call = ScreensMod.Char, ScreensMod.INNER, ScreensMod.call
local dr, inCombat, money, nameOf = ScreensMod.dr, ScreensMod.inCombat, ScreensMod.money, ScreensMod.nameOf
local safeScript, setShown = ScreensMod.safeScript, ScreensMod.setShown
local short, toast = ScreensMod.short, ScreensMod.toast
-- (2.7.1) a rider's name for a sheet's title, as drawn (W.ShowName: "Streaming: hide names"); the word when there is no name
local function riderTitle(c, word)
	local n = type(c) == "table" and W.Str(c.name) or nil
	return n and W.ShowName(n, "rider", "as") or word
end
local isWarlock, saveOrder = WizardMod.isWarlock, WizardMod.saveOrder
local T = W.Theme

local DR = W.Drive
local D = W.Driver

local K = D.kit or {}

local S, N = W.Str, W.Num

local function adv() return type(W.Advanced) ~= "function" or W.Advanced() == true end

---------------------------------------------------------------------------
-- Version 3: what the sheets show, as plain data, and what a click does, as named actions. The drawing asks nobody else.
-- One Data for every sheet of this file, picked by arg.view:
--   "form"       what the price sheet's boxes start with       { dest = a place somebody wants served }
--   "price"      the price and place sheet                     { form = what its boxes say now }
--   "note"       the note to type in the Group Finder
--   "summoners"  the raid's Warlocks and who summons
--   "menu"       a rider's row menu, or its block step         Mod.Kept.menu, made by the act "openMenu"
--   "shift"      the end of a shift                            { sharedAt }
--   "helper"     the end of a clicker's shift
--   "retire"     the card about the old addon
---------------------------------------------------------------------------

-- outside the three parts: what the console calls, and the one word of the kit a title needs

-- "Pioneer" and its kin before a rider's other words (the shipped list only)
local function pioneerOf(name)
	local look = T.PioneerLook(S(name))
	return look and (T.PioneerLabel(S(name), look) or T.PIONEER[look].word) or nil
end

-- (2.6.0, 2.9.2) The price hint under "My price": what open drivers in `dest` ask now (W.DriverList.PriceRange(dest)),
-- falling back clearly to "Across all places" when alone there (or global when dest is nil). Words only: nothing is
-- sent and the driver's price is never pre-filled or changed.
function D.MarketText(dest)
	local DL = W.DriverList
	if type(DL) ~= "table" or type(DL.PriceRange) ~= "function" then return nil end
	local place = S(dest)
	if place and place ~= "" and place ~= "Unknown" then
		local label = W.PlaceLabel(place)
		local lo, mid, hi, n = DL.PriceRange(place)
		if lo then
			if n == 1 then return W.Lf("One open driver in %s asks %s now", label, money(lo)) end
			return W.Lf("Open drivers in %s now (%d): lowest %s, middle %s, highest %s", label, n, money(lo), money(mid), money(hi))
		end
		local glo, gmid, ghi, gn = DL.PriceRange()
		if not glo then return nil end
		if gn == 1 then return W.Lf("No other open drivers in %s. Across all places: one asks %s", label, money(glo)) end
		return W.Lf("No other open drivers in %s. Across all places: lowest %s, middle %s, highest %s", label, money(glo), money(gmid), money(ghi))
	end
	local lo, mid, hi, n = DL.PriceRange()
	if not lo then return nil end
	if n == 1 then return W.Lf("One open driver asks %s now", money(lo)) end
	return W.Lf("Open drivers now: lowest %s, middle %s, highest %s", money(lo), money(mid), money(hi))
end

-- the line "Post to party" shares (<= 240 characters; nil when there is nothing to share)
function D.SplitText(cut)
	if type(cut) ~= "table" then return nil end
	local text = S(cut.text)
	if not text then
		local bits = {}
		for _, x in ipairs(cut.rows or {}) do
			if N(x.share) and x.share > 0 then bits[#bits + 1] = W.ShowName(x.name, "driver", "full") .. " " .. money(x.share) end
		end
		if #bits == 0 then return nil end
		text = "Shift split: " .. table.concat(bits, ", ")
	end
	return W.Clean(text, 240)
end

-- (2.6.3, 263-D12) "New best night!" once per server day, at the end of the shift that beat every night before
local bestNight = {}
W.Listen("DRIVE_EARNINGS_RESET", function() bestNight = {} end)
local function isBestNight(sum)
	if type(sum) ~= "table" then return false end
	if sum.bestNight ~= nil then return sum.bestNight == true end
	if bestNight.shiftAt ~= nil and sum.at == bestNight.shiftAt then return true end
	local today = dr("ServerDay")
	if today ~= nil and bestNight.day == today then return false end
	return dr("IsBestNight", sum) == true
end
-- says it, and from then on this shift is the one that has it
function D.ShiftBestNight(sum)
	local yes = isBestNight(sum)
	if yes and sum.bestNight == nil then bestNight.day, bestNight.shiftAt = dr("ServerDay"), sum.at end
	return yes
end

-- [data]
local function placeName(p)
	if type(p) == "table" then return S(p.name) end
	return S(p)
end

local function setOffer(o, label, act, arg, tip, tipTitle, foot, off)
	o = o or {}
	o.label, o.act, o.arg, o.tip, o.tipTitle, o.foot, o.off = label, act, arg, tip, tipTitle, foot, off
	return o
end

---- the price and place sheet

local function savedPrice(c) return (K.Price and K.Price()) or N(c.price) or W.MIN_PRICE or 5000 end

-- the boxes as they start: the saved price, place and names. dest: "Serve it" on what riders want fills in that place.
local function formData(arg, out)
	local c = Char() or {}
	local saved, want = S(c.dest) or "", S(arg.dest) or ""
	local place = want ~= "" and W.Clean(want, 40) or saved
	out.price, out.place, out.name = money(savedPrice(c)), place, S(c.service) or ""
	out.mode = place ~= "" and "choose" or "here"
	out.also = dr("NamesFor", place) or ""
	return out
end

-- where the riders of this form would be summoned to; nil: nobody knows
local function formPlace(form)
	if form.mode == "choose" and S(form.place) and form.place ~= "" and form.place ~= "Unknown" then return form.place end
	local p = placeName(call(W.DestHere))
	return p ~= "Unknown" and p or nil
end

-- the box still says the price that is saved: a captain's fare a crew agreed on stays, whatever the lowest is today
local function samePrice(c, form) return N(c.price) ~= nil and money(c.price) == form.price end

-- the price one press of - (dir -1) or + (1) puts in the box: the next quarter, from 5g the next half, from 20g the next whole gold
local function stepTo(copper, dir)
	local function over(edge) return copper > edge or dir > 0 and copper == edge end
	local step = over(200000) and 10000 or over(50000) and 5000 or 2500
	local to = dir > 0 and (math.floor(copper / step) + 1) * step or (math.ceil(copper / step) - 1) * step
	return math.max(W.MIN_PRICE or 5000, to)
end

-- where riders land while no place is chosen: beside me, or at the one station of a crew that stands somewhere else. nil: not known
local function standing()
	local p = placeName(call(W.DestHere))
	if not p or p == "Unknown" then return nil end
	return S((dr("AwayStation"))) or p
end

-- the towns and dungeons of the map I stand on, the nearest first (in a city: of the zone around it): "Another place" offers them before
-- anything is typed
local function placesAround(most)
	local out, map, x, y = {}, call(W.MyPosition)
	if not map then return out end
	local here, zone = placeName(call(W.DestHere)), nil
	for _, p in ipairs(W.PLACES) do if p.kind == "city" and p.mapID == map then zone = p.zone end end
	for _, p in ipairs(W.PLACES) do
		if (p.mapID == map or zone and p.zone == zone) and (p.kind == "town" or p.kind == "dungeon") and not p.r and p.name ~= here and W.PlaceUsable(p) then
			out[#out + 1] = p
		end
	end
	local function far(p) return x and y and p.mapID == map and (p.x - x) ^ 2 + (p.y - y) ^ 2 or 0 end
	table.sort(out, function(a, b)
		local fa, fb = far(a), far(b)
		if fa ~= fb then return fa < fb end
		return a.name < b.name
	end)
	return W.UI.CutAfter(out, most)
end

local function hitsInto(out, form)
	local hits = out.hits or {}
	out.hits = hits
	local list
	if form.mode == "choose" then
		if S(form.query) and form.query ~= "" then list = call(W.SearchPlaces, form.query, 3) elseif form.place == "" then list = placesAround(3) end
	end
	local n = 0
	for _, p in ipairs(type(list) == "table" and list or {}) do
		local name = placeName(p)
		if name and n < 3 then
			n = n + 1
			local h = hits[n] or {}
			hits[n] = h
			local placeTip = W.L["Summon riders to this place."]
			h.id, h.place, h.label, h.tip = name, name, W.PlaceLabel(name), placeTip
		end
	end
	for i = #hits, n + 1, -1 do hits[i] = nil end
end

-- D.MarketText in one short line: "Others in Undercity ask 1g to 2g"; nil: nobody else is open there
local function othersAsk(place)
	local DL = W.DriverList
	if type(DL) ~= "table" or type(DL.PriceRange) ~= "function" then return nil end
	local lo, _, hi, n = DL.PriceRange(place)
	if not lo then return nil end
	if n == 1 then return W.Lf("One open driver in %s asks %s now", W.PlaceLabel(place), money(lo)) end
	if money(lo) == money(hi) then return W.Lf("Others in %s ask %s", W.PlaceLabel(place), money(lo)) end
	return W.Lf("Others in %s ask %s to %s", W.PlaceLabel(place), money(lo), money(hi))
end

-- The place as a fact. A place chosen by name counts only while I stand there: where riders would be told another one, that is said before
-- it is saved (DR.ChosenMismatch has the rule).
local function spotInto(out, form)
	local spot = out.spot or {}
	out.spot = spot
	spot.warn, out.finding = nil, false
	if not out.choose then
		local here = standing()
		spot.title, spot.sub = here and W.PlaceLabel(here) or W.L["Where I stand"], here and W.L["Where I stand"] or nil
		spot.tip = W.L["Riders are summoned to the place you're standing in (it follows you)."]
		return
	end
	local known = form.place ~= "" and call(W.PlaceNamed, form.place) or nil
	-- (a place is chosen and nobody types on: its name stands on the card, and the box for it is put away)
	out.finding = not known or S(form.query) ~= nil and form.query ~= ""
	spot.title = known and W.PlaceLabel(known.name) or W.L["Choose a place"]
	spot.sub = adv() and form.place == "" and W.L["Leave it empty to use where you stand."] or nil
	spot.tip = W.L["Pick a place by name: only listed while you stand there."]
	local miss, told = nil, nil
	if known then miss, told = dr("ChosenMismatch", known.name) end
	if miss and told then
		local place = W.PlaceLabel(told)
		if dr("SamePlace", told, placeName(call(W.DestHere)) or "") == true then
			spot.warn = W.Lf("You're in %s, so riders see %s.", place, place)
		else
			spot.warn = W.Lf("Your Warlock is in %s, so riders see %s.", place, place)
		end
	elseif miss then
		spot.warn = W.Lf("You're listed where you stand: go to %s to be listed there", W.PlaceLabel(miss))
	end
end

local function priceData(arg, out)
	local c, form = Char() or {}, arg.form or formData({}, {})
	local floor, isAdv = W.MIN_PRICE or 5000, adv()
	local lowest = W.Lf("Wuber's lowest fare is %s", money(floor))
	out.title, out.priceLabel = W.L["Price and place"], W.L["My price"]
	out.priceTip = W.L["What one summon costs. Type 1g, 1g 50s or 2g, then Enter or Save. Wuber's lowest fare is 1g."]
	-- in WUBER HOUR riders pay less than the box says; the box keeps the price that comes back after it
	local own, live = savedPrice(c), dr("WuberHourActive") == true and N(dr("EffectivePrice")) or nil
	out.hour = live and live < own and W.L["WUBER HOUR"] .. " · " .. money(live) or nil
	out.hourTitle, out.hourTip = W.L["WUBER HOUR"], W.L["On: join WUBER HOUR every day from 16:20 to 17:19 realm time. Your fare caps at 67s during the hour and returns to your normal price at 17:20. Off: stay at your normal price unless you join for today."]
	-- the price
	local copper = W.ParseMoney(form.price)
	out.noteTone = copper and "quiet" or "warn"
	if copper and dr("PriceFrom") then -- (3.0.0) a crew member's window: the captain's price counts, whatever is typed here
		out.priceNote = W.L["Follows your driver's setting."]
		if not samePrice(c, form) then out.noteTone = "warn" end
	elseif not copper then
		out.priceNote = W.L["Type it like 1g, 1g 50s or 2g"]
	elseif copper < floor and not samePrice(c, form) then
		out.priceNote = W.Lf("Wuber's lowest fare is %s: it'll be %s", money(floor), money(floor))
	else
		out.priceNote = nil -- (the - rests at the lowest fare and says why)
	end
	-- - and +: the price each would put in the box; both rest while the captain's price counts
	local from = copper or own
	out.less, out.more = stepTo(from, -1), stepTo(from, 1)
	out.moreOff = dr("PriceFrom") and W.L["Follows your driver's setting."] or nil
	out.lessOff = out.moreOff or from <= floor and lowest or nil
	-- (while a place is being typed, "ea" is none yet: nothing is said about it)
	hitsInto(out, form)
	local half = #out.hits > 0
	for _, h in ipairs(out.hits) do if W.Key(h.place) == W.Key(form.query) then half = false end end
	-- (the console draws this sheet again with each redraw of its own: what the others ask is counted again for another place, else after
	-- two seconds)
	local at, t = not half and (formPlace(form) or "") or nil, GetTime()
	if out.marketOf ~= at or not out.marketAt or t - out.marketAt >= 2 then
		out.marketOf, out.marketAt = at, t
		out.market = at and at ~= "" and othersAsk(at) or nil
		if isAdv and at and not out.market then out.market = D.MarketText(at ~= "" and at or nil) end -- (nobody else there: what they ask elsewhere)
	end
	-- the place; with crew at two places or more each Warlock summons to where they stand
	local stations = D.Stations and D.Stations() or {}
	out.multi, out.multiSub = nil, nil
	if #stations >= 2 then
		local names = {}
		for _, s in ipairs(stations) do names[#names + 1] = W.PlaceLabel(S(s.place)) end
		out.multi, out.multiSub = W.L["Each Warlock summons to where they stand"], W.Lf("Right now: %s", table.concat(names, " · "))
	end
	out.toLabel = not out.multi and W.L["Summon to"] or nil
	out.mode = form.mode
	out.choose = form.mode == "choose" and not out.multi
	if out.multi then out.spot = nil else spotInto(out, form) end
	out.also = out.choose and isAdv and W.L["Also called"] or nil
	out.names = out.choose and dr("NamesFor", form.place) or "" -- (the saved ones, while it is the saved place)
	-- the name
	out.service = isAdv and W.L["Name riders see"] or nil
	local spam = isAdv and form.name ~= "" and call(W.SpamReason, form.name) or nil
	local refused = Mod.Kept.refused
	out.why = spam and W.Lf("That name looks like spam to the filter (%s). Try another.", tostring(spam))
		or isAdv and refused and refused.name == form.name and W.Lf("Name not saved: %s", refused.why) or nil
	-- (3.0.0) half a name is no place. One that was saved before may stay as it is
	local lost = out.choose and form.place ~= "" and form.place ~= (S(c.dest) or "") and not call(W.PlaceNamed, form.place)
	out.ok = copper ~= nil and not spam and not lost
	-- (no act here: a click saves what the boxes say at that moment, so the drawing hands them over)
	local saveTip = W.L["Riders see the new price and place at once; your crew gets them too."]
	out.save = setOffer(out.save, W.L["Save"], nil, nil, saveTip, W.L["Save"], nil,
		not copper and out.priceNote or spam and out.why or lost and W.L["Choose a place"] or nil)
	return out
end

---- the Group Finder note: the steps, and a short note in big letters for the driver to TYPE by hand (the game's Note box refuses
---- paste and addon SetText, so there is no copy box). Wuber never creates the listing. Words: W.GroupFinder.DRAFT_WORDS (drafts).

local function noteData(_, out)
	local WD = W.GroupFinder.DRAFT_WORDS
	out.title, out.steps = WD.listButton, WD.steps
	out.text = WD.note:format(K.Dest and K.Dest() or WD.here)
	return out
end

---- pick summoners

-- the raid's Warlocks (DR.RaidWarlocks(): key, name, shards, app), me first when I'm one
local function raidWarlocks()
	local out, seen = {}, {}
	if isWarlock() and W.myKey then
		out[1] = { key = W.myKey, name = W.Me and W.Me() or "Me", me = true, app = true, shards = dr("Shards") }
		seen[W.myKey] = true
	end
	local list = dr("RaidWarlocks")
	for _, x in ipairs(type(list) == "table" and list or {}) do
		local k = type(x) == "table" and (S(x.key) or (S(x.name) and W.Key(x.name))) or nil
		if k and not seen[k] then
			seen[k] = true
			out[#out + 1] = { key = k, name = S(x.name) or nameOf(k), app = x.app ~= false, shards = x.shards, offer = S(x.offer) }
		end
	end
	return out
end

local function placeOf(key)
	for i, k in ipairs(type(dr("Summoners")) == "table" and dr("Summoners") or {}) do
		if k == key then return i end
	end
	return nil
end
-- what a Warlock said to the card: "waiting", "no", or nil
local function saidOf(p)
	local o = type(DR.offers) == "table" and DR.offers[p.key] or nil
	local said = type(o) == "table" and o.state or nil
	return (said == "waiting" or p.offer == "waiting") and "waiting" or said or p.offer
end

local ORDER = { "summons first", "summons second", "summons third" } -- (not through W.L here: summonerRow asks W.L with the word it takes)
local function summonerRow(it, p)
	local n = placeOf(p.key)
	local said = not n and saidOf(p) or nil
	local shards = N(p.shards)
	it.key, it.me, it.app, it.n = p.key, p.me or false, p.app, n
	it.name = ScreensMod.crewName(p.name)
	it.title = p.me and W.Lf("You (%s)", it.name) or it.name
	local bits = {}
	if n then bits[1] = ORDER[n] and W.L[ORDER[n]] or W.Lf("summons %s", W.UI.Ordinal(n)) end
	if said == "waiting" then bits[#bits + 1] = W.L["waiting for a yes"] elseif said == "no" then bits[#bits + 1] = W.L["said no"] end
	bits[#bits + 1] = shards and W.Plural(shards, "%d shard", "%d shards") or W.L["shards unknown"]
	it.sub = table.concat(bits, " · ")
	it.subTone = shards == 0 and "warn" or n and "good" or "quiet"
	it.without = not p.app and W.L["no Wuber"] or nil
	it.tip = p.app and W.L["Has Wuber: gets the big button and the portal call."] or W.L["Your Wuber can't hear theirs: you call them in raid chat when it's their turn."]
	local on = n ~= nil or said == "waiting"
	local arg = it.switch and it.switch.arg or {}
	arg.key, arg.app, arg.on = p.key, p.app, not on
	local tipTitle = W.L["Summons for the raid"]
	it.switch = setOffer(it.switch, nil, "summoner", arg, p.me and W.L["On: you summon raiders too."]
		or not p.app and W.L["On: your Wuber can't hear theirs, so your big button asks them in raid chat to summon each raider."]
		or W.L["On: this Warlock gets a card to say yes; then their big button summons the next raider."], tipTitle)
	it.switch.on = on
end

local function summonersData(_, out)
	out.title, out.sub = W.L["Pick summoners"], W.L["Warlocks in your raid · tick who summons"]
	local rows, list = out.rows or {}, raidWarlocks()
	out.rows = rows
	for i, p in ipairs(list) do summonerRow(W.UI.ItemAt(rows, i, p.key), p) end
	W.UI.CutAfter(rows, #list)
	out.empty = #list == 0 and W.L["No Warlocks in your raid yet. Invite them, then tick who summons here."] or nil
	local doneTip = W.L["Back to the raid console. Ticked Warlocks who said yes summon in this order."]
	out.done = setOffer(out.done, W.L["Done"], "close", "raidpick", doneTip)
	return out
end

---- the row menu

-- the rider the open menu is about, as the queue has them now; nil: they are gone. m.loose: they were in no list to begin with
-- (Customers' "Block"), so nobody can go.
local function menuRider(m)
	if m.loose then return m.c end
	local c = W.Mod("UI.Driver.Rows").Rider(m.key, m.raid)
	return (m.raid or c == m.c) and c or nil
end

-- which of its items goes where: the one big button, the ride, note and gift side by side, the way out
local GROUP = { invite = "main", next = "main", top = "main", note = "pair", gift = "pair",
	oops = "out", falselead = "out", drop = "out", rdrop = "out", block = "out" }

local function menuData(m, out)
	local items = out.items or {}
	out.items = items
	local c = menuRider(m)
	out.gone = c == nil
	if not c then return out end
	local raid, isAdv = m.raid, adv()
	local n = 0
	-- the click carries who and what the row showed: the act compares them with the menu of that moment
	local function put(id, label, foot, icon, tone, act)
		n = n + 1
		local it = W.UI.ItemAt(items, n, id)
		it.group, it.icon, it.tone = GROUP[id] or "ride", icon, tone or "accent"
		local arg = { id = id, key = m.key, name = c.name, label = label }
		it.offer = setOffer(it.offer, label, act or "pick", arg, foot, nil, foot)
		return it
	end
	-- what Customers adds: its own acts, with what their button was drawn with
	local more = W.Mod("UI.Driver.Customers").Data({ view = "menu", key = S(c.key), name = S(c.name), raid = raid or nil })
	local function theirs(id, o, foot, icon, tone)
		local it = put(id, o.label, foot, icon, tone, "customer")
		local arg, was = it.offer.arg, o.arg
		arg.act = o.act
		if type(was) == "table" then arg.flat, arg.queued = false, was.queued else arg.flat = true end
		it.offer.tip, it.offer.tipTitle = o.tip, o.tipTitle
	end
	local function ofCustomers()
		if more.getapp then
			theirs("getapp", more.getapp, more.getapp.foot, "chat")
		elseif more.whynot then
			local it = put("getappwhy", more.whynot.label, more.whynot.foot, "portal", "quiet", "stay") -- (a reason, no action: the menu stays)
			it.offer.tip, it.offer.tipTitle = more.whynot.tip, more.whynot.tipTitle
		end
		if more.note then theirs("note", more.note, nil, "note") end
		if more.gift then theirs("gift", more.gift, nil, "gift") end
	end

	if raid then
		if not S(c.claimedBy) then put("top", W.L["Move to top"], W.L["Summoned next, before the others (click)"], "summon") end
		put("rdrop", W.L["Take off the list"], W.L["Nothing is said (right-click)"], "close", "quiet")
	else
		if c.state == "lead" then
			-- a rider's friend who is in the group already ("came with Dan?"): the words of the row's own pill
			local add = D.CanAddRider(c)
			put("invite", add and W.L["Add rider"] or W.L["Invite"], add and W.L["They want a summon too: puts them in your queue."] or W.L["Invite them to your group now"], "ride")
		elseif c.state == "joined" or c.state == "waiting" then
			put("next", (c.state == "waiting" or (N(c.tries) or 0) > 0) and W.L["Summon again"] or W.L["Summon next"], W.L["Their summon comes before the others"], "summon")
		end
		if isAdv then
			if c.state ~= "lead" then put("paid", W.L["Mark as paid"], W.L["They paid some other way (Ctrl-click)"], "coin") end -- (a lead is not invited yet)
			ofCustomers()
			put("helper", W.L["Not a rider (a clicker)"], W.L["They came to click the portal: never billed"], "star")
		end
		if dr("CanOops", c) == true then
			put("oops", W.L["Oops, wrong invite"], W.L["Says sorry and removes them"], "chat")
		elseif dr("CanFalseLead", c) == true then -- (#1131)
			put("falselead", W.L["Oops, false lead"], W.L["Not a ride request: their same words stay hidden until you reload"], "close")
		end
		put("drop", W.L["Take off the list"], isAdv and W.L["Nothing is said (right-click)"] or W.L["Nothing is said"], "close", "quiet")
		put("block", W.L["Block..."], isAdv and W.L["Never serve them again (shift-right-click)"] or W.L["Never serve them again"], "lock", "warn", "askBlock")
	end
	W.UI.CutAfter(items, n)

	-- the head
	local pioneer = pioneerOf(c.name)
	if m.blocking then
		out.title, out.sub = W.Lf("Block %s?", short(c.name)), W.L["They won't be served again"]
	elseif raid then
		out.title, out.sub = riderTitle(c, W.L["Raider"]), (pioneer and (pioneer .. " · ") or "") .. W.L["Raid summon · no charge"]
	else
		out.title = riderTitle(c, W.L["Rider"])
		out.sub = table.concat({ pioneer or "", S(c.wuberLabel) or (c.source == "wuber" and W.L["Booked through Wuber"]) or "", D.Passphrase and D.Passphrase(c) or "" }, "\1")
			:gsub("^\1+", ""):gsub("\1+$", ""):gsub("\1+", " · ")
	end
	-- the block step: a reason, then Block
	out.blocking = m.blocking and true or false
	local b = out.block or {}
	out.block = b
	b.name, b.key, b.hint = c.name, m.key, W.L["Why (they're told if you chose Block and tell them)"]
	b.hintTitle, b.hintTip = W.L["Reason"], W.L["A few words on why. Shared with your crew; told to them if that setting is on."]
	local blockTip = W.L["They won't be invited or summoned again by your crew. Undo it in Blocked."]
	b.offer = setOffer(b.offer, W.L["Block"], nil, nil, blockTip, W.L["Block"])
	return out
end

---- the end of a shift

-- "1.5g" an hour, "2.5 h" open
local function tenths(v) return W.Locale.Decimal(v >= 10 and tostring(math.floor(v + 0.5)) or (("%.1f"):format(v):gsub("%.0$", ""))) end
local function gph(copper) return copper >= 10000 and tenths(copper / 10000) .. "g" or ScreensMod.earned(copper) end
local function hoursText(minutes)
	if minutes < 60 then return W.Lf("%d min", math.floor(minutes + 0.5)) end
	return W.Lf("%s h", tenths(minutes / 60))
end

local function stat(out, i, label, value, sub, tone)
	local t = out.stats[i] or {}
	out.stats[i] = t
	t.id, t.label, t.value, t.sub, t.tone = i, label, value, sub or "", value == "-" and "quiet" or tone
end

-- "7 more verified summons to Night Driver"; nil at the top title
local function rankLine()
	local info = dr("RankInfo")
	local nxt = type(info) == "table" and info.rung and type(W.RANKS) == "table" and W.RANKS[info.rung + 1] or nil
	if not (nxt and info.nextAt) then return nil end
	return W.Plural(math.max(0, math.floor(N(info.toNext) or 0)), "%d more verified summon to %s", "%d more verified summons to %s", W.L[nxt.title])
end

-- the line for the party: once per card (sharedAt: the shift whose split was posted)
function Mod.ShiftLine(sharedAt)
	local sum = D.lastShift
	if not adv() or type(sum) ~= "table" or not sum.cut or sharedAt == sum.at then return nil end
	return D.SplitText(sum.cut)
end

-- the fair split: who did what and their share, the rule, and that helpers are paid by trade
local function splitInto(out, sum, sharedAt)
	local cut = adv() and type(sum.cut) == "table" and sum.cut or nil
	local rows = cut and type(cut.rows) == "table" and cut.rows or {}
	if #rows == 0 then
		out.split = nil
		return
	end
	local sp = out.split or { rows = {} }
	out.split = sp
	sp.title, sp.tip = W.L["Fair split"], D.CutRuleText(cut.rule, cut.pct, rows)
	for i, x in ipairs(rows) do
		local it = sp.rows[i] or {}
		sp.rows[i] = it
		it.id, it.name = i, x.key == W.myKey and W.L["You"] or W.ShowName(x.name, "driver", "full")
		it.did, it.share = D.CutWords(x.casts, x.clicks), N(x.share) and ScreensMod.earned(x.share) or "-"
	end
	W.UI.CutAfter(sp.rows, #rows)
	sp.rule, sp.note = D.CutRuleText(cut.rule, cut.pct, rows, true), W.L["Pay your clickers by trade."]
	sp.line = Mod.ShiftLine(sharedAt)
end

local function shiftData(arg, out)
	local sum = D.lastShift or {}
	local copper, rides, tips = N(sum.copper) or 0, N(sum.rides) or 0, N(sum.tips) or 0
	local crewR, crewC, open = N(sum.crewRides) or 0, N(sum.crewCopper) or 0, N(sum.open)
	out.title, out.at = W.L["Shift complete"], sum.at
	-- (round 13, I11) the split shares the crew's whole takings (mine and what my crew took), so the headline and the rate are that
	local whole = copper + crewC
	out.gold = ScreensMod.earned(whole)
	out.goldSub = W.L["this shift"] .. ((open and open >= 600) and " · " .. W.Lf("%s an hour", gph(whole / (open / 3600))) or "")
	out.stats = out.stats or {}
	stat(out, 1, W.L["Rides"], tostring(rides + crewR), crewR > 0 and W.Lf("%s yours · %s crew", rides, crewR) or rides == 1 and W.L["rider paid"] or W.L["riders paid"], "white")
	stat(out, 2, W.LC("gold received", "Tips"), tips > 0 and money(tips) or "-", nil, "fare")
	local n = 2
	if adv() then
		n = 4
		local bh = N(sum.bestHour)
		stat(out, 3, W.L["Best hour"], bh and ("%02d:00"):format(bh) or "-", bh and N(sum.bestCopper) and ScreensMod.earned(sum.bestCopper) or nil, "white")
		stat(out, 4, W.LC("hours open", "Open"), open and hoursText(open / 60) or "-", nil, "white")
	end
	W.UI.CutAfter(out.stats, n)
	out.goal, out.goalReached = nil, false
	if D.ShiftGoalText then out.goal, out.goalReached = D.ShiftGoalText(D.lastShift) end
	out.bestNight = isBestNight(D.lastShift) and W.L["New best night!"] or nil
	out.rank = rankLine()
	local total = N((dr("RidersHelped"))) or 0
	out.helped = D.RidersHelpedText(total, math.min(total, rides))
	splitInto(out, sum, arg.sharedAt)
	local doneTip = W.L["Back to your console. Earnings has every shift's numbers."]
	out.done = setOffer(out.done, W.L["Nice"], "close", "shift", doneTip, W.L["Done"])
	return out
end

local function helperData(_, out)
	local sum = D.lastHelperShift or {}
	local clicks, share = math.max(0, math.floor(N(sum.clicks) or 0)), math.max(0, math.floor(N(sum.share) or 0))
	out.title = W.L["Shift complete"]
	out.share = W.Lf("Suggested share: %s", share > 0 and money(share) or "0c")
	out.clicks = W.Plural(clicks, "%d portal clicked this shift", "%d portals clicked this shift")
	out.note = W.L["This is a suggested split, not a promise of payment."]
	local doneTip = W.L["Back to your console. Earnings has every shift's numbers."]
	out.done = setOffer(out.done, W.L["Nice"], "close", "helpershift", doneTip, W.L["Done"])
	return out
end

---- the old addon's card (the old 1.x summoning addon still drives). It never names it (the author, 18 Nov).

local function retireData(_, out)
	local db = DR.db or (W.db and W.db.drive)
	local r = Mod.Kept.retire
	out.shown = dr("Lock") == "rr" and type(db) == "table" and db.imported ~= nil and not r.later
	out.title = W.L["Your old summoning addon is still on"]
	out.tone = r.failed and "warn" or "quiet"
	-- (#230) ReloadUI from addon code is blocked in the real client (tainted): the player types it
	out.text = r.failed and W.L["Untick your old summoning addon in the AddOns list (Esc > AddOns), then type /reload."] or r.off and W.L["Type /reload to finish"]
		or W.L["Your price, crew, messages, blocked list and earnings are copied into Wuber. Switch the old addon off and Wuber drives from now on."]
	local goTip = W.L["Turns your old summoning addon off and asks you to type /reload to finish. Wuber then drives with everything it had."]
	local goTipTitle = W.L["Switch it off"]
	out.go = not (r.off and not r.failed) and setOffer(nil, W.L["Switch it off and reload"], "retire", nil, goTip, goTipTitle) or nil
	local laterTip = W.L["Keep the old addon driving for now. The card comes back next time you log in."]
	out.later = setOffer(out.later, W.L["Later"], "retireLater", nil, laterTip, W.L["Later"])
	return out
end

local VIEWS = { form = formData, price = priceData, note = noteData, summoners = summonersData, menu = menuData, shift = shiftData, helper = helperData, retire = retireData }
function Mod.Data(arg, out)
	arg = arg or {}
	local view = VIEWS[arg.view]
	if not view then error("UI.Driver.Sheets: no view " .. tostring(arg.view)) end
	return view(arg, out or {})
end

-- [acts]
Mod.Kept = { retire = {} } -- what a sheet remembers between two redraws: menu, refused (a name the engine did not take), retire
Mod.Acts = {}
local Acts, Kept = Mod.Acts, Mod.Kept

local function screenOf(name)
	local ds = W.UI and W.UI.drive
	if not ds then return nil end
	if name == "menu" or name == "retire" then return ds[name] end
	return ds.screens and ds.screens[name]
end
local function redraw(name)
	local s = screenOf(name)
	if s and s.update then s.update() end
end

-- closes one of the sheets. at once: another one comes up in its place
function Acts.close(name, atOnce)
	local s = screenOf(name)
	if not (s and s.frame) then return false, "closed" end
	s.frame:Close(atOnce)
	return true
end

-- the row no longer means what it showed: nothing is done, the sheet shows what is true now
local function changed(name)
	redraw(name)
	D.Refresh(true)
	return false, "changed"
end

-- Save, or Enter in one of the boxes (form.byKey). form: what the boxes say at this moment.
function Acts.savePrice(form)
	local c = Char()
	if not c then return false, "nobody" end
	if not priceData({ form = form }, {}).ok then return false, "wrong" end
	Kept.refused = nil
	local named = form.name ~= (S(c.service) or "")
	local function refuse(why)
		Kept.refused = { name = form.name, why = S(why) or W.L["refused"] }
		redraw("sheet")
		return false, "name"
	end
	-- the name is looked at first: a refused one saves nothing of the rest
	if named and W.Clean(form.name, 96) ~= "" then
		local _, why = W.CleanService(W.Clean(form.name, 96), W.myName)
		if why then return refuse(why) end
	end
	if not samePrice(c, form) then
		local copper, floor = W.ParseMoney(form.price), W.MIN_PRICE or 5000
		local whose = dr("PriceFrom")
		if copper < floor and not whose then
			copper = floor
			toast(W.Lf("Wuber's lowest fare is %s: your price is %s", money(floor), money(floor)), "info")
		end
		if whose then toast(DR.PriceFromLine(), "info") else dr("SetPrice", math.floor(copper + 0.5)) end
	end
	-- with 2+ stations the place is where each Warlock stands: it isn't changed here
	if #(D.Stations and D.Stations() or {}) < 2 then
		local choose = form.mode == "choose"
		dr("SetDest", choose and W.Clean(form.place, 40) or "")
		c.destWords = choose and W.Clean(form.also, 60) or ""
	end
	if named then
		local ok, why = dr("SetService", form.name)
		if ok == false then return refuse(why) end
	end
	W.Fire("SETTINGS", "price")
	call(W.SendBeacon)
	call(DR.Changed)
	if form.byKey then W.Sound("click") end -- (Save clicks by itself)
	Acts.close("sheet")
	D.Refresh(true)
	return true
end

-- the price sheet opens: what an earlier Save said about a name is over
function Acts.openPrice()
	Kept.refused = nil
	return true
end

---- pick summoners

-- (AUD-226) a full crew and one more Warlock ticked: said, with the real limit
local function crewFull()
	local c = dr("char")
	if type(c) == "table" and type(c.crew) == "table" and #c.crew < (tonumber(W.Drive.CREW_MAX) or 8) then return end
	toast(W.Lf("Crew is full (%d players)", tonumber(W.Drive.CREW_MAX) or 8), "warn")
end

-- a Warlock without Wuber: they are added, and the big button calls them in raid chat
local function addPlain(p)
	local added
	if type(DR.AddPlainSummoner) == "function" then added = dr("AddPlainSummoner", p.name) else added = dr("AddPlainHelper", p.name, "L") end
	if not added then
		crewFull()
		return false
	end
	toast(W.Lf("%s summons (no Wuber: your button calls them in raid chat)", ScreensMod.crewName(p.name)), "info")
	return true
end

-- one switch: { key, app, on = what the click sets }. false: it goes back
function Acts.summoner(arg)
	local p
	for _, x in ipairs(raidWarlocks()) do if x.key == arg.key then p = x end end
	-- they left the raid, or Wuber learnt meanwhile whether they have it (a card or a call in raid chat), or they are ticked already
	local at = p and placeOf(p.key)
	if not p or p.app ~= arg.app or (at ~= nil or saidOf(p) == "waiting") == arg.on then
		changed("raidpick")
		return nil, "changed" -- (not false: the switch shows what is true now, it does not go back)
	end
	local done = true
	local order = {}
	for _, k in ipairs(type(dr("Summoners")) == "table" and dr("Summoners") or {}) do
		if k ~= p.key then order[#order + 1] = k end
	end
	if not arg.on then
		if at then saveOrder(order) end
		if not p.me then dr("RemoveCrew", p.name) end
	elseif p.me then
		order[#order + 1] = p.key
		saveOrder(order)
	elseif p.app then
		local inCrew = dr("CrewEntry", p.key) -- (already crew: no card, they summon at once)
		done = dr("OfferCrew", p.name, "raid") ~= false
		if not done then toast(W.Lf("Couldn't ask %s", ScreensMod.crewName(p.name)), "warn")
		elseif not inCrew then toast(W.Lf("Asked %s to summon", ScreensMod.crewName(p.name)), "info") end
	else
		done = addPlain(p)
	end
	D.Refresh(true)
	redraw("raidpick")
	return done
end

---- the row menu

-- the menu opens for this record: a rider in the queue or on the raid's list, or anybody { name, paid, state, raid = false } (Customers'
-- "Block": about a customer, raid summons or not)
function Acts.openMenu(c)
	c = type(c) == "table" and c or {}
	local m = { view = "menu", c = c, name = c.name, key = S(c.key) or (S(c.name) and W.Key(c.name)) or nil }
	m.raid = c.raid ~= false and K.RaidMode ~= nil and K.RaidMode() == true
	local now = W.Mod("UI.Driver.Rows").Rider(m.key, m.raid)
	m.loose = now == nil or not m.raid and now ~= c
	m.reason = ((N(c.paid) or 0) == 0 and (c.state == "arrived" or c.state == "waiting")) and "didn't pay" or "blocked by hand"
	Kept.menu = m
	W.Mod("UI.Driver.Customers").Acts.enter({ view = "menu", key = S(c.key), name = S(c.name) })
	if W.db then W.db.holdTip = true end
	return true
end

-- the open menu, when the row { id, key, name, label } still says what it said when it was drawn
local function stillThere(arg)
	local m = Kept.menu
	if not m or arg.key ~= m.key then return nil end
	local d = menuData(m, {})
	for _, it in ipairs(d.gone and {} or d.items) do
		local a = it.offer.arg
		if a.id == arg.id and a.name == arg.name and a.label == arg.label and a.act == arg.act then return m, menuRider(m) end
	end
	return nil
end

function Acts.pick(arg)
	local m, c = stillThere(arg)
	if not m then return changed("menu") end
	local id, done = arg.id, true
	if id == "top" or id == "rdrop" then
		done = D.RaidAction(c, id == "top" and "top" or "drop")
	else
		done = D.RowAction(c, id)
	end
	Acts.close("menu")
	return done ~= false
end

-- one of Customers' items: its own act decides, with what its button was drawn with. It closes when something was done.
function Acts.customer(arg)
	if not stillThere(arg) then return changed("menu") end
	if arg.act == "openNote" then Acts.close("menu", true) end
	local done, why = W.UI.Act(W.Mod("UI.Driver.Customers"), arg.act, arg.flat and arg.name or { name = arg.name, queued = arg.queued })
	if done == false then return changed("menu") end
	Acts.close("menu")
	return done, why
end

function Acts.stay() return true end

-- "Block...": the reason is asked first. Block takes no click in its first half second: a double click on the row would hit it.
local BLOCK_AFTER = 0.5
function Acts.askBlock(arg)
	local m = stillThere(arg)
	if not m then return changed("menu") end
	m.blocking, m.blockFrom = true, GetTime() + BLOCK_AFTER
	redraw("menu")
	return true
end

-- { key, name, why = what the reason box says }
function Acts.block(arg)
	local m = Kept.menu
	local c = m and m.blocking and menuRider(m)
	if not c or arg.name ~= c.name or arg.key ~= m.key then return changed("menu") end
	if GetTime() < m.blockFrom then return false, "early" end
	local why = W.Clean(arg.why, 60)
	local done = D.RowAction(c, "block", why ~= "" and why or "blocked by hand")
	Acts.close("menu")
	return done ~= false
end

---- the end of a shift

-- the card came up: tonight's best night is said once
function Acts.shiftSeen()
	D.ShiftBestNight(D.lastShift)
	return true
end

---- the old addon's card

function Acts.retire()
	if inCombat() then
		toast(W.L["After the fight"], "warn")
		return false, "fight"
	end
	-- what the old addon recorded since the import comes over now, while its data is loaded
	dr("MergeRetired")
	local DisableAddOn = type(C_AddOns) == "table" and C_AddOns.DisableAddOn or DisableAddOn
	local done = type(DisableAddOn) == "function" and pcall(DisableAddOn, "RitualRides")
	Kept.retire.off, Kept.retire.failed = done, not done
	redraw("retire")
	D.Refresh(true) -- (the card is lower now: what stands under it moves up)
	return done
end

function Acts.retireLater()
	Kept.retire.later = true -- (this session; the card comes back at the next login)
	local db = DR.db or (W.db and W.db.drive)
	if type(db) == "table" then db.rrCard = "later" end
	D.Refresh(true)
	return true
end
-- [draw]
-- A click on something nobody can have read yet does nothing: for half a second after a sheet's rows came up, or others took their
-- place, under a mouse that lies still, the second click of a double click would do the new thing. A mouse that moved has seen it.
local UNREAD, STILL = 0.5, 8 -- seconds; pixels of the screen
local function unread(s)
	s.unreadAt = GetTime()
	s.unreadX, s.unreadY = GetCursorPosition()
end
local function tooSoon(s)
	if not s.unreadAt or GetTime() - s.unreadAt >= UNREAD or not s.frame.card:IsMouseOver() then return false end
	local x, y = GetCursorPosition()
	return math.abs(x - s.unreadX) <= STILL and math.abs(y - s.unreadY) <= STILL
end
-- this file's acts for the buttons of a sheet whose rows change place
local function guarded(s)
	return { Acts = setmetatable({}, { __index = function(_, name)
		return function(arg)
			if tooSoon(s) then return false, "unread" end
			return W.UI.Act(Mod, name, arg)
		end
	end }) }
end

-- A sheet that goes no higher than room() says (nil: as high as its page). When its parts are too tall for that, each step of `less`
-- in turn gives up some of it (whole(): all of it is back, before it is measured again); then what is in it scrolls.
local function limit(sh, room, whole, less, after)
	local fit, c = sh.FitColumn, sh.column
	function sh.FitColumn()
		whole()
		fit()
		local most = room()
		for _, step in ipairs(less) do
			if (c.full or 0) <= (c.shown or 0) + 0.5 and sh.sheetH <= (most or math.huge) + 0.5 then break end
			step()
			fit()
		end
		if most and sh.sheetH > most then
			c.maxHeight = math.max(120, most - sh.card.topPad)
			c:Layout()
		end
		if after then after(sh) end
	end
end

local function heading(c, words)
	local l = T.Text(c.body, "body", "white", "LEFT", "bold")
	l:SetText(words or "")
	return l
end

-- sets the words of a line and hides it when there are none
local function say(l, words)
	if words then l:SetText(words) end
	setShown(l, words ~= nil)
end

-- a sheet's title and the words under it. A sheet has one line for those: where they need more they stand in `line`, the first of
-- its column, on as many as they need
local function head(sh, line, title, sub)
	local fits = (sub or "") == "" or T.FitWidth(sh.sub, sub) <= (tonumber(sh.card:GetWidth()) or 0) - 72 -- (16 before them, 56 for the x)
	sh:SetTitle(title, fits and sub or nil)
	say(line, not fits and sub or nil)
end

---------------------------------------------------------------------------
-- The price and place sheet
---------------------------------------------------------------------------

local SECTION = 12 -- over a heading (with more the last card does not fit into the small window, and it scrolls)
local STEP = 48 -- - and + beside the price
local PIN = 22 -- the pin before the place
local PRICE = { "hour", "priceNote", "noteTone", "market", "less", "more", "lessOff", "moreOff", "toLabel", "multi", "multiSub", "mode", "choose", "finding", "spotWords", "also",
	"service", "why", "save", "hitWords", "all" }

local function makePrice(parent)
	local sh = T.Sheet(parent, nil, W.L["Price and place"])
	local c = sh.column
	c.cue = true
	local s = { frame = sh, data = {}, form = {}, words = { place = "", also = "" }, mode = "here", hits = {}, whole = true }
	W.UI.drive.screens.sheet = s
	local function typed() s.update() end
	local function enter() s.commit(true) end

	-- the hero: the price itself
	s.hero = T.Card(c.body, 1, 1, { kind = "raised" })
	local hero = T.Column(s.hero, { gap = "gap.usual" })
	s.priceLabel = T.Text(s.hero, "sub", "quiet", "CENTER", "medium")
	hero:Add(s.priceLabel)
	s.price = T.Field(s.hero, 200, 52, { size = "display", justify = "CENTER", max = 16, onChange = typed, onEnter = enter })
	T.OnTheme(s.price.edit, function(self) self:SetTextColor(T.RGB("fare")) end)
	s.price.edit:SetTextColor(T.RGB("fare"))
	-- - and + beside it, so nobody has to type. Each says in its tooltip what it makes of the price
	local function stepper(sign)
		local b = T.Pill(s.hero, sign, "dark", STEP, STEP)
		safeScript(b, "OnClick", function(self)
			if self.inactive then return end
			s.price:SetText(money(self.to))
			s.price.edit:ClearFocus()
			s.update()
		end)
		T.Tip(b, function(self) return money(self.to) end, function(self) return self.why end)
		return b
	end
	s.less, s.more = stepper("-"), stepper("+")
	hero:Row({ s.less, s.price, s.more }, { fill = s.price, gap = "gap.usual" })
	-- (one as wide as the other, whatever the sign: the price stands in the middle)
	local less, more = s.less.flowNeed, s.more.flowNeed
	local function both() return math.max(less(s.less), more(s.more)) end
	s.less.flowNeed, s.more.flowNeed, s.less.flowMin, s.more.flowMin = both, both, both, both
	s.priceNote = T.Text(s.hero, "caption", "quiet", "CENTER", "regular")
	hero:Add(s.priceNote)
	-- (2.6.0) what open drivers ask now
	s.market = T.Text(s.hero, "caption", "quiet", "CENTER", "regular")
	hero:Add(s.market, { gap = "gap.small" })
	c:Add(s.hero)

	s.nameLabel = c:Add(heading(c), { gap = SECTION })
	s.service = T.Field(c.body, 320, 38, { max = 32, onChange = typed, onEnter = enter, placeholder = W.L["Your name"] })
	T.Tip(s.service.edit, W.L["Name riders see"], W.L["On your card, your map pin and in your whispers. Leave it empty to use your character's name."])
	c:Add(s.service)
	s.why = c:Add(T.Text(c.body, "caption", "warn", "LEFT", "regular"), { gap = "gap.small" })
	s.save = sh:MainButton("")
	safeScript(s.save, "OnClick", function() s.commit() end)

	-- The place, and the key: made one frame after the sheet's first opening, while it has not come up yet. All of the sheet in one go is
	-- too much work for one frame.
	local function rest()
		if s.all then return end
		s.all = true
		c:Before(s.nameLabel)
		s.toLabel = c:Add(heading(c), { gap = SECTION })
		-- the place by its name, and the one button that changes it: "Another place", or the way back to where I stand
		s.where = T.Card(c.body, 1, 1, { kind = "raised" })
		local place = T.Column(s.where, { gap = "gap.usual" })
		s.spotAt = T.Column(place.body, { gap = 2 })
		s.spot = s.spotAt:Add(T.Text(s.spotAt.body, "heading", "white", "LEFT", "bold"))
		s.spotSub = s.spotAt:Add(T.Text(s.spotAt.body, "sub", "quiet", "LEFT", "regular"))
		local function way(label, mode, tip)
			local b = T.Pill(place.body, label, "dark", nil, 30)
			b.value = mode
			safeScript(b, "OnClick", function(self)
				s.mode = self.value
				if s.mode == "choose" then -- (another one than the last: an empty box, and the places around here)
					s.query, s.words.place = nil, ""
					if s.search then s.search:SetText("") end
					s.setAlso("")
				end
				s.update()
			end)
			T.Tip(b, label, tip)
			return b
		end
		s.where.buttons = {
			way(W.L["Where I stand"], "here", W.L["Riders are summoned to the place you're standing in (it follows you)."]),
			way(W.L["Another place"], "choose", W.L["Pick a place by name: only listed while you stand there."]),
		}
		s.pin = T.Icon(place.body, "pin", PIN, "accent", "ARTWORK")
		place:Row({ s.pin, s.spotAt, s.where.buttons[1], s.where.buttons[2] }, { fill = s.spotAt, gap = "gap.usual" })
		s.warn = place:Add(T.Text(place.body, "sub", "warn", "LEFT", "medium"))
		T.TipArea(s.spotAt, function() return s.data.spot and s.data.spot.title end, function() return s.data.spot and s.data.spot.tip end)
		c:Add(s.where)
		-- 2+ stations: each Warlock summons where they stand; no place to choose
		s.multi = c:Add(T.Text(c.body, "body", "white", "LEFT", "bold"), { gap = SECTION })
		s.multiSub = c:Add(T.Text(c.body, "sub", "quiet", "LEFT", "regular"), { gap = "gap.small" })
		c:Before()
		s.update()
	end

	-- The two boxes for a place are made when the driver first chooses one (most stay with where they stand). Until then s.words says
	-- what they start with.
	local function searchBox()
		c:Before(s.nameLabel)
		s.search = T.Field(c.body, 320, 38, { placeholder = W.L["Search places (Undercity, Ratchet...)"], max = 40, onChange = function(text) s.results(text) end, onEnter = enter }) -- (#304)
		s.search:SetText(s.words.place)
		T.Tip(s.search.edit, W.L["Choose a place"], W.L["Type part of a place's name and click it below."])
		c:Add(s.search)
		for i = 1, 3 do
			local h = T.Pill(c.body, "", "dark", 60, 30)
			h:HookScript("OnMouseDown", function(self) self.down = self.place end)
			safeScript(h, "OnClick", function(self)
				local from = self.down
				self.down = nil
				if from and from ~= self.place then return end
				s.search:SetText(self.place)
				s.search.edit:ClearFocus()
				s.query = nil
				s.update()
			end)
			s.hits[i] = h
		end
		s.hitRow = c:Row(s.hits, { gap = "gap.small", breaks = true }) -- (a long name goes on to a next line, whole)
		c:Before()
	end
	local function alsoBox()
		c:Before(s.nameLabel)
		s.alsoLabel = c:Add(heading(c), { gap = SECTION })
		s.also = T.Field(c.body, 320, 38, { placeholder = W.L["Other names for this place"], max = 60, onEnter = enter }) -- (#304)
		s.also:SetText(s.words.also)
		T.Tip(s.also.edit, W.L["Also called"], W.L["Other words riders use for this place, separated by commas (uc, under city). Wuber spots them in chat."])
		c:Add(s.also)
		c:Before()
	end

	-- the other names of the place: filled with what is saved for it, until somebody types there
	function s.setAlso(words)
		s.words.also, s.filled = words, words
		if s.also then s.also:SetText(words) end
	end
	-- what the boxes say now
	function s.read()
		local f = s.form
		f.price, f.mode, f.name, f.query, f.byKey = s.price:Text(), s.mode, s.service:Text(), s.query, nil
		f.place, f.also = s.search and s.search:Text() or s.words.place, s.also and s.also:Text() or s.words.also
		return f
	end
	function s.update()
		local d = Mod.Data({ view = "price", form = s.read() }, s.data)
		s.isMulti = d.multi ~= nil
		if s.form.also == s.filled and s.filled ~= d.names then s.setAlso(d.names) end
		local words = ""
		for _, h in ipairs(d.hits) do words = words .. h.label .. "\n" end
		d.hitWords = words
		d.spotWords = d.spot and table.concat({ d.spot.title, d.spot.sub or "", d.spot.warn or "" }, "\n") or ""
		d.all = s.all == true
		if not T.Changed(s.hero, d, PRICE) then return end
		if s.all and d.choose and not s.search then searchBox() end
		if s.all and d.also and not s.also then alsoBox() end
		sh:SetTitle(d.title)
		sh:SetBadge(d.hour, "gold", d.hourTitle, d.hourTip)
		s.priceLabel:SetText(d.priceLabel)
		T.Tip(s.price.edit, d.priceLabel, d.priceTip)
		say(s.priceNote, d.priceNote)
		s.priceNote:SetTextColor(T.RGB(d.noteTone))
		say(s.market, d.market)
		s.less.to, s.more.to, s.less.why, s.more.why = d.less, d.more, d.lessOff, d.moreOff
		s.less:SetOff(d.lessOff)
		s.more:SetOff(d.moreOff)
		if s.all then
			say(s.toLabel, d.toLabel)
			say(s.multi, d.multi)
			say(s.multiSub, d.multiSub)
			setShown(s.where, d.spot ~= nil)
		end
		if s.all and d.spot then
			s.spot:SetText(d.spot.title)
			say(s.spotSub, d.spot.sub)
			say(s.warn, d.spot.warn)
			for _, b in ipairs(s.where.buttons) do setShown(b, (b.value == "here") == d.choose) end
		end
		if s.search then
			setShown(s.search, d.finding)
			setShown(s.hitRow, #d.hits > 0)
		end
		for i, h in ipairs(s.hits) do
			local hit = d.hits[i]
			h.place = hit and hit.place
			if hit then
				h:SetLabel(hit.label)
				T.Tip(h, hit.label, hit.tip)
			end
			setShown(h, hit ~= nil)
		end
		if s.also then
			say(s.alsoLabel, d.also)
			setShown(s.also, d.also ~= nil)
		end
		say(s.nameLabel, d.service)
		setShown(s.service, d.service ~= nil)
		say(s.why, d.why)
		s.save:Offer(d.save, Mod)
		if sh.open then sh.FitColumn() end -- (a sheet that opens is measured by its Open: once is enough)
	end
	s.layout, s.refreshMarket = s.update, s.update
	function s.results(text)
		s.query = text
		s.update()
	end
	function s.check()
		s.update()
		return s.data.ok
	end
	-- Enter in a box (byKey) or a click on Save: what the boxes say at this moment
	function s.commit(byKey)
		if not s.check() then return end
		local form = s.read()
		form.byKey = byKey
		W.UI.Act(Mod, "savePrice", form)
	end
	function s.enter(arg)
		W.UI.Act(Mod, "openPrice")
		local f = Mod.Data({ view = "form", dest = type(arg) == "table" and arg.dest or nil }, s.form)
		s.query, s.mode = nil, f.mode
		s.words.place, s.data.marketAt = f.place, nil
		s.price:SetText(f.price)
		if s.search then s.search:SetText(f.place) end
		s.setAlso(f.also)
		s.service:SetText(f.name)
		s.update()
		c.scroll:ScrollTo(0, true)
		if not s.all then W.After(0, rest) end
	end
	return s
end

---------------------------------------------------------------------------
-- The note to type in the Group Finder: big letters, never edited here (words, not a box)
---------------------------------------------------------------------------

local function makeNote(parent)
	local d = Mod.Data({ view = "note" })
	local sh = T.Sheet(parent, nil, d.title)
	local c = sh.column
	local s = { frame = sh }
	s.steps = c:Add(T.Text(c.body, "sub", "quiet", "LEFT", "regular"))
	s.card = T.Card(c.body, 1, 1, { kind = "raised" })
	s.note = T.Text(s.card, "title", "white", "CENTER", "bold")
	T.Column(s.card, {}):Add(s.note)
	T.TipArea(s.card, d.title, d.steps)
	c:Add(s.card, { gap = "gap.big" })
	function s.update()
		Mod.Data({ view = "note" }, d)
		if not T.Changed(s.card, d, { "steps", "text" }) then return end
		s.text = d.text
		s.steps:SetText(d.steps)
		s.note:SetText(d.text)
		sh.FitColumn()
	end
	s.enter = s.update
	return s
end

---------------------------------------------------------------------------
-- Raid summons: "Pick summoners": the raid's Warlocks, tick who summons
---------------------------------------------------------------------------

local SUMMONER = { "key", "title", "sub", "subTone", "n", "without", "tip", "switch" }

local function makeSummoners(parent)
	local sh = T.Sheet(parent, nil, W.L["Pick summoners"])
	local c = sh.column
	c.cue = true
	c.cue = true
	local s = { frame = sh, data = {}, scroll = c.scroll }
	W.UI.drive.screens.raidpick = s
	local acts = guarded(s)
	local list = T.List(c.body, { scroll = false, gap = "gap.usual", fields = SUMMONER,
		build = function(p)
			local r = T.ItemRow(p, { left = "icon", right = { "switch" }, mod = acts })
			r.name = r.title
			-- (the switch slid by itself: the next redraw shows what is true, whatever was drawn before)
			function r.onSwitch() T.Forget(r) end
			return r
		end,
		paint = function(r, p)
			r:Set({ title = p.title, sub = p.sub, subTone = p.subTone, icon = not p.n and "summon" or nil, num = p.n, iconTone = p.n and "accent" or "quiet",
				chips = p.without and { { id = "app", text = p.without, tone = "warn" } } or nil, switch = p.switch, tip = p.tip, picked = p.n ~= nil })
			r.p, r.toggle = p, r.controls[1].frame
		end })
	s.sub = c:Add(T.Text(c.body, "sub", "quiet", "LEFT", "regular"))
	s.list = c:Add(list)
	s.rows = { list = list.order, get = function(i) return list.order[i] end }
	s.none = c:Add(T.Text(c.body, "body", "quiet", "CENTER", "regular"))
	s.done = sh:MainButton("")
	function s.update()
		local d = Mod.Data({ view = "summoners" }, s.data)
		local ids = ""
		for _, p in ipairs(d.rows) do ids = ids .. p.id .. "\n" end
		if s.ids ~= ids then
			s.ids = ids
			unread(s)
		end
		head(sh, s.sub, d.title, d.sub)
		list:Set(d.rows)
		setShown(list, not d.empty)
		say(s.none, d.empty)
		s.done:Offer(d.done, Mod)
		sh.FitColumn()
	end
	function s.enter()
		s.ids = nil
		s.update()
		c.scroll:ScrollTo(0, true)
	end
	return s
end

---------------------------------------------------------------------------
-- The row menu (hold a name, or its "...")
---------------------------------------------------------------------------

local MENU = { pad = 12, disc = 30, text = 54, air = 8, least = 48, airTight = 4, leastTight = 40 }

-- one line of a group: a picture, what it does, and what that means; hairlines between them, one card round them all
local function paintLine(r)
	r.wash:SetShown((r.over or r.wuberPressed) and not r.inactive or false)
end
local LINE_OFFER = {
	words = function(r, words, foot)
		if r.label.wuberText == words and r.sub.wuberText == foot then return end
		r.label:SetText(words)
		r.sub:SetText(foot)
	end,
}
local function lineFit(r, width, tight)
	local room = width - MENU.text - MENU.pad
	local lh = T.FitPart(r.label, room)
	local sh = r.sub.wuberText ~= "" and T.FitPart(r.sub, room) + 2 or 0
	local h = math.max(tight and MENU.leastTight or MENU.least, lh + sh + 2 * (tight and MENU.airTight or MENU.air))
	T.PlaceOnce(r.label, "TOPLEFT", r, "TOPLEFT", MENU.text, -math.floor((h - lh - sh) / 2))
	T.PlaceOnce(r.sub, "TOPLEFT", r.label, "BOTTOMLEFT", 0, -2)
	r:SetSize(width, h)
	return h
end
local function newLine(card)
	local r = CreateFrame("Button", nil, card)
	r:SetSize(1, MENU.least)
	r:RegisterForClicks("LeftButtonUp")
	r.wash = T.Rounded(r, { T.C.accent[1], T.C.accent[2], T.C.accent[3], 0.14 }, 12, "BACKGROUND", 2)
	r.wash:SetShown(false)
	r.disc = T.Circle(r, MENU.disc, "accent", "ARTWORK")
	r.disc:SetPoint("LEFT", r, "LEFT", MENU.pad, 0)
	r.icon = T.Icon(r, "star", 15, "accent", "OVERLAY")
	r.icon:SetPoint("CENTER", r.disc, "CENTER", 0, 0)
	r.label = T.Text(r, "body", "white", "LEFT", "bold")
	r.sub = T.Text(r, "caption", "quiet", "LEFT", "regular")
	r.line = T.Line(r, "hair") -- (one pixel, wherever the row stands)
	r.line:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", MENU.text, 0)
	r.line:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -MENU.pad, 0)
	r:SetScript("OnEnter", function(self) self.over = true paintLine(self) end)
	r:SetScript("OnLeave", function(self) self.over = nil paintLine(self) end)
	r:HookScript("OnHide", function(self) self.over = nil paintLine(self) end)
	T.Press(r, { paint = paintLine })
	T.TakesOffers(r, LINE_OFFER)
	r.Fit = lineFit
	return r
end
local function paintIcon(r, it)
	T.SetIcon(r.icon, it.icon)
	if it.icon == "portal" then r.icon:SetVertexColor(1, 1, 1) else r.icon:SetVertexColor(T.RGB(it.tone)) end -- (a picture in its own colours: dark ink over it is a dark spot)
	r.disc:SetVertexColor(T.RGB(it.tone, 0.18))
	r.label:SetTextColor(T.RGB(it.tone == "warn" and "warn" or "white"))
end

local function groupFit(card, width)
	local y = 4
	for i, r in ipairs(card.shown) do
		local h = r:Fit(width - 8, card.tight)
		T.PlaceOnce(r, "TOPLEFT", card, "TOPLEFT", 4, -y)
		setShown(r.line, i < #card.shown)
		y = y + h
	end
	card:SetSize(width, y + 4)
	return y + 4
end
local function newGroup(c)
	local card = T.Card(c.body, 1, 1, { kind = "plain" })
	card.shown, card.Fit = {}, groupFit
	return c:Add(card, { gap = "gap.big" })
end

local MENU_TITLE, ITEM = { "title", "sub", "blocking" }, { "icon", "tone", "offer" }

local function makeMenu(parent)
	local sh = T.Sheet(parent, nil, W.L["Rider"])
	local c = sh.column
	c.cue = true
	local s = { frame = sh, items = {}, data = {}, scroll = c.scroll, list = c.body }
	W.UI.drive.menu = s
	-- (hunt F014) never over the Sell / Raid summons switch in the header: more options than room scroll
	local function tight(on) return function() s.ride.tight, s.out.tight = on, on end end
	limit(sh, function() return (tonumber(sh:GetHeight()) or 0) - (tonumber(W.UI.HEAD_H) or 56) end, function() tight(false)() end, { tight(true) })
	local acts = guarded(s)
	-- the one main thing (one of three), then the ride, a note and a gift side by side, and the way out
	s.sub = c:Add(T.Text(c.body, "sub", "quiet", "LEFT", "regular"))
	local main = {}
	for i, id in ipairs({ "invite", "next", "top" }) do
		main[i] = T.Pill(c.body, "", "primary", 320, 50)
		s.items[id] = main[i]
		c:Add(main[i], { gap = "gap.big" })
	end
	s.ride = newGroup(c)
	s.items.note, s.items.gift = T.Pill(c.body, "", "dark", 150, 40), T.Pill(c.body, "", "dark", 150, 40)
	s.pair = c:Grid({ s.items.note, s.items.gift })
	s.items.custnote = s.pair
	s.pair.note, s.pair.gift = s.items.note, s.items.gift
	s.out = newGroup(c)
	-- the block step: a reason, then Block
	s.reason = T.Field(c.body, 320, 42, { max = 60, placeholder = W.L["Why (they're told if you chose Block and tell them)"], onEnter = function() s.block() end }) -- (job 2767: Enter too)
	c:Add(s.reason)
	s.doBlock = T.Pill(c.body, W.L["Block"], "danger", 320, 46)
	safeScript(s.doBlock, "OnClick", function() s.block() end)
	c:Add(s.doBlock, { gap = "gap.big" })

	local HOLD = { ride = s.ride, out = s.out }
	local function paintItems(items)
		for _, r in pairs(s.items) do r.keep = nil end
		for _, card in pairs(HOLD) do for i = #card.shown, 1, -1 do card.shown[i] = nil end end
		for _, it in ipairs(items) do
			local card = HOLD[it.group]
			local r = s.items[it.id]
			if not r then
				r = newLine(card)
				s.items[it.id] = r
			end
			r.keep = true
			if card then card.shown[#card.shown + 1] = r end
			if T.Changed(r, it, ITEM) then
				if card then
					r:Offer(it.offer, acts)
					paintIcon(r, it)
				else
					it.offer.icon = it.group == "pair" and it.icon or nil
					r:Offer(it.offer, acts)
					if it.group == "main" then r.sub = r.footLine end
				end
			end
		end
		s.pair.keep = s.items.note.keep or s.items.gift.keep
		for _, r in pairs(s.items) do setShown(r, r.keep == true) end
		for _, card in pairs(HOLD) do setShown(card, #card.shown > 0) end
	end
	function s.update()
		if not s.menu then return end
		local d = Mod.Data(s.menu, s.data)
		if d.gone then
			if sh.open then sh:Close() end
			return
		end
		local ids = d.blocking and "block step" or ""
		if not d.blocking then for _, it in ipairs(d.items) do ids = ids .. it.id .. " " end end
		if s.ids ~= ids then
			s.ids = ids
			unread(s)
		end
		if T.Changed(sh, d, MENU_TITLE) then head(sh, s.sub, d.title, d.sub) end
		s.blocking = d.blocking
		paintItems(d.blocking and {} or d.items)
		setShown(s.reason, d.blocking)
		setShown(s.doBlock, d.blocking)
		if d.blocking then
			s.doBlock:Offer(d.block.offer, Mod)
			if not s.asked then
				s.asked = true
				T.Tip(s.reason.edit, d.block.hintTitle, d.block.hintTip)
				s.reason:SetText(s.menu.reason)
				pcall(s.reason.edit.SetFocus, s.reason.edit)
			end
		end
		sh.FitColumn()
	end
	s.layout = s.update
	-- who the sheet names when it is clicked, and the reason in the box
	function s.block()
		if not s.blocking then return end
		local b = s.data.block
		W.UI.Act(Mod, "block", { key = b.key, name = b.name, why = s.reason:Text() })
	end
	-- one of its rows, as it is drawn now (Customers opens the block step this way)
	function s.pick(id)
		local r = s.items[id]
		local shown = r and r:IsShown() and r.wuberShown
		if shown and shown.offer then W.UI.Act(Mod, shown.offer.act, shown.offer.arg) end
	end
	function s.enter(rider)
		W.UI.Act(Mod, "openMenu", rider)
		s.menu, s.c, s.ids, s.asked = Mod.Kept.menu, rider, nil, nil
		s.reason:SetText(s.menu.reason)
		s.update()
		c.scroll:ScrollTo(0, true)
	end
	return s
end

---------------------------------------------------------------------------
-- The end of a shift: what it brought, and the fair split with "Post to party"
---------------------------------------------------------------------------

-- how tall the card may be: its top stays under the driver status strip (the real client drew it over the strip's words). nil when
-- the console's rects are not known yet.
local function roomUnderStrip()
	local ui = D.ui
	local sb = ui and ui.console and ui.console.statusBox
	local top, base = sb and tonumber((call(sb.GetBottom, sb))), ui and ui.root and tonumber((call(ui.root.GetBottom, ui.root)))
	if top and base and top > base then return top - base - 10 end
	return nil
end

-- (run 1, group o) the sheet's top must not land inside the console's Open / Pause / Advertise row, which showed the pills' labels
-- cut in half (an in-game screenshot): when it would, the sheet grows to cover the whole row (never past the status strip)
local function coverPills(sh)
	local ui = D.ui
	local v, root = ui and ui.console, ui and ui.root
	local base = root and tonumber((call(root.GetBottom, root)))
	local h = sh.sheetH
	if not (v and base and h) then return end
	local top
	for _, name in ipairs({ "open", "pause", "advert", "pick" }) do
		local p = v[name]
		if p and call(p.IsShown, p) then
			local t, b = tonumber((call(p.GetTop, p))), tonumber((call(p.GetBottom, p)))
			if t and b and b - base + 0.5 < h and h < t - base - 0.5 then top = math.max(top or 0, t - base) end
		end
	end
	if not top then return end
	local room = roomUnderStrip()
	if room and top + 6 > room + 0.01 then return end
	sh:SetSheetHeight(top + 6)
end

-- the numbers under the sum: two and two in one card, or (small) all in one line, without the words under them
local function newStat(card)
	local t = CreateFrame("Frame", nil, card)
	t.value = T.Text(t, "title", "white", "CENTER", "bold")
	t.label = T.Text(t, "sub", "white", "CENTER", "medium")
	t.sub = T.Text(t, "caption", "quiet", "CENTER", "regular")
	T.TipArea(t, function() return t.sub.wuberText ~= "" and t.label.wuberText or nil end, function() return t.sub.wuberText end)
	return t
end
local function statFit(t, width, small)
	if t.small ~= small then
		t.small = small
		T.SetFont(t.value, small and "heading" or "title", "bold")
		T.SetFont(t.label, small and "caption" or "sub", "medium")
	end
	setShown(t.sub, not small and t.sub.wuberText ~= "")
	local y = 0
	for _, fs in ipairs({ t.value, t.label, t.sub }) do
		if fs:IsShown() then
			local h = T.FitPart(fs, width)
			T.PlaceOnce(fs, "TOP", t, "TOP", 0, -y)
			y = y + h + 1
		end
	end
	return y
end
local function statsFit(card, width)
	local small, n = card.small or false, 0
	for _, t in ipairs(card.tiles) do if t:IsShown() then n = n + 1 end end
	local across, pad = small and math.max(1, n) or 2, small and 8 or 12
	local w = math.floor((width - (across + 1) * pad) / across)
	local y = pad
	for i = 1, n, across do
		local h = 0
		for k = i, math.min(n, i + across - 1) do h = math.max(h, statFit(card.tiles[k], w, small)) end
		for k = i, math.min(n, i + across - 1) do
			card.tiles[k]:SetSize(w, h)
			T.PlaceOnce(card.tiles[k], "TOPLEFT", card, "TOPLEFT", pad + (k - i) * (w + pad), -y)
		end
		y = y + h + 16
	end
	card:SetSize(width, y - 16 + pad)
	return y - 16 + pad
end

-- who did what, and their share
local SPLIT = { pad = 14, air = 7 }
local function splitFit(card, width)
	local y = 4
	for _, l in ipairs(card.lines) do
		if l:IsShown() then
			local w = width - 2 * SPLIT.pad
			local money = math.ceil(T.FitWidth(l.what, l.what.wuberText)) + 2
			local h = math.max(T.FitPart(l.name, w - money - 10), T.FitPart(l.what, money)) + 2 * SPLIT.air
			T.PlaceOnce(l.name, "LEFT", l, "LEFT", 0, 0)
			T.PlaceOnce(l.what, "RIGHT", l, "RIGHT", 0, 0)
			l:SetSize(w, h)
			T.PlaceOnce(l, "TOPLEFT", card, "TOPLEFT", SPLIT.pad, -y)
			y = y + h
		end
	end
	card:SetSize(width, y + 4)
	return y + 4
end
local function newShare(card)
	local l = CreateFrame("Frame", nil, card)
	l.name = T.Text(l, "sub", "white", "LEFT", "medium")
	l.what = T.Text(l, "sub", "fare", "RIGHT", "bold")
	l.line = T.Line(l, "hair")
	l.line:SetPoint("BOTTOMLEFT", l, "BOTTOMLEFT", 0, 0)
	l.line:SetPoint("BOTTOMRIGHT", l, "BOTTOMRIGHT", 0, 0)
	return l
end

-- "Post to party": the secure WuberShareButton (UI.Share) lies over it and posts the line it was drawn with, on the player's own
-- click, once per card. Its size is made for both its words (T.Reserve): the overlay never has to grow in a fight.
local function newPost(s, sh, c)
	local post = T.Pill(c.body, W.L["Post to party"], "primary", 156, 46)
	T.Reserve(post, { W.L["Post to party"], W.L["Share after combat"] })
	safeScript(post, "OnClick", function()
		-- (reached only when the secure button isn't over it: say why)
		if W.InCombat() then W.UI.Toast(W.L["Share after combat"], "warn") else W.UI.Toast(W.L["Join a party to post the split"], "info") end
	end)
	T.Tip(post, W.L["Post to party"], function()
		local line = s.data.split and s.data.split.line
		return (W.InCombat() and W.L["Waits for the fight to end, then you can post the split in party chat (raid chat in a raid), once, on your click."]
			or W.L["Posts the split in party chat (raid chat in a raid), once, on your click."])
			.. (line and ("\n\n" .. line) or "") .. "\n\n" .. W.L["Nothing is paid by this: trade your clickers their share."]
	end)
	-- (#16) the pill shows at once, but while the card rises it lies under the window's foot: the secure overlay must not dock there.
	-- post.dockHold (read by UI.Share.Target and UI.Secure) is true while the sheet moves and the pill is outside the window. A frame of
	-- its own looks each frame till it clears (the sheet's OnUpdate is set anew for each move, which takes any hook on it away).
	local function inside()
		local pb, pt, sb, st = tonumber((post:GetBottom())), tonumber((post:GetTop())), tonumber((sh:GetBottom())), tonumber((sh:GetTop()))
		return not (pb and pt and sb and st) or (pb >= sb - 0.5 and pt <= st + 0.5)
	end
	local watch = CreateFrame("Frame", nil, sh)
	function s.holdDock()
		post.dockHold = (sh.run ~= nil and not inside()) or nil
		watch:SetShown(post.dockHold == true)
	end
	watch:Hide()
	safeScript(watch, "OnUpdate", function()
		s.holdDock()
		if not post.dockHold then W.UI.SyncSecure() end
	end)
	local function shared()
		s.sharedAt = s.data.at
		s.update()
	end
	post.onShared = shared
	W.UI.Share.Register(post, function() return sh.open and Mod.ShiftLine(s.sharedAt) or nil end,
		{ label = W.L["Post to party"], onShared = shared })
	return post
end

local SHIFT = { "gold", "goldSub", "goal", "goalReached", "bestNight", "rank", "helped", "words", "post" }

local function makeShift(parent)
	local sh = T.Sheet(parent, nil, W.L["Shift complete"])
	local c = sh.column
	c.cue = true
	local s = { frame = sh, data = {}, tiles = {} }
	W.UI.drive.screens.shift = s
	local function centred(size, colour, weight, gap)
		return c:Add(T.Text(c.body, size, colour, "CENTER", weight), { gap = gap })
	end
	s.gold = centred("hero", "fare", "bold", 0)
	s.goldSub = centred("sub", "quiet", "medium", "gap.small")
	s.bestNight = centred("body", "fare", "bold", "gap.usual")
	s.goal = centred("sub", "fare", "bold", "gap.usual")
	s.stats = T.Card(c.body, 1, 1, { kind = "plain" })
	s.stats.tiles, s.stats.Fit = s.tiles, statsFit
	for i = 1, 4 do s.tiles[i] = newStat(s.stats) end
	c:Add(s.stats, { gap = "gap.big" })
	s.rank = centred("sub", "quiet", "regular", "gap.big")
	s.helped = centred("sub", "quiet", "regular", "gap.small")
	-- (the split is what the crew waits for: the numbers in one line, then the lines that Earnings has too, make room for it)
	limit(sh, roomUnderStrip, function()
		s.stats.small = false
		for _, k in ipairs({ "helped", "rank", "goal" }) do setShown(s[k], s.data[k] ~= nil) end
	end, { function() s.stats.small = true end, function() s.helped:Hide() end, function() s.rank:Hide() end, function() s.goal:Hide() end }, coverPills)
	-- the split is made the first time a crew has one
	local function makeSplit()
		local p = { head = c:Add(heading(c), { gap = "gap.big" }) }
		p.card = T.Card(c.body, 1, 1, { kind = "plain" })
		p.card.lines, p.lines, p.card.Fit = {}, nil, splitFit
		p.lines = p.card.lines
		c:Add(p.card)
		p.headHit = T.TipArea(p.card, W.L["Fair split"], function() return s.data.split and s.data.split.tip end)
		p.rule = c:Add(T.Text(c.body, "caption", "quiet", "LEFT", "regular"))
		p.note = c:Add(T.Text(c.body, "caption", "white", "LEFT", "medium"), { gap = "gap.small" })
		p.post = s.post
		s.split = p
	end
	s.post = newPost(s, sh, c)
	s.done = T.Pill(c.body, W.L["Nice"], "primary", 76, 46)
	local air = CreateFrame("Frame", nil, c.body) -- (between the last words and the buttons)
	air:SetSize(1, 1)
	c:Foot(air)
	c:Foot(c:Row({ s.post, s.done }, { fill = s.done }))
	-- (UI.Share shows and hides it by itself: Nice makes room at once)
	for _, ev in ipairs({ "OnShow", "OnHide" }) do s.post:HookScript(ev, function() if sh.open then sh.FitColumn() end end) end
	-- (#16) a closed card has no line to share: the pill and its overlay go with the first frame of the drop
	sh.onClose = function() W.UI.Share.Sync() end

	local function paintSplit(sp)
		if sp and not s.split then makeSplit() end
		local p = s.split
		if not p then return end
		for _, part in ipairs({ p.head, p.card, p.rule, p.note }) do setShown(part, sp ~= nil) end
		if not sp then return end
		p.head:SetText(sp.title)
		for i, it in ipairs(sp.rows) do
			local l = p.lines[i] or newShare(p.card)
			p.lines[i] = l
			l.name:SetText(it.name .. T.Code("quiet") .. " · " .. it.did .. "|r")
			l.what:SetText(it.share)
			setShown(l, true)
			setShown(l.line, i < #sp.rows)
		end
		for i = #sp.rows + 1, #p.lines do setShown(p.lines[i], false) end
		p.rule:SetText(sp.rule)
		p.note:SetText(sp.note)
	end
	function s.update()
		W.UI.Act(Mod, "shiftSeen")
		local d = Mod.Data({ view = "shift", sharedAt = s.sharedAt }, s.data)
		-- the pill: only in a group and with a line to share; in a fight it waits. UI.Share owns its words and whether it shows
		W.UI.Share.Sync()
		d.post = s.post:IsShown() and s.post.label.wuberText or ""
		d.done.style = d.post == W.L["Post to party"] and "dark" or nil -- (one gold button)
		-- everything in the tiles and the split, as one value to compare
		local words = { d.title }
		for _, t in ipairs(d.stats) do words[#words + 1] = t.label .. t.value .. t.sub end
		for _, it in ipairs(d.split and d.split.rows or {}) do words[#words + 1] = it.name .. it.did .. it.share end
		words[#words + 1] = d.split and d.split.rule or ""
		d.words = table.concat(words, "\n")
		if T.Changed(s.stats, d, SHIFT) then
			sh:SetTitle(d.title)
			s.gold:SetText(d.gold)
			s.goldSub:SetText(d.goldSub)
			say(s.bestNight, d.bestNight)
			say(s.goal, d.goal)
			s.goal:SetTextColor(T.RGB(d.goalReached and "fare" or "quiet"))
			for i, t in ipairs(s.tiles) do
				local it = d.stats[i]
				setShown(t, it ~= nil)
				if it then
					t.value:SetText(it.value)
					t.value:SetTextColor(T.RGB(it.tone))
					t.label:SetText(it.label)
					t.sub:SetText(it.sub)
				end
			end
			say(s.rank, d.rank)
			say(s.helped, d.helped)
			paintSplit(d.split)
			s.done:Offer(d.done, Mod)
			if not d.done.style then T.SetFont(s.done.label, "body", "bold") end -- (the main button's words are bold on every sheet)
		end
		sh.FitColumn() -- (each time: what stands behind its top edge may have moved)
		s.holdDock()
	end
	function s.enter() c.scroll:ScrollTo(0, true) end
	return s
end

local function makeHelper(parent)
	local sh = T.Sheet(parent, nil, W.L["Shift complete"])
	local c = sh.column
	local s = { frame = sh, data = {} }
	W.UI.drive.screens.helpershift = s
	s.card = T.Card(c.body, 1, 1, { kind = "raised" })
	local inner = T.Column(s.card, { gap = "gap.usual" })
	s.clicks = inner:Add(T.Text(s.card, "body", "white", "CENTER", "medium"))
	s.share = inner:Add(T.Text(s.card, "title", "fare", "CENTER", "bold"))
	c:Add(s.card)
	s.note = c:Add(T.Text(c.body, "caption", "quiet", "CENTER", "regular"), { gap = "gap.big" })
	s.done = sh:MainButton("")
	function s.update()
		local d = Mod.Data({ view = "helper" }, s.data)
		if not T.Changed(s.card, d, { "title", "share", "clicks", "note", "done" }) then return end
		sh:SetTitle(d.title)
		s.share:SetText(d.share)
		s.clicks:SetText(d.clicks)
		s.note:SetText(d.note)
		s.done:Offer(d.done, Mod)
		sh.FitColumn()
	end
	return s
end

---------------------------------------------------------------------------
-- The old addon's card (in the Drive tab's provider view while the old 1.x summoning addon still drives)
---------------------------------------------------------------------------

local function makeRetire(parent)
	local card = T.Card(parent, INNER, 1, { kind = "raised" })
	local c = T.Column(card, { gap = "gap.usual", pad = 16 })
	card.data = {}
	card.icon = T.Icon(card, "summon", 20, "accent", "OVERLAY")
	card.title = T.Text(card, "body", "white", "LEFT", "bold")
	c:Add(c:Row({ card.icon, card.title }, { fill = card.title }))
	card.text = c:Add(T.Text(card, "sub", "quiet", "LEFT", "regular"))
	card.go = c:Add(T.Pill(card, "", "primary", INNER - 32, 44), { gap = "gap.big" })
	card.later = c:Add(T.Pill(card, "", "ghost", 100, 32))
	-- -> whether it is shown now (the page places it and asks its height)
	card.update = function()
		local d = Mod.Data({ view = "retire" }, card.data)
		setShown(card, d.shown)
		if d.shown and T.Changed(card, d, { "title", "text", "tone", "go", "later" }) then
			card.title:SetText(d.title)
			card.text:SetText(d.text)
			card.text:SetTextColor(T.RGB(d.tone))
			if d.go then card.go:Offer(d.go, Mod) end
			setShown(card.go, d.go ~= nil)
			card.later:Offer(d.later, Mod)
			card:SetHeight(c:Fit(INNER))
		end
		return d.shown
	end
	W.UI.drive.retire = card
	return card
end
-- [end]

-- (UI.Driver.Console makes each the first time it is shown)
D.screens.sheet, D.screens.gflist, D.screens.raidpick, D.screens.menu = makePrice, makeNote, makeSummoners, makeMenu
D.screens.shift, D.screens.helpershift, D.screens.retire = makeShift, makeHelper, makeRetire

-- the open shift card again (it was drawn as its frame, or as what D.ShowSheet keeps of it)
function D.PaintSplit(s) return s.update() end

-- what an open sheet shows changed in Settings: Simple or Advanced, tonight's goal
W.Listen("SETTINGS", function(key)
	if key ~= "advanced" and key ~= "drive.goal" then return end
	local ds = W.UI and W.UI.drive
	if not (ds and ds.screens) then return end
	for _, s in ipairs({ ds.screens.shift or false, key == "advanced" and ds.screens.sheet or false, key == "advanced" and ds.menu or false }) do
		if s and s.frame.open then s.update() end
	end
end)
