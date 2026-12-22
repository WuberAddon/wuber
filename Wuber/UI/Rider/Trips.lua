-- Module: UI.Rider.Trips
-- Purpose: the Trips tab: the rider's level in the portal, the time saved, habits, rainchecks, milestones and every trip.
-- API: UI.trips, UI.TripsHM, UI.BuildTrips, UI.TripsHabits, UI.TripsChips, UI.UpdateTrips, UI.RaincheckList, Mod.Data, Mod.Acts,
--   Mod.Items, Mod.Item, Mod.MedalItem, Mod.Medal (the trophy shelf uses them too), Mod.Cover (what opens over the page says so),
--   Mod.Scrolling (a column that goes soft at its edges by itself; the shelf's too), Mod.foldBuild, Mod.foldLayout, Mod.view
-- Internals: levelOf, savedInto, habitsInto, raincheckInto, medalsInto, linesInto, tripsInto, soften, buildHero, buildLevel, buildCell,
--   paintMedals, buildTrip, buildList, arrange, rouse, onScroll, paint, recapBlocks
-- Uses: UI.Kit
-- Later: Core.Wrapped (which month is due, through W.Mod at run time), UI.Fold (Register: the wide "trips" page), UI.Rider.Shelf
--   (UI.OpenShelf), UI.Rider.Wrapped (its card and chip, SyncSummary), UI.Weekly (its button)
-- Events: listens Listen MILESTONE, Listen RAINCHECK, Listen SETTINGS; fires (none)
-- Standalone: no
-- Test: tests/v3_trips/data_test.lua
-- Also tested in: tests/v3_trips/visit_test.lua (what an opening writes), tests/v3_trips/screen_test.lua (the page itself),
--   tests/v3_trips/looks_test.lua (how it looks, asked as numbers)
-- From: UI_Trips.lua 1-553 (Wuber 2.2.1); drawn anew in 3.0.0
--
-- Mod.Data(arg, out) says all the page shows, Mod.Acts all it does; the drawing asks nobody else. An opening writes (the medals
-- whose rule holds, the seen mark of the month's recap: Acts.open), a redraw never does.
-- Narrow: one column that scrolls, with two rows of milestones (the trophy shelf has all of them). Wide (UI.Fold): every milestone,
-- in a card in the side pane, and the recap's card at its foot. Simple shows no habits, no milestones and no recap.
-- The recap's own pieces are blocks (UI.Block) of the page "trips": wrapped_chip (beside the portal), wrapped_card, weekly.
-- UI.trips, for the recap's story and tests: body, clip (all of the page), title, view (what lies under it), cue, side =
-- { holder, clip, card }, wide, column, sideColumn (T.Column), hero, level (.ballerBadge), habits (.habit, .value, .label), rain, cells
-- (.m, its item; every milestone has one, shown or not), shelfBtn, hCount, rows (the trips' from the top: .trip, its item, .title, .sub,
-- .price, .stars), wrapCard, wrapChip, week.

local _, W = ...
local Mod = W.Module("UI.Rider.Trips", { "UI.Kit" })
local KitMod = W.Mod("UI.Kit")
local FlowMod = W.Mod("Theme.Flow")

local T, UI = W.Theme, W.UI
local A = T.Animate
local S, N, call = KitMod.S, KitMod.N, KitMod.call

local tr = { rows = {} }
UI.trips = tr
function Mod.view() return tr end

-- "4h 42m", "42m", "0m"
local function hm(sec)
	local m = math.floor((N(sec) or 0) / 60 + 0.5)
	local h = math.floor(m / 60)
	m = m - h * 60
	-- (a client whose language Wuber shows writes its own hour and minute: "1 Std. 50 Min."; English as always)
	if W.Locale.Active() then
		if h > 0 then return W.Lf("%d h %d min", h, m) end
		return W.Lf("%d min", m)
	end
	if h > 0 then return h .. "h " .. m .. "m" end
	return m .. "m"
end
UI.TripsHM = hm

-- [data]
-- what this opening of the page found (Mod.Acts.open): the month whose recap is due
local visit = {}

local TIER_MEDAL = { "tier_bronze", "tier_silver", "tier_gold" }

-- A list of items is filled again at every redraw, and an item keeps its table for as long as its id is there:
-- list = Mod.Items(out, field); item = Mod.Item(list, id, tip) for each, in order; Mod.Items() at the end.
-- tip(item): its tooltip's words, asked when it opens (one function an item, for as long as it is there).
local before = {} -- (scratch) last time's items by id
function Mod.Items(out, field)
	for id in pairs(before) do before[id] = nil end
	if not out then return end
	local list = out[field] or {}
	out[field] = list
	for i = #list, 1, -1 do before[list[i].id], list[i] = list[i], nil end
	return list
end
function Mod.Item(list, id, tip)
	local it = before[id]
	before[id] = nil
	if not it then
		it = { id = id }
		if tip then it.tip = function() return tip(it) end end
	end
	list[#list + 1] = it
	return it
end

local function money(copper) return W.Money(copper or 0) end
-- a total in the caption: whole gold from 100g, whole silver from 1g
local function roundMoney(copper)
	copper = math.floor(copper)
	if copper >= 1000000 then return W.Money(math.floor(copper / 10000 + 0.5) * 10000) end
	if copper >= 10000 then return W.Money(math.floor(copper / 100 + 0.5) * 100) end
	return W.Money(copper)
end

-- "3 Dec", as the player's language writes it; nil without a date
local function day(at)
	at = N(at)
	if not at or at <= 0 or type(date) ~= "function" then return nil end
	local shown = W.Locale and W.Locale.ShortDate and W.Locale.ShortDate(at)
	if shown then return shown end
	local ok, text = pcall(date, "%d %b", at)
	return ok and type(text) == "string" and (text:gsub("^0", "")) or nil
end

local function savedInto(out, raw, rides)
	local saved, value = N(raw.saved) or 0, N(raw.savedValue) or 0
	out.saved, out.savedText, out.savedTitle = saved, hm(saved), W.L["Time saved"]
	local caption = rides > 0 and W.Lf("%s across %s", W.Plural(rides, "%s ride", "%s rides"), W.Plural(N(raw.places) or 0, "%s place", "%s places"))
		or W.L["Your first ride starts the count"]
	-- (exact flight prices first, else what the time is worth)
	local _, flight = UI.FlightSavedLine(raw)
	local worth = value > 0 and W.Lf("worth %s of your time", roundMoney(value)) or nil
	if flight then
		caption = W.Lf("%s saved vs flying · %s", roundMoney(flight), caption)
	elseif worth then
		caption = caption .. " · " .. worth
	end
	out.savedLine = caption
	local toNext, hour = math.ceil((3600 - saved % 3600) / 60), math.floor(saved / 3600) + 1
	local tip = worth and W.Lf("Flying you didn't have to do, added up over every ride (%s min to %sh), %s.", toNext, hour, worth)
		or W.Lf("Flying you didn't have to do, added up over every ride (%s min to %sh).", toNext, hour)
	if flight then tip = tip .. " " .. W.Lf("What the flight masters would have charged for the same trips: %s.", money(flight)) end
	out.savedTip = tip .. " " .. W.L["Your time's worth is in Settings."]
end

-- how long the Gold Aviator Shades still last is asked each time the tooltip opens
local function silverTip()
	local badgeTip = { W.L["Earned by going BALLER MODE on a ride."] }
	local left = call(W.BallerShadesLine)
	if left then badgeTip[2] = { left, "gold" } end
	return badgeTip
end

-- One number on the whole page: the rides of the line under the time saved, said there and nowhere else. (W.TierProgress counts
-- them too; when the two differ the level is worked out from this one.)
local function levelOf(level, rides)
	local tier, counted, from, nextAt = call(W.TierProgress)
	if N(counted) ~= rides then
		tier = N(call(W.Tier, rides)) or 0
		from = W.TIERS[tier] and W.TIERS[tier].at or 0
		nextAt = W.TIERS[tier + 1] and W.TIERS[tier + 1].at or nil
	end
	tier = math.max(0, math.min(#TIER_MEDAL, math.floor(N(tier) or 0)))
	from, nextAt = N(from) or 0, N(nextAt)
	level.tier, level.medal = tier, TIER_MEDAL[tier]
	level.name = tier >= 1 and W.Lf("%s Rider", W.TierName(tier)) or W.L["New rider"]
	if nextAt then
		level.line = W.Lf("%s more to %s", math.max(0, nextAt - rides), W.TierName(tier + 1))
		level.share = math.max(0, math.min(1, (rides - from) / math.max(1, nextAt - from)))
	else
		level.line, level.share = W.L["the top level. Legend."]:gsub("^%l", string.upper), 1 -- (it begins the line)
	end
	local headTip = W.L["Rider levels"]
	local levelTip = W.L["Bronze from 3 rides, Silver from 10, Gold from 25. Drivers see your level when you request."]
	level.tipTitle, level.tip = headTip, levelTip
	-- my own marks on the medal: a Pioneer's (a founder has none), and the Silver Badge
	local kind = call(W.PioneerKind, W.myKey)
	level.pioneer = (kind == "rider" or kind == "driver") and call(W.IsCreator, W.myKey) ~= true and kind or nil
	level.me = W.myKey
	level.silver = call(W.HasBallerBadge) == true
	level.silverTitle, level.silverTip, level.silverPicture = W.L["Silver Badge"], silverTip, W.BALLER_BADGE_TEX
	return level
end

-- The habits' long lines, for their tooltips: [1] the go-to driver, [2] the streak, [3] what was spent, [4] flight costs saved
function UI.TripsHabits(raw)
	raw = raw or call(W.Stats) or {}
	local out = {}
	local favN, fav = N(raw.favouriteCount) or 0, S(raw.favouriteDriver)
	out[1] = (fav and favN >= 2) and W.Lf("Your go-to driver: %s · %s rides", W.ShowName(fav, "driver"), favN) or nil
	local streak = N(raw.streakDays) or 0
	out[2] = streak >= 2 and W.Lf("%s-day ride streak · ride tomorrow to keep it", streak) or nil
	local spent = N(raw.spent) or 0
	out[3] = spent > 0 and W.Lf("Spent %s on summons in all", money(spent)) or nil
	out[4] = UI.FlightSavedLine(raw)
	return out
end

-- The habits in one short line each: "Go-to: Mia (5)", "4-day streak", "Spent 6g 40s"
function UI.TripsChips(raw)
	raw = raw or call(W.Stats) or {}
	local out = {}
	local favN, fav = N(raw.favouriteCount) or 0, S(raw.favouriteDriver)
	out[1] = (fav and favN >= 2) and W.Lf("Go-to: %s (%s)", W.ShowName(fav, "driver"), favN) or nil
	local streak = N(raw.streakDays) or 0
	out[2] = streak >= 2 and W.Lf("%s-day streak", streak) or nil
	local spent = N(raw.spent) or 0
	out[3] = spent > 0 and W.Lf("Spent %s", money(spent)) or nil
	return out
end

-- On the page each is a value over what it is: "Mia", "4 days", "6g 40s" (rounded; to the copper in the tooltip)
local HABITS = W.LWords(function() return {
	{ id = "driver", title = W.L["Your go-to driver"], value = function(raw) return W.ShowName(raw.favouriteDriver, "driver") end },
	{ id = "streak", title = W.L["Ride streak"], value = function(raw) return W.Plural(raw.streakDays, "%s day", "%s days") end },
	{ id = "spent", title = W.L["Spent on summons"], value = function(raw) return roundMoney(raw.spent) end },
} end)
local function habitsInto(out, raw)
	local list, said, tips = Mod.Items(out, "habits"), UI.TripsChips(raw), UI.TripsHabits(raw)
	for i, habit in ipairs(HABITS) do
		if said[i] then
			local it = Mod.Item(list, habit.id)
			it.value, it.title, it.tip = habit.value(raw), habit.title, tips[i]
		end
	end
	Mod.Items()
end

-- The rider's rainchecks still usable (W.Raincheck.Mine(): active, not past their day), newest first.
function UI.RaincheckList()
	local R = W.Raincheck
	local list = type(R) == "table" and call(R.Mine) or nil
	local out = {}
	if type(list) ~= "table" then return out end
	local now = type(time) == "function" and time() or 0
	for _, rc in ipairs(list) do
		if type(rc) == "table" and S(rc.state) == "active" and (N(rc.expires) or now + 1) > now then out[#out + 1] = rc end
	end
	return out
end

local function raincheckInto(out)
	local list = UI.RaincheckList()
	if #list == 0 then
		out.rainchecks = nil
		return
	end
	local rainTip = {}
	for i, rc in ipairs(list) do
		local who = S(rc.driver) and W.ShowName(S(rc.driver), "driver") or S(rc.service) or W.L["a crew"]
		local cover, last = money(N(rc.cover)), UI.RaincheckDate(rc.expires)
		rainTip[i] = last and W.Lf("%s: one summon at no charge, up to %s, until %s", who, cover, last)
			or W.Lf("%s: one summon at no charge, up to %s", who, cover)
	end
	rainTip[#rainTip + 1] = W.L["Used when you book that crew again (Confirm says so)."]
	local it = out.rainchecks or {}
	out.rainchecks = it
	it.title, it.sub = W.Lf("Rainchecks (%s)", #list), rainTip[1] .. (#list > 1 and "\n" .. W.Lf("+%d more", #list - 1) or "")
	it.kind, it.icon, it.iconTone = "raised", "ride", "coupon"
	it.tipTitle, it.tip = W.L["Rainchecks"], table.concat(rainTip, "\n")
end

local function medalTip(it)
	if not it.earned then return W.Lf("How to earn: %s", it.how) end
	local when = day(it.at) -- (0: earned, nobody knows when)
	return (when and W.Lf("Earned on %s. ", when) or W.L["Earned. "]) .. it.how
end
-- one of W.MILESTONES as an item of a list (the trophy shelf's too)
function Mod.MedalItem(list, m)
	local earned = W.db and type(W.db.milestones) == "table" and W.db.milestones or {}
	local it, at = Mod.Item(list, m.id, medalTip), earned[m.id]
	it.earned = at ~= nil and at ~= false
	it.at, it.title, it.how = N(at), S(m.name) or m.id, S(m.desc) or ""
	it.tile, it.icon = UI.MilestoneTile(m.id, it.earned) or "ms_tile_ride", UI.MilestoneIcon(m.id, m)
	return it
end
local function newer(a, b)
	if (a.at or 0) ~= (b.at or 0) then return (a.at or 0) > (b.at or 0) end
	return a.nth > b.nth
end
local function medalCount() return #W.MILESTONES end
local function medalsInto(out)
	local list, best = Mod.Items(out, "medals"), out.best or {}
	out.best = best
	for i = #best, 1, -1 do best[i] = nil end
	for i, m in ipairs(W.MILESTONES) do
		local it = Mod.MedalItem(list, m)
		it.nth = i
		if it.earned then best[#best + 1] = it end
	end
	Mod.Items()
	table.sort(best, newer)
	local got = #best
	for _, it in ipairs(list) do if not it.earned then best[#best + 1] = it end end
	out.got, out.medalsTitle, out.medalsCount = got, W.L["Milestones"], W.Lf("%s of %s", got, #list)
	local shelf = out.shelf or {}
	out.shelf = shelf
	shelf.label, shelf.act = W.L["Trophy shelf"], "shelf"
	local shelfTip = W.L["Every medal, title and level in one place, and how to earn the ones you don't have yet."]
	shelf.tip = shelfTip
end

local function tripTip(it)
	local whoTip, when = it.driver and W.ShowName(it.driver, "driver", "as") or W.L["a driver"], day(it.at)
	local partsTip = { when and W.Lf("With %s on %s.", whoTip, when) or W.Lf("With %s.", whoTip) }
	if it.saved then partsTip[2] = W.Lf("Saved about %s of flying.", UI.Duration(it.saved)) end
	partsTip[#partsTip + 1] = it.rated and W.Plural(it.rated, "You gave %s star.", "You gave %s stars.") or W.L["Not rated."]
	return table.concat(partsTip, " ")
end
-- the month a trip was in, as one number to compare, and its name
local function monthOf(at)
	if not at or at <= 0 or type(date) ~= "function" then return nil end
	local ok, d = pcall(date, "*t", at)
	if not (ok and type(d) == "table" and N(d.year) and N(d.month)) then return nil end
	return d.year * 12 + d.month, W.Mod("Core.Wrapped").MonthName(d.month)
end
-- out.lines: the trips with a heading where the month changes, when they are of more than one month
local function linesInto(out)
	local trips, months, last = out.trips, 0, nil
	for _, it in ipairs(trips) do
		if it.month and it.month ~= last then months, last = months + 1, it.month end
	end
	local list, n, now = Mod.Items(out, "lines"), 0, nil
	for i, it in ipairs(trips) do
		it.first = i == 1
		if months > 1 and it.month and it.month ~= now then
			n, now, it.first = n + 1, it.month, true
			Mod.Item(list, "month" .. n).head = it.monthName
		end
		list[#list + 1] = it
	end
	Mod.Items()
end
local KEPT = 100 -- (Core.Stats keeps that many rides)
local function tripsInto(out, lifetime)
	local rides = W.db and type(W.db.rides) == "table" and W.db.rides or {}
	local list, taken = Mod.Items(out, "trips"), out.tripIds or {}
	out.tripIds = taken
	for id in pairs(taken) do taken[id] = nil end
	for i = #rides, 1, -1 do -- the newest first
		local t = rides[i]
		if type(t) == "table" and not t.unpaid then -- (an unpaid end is no trip)
			-- its own name for as long as it is kept: when it was, and which of that moment
			local id = tostring(t.at) .. "/" .. tostring(t.dest)
			taken[id] = (taken[id] or 0) + 1
			local it = Mod.Item(list, taken[id] > 1 and id .. "/" .. taken[id] or id, tripTip)
			local saved, stars, place = N(t.saved), N(t.stars), W.PlaceLabel(S(t.dest))
			it.driver, it.at, it.saved, it.rated = S(t.driver), N(t.at), saved and saved > 0 and saved or nil, stars
			it.title, it.tipTitle = place or W.L["Somewhere"], W.Lf("To %s", place or "?")
			-- (what it saved is in the tooltip: a longer line would wrap in every row)
			it.who = it.driver and W.ShowName(it.driver, "driver") or nil
			local sub, when = W.Lf("with %s", it.who or W.L["a driver"]), day(it.at)
			it.sub = when and sub .. " · " .. when or sub
			it.month, it.monthName = monthOf(it.at)
			it.price = t.guild and W.L["On the house"] or t.gift and W.L["Gift"] or money(N(t.price))
			it.stars = stars and stars >= 1 and math.floor(stars) or nil
		end
	end
	Mod.Items()
	linesInto(out)
	out.tripsTitle = W.L["Your trips"]
	-- (only the last rides are kept: with more behind them another number would stand against the one at the top)
	out.tripsCount = #rides >= KEPT and lifetime > #list and W.L["From your last 100 rides"]
		or #list > 0 and W.Plural(#list, "%d trip", "%d trips") or nil
	out.empty = #list == 0 and W.L["No trips yet. Your first ride shows up here."] or nil
end

function Mod.Data(_, out)
	out = out or {}
	local raw = call(W.Stats) or {}
	local rides, simple = N(raw.rides) or 0, not W.Advanced()
	out.title, out.simple = W.L["Trips"], simple
	out.cueTrips, out.cueMore = W.L["Scroll for your trips"], W.L["Scroll for more"]
	savedInto(out, raw, rides)
	out.level = levelOf(out.level or {}, rides)
	raincheckInto(out)
	tripsInto(out, rides)
	if simple then
		out.habits, out.medals, out.best, out.got, out.medalsTitle, out.medalsCount, out.shelf, out.recap = nil, nil, nil, nil, nil, nil, nil, nil
	else
		habitsInto(out, raw)
		medalsInto(out)
		local recap = visit.year and (out.recap or {}) or nil
		if recap then recap.year, recap.month, recap.name = visit.year, visit.month, W.Mod("Core.Wrapped").MonthName(visit.month) end
		out.recap = recap
	end
	return out
end

-- [acts]
Mod.Acts = {
	-- The page came into view. Medals whose rule holds are recorded, with their celebration (W.CheckMilestones: only new ones),
	-- and the month whose recap is due is asked for once and marked as seen.
	open = function()
		visit.asked, visit.year, visit.month = nil, nil, nil
		return Mod.Acts.look()
	end,
	-- the same page, now with everything on (Simple shows no recap, so it uses none up)
	look = function()
		local CW = W.Mod("Core.Wrapped")
		if not visit.asked and W.Advanced() then
			visit.asked = true
			visit.year, visit.month = CW.Due()
			if visit.year then CW.MarkSeen(visit.year, visit.month) end
		end
		W.CheckMilestones()
		return true
	end,
	shelf = function()
		if UI.OpenShelf() then return true end
		return false, "closed"
	end,
}

-- [draw]
local WIN_W = KitMod.WIN_W
-- the portal, the medal in it, the badges on the medal's rim, how wide the number may be, and the seconds it counts
local HERO = { ring = 176, medal = 80, badge = 24, rim = 12, number = 300, count = 1.3 }
-- the room above a part, above a section, and the milestones' card in the side pane
local ROOM = { part = 16, section = 24, cue = 22, card = 12, round = 4 }
local page = {} -- what it is made of
local over = {} -- what lies over it (Mod.Cover)

-- The page scrolls on glass, where nothing has one colour that an edge could fade into. So what comes near an edge of its view
-- loses its own strength there. Mod.Scrolling(parent, opts) -> a T.Column without the shared soft edges, and c:Soften(), after
-- every redraw: c.soft holds its parts, each a frame. (Small ones: a whole block that goes at once would leave a hole over the
-- cue. part.softWith: the part over it, with which it leaves at the upper edge: no name stays without its medal.)
local EDGE = { reach = 24, rest = 8, tall = 150, past = 0.4, out = 6, least = 0.3 }
-- how much of a part is lost at an edge: cut, how far it reaches past it (less than 0: it has not come to it yet). It begins to go
-- on the way there and is gone where the edge would cut it: no word and no medal is ever seen cut. Only the portal takes longer.
-- (All of it past the edge: the view hides it, and it is as it was. Fainter than EDGE.least words are only a smudge: they go.)
local function lost(cut, high)
	if cut >= high + EDGE.out then return 0 end
	return (cut + EDGE.reach) / (EDGE.reach + (high > EDGE.tall and high * EDGE.past or 0))
end
local function soften(c)
	local top, max, view = c.scroll.offset or 0, c.scroll.max or 0, N(c.scroll:GetHeight()) or 0
	for _, part in ipairs(c.soft) do
		if part.softTop then
			-- (at rest at either end nothing is lost, however near the edge it stands)
			local from = part.softWith and part.softWith.softTop or part.softTop
			local up = math.min(top / EDGE.rest, lost(top - from, part.softTop + part.softHigh - from), 1)
			local low = math.min((max - top) / EDGE.rest, lost(part.softTop + part.softHigh - top - view, part.softHigh), 1)
			local alpha = 1 - math.max(0, up, low)
			if alpha < EDGE.least and part.softHigh <= EDGE.tall then alpha = 0 end
			if alpha ~= part.softAlpha then
				part.softAlpha = alpha
				part:SetAlpha(alpha)
			end
		end
	end
end
-- where each stands in the column, asked once after every redraw
local function measureSoft(c)
	local body = c.body:GetTop()
	for _, part in ipairs(c.soft) do
		local top, high = part:IsVisible() and part:GetTop() or nil, N(part:GetHeight()) or 0
		part.softTop, part.softHigh = body and top and high > 0 and body - top or nil, high
	end
	soften(c)
end
-- (The shared edges would be a grey strip on glass. The bar stays. lift: over the medals, 11 up, and under the Wrapped story, which
-- opens 30 over the tab.)
function Mod.Scrolling(parent, opts)
	local c = T.Column(parent, opts)
	local edge = c.scroll.edgeFade
	edge.lift = 16
	edge.top:SetTexture(nil)
	edge.bottom:SetTexture(nil)
	c.soft, c.Soften, c.onScroll = {}, measureSoft, function() soften(c) end
	return c
end

-- A round medal: a tile under its white glyph, or a picture of its own (a rider's level, a driver's title). Not earned: dim.
-- medal:SetMedal(tile, glyph or nil, earned); a picture that is no icon: medal.paint(texture) puts it there instead.
local LIT = { 1, 1, 1 } -- on a medal's own colour: white in every theme (the theme's own words are dark in a light one)
local dress
function dress(f)
	-- (the grey tile of a milestone not earned yet is near black: in a light theme a quiet disc stands for it)
	local pale = f.locked and T.IsLight()
	f.tile:SetShown(not pale)
	f.disc:SetShown(pale and true or false)
	local strength = f.locked and not pale and 0.6 or 1
	f.glyph:SetVertexColor(T.RGB(pale and "quiet" or LIT, strength))
	if f.strength ~= strength then -- (in a page that fades in the game takes no other strength: once more after it)
		f.strength = strength
		T.AfterFade(f, f, dress)
	end
end
function Mod.Medal(parent, size)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(size, size)
	f.disc = T.Circle(f, size, "line", "ARTWORK")
	f.tile, f.glyph = T.Icon(f, "ms_tile_lock", size, LIT, "ARTWORK"), T.Icon(f, "ms_car", size, LIT, "OVERLAY")
	for _, part in ipairs({ f.disc, f.tile, f.glyph }) do part:SetPoint("CENTER", f, "CENTER") end
	T.OnTheme(f, dress)
	function f.SetMedal(self, tile, glyph, earned)
		if not (self.paint and self.paint(self.tile)) then T.SetIcon(self.tile, tile) end
		if glyph then
			T.SetIcon(self.glyph, glyph)
			-- (a milestone's picture has its room round it, WUBER HOUR's clock little of it, and any other icon none)
			local own = size * (glyph:find("^ms_wuberhour") and 0.64 or glyph:find("^ms_") and 1 or 0.5)
			self.glyph:SetSize(own, own)
		end
		self.glyph:SetShown(glyph ~= nil)
		self.locked = glyph and not earned
		dress(self)
		-- (a milestone has a grey tile of its own)
		local grey = not (earned or glyph)
		T.Try(self.tile, "SetDesaturated", grey)
		if grey then self.tile:SetVertexColor(0.62, 0.60, 0.70, 0.75) else self.tile:SetVertexColor(1, 1, 1, 1) end
	end
	return f
end

local function countTo(big, from, to)
	T.Glide(big, HERO.count, function(fs, k) fs:SetText(hm(from + (to - from) * k)) end, function(fs) fs:SetText(hm(to)) end)
end

-- The portal with the rider's level in it, and under it the time saved
local HERO_FIELDS = { "savedText", "savedTitle", "savedLine" }
local function buildHero(parent)
	local h = CreateFrame("Frame", nil, parent)
	local c = T.Column(h, { pad = 0, gap = "gap.small" })
	h.column, h.rows = c, {}
	local spot = CreateFrame("Frame", nil, c.body)
	spot:SetHeight(HERO.ring)
	c:Add(spot)
	h.spot = spot
	h.portal = W.FX.Portal(spot, HERO.ring, { ring = true })
	if h.portal then
		h.portal:SetPoint("CENTER", spot, "CENTER")
		h.portal:Set({ open = 0 }) -- (it opens as the page does)
	end
	-- each line in a frame of its own: they go soft at the page's edge one after the other
	local function line(size, tone, weight, gap)
		local fs = T.Text(c.body, size, tone, "CENTER", weight)
		h.rows[#h.rows + 1] = c:Add(c:Row({ fs }, { fill = fs }), { gap = gap })
		return fs
	end
	-- the number, one size smaller in a language that writes it longer than the page is wide ("6 Std. 40 Min.")
	h.sizes = { line("hero", "white", "bold", "gap.big"), line("display", "white", "bold", "gap.big") }
	h.big = h.sizes[1]
	h.label = line("body", "white", "medium")
	-- what it adds up from, and in a line of its own what it is worth where the two do not fit beside each other
	h.line, h.line2 = line("sub", "quiet", "regular"), line("sub", "quiet", "regular")
	h:EnableMouse(true)
	T.Tip(h, function() return page.data and page.data.savedTitle end, function() return page.data and page.data.savedTip end)
	return h
end
local function paintHero(h, d, fresh)
	if T.Changed(h, d, HERO_FIELDS) then
		h.label:SetText(d.savedTitle)
		local one, two = d.savedLine, nil
		if T.FitWidth(h.line, one) > WIN_W - 2 * T.Look("pad.page") then one, two = one:match("^(.-) · (.+)$") end
		h.line:SetText(one or d.savedLine)
		h.line2:SetText(two or "")
	end
	-- it counts up when the page opens and when it grew; as text only, and it ends on the true number
	local from = fresh and 0 or h.saved or d.saved
	if h.counting ~= d.saved or fresh then
		h.counting = d.saved
		T.GlideStop(h.big)
		h.big = h.sizes[T.FitWidth(h.sizes[1], d.savedText) > HERO.number and 2 or 1]
		for _, big in ipairs(h.sizes) do big:SetShown(big == h.big) end
		if d.saved > from and T.MayMove(tr.body) ~= "off" then
			countTo(h.big, from, d.saved)
		else
			h.big:SetText(d.savedText)
		end
	end
	h.saved = d.saved
end

-- The level: its medal stands in the portal, its name, its line and the way to the next one under the time saved
local LEVEL_FIELDS = { "tier", "medal", "name", "line", "share", "pioneer", "me", "silver" }
local function buildLevel(parent, spot)
	local f = CreateFrame("Frame", nil, parent)
	local c = T.Column(f, { pad = 0, gap = "gap.usual" })
	f.column = c
	f.title = T.Text(c.body, "body", "white", "LEFT", "bold")
	f.sub = T.Text(c.body, "sub", "quiet", "RIGHT", "regular")
	c:Row({ f.title, f.sub }, { fill = f.sub })
	f.bar = c:Add(T.Bar(c.body, WIN_W - 2 * T.Look("pad.page"), 4, "accent"))
	f.medal = Mod.Medal(spot, HERO.medal)
	f.medal:SetPoint("CENTER", spot, "CENTER")
	f.medal:SetFrameLevel((N(spot:GetFrameLevel()) or 0) + 6) -- (over the portal's own lights)
	f.rim = CreateFrame("Frame", nil, spot) -- (the badges stand on it: they show before the first medal too)
	f.rim:SetAllPoints(f.medal)
	f.rim:SetFrameLevel(f.medal:GetFrameLevel() + 1)
	for _, one in ipairs({ f, f.medal }) do
		one:EnableMouse(true)
		T.Tip(one, function() return f.wuberShown and f.wuberShown.name and page.data.level.tipTitle end, function() return page.data.level.tip end)
	end
	return f
end
local function paintLevel(f, d)
	if not T.Changed(f, d, LEVEL_FIELDS) then return end
	f.title:SetText(d.name)
	f.sub:SetText(d.line)
	f.bar:SetValue(d.share, T.MayMove(f) ~= "off")
	f.medal:SetShown(d.medal ~= nil)
	if d.medal then f.medal:SetMedal(d.medal, nil, true) end
	-- a level fills the portal; before the first one it opens as the rides add up
	page.open = d.medal and 1 or 0.3 + 0.4 * d.share
	T.ShowPioneer(f, "pioneer", d.pioneer, HERO.badge, f.rim, true, d.me)
	if d.silver and not f.ballerBadge then
		local b = CreateFrame("Frame", nil, f.rim)
		b:SetSize(HERO.badge, HERO.badge)
		b.tex = b:CreateTexture(nil, "OVERLAY")
		b.tex:SetAllPoints(b)
		b.tex:SetTexture(d.silverPicture)
		b:EnableMouse(true)
		T.Tip(b, function() return page.data.level.silverTitle end, function() return page.data.level.silverTip() end)
		f.ballerBadge = b
	end
	if f.ballerBadge then f.ballerBadge:SetShown(d.silver) end
	-- on the medal's rim; without a medal one stands in the middle of the portal, two beside each other
	local badges = { d.pioneer and f.pioneer, d.silver and f.ballerBadge }
	for i, side in ipairs({ -1, 1 }) do
		local b = badges[i]
		if b and d.medal then
			T.PlaceOnce(b, "CENTER", f.rim, i == 1 and "TOPRIGHT" or "BOTTOMRIGHT", -HERO.rim, side * HERO.rim)
		elseif b then
			T.PlaceOnce(b, "CENTER", f.rim, "CENTER", badges[3 - i] and side * (HERO.badge / 2 + 2) or 0, 0)
		end
	end
end

-- The habits: as many equal columns as there are of them, each a picture, its value and what that is
local HABIT_LOOK = { driver = { "heart", "magenta" }, streak = { "star", "glow" }, spent = { "coin", "gold" } }
local HABIT_FIELDS = { "value", "title", "tip" }
local function buildHabits(parent)
	local all = {}
	for i, habit in ipairs(HABITS) do
		local f = CreateFrame("Frame", nil, parent)
		local c, look = T.Column(f, { pad = 0, gap = 3 }), HABIT_LOOK[habit.id]
		local top = CreateFrame("Frame", nil, c.body)
		top:SetHeight(16)
		f.icon = T.Icon(top, look[1], 14, look[2], "ARTWORK")
		f.icon:SetPoint("CENTER", top, "CENTER")
		c:Add(top)
		f.value, f.label = T.Text(c.body, "body", "white", "CENTER", "bold"), T.Text(c.body, "caption", "quiet", "CENTER", "regular")
		f.lines = { top, c:Add(c:Row({ f.value }, { fill = f.value })), c:Add(c:Row({ f.label }, { fill = f.label })) }
		f.lines[2].softWith, f.lines[3].softWith = top, top
		f:EnableMouse(true)
		T.Tip(f, function(self) return self.wuberShown and self.wuberShown.title end, function(self) return self.wuberShown.tip end)
		f.habit, all[i] = habit.id, f
	end
	return all
end
local function paintHabits(all, list)
	for _, f in ipairs(all) do
		local mine
		for _, it in ipairs(list or {}) do if it.id == f.habit then mine = it end end
		f:SetShown(mine ~= nil)
		if mine and T.Changed(f, mine, HABIT_FIELDS) then
			f.value:SetText(mine.value)
			f.label:SetText(mine.title)
		end
	end
end

-- A milestone: its medal and its name, on two lines where it must. Narrow shows two rows of them, the newest earned and the next
-- to earn, and the trophy shelf has them all; wide has room for every one.
-- word: a longer word than this does not take a column from all the others. It hangs over its cell instead, at most as far as
-- the gap beside it is wide.
local CELL = { medal = 48, gap = 6, cols = 4, wideCols = 3, rows = 2, word = 96, side = 9 }
local MEDAL_FIELDS = { "title", "earned", "tile", "icon", "tip" }
local function longest(cell) -- (kept: every redraw asks all of them, 17 calls to the game each)
	local text = cell.name.wuberText
	if cell.wordOf ~= text or cell.wordMark ~= FlowMod.mark then
		cell.wordOf, cell.wordMark, cell.word = text, FlowMod.mark, select(2, FlowMod.Need(cell.name))
	end
	return cell.word
end
local function buildCell(parent)
	local cell = CreateFrame("Frame", nil, parent)
	cell.medal = Mod.Medal(cell, CELL.medal)
	cell.medal:SetPoint("TOP", cell, "TOP", 0, 0)
	cell.words = CreateFrame("Frame", nil, cell)
	cell.words.softWith = cell.medal
	cell.words:SetPoint("TOP", cell.medal, "BOTTOM", 0, -CELL.gap)
	cell.name = T.Text(cell.words, "caption", "white", "CENTER", "medium")
	cell.name:SetPoint("TOP", cell.words, "TOP")
	function cell.Fit(self, width)
		local words = math.max(width, math.min(longest(self), width + 2 * CELL.side))
		local high = T.FitPart(self.name, words)
		self.words:SetSize(words, high)
		self:SetSize(width, CELL.medal + CELL.gap + high)
		return self:GetHeight()
	end
	function cell.flowNeed() return CELL.medal end
	function cell.flowMin() return page.word or CELL.medal end -- (all of them the same: a new medal in view moves no column)
	cell:EnableMouse(true)
	T.Tip(cell, function(self) return self.wuberShown.title end, function(self) return self.wuberShown.tip() end)
	return cell
end
local function across(width, cols) return math.floor((width - (cols - 1) * T.Look("gap.usual")) / cols) end
-- how many of them stand side by side in the narrow page (as the grid decides it, from the longest word)
local function narrowCols()
	local width, n = WIN_W - 2 * T.Look("pad.page"), CELL.cols
	while n > 1 and across(width, n) < page.word do n = n - 1 end
	return n
end
-- the medal cell i shows: the wide page's in their own order; the narrow one's newest first, then the next to earn
local function medalAt(d, i, new, next)
	if tr.wide then return d.medals[i] end
	if i <= new then return d.best[i] elseif i <= new + next then return d.best[d.got + i - new] end
	return d.best[i <= d.got + next and i - next or i] -- (the rest, out of sight)
end
local function paintMedals(cells, d)
	if not d.medals then -- (Simple: nobody has looked at them yet)
		for _, cell in ipairs(cells) do
			cell.m = nil
			cell:Hide()
		end
		return
	end
	local first, seen = page.seen == nil, page.seen or {}
	page.seen = seen
	local new, next, shown = 0, 0, #cells
	if not tr.wide then
		local all = #d.best
		shown = math.min(all, CELL.rows * (page.cols or CELL.cols))
		next = math.min(all - d.got, math.max(shown / CELL.rows, shown - d.got))
		new = shown - next
	end
	local word, fresh = CELL.medal, nil
	for i, cell in ipairs(cells) do
		local it = medalAt(d, i, new, next)
		cell.m = it
		cell:SetShown(it ~= nil and i <= shown)
		if it and T.Changed(cell, it, MEDAL_FIELDS) then
			cell.medal:SetMedal(it.tile, it.icon, it.earned)
			cell.name:SetText(it.title)
			cell.name:SetTextColor(T.RGB(it.earned and "white" or "quiet"))
		end
		if it then word = math.max(word, math.min(longest(cell), CELL.word)) end
		-- one burst for a medal earned since the player last looked
		if it and it.earned and not seen[it.id] then
			seen[it.id] = true
			if not first then fresh = fresh or {} fresh[#fresh + 1] = cell end
		end
	end
	page.word = word
	if not tr.wide and narrowCols() ~= page.cols then -- (another language, or the first look)
		page.cols = narrowCols()
		return paintMedals(cells, d)
	end
	for _, cell in ipairs(fresh or {}) do
		if T.MayMove(cell) ~= "off" then
			A.Pop(cell.medal, 0.4)
			W.FX.Play("milestone", cell.medal, { size = 72 })
		end
	end
end

-- A trip: a line on the glass, no card. The driver's letter, the place and who and when; at the right the price over the stars,
-- so that the words keep their room. Every one is as tall as the tallest (page.rowHigh). Or a month's name over its trips.
local TRIP = { disc = 32, gap = 10, air = 6, under = 3, star = 11, month = 10 }
local TRIP_FIELDS = { "title", "sub", "who", "price", "stars", "tip", "tipTitle", "first", "head" }
local function letter(who)
	local one = who:match("^[%z\1-\127\194-\244][\128-\191]*") or ""
	return #one == 1 and one:upper() or one
end
local function buildTrip(host)
	local row = CreateFrame("Frame", nil, host)
	row.line = T.Line(row, "white", 0.1)
	row.line:SetHeight(1)
	row.line:SetPoint("BOTTOMLEFT", row, "TOPLEFT", TRIP.disc + TRIP.gap, 2) -- (in the middle of the list's gap)
	row.line:SetPoint("BOTTOMRIGHT", row, "TOPRIGHT", 0, 2)
	row.disc = T.Circle(row, TRIP.disc, "accent", "ARTWORK")
	row.disc:SetPoint("LEFT", row, "LEFT", 0, 0)
	row.letter = T.Text(row, "body", "white", "CENTER", "bold")
	row.letter:SetPoint("CENTER", row.disc, "CENTER")
	row.icon = T.Icon(row, "summon", 16, "accent", "OVERLAY")
	row.icon:SetPoint("CENTER", row.disc, "CENTER")
	row.title, row.sub = T.Text(row, "body", "white", "LEFT", "bold"), T.Text(row, "sub", "quiet", "LEFT", "regular")
	row.price = T.Text(row, "body", "fare", "RIGHT", "bold")
	row.stars = {}
	for i = 1, 5 do row.stars[i] = T.Icon(row, "star", TRIP.star, "gold", "ARTWORK") end
	row.month = T.Text(row, "sub", "quiet", "LEFT", "bold")
	row.month:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, TRIP.under)
	-- how tall its words are at this width
	function row.Natural(self, width)
		if self.natural and self.naturalAt == width and self.naturalMark == FlowMod.mark then return self.natural end
		local price = T.FitWidth(self.price, self.price.wuberText or "")
		local right = math.ceil(math.max(price, self.trip.stars and #self.stars * (TRIP.star + 1) or 0))
		local room = math.max(1, width - TRIP.disc - 2 * TRIP.gap - right)
		-- (a long place is written one step smaller before it takes a second line)
		T.SetFont(self.title, "body", "bold")
		if FlowMod.Need(self.title) > room then T.SetFont(self.title, "sub", "bold") end
		self.subAt = T.FitPart(self.title, room) + TRIP.under
		self.wordsHigh = self.subAt + T.FitPart(self.sub, room)
		self.priceHigh = T.FitPart(self.price, right) + (self.trip.stars and TRIP.under + TRIP.star or 0)
		self.natural, self.naturalAt, self.naturalMark = math.ceil(math.max(TRIP.disc, self.wordsHigh, self.priceHigh) + 2 * TRIP.air), width, FlowMod.mark
		self.laidHigh = nil
		return self.natural
	end
	function row.Fit(self, width)
		local high
		if self.trip then
			high = math.max(self:Natural(width), page.rowHigh or 0)
			if self.laidHigh == high and self.laidWide == width then return high end -- (it stands as it did: every redraw asks every row)
			self.laidHigh, self.laidWide = high, width
			local top = math.floor((high - self.wordsHigh) / 2)
			T.PlaceOnce(self.title, "TOPLEFT", self, "TOPLEFT", TRIP.disc + TRIP.gap, -top)
			T.PlaceOnce(self.sub, "TOPLEFT", self, "TOPLEFT", TRIP.disc + TRIP.gap, -(top + self.subAt))
			top = math.floor((high - self.priceHigh) / 2)
			T.PlaceOnce(self.price, "TOPRIGHT", self, "TOPRIGHT", 0, -top)
			for i, star in ipairs(self.stars) do
				T.PlaceOnce(star, "TOPRIGHT", self, "TOPRIGHT", (i - #self.stars) * (TRIP.star + 1), -(top + self.priceHigh - TRIP.star))
			end
		else
			high = T.FitPart(self.month, width) + TRIP.month + TRIP.under
		end
		self:SetSize(width, high)
		return high
	end
	T.Tip(row, function(self) return self.trip and self.wuberShown.tipTitle end, function(self) return self.wuberShown.tip() end)
	return row
end
local function paintTrip(row, it)
	local trip = not it.head
	row.trip, row.natural, row.laidHigh = trip and it or nil, nil, nil
	row:EnableMouse(trip)
	for _, part in ipairs({ row.disc, row.title, row.sub, row.price }) do part:SetShown(trip) end
	row.month:SetShown(not trip)
	row.month:SetText(it.head or "")
	row.line:SetShown(trip and not it.first)
	row.letter:SetShown(trip and it.who ~= nil)
	row.icon:SetShown(trip and it.who == nil)
	for i, star in ipairs(row.stars) do
		star:SetShown(trip and it.stars ~= nil)
		if it.stars then star:SetVertexColor(T.RGB(i <= it.stars and "gold" or "off")) end
	end
	if not trip then return end
	row.disc:SetVertexColor(T.RGB("accent", 0.18))
	row.letter:SetText(it.who and letter(it.who) or "")
	row.title:SetText(it.title)
	row.sub:SetText(it.sub)
	row.price:SetText(it.price)
end
local function buildList(parent)
	local l = T.List(parent, {
		scroll = false, gap = "gap.small", fields = TRIP_FIELDS, build = buildTrip, paint = paintTrip,
		empty = function(host)
			page.none = T.Text(host, "sub", "quiet", "CENTER", "regular")
			page.none:SetText(page.data.empty or "")
			return page.none
		end,
	})
	local fit = l.Fit
	function l.Fit(self, width)
		local high = 0
		for _, row in ipairs(tr.rows) do high = math.max(high, row:Natural(width)) end
		page.rowHigh = high
		return fit(self, width)
	end
	return l
end

-- A block of another file (UI.Block) in a frame of its own, which can stand in either column; hidden while it has nothing to say.
local function buildBlock(parent, id)
	local f = CreateFrame("Frame", nil, parent)
	f.id = id
	function f.Fit(self, width)
		local h = T.FitPart(self.part, width)
		self:SetSize(width, h)
		return h
	end
	function f.flowNeed(self) return self.part and T.FlowNeed(self.part) or 0 end
	return f
end
local function paintBlock(f)
	f.part = UI.BlockPart("trips", f.id, f)
	f:SetShown(f.part ~= nil)
	if f.part then T.PlaceOnce(f.part, "TOPLEFT", f, "TOPLEFT", 0, 0) end
	if f == page.chip and f.part then f:Fit((T.FlowNeed(f.part))) end -- (it stands in no column)
end

-- Until UI.Rider.Wrapped and UI.Weekly bring these three blocks themselves, they are made here, of the shared parts: their old
-- builders paint a violet of their own, which no light theme's words can be read on. A file that brings its block drops its
-- builder (Card, Chip, Button), and its part of this goes.
local function recapBlocks()
	local WR, WK = W.Mod("UI.Rider.Wrapped"), W.Mod("UI.Weekly")
	if WR.Card then
		UI.Block("trips", "wrapped_card", {
			Data = function(d) return d.recap end,
			Build = function(parent)
				local row = T.ItemRow(parent, { left = "icon", right = { "chevron" } })
				function row.onClick(self, button) if button ~= "RightButton" then WR.Open(self.year, self.month) end end
				T.Tip(row, W.L["Azeroth Wrapped"], W.L["Your month in summons: places, time saved, your favourite driver. Tap to play it."])
				tr.wrapCard = row
				return row
			end,
			Paint = function(row, recap)
				row.year, row.month = recap.year, recap.month
				row:Set({ kind = "raised", icon = "star", iconTone = "gold", title = W.Lf("Your %s in Azeroth is ready", recap.name),
					sub = W.L["Tap to see your month"] })
			end,
		})
	end
	if WR.Chip then
		UI.Block("trips", "wrapped_chip", {
			Data = function(d) return not d.simple and not d.recap and #WR.Months() > 0 and d or nil end,
			Build = function(parent)
				tr.wrapChip = WR.Chip(parent)
				tr.wrapChip.tag:SetTag(W.L["Wrapped"], "accent", "ink")
				return tr.wrapChip
			end,
			Paint = function() end,
		})
	end
	if WK.Button then
		UI.Block("trips", "weekly", {
			Data = function(d) return d end,
			Build = function(parent)
				local row = T.ItemRow(parent, { left = "icon", right = { "chevron" } })
				function row.onClick(_, button) if button ~= "RightButton" then WK.Show("this") end end
				T.Tip(row, W.L["Show my week"], W.L["Your week so far: rides, time saved, top driver and medals, and for drivers summons, riders served and title progress."])
				tr.week = row
				return row
			end,
			Paint = function(row) row:Set({ kind = "raised", icon = "clock", title = W.L["Show my week"] }) end,
		})
	end
end

-- What stands where. Narrow: all of it in one column. Wide: the milestones and the month's recap in the side pane's card, whose
-- heading stays while they scroll.
local function arrange(wide)
	local p, main, side, frame = page, page.main, page.side, page.frame
	local function row(c, gap, parts, fill) return c:Add(c:Row(parts, { fill = fill }), { gap = gap }) end
	local function grid(c, gap, parts, cols) c:Add(c:Grid(parts, { cols = cols }), { gap = gap }) end
	for _, c in ipairs({ main, side }) do -- (what goes to another place goes there whole)
		for _, part in ipairs(c.fixed or {}) do
			part.softAlpha = 1
			part:SetAlpha(1)
		end
		c.fixed, c.soft = {}, {}
	end
	main:Clear()
	main:Add(p.hero)
	if side then
		side:Clear()
		frame:Clear()
	end
	-- (offered on one visit a month: it must be seen without a scroll)
	if wide then frame:Foot(p.card) else main:Add(p.card, { gap = ROOM.part }) end
	main:Add(p.level, { gap = ROOM.section })
	grid(main, ROOM.part, p.tags, #p.tags)
	main:Add(p.rain, { gap = ROOM.part })
	local mHead = row(wide and frame or main, ROOM.section, { p.mTitle, p.mCount, p.shelf }, p.mCount)
	if wide then frame:Add(p.hold, { fill = true, gap = "gap.small" }) end
	local c = wide and side or main
	grid(c, "gap.big", p.cells, wide and CELL.wideCols or CELL.cols)
	c:Add(p.weekly, { gap = ROOM.part })
	local tHead = row(main, ROOM.section, { p.tTitle, p.tCount }, p.tCount)
	main:Add(p.list, { gap = "gap.usual" })
	-- what goes soft at the edges, part by part
	main.fixed = { p.hero.spot, p.level, p.rain, tHead }
	for _, part in ipairs(p.hero.rows) do table.insert(main.fixed, part) end
	for _, tag in ipairs(p.tags) do
		for _, part in ipairs(tag.lines) do table.insert(main.fixed, part) end
	end
	if not wide then for _, part in ipairs({ p.card, mHead }) do table.insert(main.fixed, part) end end
	for _, cell in ipairs(p.cells) do
		table.insert(c.fixed, cell.medal)
		table.insert(c.fixed, cell.words)
	end
	table.insert(c.fixed, p.weekly)
end
-- the parts of this moment: the fixed ones, and in the page's own column the trips
local function softParts(c)
	local soft, n = c.soft, 0
	for _, part in ipairs(c.fixed) do n = n + 1 soft[n] = part end
	if c == page.main then
		for _, it in ipairs(page.data.lines) do
			n = n + 1
			soft[n] = page.list:Row(it.id)
		end
	end
	for i = #soft, n + 1, -1 do soft[i] = nil end
	c:Soften()
end

-- The portal sleeps while nobody can see it: scrolled away, or under what lies over the page.
local function rouse()
	local portal = page.hero.portal
	local seen = not over.story and (tr.wide or not over.shelf) and page.main:InView(page.hero.spot) and true or false
	if not portal or seen == page.awake then return end
	page.awake = seen
	if seen then portal:Play() else portal:Stop() end
end

-- Mod.Cover(by, on): what lies over the page now, "story" (the month's recap, over all of it) or "shelf" (the trophy shelf: under
-- the header, or in the wide window in the place of the milestones' card). What is under it is out of sight.
local function fadeTo(f, alpha)
	if not f or f.coverTo == alpha then return end
	local from = f:GetAlpha()
	f.coverTo = alpha
	T.Glide(f, T.MayMove(tr.body) ~= "off" and T.MOTION.fade or 0, function(o, k) o:SetAlpha(from + (alpha - from) * k) end, function(o) o:SetAlpha(alpha) end)
end
function Mod.Cover(by, on)
	over[by] = on and true or nil
	if not page.main then return end
	if on and by == "story" then UI.CloseShelf(true) end
	tr.clip:SetAlpha(over.story and 0 or 1)
	if tr.side then tr.side.clip:SetAlpha(over.story and 0 or 1) end
	local shelf = over.shelf and 0 or 1
	fadeTo(tr.view, tr.wide and 1 or shelf)
	fadeTo(tr.cue, tr.wide and 1 or shelf)
	if tr.side then fadeTo(tr.side.card, tr.wide and shelf or 1) end
	rouse()
end

-- While more lies below, a line under the page says so ("Scroll for your trips" as long as those are what lies below).
local function onScroll(top, max)
	local p = page
	local more = max - top > T.Look("pad.page") -- (the last of it is only the page's own room at its foot)
	if p.more ~= more then
		p.more = more
		p.cue:SetShown(more)
		tr.view:SetPoint("BOTTOMRIGHT", tr.clip, "BOTTOMRIGHT", 0, more and ROOM.cue or 0)
	end
	if more and p.data then p.cue:SetText((p.main:InView(p.tTitle) or p.main:InView(p.list)) and p.data.cueMore or p.data.cueTrips) end
	soften(p.main)
	rouse()
end

-- (speed) A row is a dozen parts and its words are measured, and up to 100 trips stand here: the first opening makes the rows of
-- one screen and the next frames the others, some at a time. Once made they stay, so this is only about lines that have no row yet.
local FIRST, MORE = 12, 12
local grow
local function setLines(d)
	local p = page
	local some = d.lines
	p.upTo = p.upTo or FIRST
	if p.upTo >= #d.lines then
		p.upTo = math.huge -- (all are made: a trip that comes later is there at once)
	else
		some = p.some or {}
		p.some = some
		for i = 1, math.max(#some, p.upTo) do some[i] = i <= p.upTo and d.lines[i] or nil end
		if not p.growing then
			p.growing = true
			W.After(0, grow)
		end
	end
	p.list:Set(some)
	for i = 1, math.max(#d.trips, #tr.rows) do tr.rows[i] = d.trips[i] and p.list:Row(d.trips[i].id) or nil end
end
function grow()
	local p = page
	p.growing = nil
	if not tr.body:IsVisible() then return end -- (the next opening goes on)
	p.upTo = p.upTo + MORE
	setLines(p.data)
	p.main:Layout()
	softParts(p.main)
end

local function paint(d, fresh)
	local p = page
	p.data = d
	UI.BlockArg("trips", d)
	tr.title:SetText(d.title)
	paintHero(p.hero, d, fresh)
	paintLevel(p.level, d.level)
	paintHabits(p.tags, d.habits)
	p.rain:SetShown(d.rainchecks ~= nil)
	if d.rainchecks then p.rain:Set(d.rainchecks) end
	for _, part in ipairs({ p.mTitle, p.mCount, p.shelf }) do part:SetShown(d.medals ~= nil) end
	if d.medals then
		p.mTitle:SetText(d.medalsTitle)
		p.mCount:SetText(d.medalsCount)
		p.shelf:Offer(d.shelf, Mod)
	end
	paintMedals(p.cells, d)
	for _, block in ipairs(p.blocks) do paintBlock(block) end
	p.tTitle:SetText(d.tripsTitle)
	p.tCount:SetText(d.tripsCount or "")
	setLines(d)
	if p.none then p.none:SetText(d.empty or "") end
	p.main:Layout()
	softParts(p.main)
	if p.side and tr.wide then
		p.frame:Layout()
		p.side:Layout()
		softParts(p.side)
	end
	if p.hero.portal then p.hero.portal:Set({ open = p.open }) end
	rouse() -- (a page just shown sends no scroll)
end

function UI.UpdateTrips()
	if not page.main then return end
	local fresh = page.fresh
	page.fresh = nil
	paint(Mod.Data(nil, page.data), fresh)
	if fresh and T.MayMove(tr.body) ~= "off" then
		A.Stagger({ page.hero, page.level }, 0.05, "SlideUp")
	end
end

function UI.BuildTrips(body)
	tr.body = body
	recapBlocks()
	-- all of it in one frame: what opens over the page (the Wrapped story, a pushed page) puts that away, there is no wall behind it
	tr.clip = CreateFrame("Frame", nil, body)
	tr.clip:SetAllPoints(body)
	-- the title stands in the window's header row, beside its buttons; the page scrolls under it
	tr.title = T.Text(tr.clip, "title", "white", "LEFT", "bold")
	tr.title:SetPoint("LEFT", tr.clip, "TOPLEFT", T.Look("pad.page"), -28)
	tr.view = CreateFrame("Frame", nil, tr.clip)
	tr.view:SetPoint("TOPLEFT", tr.clip, "TOPLEFT", 0, -UI.HEAD_ROW - 2)
	tr.view:SetPoint("BOTTOMRIGHT", tr.clip, "BOTTOMRIGHT", 0, 0)
	local p, main = page, Mod.Scrolling(tr.view, { scroll = true })
	p.main = main
	p.hero = buildHero(main.body)
	p.level = buildLevel(main.body, p.hero.spot)
	p.tags = buildHabits(main.body)
	-- (in the corner beside the round portal)
	p.chip = buildBlock(p.hero.spot, "wrapped_chip")
	p.chip:SetPoint("TOPRIGHT", p.hero.spot, "TOPRIGHT", 0, 0)
	p.rain = T.ItemRow(main.body, { left = "icon" })
	T.Tip(p.rain, function(self) return self.wuberShown and self.wuberShown.tipTitle end, function(self) return self.wuberShown.tip end)
	p.card, p.weekly = buildBlock(main.body, "wrapped_card"), buildBlock(main.body, "weekly")
	p.blocks = { p.chip, p.card, p.weekly }
	p.mTitle, p.mCount = T.Text(main.body, "heading", "white", "LEFT", "bold"), T.Text(main.body, "sub", "quiet", "RIGHT", "regular")
	p.shelf = T.RoundButton(main.body, "trophy", 28, "card")
	p.cells = {}
	for i = 1, medalCount() do p.cells[i] = buildCell(main.body) end
	p.tTitle, p.tCount = T.Text(main.body, "heading", "white", "LEFT", "bold"), T.Text(main.body, "sub", "quiet", "RIGHT", "regular")
	p.list = buildList(main.body)
	p.cue = T.Text(tr.clip, "caption", "quiet", "CENTER", "medium")
	p.cue:SetPoint("BOTTOM", tr.clip, "BOTTOM", 0, 6)
	p.cue:Hide()
	tr.column, tr.level, tr.hero, tr.habits, tr.rain = main, p.level, p.hero, p.tags, p.rain
	tr.cells, tr.shelfBtn, tr.hCount, tr.cue = p.cells, p.shelf, p.tCount, p.cue
	arrange(false)
	main.onScroll = onScroll
	body:SetScript("OnShow", function()
		W.Safe("trips", function()
			page.fresh = true
			UI.Act(Mod, "open")
			UI.UpdateTrips()
		end)
	end)
	body:HookScript("OnHide", function() -- (it opens again when the page does)
		if page.hero.portal then page.hero.portal:Set({ open = 0 }) end
	end)
	if UI.Fold then UI.Fold.Register("trips", { build = Mod.foldBuild, layout = Mod.foldLayout }) end
end

-- the side pane's card, made on the first unfold: the milestones' heading, under it all of them in a column that scrolls, and the
-- month's recap at its foot
function Mod.foldBuild(holder)
	local clip = CreateFrame("Frame", nil, holder)
	clip:SetAllPoints(holder)
	tr.side = { holder = holder, clip = clip }
	local card = CreateFrame("Frame", nil, clip)
	card:SetPoint("TOPLEFT", clip, "TOPLEFT", ROOM.round, -UI.HEAD_ROW - ROOM.card)
	card:SetPoint("BOTTOMRIGHT", clip, "BOTTOMRIGHT", -T.Look("pad.page"), ROOM.cue)
	T.Surface(card, "plain")
	tr.side.card = card
	local under = CreateFrame("Frame", nil, card) -- (inside its round corners)
	under:SetPoint("TOPLEFT", card, "TOPLEFT", ROOM.round, -ROOM.round)
	under:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -ROOM.round, ROOM.round)
	page.frame = T.Column(under, { pad = "pad.card" })
	local hold = CreateFrame("Frame", nil, page.frame.body)
	function hold.Fit(self, width) -- (the heading and the foot leave it its height)
		self:SetWidth(width)
		return 1
	end
	page.hold = hold
	page.side = Mod.Scrolling(hold, { scroll = true, pad = CELL.side })
	-- (its own room lies outside the frame: the medals stand under the heading's first letter, the bar beside them)
	page.side:ClearAllPoints()
	page.side:SetPoint("TOPLEFT", hold, "TOPLEFT", -CELL.side, 0)
	page.side:SetPoint("BOTTOMRIGHT", hold, "BOTTOMRIGHT", CELL.side, 0)
	tr.sideColumn = page.side
end

function Mod.foldLayout(unfolded)
	if not tr.side then return end
	tr.wide = unfolded and true or false
	arrange(tr.wide)
	UI.UpdateTrips()
	if UI.ShelfShown() then UI.OpenShelf() end -- (it goes where the milestones went; folding, it has closed with the side pane)
	W.Mod("UI.Rider.Wrapped").SyncSummary() -- (the story's month list stands in the side pane)
end

-- [end]
local function again()
	if tr.body and tr.body:IsVisible() then UI.UpdateTrips() end
end
W.Listen("MILESTONE", again)
W.Listen("RAINCHECK", again)
W.Listen("SETTINGS", function(key)
	if key ~= "advanced" or not (tr.body and tr.body:IsVisible()) then return end
	UI.Act(Mod, "look")
	UI.UpdateTrips()
end)
