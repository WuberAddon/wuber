-- Module: UI.Rider.Trips
-- Purpose: the Trips tab: the rider's level in the portal, the time saved, habits, rainchecks, milestones and every trip.
-- API: UI.trips, UI.TripsHM, UI.BuildTrips, UI.TripsHabits, UI.TripsChips, UI.UpdateTrips, UI.RaincheckList, Mod.Data, Mod.Acts,
--   Mod.Items, Mod.Item, Mod.MedalItem, Mod.Medal (the trophy shelf uses them too), Mod.foldBuild, Mod.foldLayout, Mod.view
-- Internals: levelOf, savedInto, habitsInto, raincheckInto, medalsInto, tripsInto, buildHero, buildLevel, buildCell, buildList,
--   arrange, onScroll, paint, recapBlocks
-- Uses: UI.Kit
-- Later: Core.Wrapped (which month is due, through W.Mod at run time), UI.Fold (Register: the wide "trips" page), UI.Rider.Shelf
--   (UI.OpenShelf), UI.Rider.Wrapped (its card and chip, SyncSummary), UI.Weekly (its button)
-- Events: listens Listen MILESTONE, Listen RAINCHECK, Listen SETTINGS; fires (none)
-- Standalone: no
-- Test: tests/v3_trips/data_test.lua
-- Also tested in: tests/v3_trips/visit_test.lua (what an opening writes), tests/v3_trips/screen_test.lua (the page itself)
-- From: UI_Trips.lua 1-553 (Wuber 2.2.1); drawn anew in 3.0.0
--
-- Mod.Data(arg, out) says all the page shows, Mod.Acts all it does; the drawing asks nobody else. An opening writes (the medals
-- whose rule holds, the seen mark of the month's recap: Acts.open), a redraw never does.
-- Narrow: one column that scrolls. Wide (UI.Fold): the milestones have a column of their own in the side pane, and the recap's
-- card stands at its foot. Simple shows no habits, no milestones and no recap.
-- The recap's own pieces are blocks (UI.Block) of the page "trips": wrapped_chip (beside the portal), wrapped_card, weekly.
-- UI.trips, for the recap's story, the Lab and tests: body, clip (all of the page), title, view (what lies under it), cue, side = { holder, clip, card }, wide,
-- column, sideColumn (T.Column), hero, level (.ballerBadge), habits, rain, cells (.m, its item), shelfBtn, hCount, rows (the trips' from the top,
-- .trip, its item, .price), wrapCard, wrapChip, week.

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

-- One number on the whole page: the rides of the line under the time saved. (W.TierProgress counts them too; when the two
-- differ the level is worked out from this one.)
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
	local count = W.Plural(rides, "%s ride", "%s rides")
	if nextAt then
		level.line = count .. " · " .. W.Lf("%s more to %s", math.max(0, nextAt - rides), W.TierName(tier + 1))
		level.share = math.max(0, math.min(1, (rides - from) / math.max(1, nextAt - from)))
	else
		level.line, level.share = count .. " · " .. W.L["the top level. Legend."], 1
	end
	local headTip = W.L["Rider levels"]
	local levelTip = W.L["Bronze from 3 rides, Silver from 10, Gold from 25. Drivers see your level when you request."]
	level.tipTitle, level.tip = headTip, levelTip
	-- my own marks on the medal: a Pioneer's (a founder has none), and the Silver Badge
	local kind = call(W.PioneerKind, W.myKey)
	level.pioneer = (kind == "rider" or kind == "driver") and call(W.IsCreator, W.myKey) ~= true and kind or nil
	level.me = W.myKey
	level.silver = call(W.HasBallerBadge) == true
	level.silverTitle, level.silverTip = W.L["Silver Badge"], silverTip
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

-- The habits' own words: "Go-to: Mia (5)", "4-day streak", "Spent 6g 40s"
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

local HABITS = W.LWords(function() return {
	{ id = "driver", headTip = W.L["Your go-to driver"] },
	{ id = "streak", headTip = W.L["Ride streak"] },
	{ id = "spent", headTip = W.L["Spent on summons"] },
} end)
local function habitsInto(out, raw)
	local list, words, tips = Mod.Items(out, "habits"), UI.TripsChips(raw), UI.TripsHabits(raw)
	for i, habit in ipairs(HABITS) do
		if words[i] then
			local it = Mod.Item(list, habit.id)
			it.text, it.tipTitle, it.tip = words[i], habit.headTip, tips[i]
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
	it.title, it.icon, it.iconTone, it.tip = W.Lf("Rainchecks (%s)", #list), "ride", "coupon", table.concat(rainTip, "\n")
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
local function medalsInto(out)
	local list, got = Mod.Items(out, "medals"), 0
	for _, m in ipairs(W.MILESTONES) do
		if Mod.MedalItem(list, m).earned then got = got + 1 end
	end
	Mod.Items()
	out.medalsTitle, out.medalsCount = W.L["Milestones"], W.Lf("%s of %s", got, #list)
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
local function tripsInto(out)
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
			local sub, when = W.Lf("with %s", it.driver and W.ShowName(it.driver, "driver") or W.L["a driver"]), day(it.at)
			if when then sub = sub .. " · " .. when end
			if it.saved then sub = sub .. " · " .. W.Lf("saved %s", UI.Duration(it.saved)) end
			it.sub, it.icon = sub, "summon"
			it.price = t.guild and W.L["On the house"] or t.gift and W.L["Gift"] or money(N(t.price))
			it.stars = stars and stars >= 1 and math.floor(stars) or nil
		end
	end
	Mod.Items()
	out.tripsTitle = W.L["Your trips"]
	out.tripsCount = #list > 0 and W.Plural(#list, "%d trip", "%d trips") or nil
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
	tripsInto(out)
	if simple then
		out.habits, out.medals, out.medalsTitle, out.medalsCount, out.shelf, out.recap = nil, nil, nil, nil, nil, nil
	else
		habitsInto(out, raw)
		medalsInto(out)
		local recap = visit.year and (out.recap or {}) or nil
		if recap then recap.year, recap.month = visit.year, visit.month end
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
-- the room above a part, above a section, and a milestone's own
local ROOM = { part = 16, section = 24, cell = 48, cellGap = 6, cols = 4, wideCols = 3, cue = 22, card = 12, round = 4 }
local page = {} -- what it is made of

-- A round medal: a tile under its white glyph, or a picture of its own (a rider's level, a driver's title). Not earned: dim.
-- medal:SetMedal(tile, glyph or nil, earned); a picture that is no icon: medal.paint(texture) puts it there instead.
local LIT = { 1, 1, 1 } -- on a medal's own colour: white in every theme (the theme's own words are dark in a light one)
local function dress(f)
	-- (the grey tile of a milestone not earned yet is near black: in a light theme a quiet disc stands for it)
	local pale = f.locked and T.IsLight()
	f.tile:SetShown(not pale)
	f.disc:SetShown(pale and true or false)
	f.glyph:SetVertexColor(T.RGB(pale and "quiet" or LIT, f.locked and not pale and 0.6 or 1))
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
	h.column = c
	local spot = CreateFrame("Frame", nil, c.body)
	spot:SetHeight(HERO.ring)
	c:Add(spot)
	h.spot = spot
	h.portal = W.FX.Portal(spot, HERO.ring, { ring = true })
	if h.portal then
		h.portal:SetPoint("CENTER", spot, "CENTER")
		h.portal:Set({ open = 0 }) -- (it opens as the page does)
	end
	-- the number, one size smaller in a language that writes it longer than the page is wide ("6 Std. 40 Min.")
	h.sizes = { T.Text(c.body, "hero", "white", "CENTER", "bold"), T.Text(c.body, "display", "white", "CENTER", "bold") }
	for _, big in ipairs(h.sizes) do c:Add(big, { gap = "gap.big" }) end
	h.big = h.sizes[1]
	h.label = c:Add(T.Text(c.body, "body", "white", "CENTER", "medium"), { gap = "gap.small" })
	h.line = c:Add(T.Text(c.body, "sub", "quiet", "CENTER", "regular"), { gap = "gap.small" })
	h:EnableMouse(true)
	T.Tip(h, function() return page.data and page.data.savedTitle end, function() return page.data and page.data.savedTip end)
	return h
end
local function paintHero(h, d, fresh)
	if T.Changed(h, d, HERO_FIELDS) then
		h.label:SetText(d.savedTitle)
		h.line:SetText(d.savedLine)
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
		b.tex:SetTexture(W.BALLER_BADGE_TEX)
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

-- The habits: a picture and a few words each, on one line where they fit
local HABIT_LOOK = { driver = { "heart", "magenta" }, streak = { "star", "glow" }, spent = { "coin", "gold" } }
local HABIT_FIELDS = { "text", "tipTitle", "tip" }
local function buildHabits(c)
	local tags = {}
	for i, habit in ipairs(HABITS) do
		local look = HABIT_LOOK[habit.id]
		local tag = T.Tag(c.body, "", { size = "caption", fill = { 0, 0, 0, 0 }, icon = look[1], iconColour = look[2], iconSize = 13, h = 20, pad = 2 })
		tag:EnableMouse(true)
		T.Tip(tag, function(self) return self.wuberShown and self.wuberShown.tipTitle end, function(self) return self.wuberShown.tip end)
		tag.habit, tags[i] = habit.id, tag
	end
	return tags
end
local function paintHabits(tags, list)
	for _, tag in ipairs(tags) do
		local mine
		for _, it in ipairs(list or {}) do if it.id == tag.habit then mine = it end end
		tag:SetShown(mine ~= nil)
		if mine and T.Changed(tag, mine, HABIT_FIELDS) then tag:SetTag(mine.text) end
	end
end

-- A milestone: its medal and its name, on two lines where it must
local MEDAL_FIELDS = { "title", "earned", "tile", "icon", "tip" }
local function buildCell(parent)
	local cell = CreateFrame("Frame", nil, parent)
	cell.medal = Mod.Medal(cell, ROOM.cell)
	cell.medal:SetPoint("TOP", cell, "TOP", 0, 0)
	cell.name = T.Text(cell, "caption", "white", "CENTER", "medium")
	cell.name:SetPoint("TOP", cell.medal, "BOTTOM", 0, -ROOM.cellGap)
	function cell.Fit(self, width)
		self:SetSize(width, ROOM.cell + ROOM.cellGap + T.FitPart(self.name, width))
		return self:GetHeight()
	end
	function cell.flowNeed() return ROOM.cell end
	function cell.flowMin(self) return math.max(ROOM.cell, (select(2, FlowMod.Need(self.name)))) end -- (its longest word)
	cell:EnableMouse(true)
	T.Tip(cell, function(self) return self.wuberShown.title end, function(self) return self.wuberShown.tip() end)
	return cell
end
local function paintMedals(cells, list)
	local first, seen = page.seen == nil, page.seen or {}
	page.seen = seen
	for i, cell in ipairs(cells) do
		local it = list and list[i]
		cell.m = it
		cell:SetShown(it ~= nil)
		if it and T.Changed(cell, it, MEDAL_FIELDS) then
			cell.medal:SetMedal(it.tile, it.icon, it.earned)
			cell.name:SetText(it.title)
			cell.name:SetTextColor(T.RGB(it.earned and "white" or "quiet"))
		end
		-- one burst for a medal earned since the player last looked
		if it and it.earned and not seen[it.id] then
			seen[it.id] = true
			if not first and T.MayMove(cell) ~= "off" then
				A.Pop(cell.medal, 0.4)
				W.FX.Play("milestone", cell.medal, { size = 72 })
			end
		end
	end
end

local TRIP_FIELDS = { "title", "sub", "icon", "price", "stars", "tip", "tipTitle" }
local function buildList(parent)
	return T.List(parent, {
		scroll = false, gap = "gap.small", fields = TRIP_FIELDS,
		build = function(host)
			local row = T.ItemRow(host, { left = "icon", right = { "stars", "price" } })
			T.Tip(row, function(self) return self.wuberShown and self.wuberShown.tipTitle end, function(self) return self.wuberShown.tip() end)
			return row
		end,
		paint = function(row, it)
			row:Set(it)
			row.trip, row.price = it, row.controls[2].frame
		end,
		empty = function(host)
			page.none = T.Text(host, "sub", "quiet", "CENTER", "regular")
			page.none:SetText(page.data.empty or "")
			return page.none
		end,
	})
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

-- Until UI.Rider.Wrapped and UI.Weekly bring these three blocks themselves, their old builders stand in for them here. A file
-- that brings its block drops its builder (Card, Chip, Button), and its part of this goes.
local function recapBlocks()
	local WR, WK = W.Mod("UI.Rider.Wrapped"), W.Mod("UI.Weekly")
	if WR.Card then
		UI.Block("trips", "wrapped_card", {
			Data = function(d) return d.recap end,
			Build = function(parent) tr.wrapCard = WR.Card(parent) return tr.wrapCard end,
			Paint = function(card, recap) card:SetMonth(recap.year, recap.month) end,
		})
	end
	if WR.Chip then
		UI.Block("trips", "wrapped_chip", {
			Data = function(d) return not d.simple and not d.recap and #WR.Months() > 0 and d or nil end,
			Build = function(parent) tr.wrapChip = WR.Chip(parent) return tr.wrapChip end,
			Paint = function() end,
		})
	end
	if WK.Button then
		UI.Block("trips", "weekly", {
			Data = function(d) return d end,
			Build = function(parent) tr.week = WK.Button(parent, WIN_W - 2 * T.Look("pad.page")) return tr.week end,
			Paint = function() end,
		})
	end
end

-- What stands where. Narrow: all of it in one column; wide: the milestones and the recaps in the side pane's.
local function arrange(wide)
	local p, main, side = page, page.main, page.side
	local function row(c, gap, parts, opts) c:Add(c:Row(parts, opts), { gap = gap }) end
	main:Clear()
	main:Add(p.hero)
	main:Add(p.level, { gap = ROOM.section })
	row(main, ROOM.part, p.tags, { align = "CENTER", breaks = true, gap = ROOM.part })
	if side then side:Clear() end
	if wide then side:Foot(p.card) else main:Add(p.card, { gap = ROOM.part }) end
	main:Add(p.rain, { gap = ROOM.part })
	local c = wide and side or main
	row(c, ROOM.section, { p.mTitle, p.mCount, p.shelf }, { fill = p.mCount })
	c:Add(c:Grid(p.cells, { cols = wide and ROOM.wideCols or ROOM.cols, gap = wide and ROOM.part or "gap.usual" }), { gap = "gap.big" })
	c:Add(p.weekly, { gap = ROOM.part })
	row(main, ROOM.section, { p.tTitle, p.tCount }, { fill = p.tCount })
	main:Add(p.list, { gap = "gap.big" })
end

-- The portal sleeps while it is scrolled away.
local function rouse()
	local portal, seen = page.hero.portal, page.main:InView(page.hero.spot)
	if not portal or seen == page.awake then return end
	page.awake = seen
	if seen then portal:Play() else portal:Stop() end
end

-- While more lies below, a strip under the page says so ("Scroll for your trips" as long as those are what lies below).
local function onScroll(top, max)
	local p = page
	local more = max - top > T.Look("pad.page") -- (the last of it is only the page's own room at its foot)
	if p.more ~= more then
		p.more = more
		p.cue:SetShown(more)
		p.strip:SetShown(more)
		if p.sideStrip then p.sideStrip:SetShown(more) end
		tr.view:SetPoint("BOTTOMRIGHT", tr.clip, "BOTTOMRIGHT", 0, more and ROOM.cue or 0)
	end
	if more and p.data then p.cue:SetText((p.main:InView(p.tTitle) or p.main:InView(p.list)) and p.data.cueMore or p.data.cueTrips) end
	rouse()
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
	paintMedals(p.cells, d.medals)
	for _, block in ipairs(p.blocks) do paintBlock(block) end
	p.tTitle:SetText(d.tripsTitle)
	p.tCount:SetText(d.tripsCount or "")
	p.list:Set(d.trips)
	if p.none then p.none:SetText(d.empty or "") end
	for i = 1, math.max(#d.trips, #tr.rows) do tr.rows[i] = d.trips[i] and p.list:Row(d.trips[i].id) or nil end
	p.main:Layout()
	if tr.wide then p.side:Layout() end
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

-- A column that scrolls. Its soft edges stand over the medals (11 up) and under the Wrapped story, which opens 30 over the tab.
local function scrolling(parent, opts)
	local c = T.Column(parent, opts)
	c.scroll.edgeFade.lift = 16
	return c
end

-- The strip at a pane's foot, where the cue stands: it goes on from the page's soft lower edge, in the same shade (T.EdgeFade
-- on glass), and under the milestones' card too
local function shade(strip)
	local r, g, b = T.RGB(T.Look("text.shade"))
	strip:SetColorTexture(r, g, b, T.GlassWindow() and 0.5 or 0)
end
local function footStrip(pane)
	local strip = pane:CreateTexture(nil, "BACKGROUND")
	strip:SetPoint("BOTTOMLEFT", pane, "BOTTOMLEFT", 0, 0)
	strip:SetPoint("TOPRIGHT", pane, "BOTTOMRIGHT", 0, ROOM.cue)
	T.OnTheme(strip, shade)
	shade(strip)
	strip:Hide()
	return strip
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
	local p, main = page, scrolling(tr.view, { scroll = true })
	p.main = main
	p.hero = buildHero(main.body)
	p.level = buildLevel(main.body, p.hero.spot)
	p.tags = buildHabits(main)
	-- (in the corner beside the round portal)
	p.chip = buildBlock(p.hero.spot, "wrapped_chip")
	p.chip:SetPoint("TOPRIGHT", p.hero.spot, "TOPRIGHT", 0, 0)
	p.rain = T.ItemRow(main.body, { left = "icon" })
	p.card, p.weekly = buildBlock(main.body, "wrapped_card"), buildBlock(main.body, "weekly")
	p.blocks = { p.chip, p.card, p.weekly }
	p.mTitle, p.mCount = T.Text(main.body, "heading", "white", "LEFT", "bold"), T.Text(main.body, "sub", "quiet", "RIGHT", "regular")
	p.shelf = T.RoundButton(main.body, "trophy", 28, "card")
	p.cells = {}
	for i = 1, #W.MILESTONES do p.cells[i] = buildCell(main.body) end
	p.tTitle, p.tCount = T.Text(main.body, "heading", "white", "LEFT", "bold"), T.Text(main.body, "sub", "quiet", "RIGHT", "regular")
	p.list = buildList(main.body)
	p.cue = T.Text(tr.clip, "caption", "quiet", "CENTER", "medium")
	p.cue:SetPoint("BOTTOM", tr.clip, "BOTTOM", 0, 6)
	p.cue:Hide()
	p.strip = footStrip(tr.clip)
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

-- the side pane's column, made on the first unfold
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
	page.side = scrolling(under, { scroll = true, foot = true, pad = "pad.card" })
	tr.sideColumn, page.sideStrip = page.side, footStrip(clip)
	page.sideStrip:SetShown(page.more == true) -- (made while the page already scrolls)
end

function Mod.foldLayout(unfolded)
	if not tr.side then return end
	tr.wide = unfolded and true or false
	arrange(tr.wide)
	UI.UpdateTrips()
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
