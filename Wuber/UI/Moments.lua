-- Module: UI.Moments
-- Purpose: Ride toasts and minimap flash on RIDE (on arrival with a fare due it asks UI.OpenForPay,
--   from UI.Rider.Pay, to open the app on the pay screen), the milestone / level-up pop card (UI.Celebrate,
--   UI.ShowNextPop), favourite/watch online toasts, the note that another addon accepts summons by itself (AS).
-- API: UI.MilestoneIcon, UI.MilestoneTile, UI.MilestoneInfo, UI.ShowNextPop, UI.Celebrate, UI.RaincheckOffer, UI.RaincheckDate, UI.RankCard, UI.FirstFareCard, UI.PioneerClaimCard
-- Internals: onRide, buildOffer, buildOfferCard, wireOffer, rankHeld, wireRank, buildRankCard
-- Uses: UI.Kit, UI.Rider.Ride
-- Later: UI.Share, UI.WhatsNew (PlaceBeside), UI.Tips (NoteTabAsked)
-- Events: listens login, RIDE, MILESTONE, FAV_ONLINE, WATCH_HIT, RAINCHECK, DRIVE_RANK, DRIVE_PAID, DRIVE, On PLAYER_REGEN_DISABLED, On PLAYER_REGEN_ENABLED; fires (none);
--   gives Mod.popCount()
--   (the accessor UI.Window reads pops through), Mod.WhyMilestone() (/wuber why: a held card's reason)
-- Standalone: no
-- Test: tests/ui/moments_test.lua
-- From: UI.lua 4122-4353 (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("UI.Moments", { "UI.Kit", "UI.Rider.Ride" })
local KitMod = W.Mod("UI.Kit")
local RideMod = W.Mod("UI.Rider.Ride")
local ENDED = KitMod.ENDED
local N = KitMod.N
local RIDE_RANK = KitMod.RIDE_RANK
local S = KitMod.S
local call = KitMod.call
local driverView = KitMod.driverView
local inCombat = KitMod.inCombat
local money = KitMod.money
local now = KitMod.now
local rideActive = KitMod.rideActive
local rideView = KitMod.rideView
local function setShown(f, on) if on then f:Show() else f:Hide() end end
local safeScript = KitMod.safeScript
local ui = KitMod.ui
local invitePending = RideMod.invitePending
local T = W.Theme
local A = T.Animate
local Try = T.Try
local UI = W.UI

---------------------------------------------------------------------------
-- Ride toasts and the minimap flash
---------------------------------------------------------------------------

-- (2.7.0) a gifted ride (Net.Rides): the paid flash (FX.Moments) and one line saying who gave it
local function giver(r) return W.ShowName(r.driver or "", "driver") end
W.Listen("GIFTED", function(r)
	-- (2.8.2) a guild ride on the house: said as that, not as a gift
	if type(r) == "table" and r.guildRide then UI.Toast(W.Lf("%s's guild ride: on the house", giver(r)), "paid") return end
	UI.Toast(W.Lf("%s gifted you this ride!", giver(r)), "paid")
end)
W.Listen("GIFT_NOPAY", function(r) UI.Toast(W.Lf("No need to pay: %s gifted this ride", giver(r)), "warn") end)

local function onRide()
	local rv = rideView()
	if not rv then return end
	-- the flight cost is quoted while the rider is still where they booked from
	if rideActive(rv) and rv.rank <= RIDE_RANK.ingroup then UI.FlightQuote(rv) end
	if rv.state == "done" then UI.CountFlightSaved(rv) end
	-- (2.9.6) somebody else's group invite keeps the driver's out: said once for each of them
	local other = rideActive(rv) and RideMod.otherInvite(rv)
	if other and rv.raw.otherTold ~= other then
		rv.raw.otherTold = other
		local head, line = RideMod.otherInviteWords(rv, other)
		UI.Toast(head .. ". " .. line, "warn")
	end
	-- (2.9.6) and another group of their own does too
	local grouped = rideActive(rv) and RideMod.otherGroupLine(rv)
	if grouped and not rv.raw.groupLineTold then UI.Toast(grouped, "warn") end
	rv.raw.groupLineTold = grouped and true or nil
	local seen = ui.toasted[rv.id]
	local mark = rv.state .. (rv.portalUp and "+portal" or "")
	if seen == mark then return end
	ui.toasted[rv.id] = mark
	ui.peek = nil -- the ride moved on: back to its screen
	local who, dest, price = rv.short, rv.dest, money(rv.price)
	if rv.portalUp then
		UI.Toast(W.Lf("Accept the summon to %s!", W.PlaceLabel(dest)), "summon")
	elseif rv.state == "accepted" then
		UI.Toast(W.Lf("%s accepted - %s to %s", who, price, W.PlaceLabel(dest)), "accepted")
	elseif rv.state == "invited" then
		if rv.raw and W.Plain(rv.raw.autoAccepted) == true then
			UI.Toast(W.Lf("Joining %s's group", who), "info")
		elseif not RideMod.otherInvite(rv, true) and not W.InGroup() then
			UI.Toast(W.Lf("%s invited you. Accept the invite.", who), "info")
		end
	elseif rv.state == "arrived" then
		UI.Toast(W.Lf("You've arrived in %s", W.PlaceLabel(dest)), "arrived")
		-- something still due: the app opens on the pay screen (UI.Rider.Pay; once per ride, not in combat)
		if UI.OpenForPay then UI.OpenForPay("arrived") end
	elseif rv.state == "paying" then
		-- the same amount the pay card and strip ask for: what is left, plus the chosen tip
		local due = UI.PayTotal and UI.PayTotal(rv)
		UI.Toast(W.Lf("Trade %s %s", rv.payto or who, due and due > 0 and money(due) or price), "info")
	elseif rv.state == "declined" then
		UI.Toast(W.Lf("%s can't take this ride", who), "warn")
	elseif rv.state == "timeout" then
		UI.Toast(W.Lf("No answer from %s", who), "warn")
	elseif rv.state == "failed" then
		UI.Toast(W.L["The ride didn't work out"], "error")
	end
	UI.FlashMinimap(rv.portalUp and not (ui.win and ui.win:IsShown()))
end


-- (2.9.5) Another addon that accepts summons by itself. Wuber never does that, so a rider who switched "Auto-accept my driver's
-- invite" off to check the fare is still taken along by it. While that addon's own switch is really on, one calm note says so and
-- where to switch it off: once a ride is booked (or, if that comes first, when the summon is up), after the ride's own notes, once
-- per addon (W.db.summonTold: the character it was said to; said again only after that character has seen its switch off).
-- Read only: nothing of theirs is ever changed.
local AS = { WAIT = 5, SEEN = 4, TRIES = 90, LOGIN = 10, loginAt = nil, on = false }
-- (a plain pcall: another addon's error is not written down as ours)
function AS.ask(fn, ...)
	if type(fn) ~= "function" then return nil end
	local fine, v = pcall(fn, ...)
	if fine then return W.Plain(v) end
	return nil
end
function AS.loaded(name)
	return AS.ask((type(C_AddOns) == "table" and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded, name) == true
end
-- isOn() -> true, false (its switch is off) or nil (not here, or not to be told)
AS.list = {
	-- (accepts at once out of a fight, else when it ends; it stands down while the game's gamepad screens are on)
	{ id = "naowh", name = "Naowh Forever", path = "/naowh > Dungeons & Groups > Group Tools > Accept Summons", isOn = function()
		if not AS.loaded("NaowhForever_QoL") then return nil end
		local ns = rawget(_G, "NaowhForever")
		local q = type(ns) == "table" and ns.QoLSettings
		local get = type(q) == "table" and q.Get
		local all, sw = AS.ask(get, "enabled"), AS.ask(get, "acceptSummons")
		if all == false or sw == false then return false end
		if all ~= true or sw ~= true or AS.ask(ns.GamepadStandDown) == true then return nil end
		return true
	end },
	-- (accepts 10 seconds after the summon came; its saved table holds the switch as it was at login)
	{ id = "leatrix", name = "Leatrix Plus", path = "/ltp > Automation > Accept summon", isOn = function()
		if not AS.loaded("Leatrix_Plus") then return nil end
		local d = rawget(_G, "LeaPlusDB")
		local v = type(d) == "table" and W.Plain(d.AutoAcceptSummon) or nil
		if v == "On" then return true elseif v == "Off" then return false end
		return nil
	end },
}
-- the first addon the rider has not been told about, or nil
function AS.next()
	local db = W.db
	if type(db) ~= "table" or db.autoAccept ~= false then return nil end
	local told = type(db.summonTold) == "table" and db.summonTold or {}
	for _, a in ipairs(AS.list) do
		local on = AS.ask(a.isOn)
		-- (not when the addon is only missing on this character, nor for another character: Naowh Forever keeps a profile for each)
		if on == false and told[a.id] == W.Me() then told[a.id] = nil end
		if on == true and not told[a.id] then return a end
	end
	return nil
end
-- a ride is booked and the rider has not travelled yet
function AS.due()
	local rv = rideView()
	return rv ~= nil and rideActive(rv) and rv.rank >= RIDE_RANK.accepted and rv.rank < RIDE_RANK.arrived
		and not (rv.raw and rv.raw.summonAccepted)
end
function AS.told(a)
	if type(W.db.summonTold) ~= "table" then W.db.summonTold = {} end
	W.db.summonTold[a.id] = W.Me()
end
function AS.step(left)
	local a = left > 0 and AS.due() and AS.next() or nil
	if not a then AS.on = false return end
	-- (never over the ride's own notes, nor where nobody can see it)
	local t
	if not UI.ToastShowing() and not UI.NpcWindowUp() and UI.MayOpen("toastnow") then
		t = UI.Toast(W.Lf("%s accepts summons for you. To check the fare first, switch that off: %s", a.name, a.path), "autosummon",
			function() AS.told(a) UI.Toggle(true) end)
	end
	if type(t) ~= "table" then W.After(1, function() AS.step(left - 1) end) return end
	t.tip = W.L["Click to open Wuber."]
	local text = t.message
	-- told only when it stayed up long enough to read (a ride note may take its place)
	W.After(AS.SEEN, function()
		if t.message == text and W.Plain(Try(t, "IsShown")) == true then AS.told(a) end
		AS.step(left - AS.SEEN)
	end)
end
W.OnLogin(function() AS.loginAt = now() end)
W.Listen("RIDE", function()
	if AS.on or not AS.loginAt or now() - AS.loginAt < AS.LOGIN then return end
	if not (AS.due() and AS.next()) then return end
	AS.on = true
	W.After(AS.WAIT, function() AS.step(AS.TRIES) end)
end)

---------------------------------------------------------------------------
-- Moments: the milestone / level-up pop card (one at a time, never in combat or during a
-- ride), favourite and watch toasts. FX.lua plays the ride's own screen effects.
---------------------------------------------------------------------------

-- (2.6.0, the flat phone look) a milestone is a round tile in its family's colour (Media/ms_tile_<family>;
-- ms_tile_lock, grey, until it is earned) under ONE white glyph the tile's size (Media/ms_<glyph>: the icon
-- W.MILESTONES gives it); a rider level is its own metal medal (Media/tier_bronze, _silver, _gold), drawn whole.
local MS_FAMILY = {
	first = "ride", rides5 = "ride", rides10 = "ride", rides25 = "ride", rides50 = "ride", rides100 = "ride",
	explorer = "place", globetrotter = "place", worldwalker = "place", hoursaver = "time", daysaver = "time",
	loyal = "extra", weekend = "extra", nightowl = "night",
	-- (2.6.0) streaks and the Clicker medals are extras; the first city, town and dungeon are places
	streak3 = "extra", streak7 = "extra", click1 = "extra", click10 = "extra", click50 = "extra",
	city = "place", town = "place", dungeon = "place",
	-- (2.9.1) WUBER HOUR badges
	wuberhour_driver = "time", wuberhour_rider = "extra",
}
local TIER_MEDAL = { "tier_bronze", "tier_silver", "tier_gold" }
local MEDIA_OK = {
	ride = true, star = true, pin = true, clock = true, heart = true, summon = true, check = true,
	trophy = true, coin = true, bell = true, circle = true, radar = true,
	ms_car = true, ms_pin = true, ms_heart = true, ms_moon = true, ms_hourglass = true, ms_clock = true,
	ms_calendar = true, ms_5 = true, ms_10 = true, ms_25 = true, ms_50 = true, ms_100 = true,
	ms_flame = true, ms_portal = true, -- (2.6.0) the streaks, the Clicker medals
	ms_wuberhour_drive = true, ms_wuberhour_ride = true, -- (2.9.1) WUBER HOUR badges
}

-- The Media glyph for a milestone id (a level: its whole medal).
function UI.MilestoneIcon(id, m)
	id = S(id) or ""
	local level = tonumber(id:match("^tier(%d)$"))
	if level then return TIER_MEDAL[level] or "trophy" end
	if type(m) ~= "table" then m = UI.MilestoneInfo(id) end
	local icon = type(m) == "table" and S(m.icon)
	if icon and MEDIA_OK[icon] then return icon end
	return "star"
end

-- The round tile under a milestone's glyph: its family's colour once earned, grey before; nil for a level
-- (its medal is the whole picture).
function UI.MilestoneTile(id, earned)
	id = S(id) or ""
	if id:match("^tier%d") then return nil end
	if not earned then return "ms_tile_lock" end
	return "ms_tile_" .. (MS_FAMILY[id] or "ride")
end

function UI.MilestoneInfo(id)
	if type(W.MilestoneInfo) == "function" then
		local m = call(W.MilestoneInfo, id)
		if type(m) == "table" then return m end
	end
	if type(W.MILESTONES) == "table" then
		for _, m in ipairs(W.MILESTONES) do
			if type(m) == "table" and m.id == id then return m end
		end
	end
	return nil
end

local pops, popFrame = {}, nil

local function buildPop()
	local f = CreateFrame("Button", nil, UIParent)
	f:SetSize(310, 112)
	-- TOOLTIP: the Skip the bird card can ride that high over another card, and must not take this card's tap
	f:SetFrameStrata("TOOLTIP")
	f:SetFrameLevel(900) -- and high in it, so a card that rises later (the bird card) stays under
	f:SetPoint("TOP", UIParent, "TOP", 0, -84)
	f.under = CreateFrame("Frame", nil, f)
	f.under:SetAllPoints(f)
	f.under:SetFrameLevel(math.max(0, f:GetFrameLevel() - 1))
	f.glow = T.OuterGlow(f.under, "gold", 0.55, 18)
	f.card = T.Card(f, 310, 112, { colour = { 0.09, 0.08, 0.17, 0.98 }, radius = 20, border = "goldDeep", solid = true })
	f.card:SetAllPoints(f)
	local host = f.card -- everything sits on the card (a child frame draws over its parent)
	f.disc = CreateFrame("Frame", nil, host)
	f.disc:SetSize(68, 68)
	f.disc:SetPoint("LEFT", f, "LEFT", 18, 0)
	f.halo = T.Tex(f.disc, "glow", "BACKGROUND")
	f.halo:SetSize(130, 130)
	f.halo:SetPoint("CENTER", f.disc, "CENTER")
	f.halo:SetVertexColor(T.RGB("gold", 0.45))
	-- (2.6.0, the flat phone look) the milestone's round tile, or a level's whole medal, and one white glyph
	-- the tile's size (UI.MilestoneTile, UI.MilestoneIcon); no ring
	f.tile = T.Icon(f.disc, "ms_tile_ride", 64, "white", "ARTWORK")
	f.tile:SetPoint("CENTER", f.disc, "CENTER")
	f.icon = T.Icon(f.disc, "ms_car", 64, "white", "OVERLAY")
	f.icon:SetPoint("CENTER", f.disc, "CENTER")
	f.kicker = T.Text(host, "caption", "muted", "LEFT", "bold")
	f.kicker:SetPoint("TOPLEFT", f, "TOPLEFT", 100, -20)
	f.title = T.Text(host, "heading", "white", "LEFT", "bold")
	f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 100, -36)
	f.title:SetWidth(196)
	f.sub = T.Text(host, "sub", "muted", "LEFT", "regular")
	f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -5)
	f.sub:SetWidth(196)
	Try(f.sub, "SetWordWrap", true)
	Try(f.sub, "SetMaxLines", 2)
	f:RegisterForClicks("LeftButtonUp")
	safeScript(f, "OnClick", function(self)
		self.token = (self.token or 0) + 1
		A.FadeOut(self, 0.15, function() W.After(0.3, UI.ShowNextPop) end)
		UI.Toggle(true)
		-- Settings would stay up over the Trips tab: put it away first (as UI.Show does)
		if ui.settingsOpen and UI.CloseSettings then UI.CloseSettings(true) end
		UI.SelectTab("Trips")
		-- the tap asked for Trips: the first-open login tip must not move the phone to Home
		local tips = W.Mod("UI.Tips")
		if type(tips) == "table" and type(tips.NoteTabAsked) == "function" then tips.NoteTabAsked() end
	end)
	T.Tip(f, W.L["Nice one!"], W.L["Click to see your trips and milestones."])
	f:Hide()
	return f
end

-- why the next card waits ("combat", "ride": a ride not ended), or nil when it may show
local function heldFor(what)
	if inCombat() then return "combat" end
	local rv = rideView()
	if rv and not ENDED[rv.state] then return "ride" end
	-- the one shared answer (UI.MayOpen): a cinematic, the login delay, the world map, another card up
	local okNow, why = UI.MayOpen(what)
	if not okNow then return why or "other" end
	return nil
end
local function popHeld() return heldFor("milestone") end
local function popAllowed() return popHeld() == nil end

function UI.ShowNextPop()
	if popFrame and popFrame:IsShown() then return end
	if #pops == 0 then return end
	if not popAllowed() then
		if not ui.popWait then
			ui.popWait = true
			W.After(1, function()
				ui.popWait = false
				UI.ShowNextPop()
			end)
		end
		return
	end
	local p = table.remove(pops, 1)
	popFrame = popFrame or buildPop()
	local f = popFrame
	ui.pop = f
	-- another card at the top of the screen (What's new) must not sit over this one and take its tap
	f:Raise()
	f.kicker:SetText(p.kicker)
	f.title:SetText(p.title)
	f.sub:SetText(p.sub or "")
	local gold = type(W.VigGold) == "function" and W.VigGold(W.myKey or (type(W.Me) == "function" and W.Me())) == true
	local tileName = p.tile or "ms_tile_ride"
	T.SetIcon(f.tile, tileName)
	if gold and type(tileName) == "string" and tileName:sub(1, 8) == "ms_tile_"
		and W.FX and type(W.FX.FrameCoords) == "function" then
		f.tile:SetTexture(T.MEDIA .. "fx\\marks_gold")
		f.tile:SetTexCoord(W.FX.FrameCoords("marks_gold", 6))
	end
	if p.icon then
		T.SetIcon(f.icon, p.icon)
		setShown(f.icon, true)
	else
		f.icon:Hide()
	end
	f.data = p
	A.Pop(f, 0.45)
	A.Pop(f.disc, 0.5, 0.12)
	W.Sound(888) -- the level-up fanfare
	if T.FxLevel() ~= "off" and W.FX and type(W.FX.Play) == "function" then
		-- (2.6.5) the light round a ride milestone is gold for the founder as well as for a VIG
		local popGold = gold or (type(W.FX.RiderGold) == "function" and W.FX.RiderGold())
		local ok, err = pcall(W.FX.Play, popGold and "milestone_gold" or "milestone", f.disc, { size = 180 })
		if not ok then W.Error("FX milestone", err) end
	end
	local token = (f.token or 0) + 1
	f.token = token
	W.After(7, function()
		if f.token ~= token then return end
		A.FadeOut(f, 0.4, function() W.After(0.3, UI.ShowNextPop) end)
	end)
end

-- a cinematic closes the card on screen: not seen. It goes back to the front of the queue (its 7 seconds are void) and comes again
-- when UI.MayOpen says so.
W.Listen("MAYOPEN_CLOSED", function(reason)
	if reason ~= "cinematic" then return end
	local f = popFrame
	if f and f:IsShown() and type(f.data) == "table" then
		f.token = (f.token or 0) + 1
		table.insert(pops, 1, f.data)
		f:Hide()
		W.After(1, UI.ShowNextPop)
	end
end)

-- Celebrate(mainId, ids): the MILESTONE event. One card: a level-up wins, other new
-- milestones are mentioned on it.
function UI.Celebrate(mainId, ids)
	mainId = S(mainId)
	if not mainId then return end
	local m = UI.MilestoneInfo(mainId) or { name = mainId }
	local p = { icon = UI.MilestoneIcon(mainId, m), tile = UI.MilestoneTile(mainId, true) }
	if not p.tile then p.tile, p.icon = p.icon, nil end -- a level: its medal is the whole picture
	local level = tonumber(mainId:match("^tier(%d)$"))
	local others = 0
	if type(ids) == "table" then
		for _, id in ipairs(ids) do
			if id ~= mainId and not tostring(id):match("^tier") then others = others + 1 end
		end
	end
	if level then
		local name = type(W.TierName) == "function" and S(call(W.TierName, level)) or (T.TIER[level] and T.TIER[level].name) or W.L["New"]
		p.kicker = W.L["Level up"]
		p.title = W.Lf("You're a %s rider!", name)
		p.sub = W.Lf("Drivers now see you as a %s rider.", name)
		p.colour = T.TIER[level] and T.TIER[level].colour or "gold"
	else
		p.kicker = W.L["Milestone"]
		p.title = W.Lf("%s unlocked!", S(m.name) or mainId)
		p.sub = S(m.desc) or ""
	end
	if others > 0 then p.sub = p.sub .. " " .. W.Plural(others, "Plus %d more milestone.", "Plus %d more milestones.") end
	pops = { p } -- one pop slot: the newest wins
	UI.ShowNextPop()
	UI.Refresh()
end

W.Listen("MILESTONE", function(mainId, ids) UI.Celebrate(mainId, ids) end)

-- Favourites and watched places coming online (Net merges them and keeps the rate limits).
local function onlineToast(kind, driver, count)
	local d = driverView(driver)
	if not d then return end -- (a fight no longer drops it: UI.Toast holds a background toast until UI.MayOpen says yes)
	count = N(count) or 1
	local text
	if kind == "fav" then
		if count > 1 then
			text = W.Lf("%s favourites online · %s %s to %s", count, d.short, money(d.price), W.PlaceLabel(d.dest))
		else
			text = W.Lf("%s is online · %s to %s", d.short, money(d.price), W.PlaceLabel(d.dest))
		end
	else
		-- a pinned bounty's place is served now: say so; the bounty ends
		local bplace = ui.bountyPlace
		local B = W.Bounty
		local mine = type(B) == "table" and type(B.Mine) == "function" and call(B.Mine) or nil
		if type(mine) == "table" and S(mine.place) then bplace = mine.place end
		-- the bounty just ended as served (BOUNTY listener): its place still counts for 10 s
		local sv = ui.bountyServed
		if not bplace and sv and sv.at and now() - sv.at < 10 then bplace = sv.place end
		local same = bplace and type(W.SamePlace) == "function" and call(W.SamePlace, bplace, d.dest) == true
		if same then
			if ui.bountyServed and ui.bountyServed.at and now() - ui.bountyServed.at < 10 then return end
			text = W.Lf("%s now summons to %s · %s. Your bounty ended.", d.short, W.PlaceLabel(d.dest), money(d.price))
			ui.bountyServed = { place = bplace, at = now() }
		elseif count > 1 then
			text = W.Lf("%s drivers to %s are online · from %s", count, W.PlaceLabel(d.dest), money(d.price))
		else
			text = W.Lf("A driver to %s is online · %s %s", W.PlaceLabel(d.dest), d.short, money(d.price))
		end
	end
	local function open() UI.Show("confirm", d.key) end
	-- held back (a fight, a dungeon): said later only if the driver still drives
	local function still()
		local row = type(W.drivers) == "table" and W.drivers[d.key]
		local v = driverView(row)
		return v ~= nil and v.state == "open" and not row.told -- (a told row is hearsay: it announces nobody)
	end
	if kind == "fav" then
		-- (2.6.0) a favourite started driving: one quiet toast with a Ride button that opens the driver to book
		UI.Toast(text, "favonline", open, nil, { label = W.L["Ride"], tip = W.L["Click to see this driver and book a ride."], fn = open }, still)
		return
	end
	UI.Toast(text, kind, open, nil, nil, still)
end
-- The rider's bounty ended because a driver serves the place now (Net.Bounty: BOUNTY("mine", nil,
-- "served", driverName)): one toast, whichever of this and WATCH_HIT comes first.
W.Listen("BOUNTY", function(kind, b, why, who)
	if kind ~= "mine" then return end
	if not b and why == "served" then
		local place = ui.bountyPlace
		if place and not (ui.bountyServed and ui.bountyServed.at and now() - ui.bountyServed.at < 10) then
			UI.Toast(W.Lf("%s now summons to %s. Your bounty ended.", S(who) and W.ShowName(S(who), "driver") or W.L["A driver"], W.PlaceLabel(place)), "watch")
			ui.bountyServed = { place = place, at = now() }
		end
	end
	if type(b) == "table" and S(b.place) then ui.bountyPlace = S(b.place) end
	if not b then ui.bountyPlace = nil end
	UI.Refresh(true)
end)
-- A bounty pinned before a /reload: remember its place now, so the toast still knows it if Home is never opened.
W.OnLogin(function()
	local B = W.Bounty
	local m = type(B) == "table" and type(B.Mine) == "function" and call(B.Mine) or nil
	if type(m) == "table" and S(m.place) then ui.bountyPlace = S(m.place) end
end)
W.Listen("FAV_ONLINE", function(driver, count) onlineToast("fav", driver, count) end)
W.Listen("WATCH_HIT", function(driver, count) onlineToast("watch", driver, count) end)

---------------------------------------------------------------------------
-- A raincheck offered: "Anita offers a raincheck: one free summon, up to 50s, until
-- 25 Nov. Accept / No thanks". Active only once the driver's Wuber gets the Accept.
---------------------------------------------------------------------------

-- "25 Nov"
function UI.RaincheckDate(at)
	at = N(at)
	if not at or type(date) ~= "function" then return nil end
	local shownDate = W.Locale and W.Locale.ShortDate and W.Locale.ShortDate(at)
	if shownDate then return shownDate end
	local ok, text = pcall(date, "%d %b", at)
	if ok and type(text) == "string" then return (text:gsub("^0", "")) end
	return nil
end

local offerFrame, offerCard
-- (Design 2) the offer is a sheet: inside the phone (over the whole window, so it takes the window's scale)
-- while the app is open, and the same look as a card that stands alone at the top of the screen while the app is
-- closed. Title "Raincheck", the words, "Accept" as the main button, "No thanks" as a link.
local SHEET_H = 214
local function wireOffer(f)
	local body = f.body
	f.head = T.Text(body, "heading", "white", "LEFT", "bold")
	f.head:SetPoint("TOPLEFT", body, "TOPLEFT", 16, -4)
	f.head:SetPoint("TOPRIGHT", body, "TOPRIGHT", -16, -4)
	Try(f.head, "SetWordWrap", true)
	f.sub = T.Text(body, "sub", "muted", "LEFT", "regular")
	f.sub:SetPoint("TOPLEFT", f.head, "BOTTOMLEFT", 0, -6)
	f.sub:SetPoint("TOPRIGHT", f.head, "BOTTOMRIGHT", 0, -6)
	Try(f.sub, "SetWordWrap", true)
	Try(f.sub, "SetMaxLines", 3)
	local function answer(yes)
		local R = W.Raincheck
		local id = f.id
		if not id or type(R) ~= "table" then f:Close() return end
		-- (r47) read the driver's name first: Accept/Decline can raise RAINCHECK, which shows the next offer on this card
		local who = f.who
		local ok = call(yes and R.Accept or R.Decline, id)
		-- a refused Accept (three held, send failed) leaves the offer open to come back; a decline retires it
		if ok or not yes then
			ui.rcSeen = ui.rcSeen or {}
			ui.rcSeen[id] = true
		end
		-- (round 34) "Raincheck kept" waits for Net.Raincheck's RAINCHECK "kept" (the listener below)
		if yes and ok then
			ui.rcKept = ui.rcKept or {}
			ui.rcKept[id] = who or W.L["this crew"]
		elseif yes then
			UI.Toast(W.L["Couldn't answer right now"], "warn")
		end
		-- (r47) only close when the card still shows this offer, not a newly shown next one
		if f.id == id then f:Close() end
	end
	f.yes = f:MainButton(W.L["Accept"], function() answer(true) end,
		W.L["Your next summon from this crew costs nothing, up to the amount shown. Nothing is paid back in gold."])
	f.no = f:Link(W.L["No thanks"], function() answer(false) end, W.L["Turn it down. Nothing changes."])
	-- the home map's location pill steps aside while the sheet shows (HomeMap reads ui.rcOffer)
	safeScript(f, "OnShow", function()
		UI.Refresh(true)
		if not KitMod.inCombat() and UI.SyncSecure then W.Safe("secure", UI.SyncSecure) end
	end)
	safeScript(f, "OnHide", function()
		if f.HeadDown then f:HeadDown() end -- (r49, E1-07) the header's buttons come down with the sheet
		UI.Refresh(true)
		if not KitMod.inCombat() and UI.SyncSecure then W.Safe("secure", UI.SyncSecure) end
	end)
	f:Hide()
end

-- (E3b-09) the room under the raincheck sheet: the tab bar's height, or 0 while the bar is away (the live ride page)
local function sheetFoot()
	if type(UI.TabsHidden) == "function" and UI.TabsHidden() then return 0 end
	return UI.TABBAR_H or 56
end

-- (E3b-01) the holder is the whole screen from the window's top down to the tab bar (or the foot): the dim lies over
-- the page whole, the header zone too, so no page row is cut by the sheet's edge; the dim's header strip takes no
-- mouse (T.Sheet opts.head), so the header's buttons stay usable
local function placeOffer(f)
	local holder = f.holder
	if not (holder and ui.win) then return end
	f.foot = sheetFoot()
	holder:ClearAllPoints()
	holder:SetPoint("TOPLEFT", ui.win, "TOPLEFT", 0, 0)
	holder:SetPoint("BOTTOMRIGHT", ui.win, "BOTTOMRIGHT", 0, f.foot)
end

local function buildOffer()
	-- a holder above everything the window draws (home cards sit in a higher strata than the window itself)
	local holder = CreateFrame("Frame", nil, ui.win)
	-- (design 2) the sheet rests on the tab bar (or the foot while the bar is away) and the tabs stay free; a tab
	-- click closes the offer as its x would
	holder:SetFrameStrata("FULLSCREEN_DIALOG")
	holder:SetFrameLevel(400)
	local f = T.Sheet(holder, SHEET_H, W.L["Raincheck"], { head = UI.HEAD_H or 56 })
	f.host, f.holder = ui.win, holder
	placeOffer(f)
	local tab
	holder:SetScript("OnUpdate", function()
		if not f.open then tab = nil return end
		if f.foot ~= sheetFoot() then placeOffer(f) end
		if tab == nil then tab = ui.tab or false end
		if (ui.tab or false) ~= tab then tab = nil f:Close() end
	end)
	wireOffer(f)
	return f
end

local function buildOfferCard()
	local f = T.SheetCard(UIParent, 310, SHEET_H, W.L["Raincheck"])
	f:SetFrameStrata("FULLSCREEN_DIALOG")
	f:SetPoint("TOP", UIParent, "TOP", 0, -84)
	wireOffer(f)
	return f
end

-- Shows the newest raincheck offer the rider hasn't answered (W.Raincheck.Mine(), state "offered").
function UI.RaincheckOffer()
	local R = W.Raincheck
	if type(R) ~= "table" or type(R.Mine) ~= "function" then return nil end
	local list = call(R.Mine)
	if type(list) ~= "table" then return nil end
	ui.rcSeen = ui.rcSeen or {}
	for _, rc in ipairs(list) do
		local id = type(rc) == "table" and S(rc.id)
		if id and S(rc.state) == "offered" and not ui.rcSeen[id] then
			-- (may it open now?) a fight, a cinematic, the login delay, the world map or another card up: asked again every second
			if not UI.MayOpen("raincheck") then
				UI.WhenMayOpen("raincheck", UI.RaincheckOffer, { every = 1 })
				return nil
			end
			local win = ui.win
			local inApp = (win and win:IsShown()) and true or false
			if inApp and offerFrame and offerFrame.host ~= win then offerFrame = nil end
			local f
			if inApp then
				offerFrame = offerFrame or buildOffer()
				f = offerFrame
				if offerCard and offerCard:IsShown() then offerCard:Close(true) end
			else
				offerCard = offerCard or buildOfferCard()
				f = offerCard
				if offerFrame and offerFrame:IsShown() then offerFrame:Close(true) end
			end
			f.id = id
			local who = S(rc.driver) and W.ShowName(S(rc.driver), "driver") or S(rc.service) or W.L["Your driver"]
			f.who = who
			f.head:SetText(W.Lf("%s offers a raincheck", who))
			local cover, untilDay = N(rc.cover), UI.RaincheckDate(rc.expires)
			if cover and untilDay then f.sub:SetText(W.Lf("One summon at no charge, up to %s, until %s.", money(cover), untilDay))
			elseif cover then f.sub:SetText(W.Lf("One summon at no charge, up to %s.", money(cover)))
			elseif untilDay then f.sub:SetText(W.Lf("One summon at no charge, until %s.", untilDay))
			else f.sub:SetText(W.L["One summon at no charge."]) end
			ui.rcOffer = f
			if f.holder then placeOffer(f) end
			if not (f.open and f:IsShown()) then f:Open() end
			return f
		end
	end
	return nil
end

-- (round 34) an Accept the driver got: "kept"; one lost ("No player named"): "offer" again, the card comes back
W.Listen("RAINCHECK", function(op, id)
	local who = ui.rcKept and id and ui.rcKept[id]
	if who and (op == "kept" or op == "offer") then
		ui.rcKept[id] = nil
		if op == "kept" then
			UI.Toast(W.Lf("Raincheck kept: one summon at no charge from %s", who), "found")
		else
			if ui.rcSeen then ui.rcSeen[id] = nil end
			UI.Toast(W.L["Couldn't answer right now"], "warn")
		end
	end
	UI.RaincheckOffer()
end)

-- a /reload or a login inside the offer's 30 minutes: the saved offer comes back once (the event above fired before)
local offerLoginDone
W.On("PLAYER_ENTERING_WORLD", function()
	if offerLoginDone then return end
	offerLoginDone = true
	W.After(5, function() W.Safe("raincheckLogin", UI.RaincheckOffer) end)
end)

---------------------------------------------------------------------------
-- Driver ranks, part 3: the new-title card and guild brag pill
---------------------------------------------------------------------------

local RANK_SHEET_H = 176
local CLAIM_AT = 420
local CLAIM_SHEET_H = 160
local CLAIM_OPEN_H = 228
local rankCard, claimCard, lastRank

local function rankHeld()
	local why = heldFor("rank")
	if why then return why end
	if popFrame and popFrame:IsShown() then return "pop" end
	if (offerFrame and offerFrame:IsShown()) or (offerCard and offerCard:IsShown()) then return "offer" end
	if (rankCard and rankCard:IsShown()) or (claimCard and claimCard:IsShown()) then return "rank" end
	return nil
end

local function myShortName()
	local me = S(W.myName)
	if not me and type(W.UnitName) == "function" then me = S(call(W.UnitName, "player")) end
	if me and type(W.Short) == "function" then
		local short = S(call(W.Short, me))
		if short then return short end
	end
	return me or "Driver"
end

local function rankBragLine(f)
	if f.firstFare then
		local copper = N(f.firstFareCopper) or 0
		if copper <= 0 then return nil end
		local ch = W.Char()
		if type(ch) == "table" and ch.firstFareBrag then return nil end
		return "[Wuber] " .. myShortName() .. " just took their first Wuber fare (" .. money(copper) .. ")."
	end
	local rung = N(f.rung)
	local n = N(f.rankN)
	local title = S(f.rankTitle)
	if not rung or not n or not title then return nil end
	local ch = W.Char()
	local r = type(ch) == "table" and type(ch.rank) == "table" and ch.rank or nil
	local brag = r and N(r.bragRung) or 0
	if brag >= rung then return nil end
	local who = myShortName()
	-- a run of four digits is refused by the line checks (a phone-number look), so 1000 is written 1,000
	n = tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	if title == "Has The Knowledge" then
		return "[Wuber] " .. who .. " has summoned " .. n .. " riders and Has The Knowledge."
	end
	if title == "Been Busy, Mate?" then
		return "[Wuber] " .. who .. " has summoned " .. n .. " riders and Been Busy, Mate?"
	end
	if title == "2 Mins Away" then
		return "[Wuber] " .. who .. " has summoned " .. n .. " riders and is 2 Mins Away."
	end
	if title == "Free Mints" then
		return "[Wuber] " .. who .. " has summoned " .. n .. " riders and has Free Mints."
	end
	if title == "Knows a Shortcut" then
		return "[Wuber] " .. who .. " has summoned " .. n .. " riders and Knows a Shortcut."
	end
	if title == "Card Machine's Broken" then
		return "[Wuber] " .. who .. " has summoned " .. n .. " riders and the Card Machine's Broken."
	end
	if title == "High Mileage" then
		return "[Wuber] " .. who .. " has summoned " .. n .. " riders and reached High Mileage."
	end
	if title == "The Dispatcher" or title == "Lord of the Rift" then
		return "[Wuber] " .. who .. " has summoned " .. n .. " riders and is now " .. title .. "."
	end
	if title == "Literally Uber" then
		return "[Wuber] " .. who .. " has summoned " .. n .. " riders and is Literally Uber."
	end
	local art = title:match("^[AEIOUaeiou]") and "an " or "a "
	return "[Wuber] " .. who .. " has summoned " .. n .. " riders and is now " .. art .. title .. "."
end

local function wireRank(f)
	local body = f.body
	f.head = T.Text(body, "heading", "white", "LEFT", "bold")
	f.head:SetPoint("TOPLEFT", body, "TOPLEFT", 16, -4)
	f.head:SetPoint("TOPRIGHT", body, "TOPRIGHT", -16, -4)
	Try(f.head, "SetWordWrap", true)
	f.sub = T.Text(body, "sub", "muted", "LEFT", "regular")
	f.sub:SetPoint("TOPLEFT", f.head, "BOTTOMLEFT", 0, -6)
	f.sub:SetPoint("TOPRIGHT", f.head, "BOTTOMRIGHT", 0, -6)
	Try(f.sub, "SetWordWrap", true)
	Try(f.sub, "SetMaxLines", 2)
	-- the brag pill: the same dark pill every share pill is (T.Pill), never a colour of its own
	-- (124 at least; the kit's box grows it for longer words, as the share pills are)
	local p = T.Pill(body, W.L["Tell the guild"], "dark", 124, 30)
	p:SetPoint("TOPLEFT", f.sub, "BOTTOMLEFT", 0, -14)
	T.Tip(p, W.L["Tell the guild"], W.L["Posts one line in guild chat, on this click: your new title and your verified summons. Party or raid chat when you have no guild. Once for each title."])
	p:Hide()
	f.pill = p
	local Sh = UI.Share
	if type(Sh) == "table" and type(Sh.Register) == "function" then
		call(Sh.Register, p, function() return rankBragLine(f) end, {
			label = W.L["Tell the guild"],
			guild = true,
			onShared = function()
				if f.firstFare then
					local ch = W.Char()
					if type(ch) == "table" then ch.firstFareBrag = true end
				else
					local rung = N(f.rung)
					if rung then
						local ch = W.Char()
						if type(ch) == "table" then
							if type(ch.rank) ~= "table" then ch.rank = { n = 0, seen = {} } end
							ch.rank.bragRung = rung
						end
					end
				end
				p:Hide()
				f:Close()
			end,
		})
	end
	safeScript(f, "OnShow", function() UI.Refresh(true) end)
	safeScript(f, "OnHide", function()
		UI.Refresh(true)
		-- the window may be shut: its refresh would not put the share overlay away from the closed card
		if type(UI.SyncSecure) == "function" then call(UI.SyncSecure) end
		W.After(0.3, UI.RankCard)
	end)
	f:Hide()
end

local function buildRankCard()
	local f = T.SheetCard(UIParent, 310, RANK_SHEET_H, W.L["New title"])
	f:SetFrameStrata("FULLSCREEN_DIALOG")
	f:SetPoint("TOP", UIParent, "TOP", 0, -84)
	wireRank(f)
	return f
end

-- the New title card stands beside the phone like the What's new card: clear of Wuber's window, the floating big
-- button and the mini console (UI.WhatsNew's PlaceBeside); where there is no such room it keeps the top of the screen
local function placeRank(f, h)
	local NewsMod = W.Mod("UI.WhatsNew")
	local ok, placed = false, false
	if type(NewsMod) == "table" and type(NewsMod.PlaceBeside) == "function" then
		ok, placed = pcall(NewsMod.PlaceBeside, f, 310, h or RANK_SHEET_H, -84)
	end
	if not (ok and placed) then
		f:ClearAllPoints()
		f:SetPoint("TOP", UIParent, "TOP", 0, -84)
	end
end

-- while it shows: the phone or the big button moved under it, so it stands beside them again
local function watchRank(token)
	local f = (rankCard and rankCard:IsShown() and rankCard) or (claimCard and claimCard:IsShown() and claimCard) or nil
	if token ~= ui.rankWatch or not f then return end
	placeRank(f, f:GetHeight())
	if f == rankCard and type(UI.SyncSecure) == "function" then call(UI.SyncSecure) end
	W.After(1, function() watchRank(token) end)
end

-- Shows the waiting new-title card if a rung >= 2 hasn't been seen yet, or the first-fare card.
function UI.RankCard()
	local ch = W.Char()
	local r = type(ch) == "table" and type(ch.rank) == "table" and ch.rank or nil
	local rung = r and N(r.cardRung)
	if not rung or rung < 2 then return UI.FirstFareCard() end
	rung = math.floor(rung)
	local seen = N(r.cardSeen) or 0
	if seen >= rung then return UI.FirstFareCard() end
	if claimCard and claimCard:IsShown() then
		ch.pioneerClaimSeen = nil
		claimCard:Close(true)
	end
	if rankHeld() then
		if not ui.rankWait then
			ui.rankWait = true
			W.After(1, function()
				ui.rankWait = false
				UI.RankCard()
			end)
		end
		return nil
	end
	local n = N(r.n)
	local title
	if lastRank and lastRank.rung == rung then
		if not n or n < (lastRank.n or 0) then n = lastRank.n end
		title = S(lastRank.title)
	end
	if not title and type(W.RANKS) == "table" and type(W.RANKS[rung]) == "table" then
		title = S(W.RANKS[rung].title)
	end
	if not title and n and type(W.RankOf) == "function" then
		local _, t = call(W.RankOf, n)
		title = S(t)
	end
	if not n or n < 0 then
		n = (type(W.RANKS) == "table" and type(W.RANKS[rung]) == "table" and N(W.RANKS[rung].at)) or 0
	end
	n = math.floor(n)
	title = title or "New title" -- not through W.L here: an English id, drawn through W.L below
	rankCard = rankCard or buildRankCard()
	ui.rankCard = rankCard -- (UI.MayOpen reads it: nothing else opens over the title card)
	local f = rankCard
	f.firstFare = nil
	f.firstFareCopper = nil
	f.rung = rung
	f.prevSeen = N(r.cardSeen)
	f.rankN = n
	f.rankTitle = title
	f:SetTitle(W.L["New title"])
	-- (the rank title is an English id from W.RANKS, compared and posted in English: translated only where drawn)
	local topRank = rung >= (W.TOP_RANK_RUNG or 9)
	f.head:SetTextColor(T.RGB(topRank and "gold" or "white"))
	local FXm = W.FX
	local founder = type(W.IsCreator) == "function" and type(W.Me) == "function" and call(W.IsCreator, W.Me()) == true
	local emblemId = rung >= 6 and type(FXm) == "table" and type(FXm.TitleForRung) == "function" and FXm.TitleForRung(rung, founder) or nil
	if emblemId and not f.emblem and type(FXm.TitleEmblem) == "function" then
		f.emblem = FXm.TitleEmblem(f.body, 34, 34)
		if f.emblem then f.emblem:SetPoint("TOPRIGHT", f.body, "TOPRIGHT", -16, -4) end
	end
	if f.emblem then
		if emblemId then
			f.emblem:SetTitle(emblemId, not founder and type(W.VigGold) == "function" and type(W.Me) == "function" and call(W.VigGold, W.Me()) == true)
			f.head:SetPoint("TOPRIGHT", f.body, "TOPRIGHT", -58, -4)
		else
			f.emblem:Hide()
			f.head:SetPoint("TOPRIGHT", f.body, "TOPRIGHT", -16, -4)
		end
	end
	f.head:SetText(W.L[title])
	f.sub:SetText(W.Lf("%s verified summons", n))
	T.Tip(f.pill, W.L["Tell the guild"], W.L["Posts one line in guild chat, on this click: your new title and your verified summons. Party or raid chat when you have no guild. Once for each title."])
	r.cardSeen = rung
	local Sh = UI.Share
	if type(Sh) == "table" and type(Sh.Sync) == "function" then call(Sh.Sync) end
	placeRank(f)
	if not (f.open and f:IsShown()) then f:Open() end
	ui.rankWatch = (ui.rankWatch or 0) + 1
	local token = ui.rankWatch
	W.After(1, function() watchRank(token) end)
	if type(UI.SyncSecure) == "function" then call(UI.SyncSecure) end
	return f
end

-- Shows the waiting first-fare card once per character (never for a driver who already has a title),
-- or the Pioneer Driver claim card when nothing else is waiting.
function UI.FirstFareCard()
	local ch = W.Char()
	local ff = type(ch) == "table" and type(ch.firstFare) == "table" and ch.firstFare or nil
	if not ff or ch.firstFareSeen then return UI.PioneerClaimCard() end
	local DR = W.Drive
	local info = type(DR) == "table" and type(DR.RankInfo) == "function" and DR.RankInfo() or nil
	local rung = info and N(info.rung) or 1
	if rung >= 2 then
		ch.firstFareSeen = true
		return UI.PioneerClaimCard()
	end
	if rankHeld() then
		if not ui.rankWait then
			ui.rankWait = true
			W.After(1, function()
				ui.rankWait = false
				UI.RankCard()
			end)
		end
		return nil
	end
	local n = math.max(0, math.floor((info and N(info.n)) or 0))
	local title = (info and S(info.title)) or "Learner"
	local nextRung = type(W.RANKS) == "table" and W.RANKS[rung + 1] or nil
	local nextAt = (info and N(info.nextAt)) or (nextRung and N(nextRung.at)) or 10
	local nextTitle = (nextRung and S(nextRung.title)) or "Cabbie"
	local who = S(ff.who) and W.ShowName(S(ff.who), "rider") or "Rider"
	local copper = N(ff.copper) or 0
	rankCard = rankCard or buildRankCard()
	ui.rankCard = rankCard
	local f = rankCard
	f.firstFare = true
	f.firstFareCopper = copper
	f.rung = nil
	f.rankN = nil
	f.rankTitle = nil
	f:SetTitle(W.L["First fare!"])
	f.head:SetTextColor(T.RGB("white"))
	if f.emblem then
		f.emblem:Hide()
		f.head:SetPoint("TOPRIGHT", f.body, "TOPRIGHT", -16, -4)
	end
	f.head:SetText(W.Lf("%s from %s", money(copper), who))
	f.sub:SetText(W.Lf("%s \194\183 %s of %s to %s", W.L[title], n, math.floor(nextAt), W.L[nextTitle]))
	T.Tip(f.pill, W.L["Tell the guild"], W.L["Posts one line in guild chat, on this click: your first Wuber fare. Party or raid chat when you have no guild. Once per character."])
	ch.firstFareSeen = true
	local Sh = UI.Share
	if type(Sh) == "table" and type(Sh.Sync) == "function" then call(Sh.Sync) end
	placeRank(f)
	if not (f.open and f:IsShown()) then f:Open() end
	ui.rankWatch = (ui.rankWatch or 0) + 1
	local token = ui.rankWatch
	W.After(1, function() watchRank(token) end)
	if type(UI.SyncSecure) == "function" then call(UI.SyncSecure) end
	return f
end

local function buildClaimCard()
	local f = T.SheetCard(UIParent, 310, CLAIM_SHEET_H, W.L["Pioneer Driver"])
	f:SetFrameStrata("FULLSCREEN_DIALOG")
	f:SetPoint("TOP", UIParent, "TOP", 0, -84)
	local body = f.body
	f.head = T.Text(body, "heading", "white", "LEFT", "bold")
	f.head:SetPoint("TOPLEFT", body, "TOPLEFT", 16, -4)
	f.head:SetPoint("TOPRIGHT", body, "TOPRIGHT", -16, -4)
	Try(f.head, "SetWordWrap", true)
	f.sub = T.Text(body, "sub", "muted", "LEFT", "regular")
	f.sub:SetPoint("TOPLEFT", f.head, "BOTTOMLEFT", 0, -6)
	f.sub:SetPoint("TOPRIGHT", f.head, "BOTTOMRIGHT", 0, -6)
	Try(f.sub, "SetWordWrap", true)
	local p = T.Pill(body, W.L["Show my claim"], "dark", 140, 30)
	p:SetPoint("TOPLEFT", f.sub, "BOTTOMLEFT", 0, -14)
	safeScript(p, "OnClick", function()
		if f.showDetails then f:showDetails() end
	end)
	f.claimBtn = p
	f.who = T.Text(body, "sub", "white", "LEFT", "bold")
	f.who:SetPoint("TOPLEFT", body, "TOPLEFT", 16, -4)
	f.who:SetPoint("TOPRIGHT", body, "TOPRIGHT", -16, -4)
	f.who:Hide()
	f.ruleset = T.Text(body, "sub", "white", "LEFT", "regular")
	f.ruleset:SetPoint("TOPLEFT", f.who, "BOTTOMLEFT", 0, -4)
	f.ruleset:SetPoint("TOPRIGHT", f.who, "BOTTOMRIGHT", 0, -4)
	Try(f.ruleset, "SetWordWrap", true)
	f.ruleset:Hide()
	f.count = T.Text(body, "sub", "muted", "LEFT", "regular")
	f.count:SetPoint("TOPLEFT", f.ruleset, "BOTTOMLEFT", 0, -4)
	f.count:SetPoint("TOPRIGHT", f.ruleset, "BOTTOMRIGHT", 0, -4)
	f.count:Hide()
	f.when = T.Text(body, "sub", "muted", "LEFT", "regular")
	f.when:SetPoint("TOPLEFT", f.count, "BOTTOMLEFT", 0, -4)
	f.when:SetPoint("TOPRIGHT", f.count, "BOTTOMRIGHT", 0, -4)
	f.when:Hide()
	f.note = T.Text(body, "caption", "muted", "LEFT", "regular")
	f.note:SetPoint("TOPLEFT", f.when, "BOTTOMLEFT", 0, -8)
	f.note:SetPoint("TOPRIGHT", f.when, "BOTTOMRIGHT", 0, -8)
	Try(f.note, "SetWordWrap", true)
	f.note:Hide()
	function f.showPrompt(self, count)
		self:SetHeight(CLAIM_SHEET_H)
		self.claimCount = count
		self.who:Hide()
		self.ruleset:Hide()
		self.count:Hide()
		self.when:Hide()
		self.note:Hide()
		self.head:SetText(W.Plural(count, "%d confirmed summon.", "%d confirmed summons."))
		self.sub:SetText(W.L["You can claim a Pioneer Driver place."])
		setShown(self.head, true)
		setShown(self.sub, true)
		setShown(self.claimBtn, true)
	end
	function f.showDetails(self)
		self:SetHeight(CLAIM_OPEN_H)
		self.head:Hide()
		self.sub:Hide()
		self.claimBtn:Hide()
		local who = S(W.myName) or myShortName()
		local rs = type(W.Ruleset) == "function" and call(W.Ruleset) or nil
		local today = type(date) == "function" and date("%Y-%m-%d") or ""
		self.who:SetText(who)
		if type(rs) == "string" and rs ~= "" then
			self.ruleset:SetText(W.Lf("Realm type: %s", rs))
		else
			self.ruleset:SetText(W.L["Realm type: not known. Please write it in your post."])
		end
		local n = self.claimCount or CLAIM_AT
		self.count:SetText(W.Plural(n, "Confirmed summon: %d", "Confirmed summons: %d"))
		self.when:SetText(today)
		self.note:SetText(W.L["Post a picture of this card in the Wuber Discord's pioneers channel."])
		setShown(self.who, true)
		setShown(self.ruleset, true)
		setShown(self.count, true)
		setShown(self.when, true)
		setShown(self.note, true)
		placeRank(self, CLAIM_OPEN_H)
	end
	safeScript(f, "OnShow", function() UI.Refresh(true) end)
	safeScript(f, "OnHide", function()
		UI.Refresh(true)
		W.After(0.3, UI.RankCard)
	end)
	f:Hide()
	return f
end

-- Shows the Pioneer Driver claim card once per character at 420+ confirmed summons while places are left.
function UI.PioneerClaimCard()
	local left = N(W.PIONEER_LEFT) or 0
	if left <= 0 then return nil end
	local ch = W.Char()
	if type(ch) ~= "table" or ch.pioneerClaimSeen then return nil end
	if type(W.IsPioneer) == "function" then
		local me = (type(W.Me) == "function" and call(W.Me)) or W.myKey
		if me and call(W.IsPioneer, me, "driver") == true then return nil end
	end
	local DR = W.Drive
	local info = type(DR) == "table" and type(DR.RankInfo) == "function" and DR.RankInfo() or nil
	local n = info and N(info.n)
	if not n or n < CLAIM_AT then return nil end
	n = math.floor(n)
	if rankHeld() then
		if not ui.rankWait then
			ui.rankWait = true
			W.After(1, function()
				ui.rankWait = false
				UI.RankCard()
			end)
		end
		return nil
	end
	claimCard = claimCard or buildClaimCard()
	ui.rankCard = claimCard
	claimCard:showPrompt(n)
	ch.pioneerClaimSeen = true
	placeRank(claimCard, CLAIM_SHEET_H)
	if not (claimCard.open and claimCard:IsShown()) then claimCard:Open() end
	ui.rankWatch = (ui.rankWatch or 0) + 1
	local token = ui.rankWatch
	W.After(1, function() watchRank(token) end)
	return claimCard
end

-- a cinematic closes the title card: not seen (what was saved before is put back), and it comes again when UI.MayOpen says so
W.Listen("MAYOPEN_CLOSED", function(reason)
	if reason ~= "cinematic" then return end
	local ch = W.Char()
	if claimCard and claimCard:IsShown() then
		if type(ch) == "table" then ch.pioneerClaimSeen = nil end
		claimCard:Close(true)
		return
	end
	if not (rankCard and rankCard:IsShown()) then return end
	if rankCard.firstFare then
		if type(ch) == "table" then ch.firstFareSeen = nil end
		rankCard:Close(true)
		return
	end
	local r = type(ch) == "table" and type(ch.rank) == "table" and ch.rank or nil
	if r and N(r.cardSeen) == rankCard.rung then r.cardSeen = rankCard.prevSeen end
	rankCard:Close(true)
end)

W.Listen("DRIVE_PAID", function(name, copper, tip, cashierKey, mine, how)
	copper = N(copper) or 0
	if not mine or how == "m" or copper <= 0 then return end
	local ch = W.Char()
	if type(ch) ~= "table" or ch.firstFareSeen or type(ch.firstFare) == "table" then return end
	local DR = W.Drive
	local info = type(DR) == "table" and type(DR.RankInfo) == "function" and DR.RankInfo() or nil
	if type(info) == "table" and (N(info.rung) or 1) >= 2 then return end
	local who = S(name)
	ch.firstFare = { copper = copper, who = who or "Rider" }
	UI.FirstFareCard()
end)

W.Listen("DRIVE_RANK", function(n, rung, title, rungChanged)
	n = N(n)
	rung = N(rung)
	if rungChanged == true and rung and rung >= 2 then
		rung = math.floor(rung)
		lastRank = { n = n or 0, rung = rung, title = S(title) }
		local ch = W.Char()
		if type(ch) == "table" then
			if type(ch.rank) ~= "table" then ch.rank = { n = 0, seen = {} } end
			ch.rank.cardRung = rung
		end
		UI.RankCard()
		return
	end
	if n and n >= CLAIM_AT then
		UI.RankCard()
	end
end)

W.Listen("DRIVE", function()
	UI.RankCard()
end)

-- the pill's words and its overlay follow a fight even when the window is shut (the window's refresh does nothing then)
local function rankSync()
	if not (rankCard and rankCard:IsShown()) then return end
	local Sh = UI.Share
	if type(Sh) == "table" and type(Sh.Sync) == "function" then call(Sh.Sync) end
	if type(UI.SyncSecure) == "function" then call(UI.SyncSecure) end
end
W.On("PLAYER_REGEN_DISABLED", function() W.After(0.5, rankSync) end)
W.On("PLAYER_REGEN_ENABLED", function()
	rankSync()
	W.After(1, UI.RankCard)
end)

W.OnLogin(function()
	UI.RankCard()
end)

-- internals other modules use (bound at load by later modules, or called late)
Mod.onRide = onRide
-- pops is rebound (UI.Celebrate keeps one pop slot), so UI.Window reads its length through this
function Mod.popCount() return #pops end

-- (REC-01) /wuber why: the milestone / level-up card held back right now (UI.ShowNextPop's own
-- rules, read only), or nil when none waits
local POP_WHY = W.LWords(function() return {
	up = W.L["Milestone card: waits until the card on screen closes."],
	combat = W.L["Milestone card: waits until combat ends."],
	ride = W.L["Milestone card: waits until your ride ends."],
} end)
function Mod.WhyMilestone()
	if #pops == 0 then return nil end
	if popFrame and popFrame:IsShown() then return POP_WHY.up end
	local why = popHeld()
	return why and POP_WHY[why] or nil
end
