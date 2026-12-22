-- Module: UI.Rider.Done
-- Purpose: Done and Sorry screens, and "Say thanks" (after a summon from a seller heard in chat, Net.Heard).
-- API: UI.RaincheckAskable
-- Internals: Mod.Data, Mod.Acts, buildDone, buildSorry, buildThanks, askPill
-- Uses: UI.Kit
-- Later: UI.Share (the share pill's registration, at run time), UI.Rider.Confirm (Acts.pinFor, tierChip), Drive.Mail (Mod.RiderLine: the unpaid end's
--   "Send 5g to Anita Lift by mail, subject Wuber."), Net.Heard (W.Heard.Card, SayThanks, CardDone at run time)
-- Events: listens (none); fires (none)
-- Standalone: no
-- Test: tests/ui/rider/done_test.lua
-- From: UI.lua 3673-4039 (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("UI.Rider.Done", { "UI.Kit" })

local KitMod = W.Mod("UI.Kit")
local INNER = KitMod.INNER
local N = KitMod.N
local PAD = KitMod.PAD
local S = KitMod.S
local call = KitMod.call
local duration = KitMod.duration
local money = KitMod.money
local myKey = KitMod.myKey
local rideView = KitMod.rideView
local safeScript = KitMod.safeScript
local setShown = KitMod.setShown
local inCombat = KitMod.inCombat
local inGroup = KitMod.inGroup
local ui = KitMod.ui
local T = W.Theme
local noGlow = T.NoGlow -- (design round 1) the shared no-op glow, Theme.Widgets
local A = T.Animate
local Try = T.Try
local UI = W.UI

---------------------------------------------------------------------------
-- Round 8: "Ask for a raincheck" and the arrival share (5.12)
---------------------------------------------------------------------------

-- A paid ride that failed before you arrived, within 30 minutes of paying: worth asking the
-- driver for a raincheck (the driver's Wuber decides; this only shows the button).
function UI.RaincheckAskable(rv)
	local R = W.Raincheck
	if not rv or type(R) ~= "table" or type(R.Ask) ~= "function" then return false end
	if ui.rcAsked and ui.rcAsked[rv.id] then return false end
	local r = rv.raw or {}
	if type(R.CanAsk) == "function" then return call(R.CanAsk, rv.id) == true end
	local price, paid = N(rv.price) or 0, N(r.paid) or 0
	if price <= 0 or paid < price or r.unpaid then return false end
	if W.Plain(r.arrived) == true or N(r.arrivedAt) or rv.state == "done" then return false end
	local paidAt, t = N(r.paidAt), type(time) == "function" and time() or nil
	if paidAt and t and t - paidAt > 30 * 60 then return false end
	return true
end

local function askPill(f, s)
	local b = T.Pill(f, W.L["Ask for a raincheck"], "dark", INNER, 40)
	b:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD, T.MAIN.foot + T.MAIN.h + 8)
	safeScript(b, "OnClick", function(self)
		if self.inactive then return end
		local rv = rideView()
		if not rv then return end
		local ok = call(W.Raincheck and W.Raincheck.Ask, rv.id)
		if ok then
			ui.rcAsked = ui.rcAsked or {}
			ui.rcAsked[rv.id] = true
			UI.Toast(W.Lf("Asked %s for a raincheck", rv.short), "info")
		else
			UI.Toast(W.L["Couldn't ask right now"], "warn")
		end
		UI.Refresh(true)
	end)
	T.Tip(b, W.L["Ask for a raincheck"], W.L["You paid and the summon didn't happen. Ask the driver for one summon later at no charge instead. "]
		.. W.L["Wuber never sends gold back; the driver decides."], "ANCHOR_TOP")
	b:Hide()
	return b
end

local function inRideGroup(r)
	if not r or type(W.InGroupWith) ~= "function" then return false end
	return W.InGroupWith(r.driverKey or r.driver) or (r.inviter ~= nil and W.InGroupWith(r.inviter))
end

local function hasOrigGroupMember(r)
	if not r or type(r.origGroup) ~= "table" or type(W.GroupKeys) ~= "function" then return false end
	for k in pairs(W.GroupKeys()) do
		if r.origGroup[k] then return true end
	end
	return false
end

local function samePlace(a, b)
	if not (S(a) and S(b)) then return false end
	if type(W.SamePlace) == "function" then return call(W.SamePlace, a, b) == true end
	return a:lower() == b:lower()
end

-- Mod.Data({ view = "done", "sorry" or "thanks", place = }, out) -> all that page shows, or nil: there is nothing to say.
-- place: the page was opened for a place no driver is open to. Every button is an offer (b:Offer) in the field of its name.
--   done    kind "paid", "crew" or "unpaid"; title, paidLine, thanksLine, rated, stars, habit, glowTier and glowLine, saved, flight,
--           unpaidLines; done, leave, ask, shareLine and shareTip
--   sorry   kind "no" or "nobody"; title, sub, glyph, nextHead, next (a T.ItemRow's item with the driver's key), told (what
--           Acts.nobody wants, with an id: say it once), again, ask, unpin, watch
--   thanks  title, here, question, why, hint, found; say, done
local REASON_TEXT = W.LWords(function() return {
	busy = W.L["They're busy with another ride."],
	full = W.L["Their group is full right now."],
	closed = W.L["They've just closed for now."],
	blocked = W.L["They can't take your request."],
	price = W.L["Their price has just changed."],
	helper = W.L["Leave their group first, then ask for a ride."],
	crew = W.L["You're on their crew, so they can't take you as a rider."],
	hold = W.L["Try again a little later."],
	invite = W.L["Their group invite wasn't accepted. Ask again, then accept the invite."],
} end)

-- an offer in out[field], or none
local function offer(out, field, on, label, tipTitle, tip, arg)
	if not on then
		out[field] = nil
		return
	end
	local o = out[field] or {}
	out[field] = o
	o.label, o.act, o.arg, o.tipTitle, o.tip = label, field, arg, tipTitle, tip
	return o
end

local function samePlace(a, b) return S(a) and S(b) and W.SamePlace(a, b) == true or false end

local function askInto(out, rv, on)
	local askTip = W.L["You paid and the summon didn't happen. Ask the driver for one summon later at no charge instead. "]
		.. W.L["Wuber never sends gold back; the driver decides."]
	offer(out, "ask", on and UI.RaincheckAskable(rv), W.L["Ask for a raincheck"], W.L["Ask for a raincheck"], askTip)
end

-- still in the group of a driver who is done with us, where the game wants a click to leave (and it was no group of our own)
local function mustLeave(r)
	if not (W.IsBlocked("leave") and W.db.autoLeave ~= false and inGroup()) or r.wasGrouped then return false end
	if not (W.InGroupWith(r.driverKey or r.driver) or (r.inviter ~= nil and W.InGroupWith(r.inviter))) then return false end
	if type(r.origGroup) == "table" then
		for key in pairs(W.GroupKeys()) do if r.origGroup[key] then return false end end
	end
	return true
end

-- Not paid: never "saved to your trips" (it isn't), and plainly what leaving unpaid risks. After a summon that was never paid, how to
-- pay by mail still: Wuber only says it, the rider sends the mail. Taken out of the group with the summon box up: no summon was
-- taken, nothing is owed.
local function unpaidInto(out, r)
	local lines = out.unpaidLines or {}
	out.unpaidLines, out.mailLine, lines[2], lines[3] = lines, nil, nil, nil
	if r.removed then
		lines[1] = W.L["Removed from the group"]
		return
	end
	lines[1] = W.L["Not paid, so no level progress."]
	if r.endedBy ~= "rider" then lines[2] = W.L["Drivers can block riders who don't pay."] end
	out.mailLine = S(call(W.Mod("Drive.Mail").RiderLine, r))
	lines[#lines + 1] = out.mailLine
end

local PAID_ONLY = { "paidLine", "thanksLine", "habit", "glowTier", "glowLine", "saved", "flight" }
local function paidInto(out, rv, r, adv)
	-- what was really paid (the tip included) when the trade said so, else the fare
	local paid = N(r.paid)
	paid = (paid and paid > 0) and paid or rv.price
	out.paidLine = (paid and paid > 0) and W.Lf("Paid %s to %s", money(paid), rv.payto or rv.short) or nil
	out.thanksLine = W.Lf("Thank you for\nriding with %s", rv.short):gsub("%s*\n%s*", " ")
	out.habit = adv and UI.HabitLine(rv.driverKey) or nil
	local glow = type(r.glow) == "table" and r.glow or nil
	out.glowTier, out.glowLine = glow and glow.tier or nil, glow and UI.GlowLine(glow, rv.short) or nil
	local saved = rv.saved
	if saved and saved > 0 then
		local known = r.savedHow == "own" or r.savedHow == "shared"
		out.saved = known and W.Lf("You saved %s of flying · saved to your trips", duration(saved))
			or W.Lf("You saved about %s of flying · saved to your trips", duration(saved))
	else
		out.saved = W.L["Saved to your trips"]
	end
	-- the short form: "Flying: 23s · this summon really cost 37s"
	out.flight = adv and UI.FlightLine(rv, true, nil, true, true) or nil
end

local function doneInto(out)
	local rv = rideView()
	if not rv then return nil end
	local r, adv = rv.raw or {}, W.Advanced()
	local kind = r.unpaid and "unpaid" or r.crewRide and "crew" or "paid"
	out.id, out.kind = rv.id, kind
	out.title = kind == "unpaid" and W.L["Ride ended"] or W.PlaceLabel(rv.dest)
	out.rated, out.stars = rv.rated and true or false, rv.stars
	for _, field in ipairs(PAID_ONLY) do out[field] = nil end
	if kind == "unpaid" then unpaidInto(out, r) else out.unpaidLines, out.mailLine = nil, nil end
	if kind == "crew" then out.thanksLine = W.L["Crew ride"] elseif kind == "paid" then paidInto(out, rv, r, adv) end
	-- one button beside Done, the first that fits: leave the group, share the arrival (UI.Share shows that one), ask for a raincheck
	local leave = kind == "paid" and mustLeave(r)
	offer(out, "leave", leave, W.L["Leave group"], W.L["Leave group"], W.L["Leaves the driver's group for you."])
	local line = adv and kind ~= "unpaid" and not (ui.flexShared and ui.flexShared[rv.id]) and UI.FlexText(rv) or nil
	out.shareLine, out.shareTipTitle = line, W.L["Share"]
	out.shareTip = line and W.Lf("Posts to your group: \"%s\"", line) or W.L["Posts one line to your party."]
	askInto(out, rv, not leave and not (line and inGroup()))
	local doneTip = kind == "crew" and W.L["Back to the list of drivers."]
		or kind == "unpaid" and W.L["Back to the drivers. An unpaid ride isn't saved in Trips."]
		or W.L["Back to the drivers. This trip is saved in Trips."]
	offer(out, "done", true, W.L["Done"], W.L["Done"], doneTip)
	return out
end

-- The next driver to the same place, never the one who said no. One with a very low fare only when there is no other.
local function nextBest(rv)
	if not rv then return nil end
	local quiet, low = W.DriverList.Quiet, nil
	for _, d in ipairs(UI.Drivers()) do
		if d.key ~= rv.driverKey and d.state ~= "paused" and d.key ~= myKey() and samePlace(d.dest, rv.dest) then
			if not (quiet and call(quiet, W.drivers[d.key]) == true) then return d end
			low = low or d
		end
	end
	return low
end

-- seen: the asked list "nobody" was said about, and the ride it was said for. A single driver's no later on is not taken for it again.
local seen = {}
local function nobodyInto(out, rv, place)
	local bs = W.Booking.ON and call(W.Booking.State) or nil
	local asked
	if not place and bs and not bs.active and bs.status == "nobody" and S(bs.place) then
		if type(bs.list) ~= "table" or #bs.list == 0 then
			place = bs.place
		elseif (not rv or rv.state == "declined" or rv.state == "timeout") and not (seen.list == bs.list and rv and rv.id ~= seen.ride) then
			place, asked = bs.place, bs.list
		end
	end
	if not place then return false end
	local label = W.PlaceLabel(place)
	out.kind, out.glyph = "nobody", "close"
	out.title = asked and W.L["Nobody could take it right now"] or W.Lf("No driver is open to %s right now.", label)
	local told = out.told or {}
	out.told = told
	told.place, told.list, told.ride, told.id = place, asked, rv and rv.id or nil, (rv and rv.id or "") .. "/" .. place
	local mine = UI.BountyMine()
	local pinned = mine and samePlace(mine.place, place) or false
	out.sub = pinned and W.L["Your wish is pinned: drivers see it."] or nil
	offer(out, "unpin", pinned, W.L["Unpin"], W.L["Take the bounty down"], W.L["Drivers stop seeing it."])
	local on = UI.IsWatching(place)
	local watchTip = on and W.Lf("You'll get a note when a driver to %s comes online. Click to stop.", label)
		or W.Lf("Get a note the moment a driver to %s comes online.", label)
	offer(out, "watch", true, on and W.L["We'll tell you when one's online"] or W.L["Tell me when a driver opens"],
		W.L["Tell me when a driver comes online"], watchTip, place).icon = "bell"
	return true
end

local function whyInto(out, rv)
	local who, state = rv and rv.short or W.L["The driver"], rv and rv.state
	out.kind, out.glyph = "no", state == "timeout" and "ride" or "close"
	if state == "timeout" then
		out.title, out.sub = W.Lf("No answer from %s", who), W.L["Drivers sometimes step away. Try another one."]
	elseif state == "cancelled" then
		-- (AUD-190) a fare paid by trade can be asked back: "Nothing to pay" would be wrong beside that button
		out.title, out.sub = W.L["Ride cancelled"], UI.RaincheckAskable(rv) and W.L["Pick another driver when you're ready."]
			or W.L["Nothing to pay. Pick another driver when you're ready."]
	elseif state == "failed" then
		out.title, out.sub = W.L["This ride didn't work out"], W.L["Something went wrong along the way. Try another driver."]
	else
		local reason = rv and rv.reason or ""
		out.title = reason == "helper" and W.Lf("You're helping %s right now", who) or W.Lf("%s can't take this one", who)
		-- (in a group without the driver their invite can't reach us: what to do, not "busy")
		out.sub = reason == "group" and W.Lf("You're in a group. Leave it so %s can invite you.", who)
			or REASON_TEXT[reason] or W.L["They can't take your ride right now."]
	end
end

local function sorryInto(out, place)
	local rv = rideView()
	offer(out, "again", true, W.L["Try another driver"], W.L["Try another driver"], W.L["Back to the list of drivers."])
	if nobodyInto(out, rv, place) then
		out.ask, out.next = nil, nil
		return out
	end
	out.told, out.unpin, out.watch = nil, nil, nil
	whyInto(out, rv)
	askInto(out, rv, true)
	local d = nextBest(rv)
	local item = d and (out.next or {}) or nil
	out.next = item
	if d then
		out.nextHead = W.L["Next best to the same place"]
		local nextTip = W.L["The cheapest other driver going to the same place. Click to book them."]
		item.key, item.title, item.who, item.price = d.key, d.service .. " · " .. d.short, d.short, money(d.price)
		item.tipTitle, item.tip = W.L["Next best driver"], nextTip
	end
	return out
end

-- after a summon from a seller heard in chat, who isn't on Wuber (Net.Heard)
local function thanksInto(out)
	local c = call(W.Heard.Card)
	if not c then return nil end
	local who = W.ShowName(c.name, "seller")
	out.title, out.here = W.PlaceLabel(c.place), W.L["You're here"]
	out.question = W.Lf("Good summon from %s?", who)
	out.why = W.Lf("%s sells summons in chat and isn't on Wuber yet.", who)
	out.hint = W.L["Puts a message in your chat box. You press Enter."]
	out.found = W.Lf("You found %s in \"Heard in chat\"", who)
	local sayTip = W.Lf("Puts %s in your chat box. Nothing is sent until you press Enter.", "\"" .. W.Heard.THANKS .. "\"")
	offer(out, "say", true, W.L["Say thanks"], W.L["Say thanks"], sayTip)
	local endTip = W.L["Back to the drivers. Wuber won't ask about this player again."]
	offer(out, "thanked", true, W.L["Done"], W.L["Done"], endTip)
	return out
end

function Mod.Data(arg, out)
	out = out or {}
	if arg.view == "done" then return doneInto(out) end
	if arg.view == "thanks" then return thanksInto(out) end
	return sorryInto(out, S(arg.place))
end

local function away()
	UI.Dismiss()
	return true
end
Mod.Acts = {
	done = away,
	again = away,
	leave = function()
		W.Mod("UI.Rider.Confirm").leaveGroup()
		return true
	end,
	-- one to five stars -> false: they could not be sent, and may be given again
	rate = function(stars) return call(W.Rate, stars) ~= false end,
	ask = function()
		local rv = rideView()
		if not rv then return false, "gone" end
		local ok = call(W.Raincheck.Ask, rv.id)
		if ok then
			ui.rcAsked = ui.rcAsked or {}
			ui.rcAsked[rv.id] = true
			UI.Toast(W.Lf("Asked %s for a raincheck", rv.short), "info")
		else
			UI.Toast(W.L["Couldn't ask right now"], "warn")
		end
		UI.Refresh(true)
		return ok and true or false
	end,
	-- the arrival went to the group: once a ride
	shared = function(id)
		ui.flexShared = ui.flexShared or {}
		ui.flexShared[id] = true
		UI.Refresh(true)
		return true
	end,
	next = function(key)
		UI.Dismiss(true)
		return UI.Show("confirm", key)
	end,
	unpin = function()
		UI.CancelBounty()
		return true
	end,
	watch = function(place)
		UI.ToggleWatch(place)
		return true
	end,
	-- Nobody took the ride: said once, when the result arrives (told: Data's). The wish is pinned for the player, by the rules of
	-- UI.Rider.Confirm's Acts.pinFor. In a fight or an instance nothing is pinned -> false, "later": say it again.
	nobody = function(told)
		if told.list then seen.list, seen.ride = told.list, told.ride end
		if W.InCombat() or W.InInstance() then return false, "later" end
		return W.Mod("UI.Rider.Confirm").Acts.pinFor(told.place)
	end,
	-- the page goes: a booking that ended is not shown again
	left = function()
		local bs = W.Booking.ON and call(W.Booking.State) or nil
		if bs and not bs.active and bs.list then ui.dismissedBooking = bs.list end
		return true
	end,
	-- fills the player's own chat box, nothing more: the player presses Enter
	say = function() return call(W.Heard.SayThanks) end,
	thanked = function()
		W.Heard.CardDone()
		UI.Refresh(true)
		return true
	end,
}

---------------------------------------------------------------------------
-- Screen: Done
---------------------------------------------------------------------------

-- Done (the author's pick, 05 v3): "✓ Undercity · Paid 60s to Mia" on top, then one card with the
-- driver's portal avatar over its edge: "Thank you for riding with Mia", five stars, your
-- habit with them; under it the time saved and what flying would have cost, as quiet pills
-- (only what we know), and Done. An unpaid end: a grey coin, "Ride ended" and one calm card.
local function buildDone(body)
	local s = { frame = CreateFrame("Frame", nil, body) }
	local f = s.frame
	f:SetAllPoints(body)
	f:Hide()
	-- the top line: a small check disc and the place and fare
	local top = CreateFrame("Frame", nil, f)
	top:SetSize(INNER, 40)
	top:SetPoint("TOP", f, "TOP", 0, -18)
	local badge = CreateFrame("Frame", nil, top)
	badge:SetSize(32, 32)
	s.ring = A.Pulse(badge, { size = 70, colour = "magenta", alpha = 0.55, period = 1.4, rings = 1, from = 0.45, start = false })
	s.halo = noGlow() -- (design 1) no halo behind the badge: shown or hidden, it draws nothing
	s.haloOff = noGlow()
	local disc = CreateFrame("Frame", nil, badge)
	disc:SetAllPoints(badge)
	disc:SetFrameLevel(s.ring.frame:GetFrameLevel() + 2)
	local circle = T.Circle(disc, 32, "accent", "ARTWORK")
	circle:SetPoint("CENTER", disc, "CENTER")
	s.disc, s.circle = disc, circle
	local tick = CreateFrame("Frame", nil, disc)
	tick:SetSize(18, 18)
	tick:SetPoint("CENTER", disc, "CENTER", 0, 0)
	local mark = T.Icon(tick, "check", 18, "ink", "OVERLAY")
	mark:SetPoint("CENTER", tick, "CENTER")
	s.tick, s.mark = tick, mark
	s.title = T.Text(top, "heading", "white", "LEFT", "bold")
	-- (design 3) the pulse ring is 70 wide round the 32 badge, so 19 reach past it: the words start 24 from the badge
	s.title:SetPoint("LEFT", badge, "RIGHT", 24, 0)
	s.title:SetWidth(INNER - 56)
	Try(s.title, "SetWordWrap", true) -- (design 2) a long headline goes on a second line (s.centreTop), never under the buttons
	Try(s.title, "SetMaxLines", 0)
	s.top, s.badge = top, badge

	-- the card, the driver's portal over its top edge
	local rate = T.Card(f, INNER, 198, { colour = "card", radius = 22 })
	rate:SetPoint("TOP", f, "TOP", 0, -112)
	s.rate = rate
	local av = CreateFrame("Frame", nil, rate)
	av:SetSize(68, 68)
	av:SetPoint("CENTER", rate, "TOP", 0, 0)
	av:SetFrameLevel((N(rate:GetFrameLevel()) or 0) + 4)
	av.ring = T.Circle(av, 68, "panel", "ARTWORK")
	av.ring:SetPoint("CENTER", av, "CENTER")
	av.art = T.Tex(av, "crest", "ARTWORK", 1) -- (2.6.0) the logo's crest (Media/crest.tga, tools/art/crest.py), not the small portal
	av.art:SetSize(62, 62)
	av.art:SetPoint("CENTER", av, "CENTER")
	s.avatar = av
	rate.q = T.Text(rate, "title", "white", "CENTER", "bold")
	-- (2.6.0, text fit F5; plan 3.1) the question hangs 8 under the crest's real bottom edge, not at a typed -42 from the card's
	-- top that assumed the 68 px art (T.Stack anchored to the picture's edge)
	-- (a /reload with an older file list has no Theme/Stack.lua: the same 8 under the crest, held by hand)
	if T.Stack then
		s.rateStack = T.Stack(av, { edge = "BOTTOM", point = "TOP", top = 8 })
		s.rateStack:Add(rate.q)
		s.rateStack:Layout()
	else
		rate.q:SetPoint("TOP", av, "BOTTOM", 0, -8)
	end
	rate.q:SetWidth(INNER - 30)
	Try(rate.q, "SetWordWrap", true)
	Try(rate.q, "SetMaxLines", 2)
	rate.note = T.Text(rate, "caption", "muted", "CENTER", "regular")
	rate.note:SetPoint("TOP", rate, "TOP", 0, -152)
	-- your habit with this driver (review #19): "4-day ride streak · 5 rides with Mia · 3g 20s in all"
	s.habit = T.Text(rate, "sub", "muted", "CENTER", "medium")
	s.habit:SetPoint("TOP", rate, "TOP", 0, -172)
	s.habit:SetWidth(INNER - 24)
	s.stars = {}
	local function paint(n)
		for i, st in ipairs(s.stars) do
			local on = i <= n
			st.fill:SetShown(on)
			st.outline:SetShown(not on)
			st.fill:SetVertexColor(T.RGB("glow"))
		end
	end
	s.paint = paint
	for i = 1, 5 do
		local st = CreateFrame("Button", nil, rate)
		st:SetSize(42, 42)
		st:SetPoint("TOP", rate, "TOP", (i - 3) * 48, -106)
		st.fill = T.Icon(st, "star", 34, "glow", "ARTWORK")
		st.fill:SetPoint("CENTER", st, "CENTER")
		st.outline = T.Icon(st, "star_outline", 34, "muted", "ARTWORK")
		st.outline:SetPoint("CENTER", st, "CENTER")
		st.fill:Hide()
		st:RegisterForClicks("LeftButtonUp")
		safeScript(st, "OnEnter", function()
			if not s.rated then paint(i) end
		end)
		safeScript(st, "OnLeave", function()
			if not s.rated then paint(s.stars.chosen or 0) end
		end)
		T.Press(st)
		safeScript(st, "OnClick", function()
			if s.rated then return end
			local ok = call(W.Rate, i)
			if ok == false then
				s.rated = false
				paint(s.stars.chosen or 0)
				rate.note:SetText(W.L["Couldn't send your rating"])
				return
			end
			s.stars.chosen = i
			s.rated = true
			paint(i)
			local pops = {}
			for k = 1, i do pops[k] = s.stars[k] end
			A.Stagger(pops, 0.06, "Pop")
			rate.note:SetText(W.Plural(i, "Thanks! You gave %d star.", "Thanks! You gave %d stars."))
		end)
		T.Tip(st, W.Plural(i, "%d star", "%d stars"), W.L["Rate your ride. Your driver is told the stars. You see your ratings in Trips."])
		s.stars[i] = st
	end
	-- the unpaid end's words (inside the same card, no avatar, no stars)
	s.unpaidText = T.Para(rate, "body", "muted", INNER - 40)
	s.unpaidText:SetJustifyH("CENTER")
	s.unpaidText:SetPoint("TOP", rate, "TOP", 0, -24)

	-- the pills: time saved (and "saved to your trips"); what flying would have cost
	local function statPill(icon)
		local p = CreateFrame("Frame", nil, f)
		p:SetSize(INNER, 40)
		p.bg = T.Rounded(p, "card", 14, "BACKGROUND", 0)
		p.icon = T.Icon(p, icon, 18, "muted", "ARTWORK")
		p.icon:SetPoint("LEFT", p, "LEFT", 16, 0)
		p.text = T.Text(p, "caption", "white", "LEFT", "medium")
		p.text:SetPoint("LEFT", p, "LEFT", 44, 0)
		p.text:SetWidth(INNER - 56)
		T.Lines(p.text, 2) -- (design 3) a long line wraps onto a second one, every word kept; the pill grows (fitPill)
		p:EnableMouse(true)
		return p
	end
	-- the pill is 40 high for one line, 48 for two
	local function fitPill(p)
		p:SetHeight(p.text.wuberWrapped and 48 or 40)
	end
	local sp = statPill("clock")
	s.savedPill = sp
	s.saved = sp.text
	T.Tip(sp, W.L["Saved to your trips"], W.L["Every paid ride goes into Trips: time saved, places, milestones."])
	local fp = statPill("coin")
	s.flightPill = fp
	s.flight = fp.text
	T.Tip(fp, W.L["Against flying"], W.L["The flight master's price for the same trip (as you, or one of your characters, saw it), against what you paid."])
	fp:Hide()
	-- (2.9.0) GLOW UP: one row under the thank-you card for a ride whose tip counted (r.glow, saved with the ride): the tier
	-- badge (22 px) and the line, on the pills' solid card. No r.glow: no row, no gap.
	local gp = statPill("star")
	gp.icon:Hide()
	gp.badge = type(UI.GlowBadgeFrame) == "function" and UI.GlowBadgeFrame(gp, 22) or nil
	if gp.badge then gp.badge:SetPoint("LEFT", gp, "LEFT", 14, 0) end
	gp:Hide()
	s.glowPill = gp
	s.done = T.MainButton(f, W.L["Done"]) -- (Design 2) the one main button's place
	safeScript(s.done, "OnClick", function()
		UI.Dismiss()
	end)
	T.Tip(s.done, W.L["Done"], function()
		if s.crew then return W.L["Back to the list of drivers."] end
		return s.unpaid and W.L["Back to the drivers. An unpaid ride isn't saved in Trips."] or W.L["Back to the drivers. This trip is saved in Trips."]
	end, "ANCHOR_TOP")
	-- the arrival share (5.12): once per ride, in a group, never in combat
	s.share = T.Pill(f, W.L["Share"], "dark", INNER, 40)
	s.share:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD, T.MAIN.foot + T.MAIN.h + 8)
	-- (text fit) the secure share overlay lies on it: sized once for both its words and locked (T.Reserve)
	if type(T.Reserve) == "function" then T.Reserve(s.share, { W.L["Share"], W.L["Share after combat"] }) end
	safeScript(s.share, "OnClick", function()
		UI.Toast(inCombat() and W.L["Share after combat"] or W.L["Join a group to share"], "info")
	end)
	T.Tip(s.share, W.L["Share"], function() return s.shareLine and W.Lf("Posts to your group: \"%s\"", s.shareLine) or W.L["Posts one line to your party."] end, "ANCHOR_TOP")
	s.share:Hide()
	if UI.Share and type(UI.Share.Register) == "function" then
		pcall(UI.Share.Register, s.share, function() return (W.Advanced() and not s.leaveShown) and s.shareLine or nil end, { label = W.L["Share"], onShared = function()
			local rv = rideView()
			if rv then ui.flexShared = ui.flexShared or {} ui.flexShared[rv.id] = true end
			s.shareLine = nil
			UI.Refresh(true)
		end })
	end
	s.ask = askPill(f, s)
	s.leave = T.Pill(f, W.L["Leave group"], "dark", INNER, 40)
	s.leave:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD, T.MAIN.foot + T.MAIN.h + 8)
	safeScript(s.leave, "OnClick", function()
		local ConfirmMod = W.Mod("UI.Rider.Confirm")
		if ConfirmMod and type(ConfirmMod.leaveGroup) == "function" then ConfirmMod.leaveGroup() end
	end)
	T.Tip(s.leave, W.L["Leave group"], W.L["Leaves the driver's group for you."], "ANCHOR_TOP")
	s.leave:Hide()

	-- the top line, centred as one: the disc and the words
	-- (design 2) the window's buttons (cog, x, the fold button) lie over the right end of this row: the line ends 8
	-- before them. Centred while it fits; a longer one moves left; one longer than the room goes on a second line,
	-- every word kept (the row is 40 high and the portal starts 20 under it: two lines of 18 fit).
	function s.centreTop()
		-- (text fit) the game's own width of the words (the larger of it and Inter's table: a Chinese or Russian client's font
		-- draws them wider than the table says, and the line was cut)
		local need = T.FitWidth and ((N(T.FitWidth(s.title, S(s.title.wuberText) or "")) or 0) / T.FIT.margin)
			or T.MeasureText(S(s.title.wuberText) or "", "heading", "bold")
		-- (folded: at least the cog and the x; the cog is still hidden when this runs on the way in from the pay screen)
		local room = UI.HeadRoom and N(UI.HeadRoom()) or 0
		if room > 0 then room = math.max(room, N(UI.HeadRoom("plain")) or 0) end
		local right = room > 0 and (INNER + PAD - room - 8) or INNER -- the row's right end, from the row's left edge
		local w = math.min(right - 56, need)
		local tw = math.min(right - 56, math.ceil(need * 1.06) + 2)
		s.title:SetWidth(tw)
		-- the row grows with the words: n lines of the heading size plus their spacing (40 for one)
		local n = math.max(1, T.ParaLines(S(s.title.wuberText) or "", "heading", "bold", tw), N(Try(s.title, "GetNumLines")) or 1)
		top:SetHeight(math.max(40, n * T.DrawnSize("heading") + (n - 1) * T.Spacing("heading")))
		-- (text fit) a title the client's font draws taller (two lines in Chinese, Russian, Korean) keeps clear of the crest on
		-- the card's top edge: the card moves down by what the words' real bottom passes it (English: never)
		local rowH = N(top:GetHeight()) or 40
		local realH = math.max(N(Try(s.title, "GetStringHeight")) or 0, n * T.DrawnSize("heading") + (n - 1) * T.Spacing("heading"))
		local base = s.rateY or 112
		local drop = math.max(0, math.ceil(18 + rowH / 2 + realH / 2 + 4 - (base - (av:IsShown() and 34 or 0))))
		if drop > 0 then
			rate:ClearAllPoints()
			rate:SetPoint("TOP", f, "TOP", 0, -(base + drop))
		end
		local left = math.max(0, math.min((INNER - (w + 56)) / 2, right - (w + 56)))
		badge:ClearAllPoints()
		badge:SetPoint("LEFT", top, "LEFT", left, 0)
	end

	function s.enter()
		local rv = rideView()
		s.rated = rv and rv.rated or false
		s.stars.chosen = rv and rv.stars or nil
		paint(s.stars.chosen or 0)
		rate.note:SetText(s.rated and W.L["Thanks for rating"] or W.L["Tap a star"])
		-- an unpaid end is no victory: no pop, no ring, no fanfare
		if rv and rv.raw and rv.raw.unpaid then return end
		A.Pop(disc, 0.45)
		A.Pop(tick, 0.35, 0.22)
		s.ring:Start()
		local token = {}
		s.token = token
		W.After(1.45, function() if s.token == token then s.ring:Stop() end end)
		A.SlideUp(rate, 24, 0.35, 0.18)
		W.Sound("found")
	end

	function s.leaveScreen() s.ring:Stop() end

	function s.update()
		local rv = rideView()
		if not rv then return end
		local r = rv.raw
		local unpaid = r and r.unpaid
		local showLeave = not unpaid and not (r and r.crewRide) and W.IsBlocked("leave") and (not W.db or W.db.autoLeave ~= false)
			and inGroup() and not (r and r.wasGrouped) and inRideGroup(r) and not hasOrigGroupMember(r)
		s.leaveShown = showLeave and true or false
		setShown(s.leave, showLeave)
		if showLeave then s.share:Hide() end
		local adv = W.Advanced()
		s.shareLine = (adv and not unpaid and not (ui.flexShared and ui.flexShared[rv.id]) and UI.FlexText) and UI.FlexText(rv) or nil
		local askable = not (s.shareLine and inGroup()) and not showLeave and UI.RaincheckAskable(rv)
		setShown(s.ask, askable)
		-- the badge: a violet tick for a paid ride, a quiet grey coin for an unpaid end
		s.circle:SetVertexColor(T.RGB(unpaid and "card" or "accent"))
		T.SetIcon(s.mark, unpaid and "coin" or "check")
		s.mark:SetVertexColor(T.RGB(unpaid and "muted" or "ink"))
		s.mark:SetSize(unpaid and 20 or 18, unpaid and 20 or 18)
		s.halo:SetShown(not unpaid)
		s.haloOff:SetShown(unpaid and true or false)
		s.unpaid = unpaid and true or false
		-- the screen can open a moment before the ride is marked unpaid: stop any celebration then
		if unpaid and s.ring then s.token = nil s.ring:Stop() end
		s.crew = r and r.crewRide and true or false -- (2.7.0) a crew ride: no rating, nothing saved
		gp:Hide() -- (2.9.0) shown below only for a paid ride whose tip counted
		for _, st in ipairs(s.stars) do setShown(st, not unpaid and not s.crew) end
		setShown(av, not unpaid)
		setShown(rate.q, not unpaid)
		setShown(rate.note, not unpaid and not s.crew)
		setShown(s.unpaidText, unpaid)
		if unpaid then
			s.title:SetText(W.L["Ride ended"])
			-- never "saved to your trips" (it isn't), and say plainly what leaving unpaid risks
			-- (payment by mail) after a summon that was never paid, what the rider can still do, in plain words: the
			-- real amount and the driver's whole name. Wuber only says it; the rider sends the mail himself.
			-- removed from the group with the summon box up: no summon was taken, so nothing is owed (no warning, no mail line)
			local removed = rv.raw and rv.raw.removed
			local MailMod = W.Mod("Drive.Mail")
			local mailLine = (not removed and type(MailMod.RiderLine) == "function") and S(call(MailMod.RiderLine, rv.raw)) or nil
			s.mailLine = mailLine
			if removed then
				s.unpaidText:SetPara(W.L["Removed from the group"])
			else
				local endedByRider = rv.raw and rv.raw.endedBy == "rider"
				local warn = endedByRider and "" or ("\n\n" .. T.Code("muted") .. W.L["Drivers can block riders who don't pay."] .. "|r")
				s.unpaidText:SetPara(W.L["Not paid, so no level progress."] .. warn
					.. (mailLine and ("\n\n" .. mailLine) or ""))
			end
			rate:SetHeight(math.max(96, (s.unpaidText.paraH or 60) + 48))
			rate:ClearAllPoints()
			rate:SetPoint("TOP", f, "TOP", 0, -88)
			s.rateY = 88
			s.habit:Hide()
			sp:Hide()
			fp:Hide()
			s.centreTop()
			return
		end
		if s.crew then
			rate:SetHeight(96)
			rate:ClearAllPoints()
			rate:SetPoint("TOP", f, "TOP", 0, -112)
			s.rateY = 112
			s.title:SetText(W.PlaceLabel(rv.dest))
			rate.q:SetText(W.L["Crew ride"])
			s.habit:Hide()
			sp:Hide()
			fp:Hide()
			s.centreTop()
			return
		end
		rate:SetHeight(198)
		rate:ClearAllPoints()
		rate:SetPoint("TOP", f, "TOP", 0, -112)
		s.rateY = 112
		-- what was really paid (the tip included) when the trade said so, else the fare
		local paid = rv.raw and N(rv.raw.paid)
		paid = (paid and paid > 0) and paid or rv.price
		s.title:SetText(W.PlaceLabel(rv.dest) .. ((paid and paid > 0) and (" · " .. W.Lf("Paid %s to %s", money(paid), rv.payto or rv.short)) or ""))
		s.centreTop()
		rate.q:SetText(W.Lf("Thank you for\nriding with %s", rv.short))
		local habit = adv and UI.HabitLine and UI.HabitLine(rv.driverKey) or nil
		if habit then s.habit:SetText(habit) end
		setShown(s.habit, habit ~= nil)
		rate.note:ClearAllPoints()
		rate.note:SetPoint("TOP", rate, "TOP", 0, habit and -152 or -158)
		local saved = rv.saved
		if saved and saved > 0 then
			local how = rv.raw and S(rv.raw.savedHow)
			local about = not (how == "own" or how == "shared")
			s.saved:SetText(about and W.Lf("You saved about %s of flying · saved to your trips", duration(saved)) or W.Lf("You saved %s of flying · saved to your trips", duration(saved)))
		else
			s.saved:SetText(W.L["Saved to your trips"])
		end
		fitPill(sp)
		sp:ClearAllPoints()
		local gl = r and type(r.glow) == "table" and type(UI.GlowLine) == "function" and UI.GlowLine(r.glow, rv.short) or nil
		if gl and gp.badge and gp.badge:SetTier(r.glow.tier) then
			gp.text:SetText(gl)
			fitPill(gp)
			gp:ClearAllPoints()
			gp:SetPoint("TOP", rate, "BOTTOM", 0, -14)
			gp:Show()
			sp:SetPoint("TOP", gp, "BOTTOM", 0, -8)
		else
			sp:SetPoint("TOP", rate, "BOTTOM", 0, -14)
		end
		sp:Show()
		-- the short form: "Flying: 23s · this summon really cost 37s" (round 9, S18: with coin icons, under a time);
		-- UI.FlightLine's brief form, a whole key in every language
		local fl = adv and UI.FlightLine(rv, true, nil, true, true) or nil
		if fl then s.flight:SetText(fl) end
		fitPill(fp)
		fp:ClearAllPoints()
		fp:SetPoint("TOP", sp, "BOTTOM", 0, -8)
		setShown(fp, fl ~= nil)
	end
	return s
end

---------------------------------------------------------------------------
-- Screen: Sorry (declined, timed out, cancelled, failed)
---------------------------------------------------------------------------

local REASON_TEXT = W.LWords(function() return {
	busy = W.L["They're busy with another ride."],
	full = W.L["Their group is full right now."],
	closed = W.L["They've just closed for now."],
	blocked = W.L["They can't take your request."],
	price = W.L["Their price has just changed."],
	helper = W.L["Leave their group first, then ask for a ride."],
	crew = W.L["You're on their crew, so they can't take you as a rider."],
	hold = W.L["Try again a little later."],
	invite = W.L["Their group invite wasn't accepted. Ask again, then accept the invite."],
} end)

-- The cheapest open or busy driver to the same place, not the one who said no.
local function nextBest(rv)
	if not rv then return nil end
	for _, d in ipairs(UI.Drivers()) do
		if d.key ~= rv.driverKey and d.state ~= "paused" and d.key ~= myKey() then
			local same
			if W.SamePlace then same = call(W.SamePlace, d.dest, rv.dest) end
			if same == nil then same = d.dest:lower() == rv.dest:lower() end
			if same then return d end
		end
	end
	return nil
end

local function buildSorry(body)
	local s = { frame = CreateFrame("Frame", nil, body) }
	local f = s.frame
	f:SetAllPoints(body)
	f:Hide()
	local icon = CreateFrame("Frame", nil, f)
	icon:SetSize(84, 84)
	icon:SetPoint("TOP", f, "TOP", 0, -64)
	s.circle = T.Circle(icon, 84, "card", "ARTWORK")
	s.circle:SetPoint("CENTER", icon, "CENTER")
	s.glyph = T.Icon(icon, "close", 34, "white", "OVERLAY")
	s.glyph:SetPoint("CENTER", icon, "CENTER")
	s.icon = icon
	s.title = T.Text(f, "title", "white", "CENTER", "bold")
	s.title:SetPoint("TOP", f, "TOP", 0, -174)
	s.title:SetWidth(INNER)
	Try(s.title, "SetWordWrap", true)
	Try(s.title, "SetMaxLines", 2)
	s.sub = T.Text(f, "body", "muted", "CENTER", "regular")
	s.sub:SetPoint("TOP", s.title, "BOTTOM", 0, -8)
	s.sub:SetWidth(300)
	Try(s.sub, "SetWordWrap", true)

	local alt = CreateFrame("Button", nil, f)
	alt:SetSize(INNER, 72)
	alt:SetPoint("TOP", f, "TOP", 0, -290)
	alt.bg = T.Rounded(alt, "card", 16, "BACKGROUND")
	alt.kicker = T.Text(alt, "caption", "muted", "LEFT", "bold")
	alt.kicker:SetPoint("TOPLEFT", alt, "TOPLEFT", 16, -14)
	alt.kicker:SetText(W.L["Next best to the same place"])
	alt.name = T.Text(alt, "body", "white", "LEFT", "bold")
	alt.name:SetPoint("TOPLEFT", alt, "TOPLEFT", 16, -32)
	alt.name:SetWidth(200)
	alt.price = T.Text(alt, "title", "gold", "RIGHT", "bold")
	alt.price:SetPoint("RIGHT", alt, "RIGHT", -16, -6)
	alt:RegisterForClicks("LeftButtonUp")
	safeScript(alt, "OnEnter", function(self) self.bg:SetColor("hover") end)
	safeScript(alt, "OnLeave", function(self) self.bg:SetColor("card") end)
	T.Press(alt, { fill = alt.bg })
	safeScript(alt, "OnClick", function(self)
		local key = self.key
		if not key then return end
		UI.Dismiss(true)
		UI.Show("confirm", key)
	end)
	T.Tip(alt, W.L["Next best driver"], W.L["The cheapest other driver going to the same place. Click to book them."])
	alt:Hide()
	s.alt = alt

	s.ask = askPill(f, s)
	s.unpin = T.Pill(f, W.L["Unpin"], "ghost", 140, 32)
	s.unpin:SetPoint("TOP", s.sub, "BOTTOM", 0, -12)
	safeScript(s.unpin, "OnClick", function()
		if UI.CancelBounty then UI.CancelBounty() end
	end)
	T.Tip(s.unpin, W.L["Take the bounty down"], W.L["Drivers stop seeing it."])
	s.unpin:Hide()

	s.watch = T.Pill(f, W.L["Tell me when a driver opens"], "dark", INNER, 36)
	s.watch:SetPoint("TOP", s.unpin, "BOTTOM", 0, -10)
	s.watch.icon = T.Icon(s.watch, "bell", 16, "glow", "OVERLAY")
	s.watch.icon:SetPoint("LEFT", s.watch, "LEFT", 18, 0)
	s.watch.label:ClearAllPoints()
	s.watch.label:SetPoint("LEFT", s.watch.icon, "RIGHT", 8, 0)
	s.watch.label:SetPoint("RIGHT", s.watch, "RIGHT", -16, 0)
	safeScript(s.watch, "OnClick", function(self)
		if self.place and UI.ToggleWatch then UI.ToggleWatch(self.place) end
	end)
	T.Tip(s.watch, W.L["Tell me when a driver comes online"], function(self)
		local p = self.place
		if not p then return W.L["Tell me when a driver opens"] end
		if UI.IsWatching and UI.IsWatching(p) then
			return W.Lf("You'll get a note when a driver to %s comes online. Click to stop.", W.PlaceLabel(p))
		end
		return W.Lf("Get a note the moment a driver to %s comes online.", W.PlaceLabel(p))
	end)
	s.watch:Hide()

	s.again = T.MainButton(f, W.L["Try another driver"])
	safeScript(s.again, "OnClick", function() UI.Dismiss() end)
	T.Tip(s.again, W.L["Try another driver"], W.L["Back to the list of drivers."], "ANCHOR_TOP")

	function s.enter(arg)
		s.nobodyOpenPlace = (type(arg) == "string" and arg ~= "") and arg or nil
		A.Pop(icon, 0.4)
	end

	function s.leaveScreen()
		s.nobodyOpenPlace, s.told = nil, s.told ~= s.nobodyOpenPlace and s.told or nil
		local bs = (type(W.Booking) == "table" and W.Booking.ON and type(W.Booking.State) == "function") and call(W.Booking.State) or nil
		if bs and not bs.active and bs.list then ui.dismissedBooking = bs.list end
	end

	function s.update()
		local rv = rideView()
		local bs = (type(W.Booking) == "table" and W.Booking.ON and type(W.Booking.State) == "function") and call(W.Booking.State) or nil
		local nobodyPlace, nobodyNoOpen, askedList = nil, false, nil
		if s.nobodyOpenPlace then
			nobodyPlace = s.nobodyOpenPlace
			nobodyNoOpen = true
		elseif bs and not bs.active and bs.status == "nobody" and S(bs.place) then
			local asked = type(bs.list) == "table" and #bs.list or 0
			if asked == 0 then
				nobodyPlace = bs.place
				nobodyNoOpen = true
			elseif (not rv or rv.state == "declined" or rv.state == "timeout")
				and not (seen.list == bs.list and rv and rv.id ~= seen.ride) then
				nobodyPlace = bs.place
				nobodyNoOpen, askedList = false, bs.list
			end
		end
		if nobodyPlace then
			T.SetIcon(s.glyph, "close")
			if nobodyNoOpen then
				s.title:SetText(W.Lf("No driver is open to %s right now.", W.PlaceLabel(nobodyPlace)))
			else
				s.title:SetText(W.L["Nobody could take it right now"])
			end
			local result = s.nobodyOpenPlace or (rv and rv.id or "") .. "/" .. nobodyPlace
			if s.told ~= result then
				local _, why = UI.Act(Mod, "nobody", { place = nobodyPlace, list = askedList, ride = rv and rv.id })
				if why ~= "later" then s.told = result end
			end
			local mine = UI.BountyMine and UI.BountyMine() or nil
			local pinnedHere = mine and samePlace(mine.place, nobodyPlace) or false
			s.sub:SetText(pinnedHere and W.L["Your wish is pinned: drivers see it."] or "")
			setShown(s.sub, pinnedHere)
			setShown(s.unpin, pinnedHere)
			s.watch.place = nobodyPlace
			local on = UI.IsWatching and UI.IsWatching(nobodyPlace) or false
			s.watch:SetLabel(on and W.L["We'll tell you when one's online"] or W.L["Tell me when a driver opens"])
			s.watch.icon:SetVertexColor(T.RGB(on and "glow" or "muted"))
			s.watch:ClearAllPoints()
			if pinnedHere then
				s.watch:SetPoint("TOP", s.unpin, "BOTTOM", 0, -10)
			else
				s.watch:SetPoint("TOP", s.title, "BOTTOM", 0, -16)
			end
			setShown(s.watch, true)
			s.ask:Hide()
			alt.key = nil
			alt:Hide()
			return
		end
		setShown(s.unpin, false)
		setShown(s.watch, false)
		setShown(s.sub, true)
		local who = rv and rv.short or W.L["The driver"]
		local st = rv and rv.state
		if st == "timeout" then
			s.title:SetText(W.Lf("No answer from %s", who))
			s.sub:SetText(W.L["Drivers sometimes step away. Try another one."])
			T.SetIcon(s.glyph, "ride")
		elseif st == "cancelled" then
			s.title:SetText(W.L["Ride cancelled"])
			-- (AUD-190) a fare paid by trade can be asked back: "Nothing to pay" would be wrong beside that button
			if UI.RaincheckAskable(rv) then
				s.sub:SetText(W.L["Pick another driver when you're ready."])
			else
				s.sub:SetText(W.L["Nothing to pay. Pick another driver when you're ready."])
			end
			T.SetIcon(s.glyph, "close")
		elseif st == "failed" then
			s.title:SetText(W.L["This ride didn't work out"])
			s.sub:SetText(W.L["Something went wrong along the way. Try another driver."])
			T.SetIcon(s.glyph, "close")
		else
			if rv and rv.reason == "helper" then
				s.title:SetText(W.Lf("You're helping %s right now", who))
			else
				s.title:SetText(W.Lf("%s can't take this one", who))
			end
			if rv and rv.reason == "group" then
				-- in a group without the driver: their invite can't reach us (what to do, not "busy")
				s.sub:SetText(W.Lf("You're in a group. Leave it so %s can invite you.", who))
			else
				s.sub:SetText(REASON_TEXT[rv and rv.reason or ""] or W.L["They can't take your ride right now."])
			end
			T.SetIcon(s.glyph, "close")
		end
		local askable = UI.RaincheckAskable(rv)
		setShown(s.ask, askable)
		local d = nextBest(rv)
		if d then
			alt.key = d.key
			alt.name:SetText(d.service .. " · " .. d.short)
			alt.price:SetText(money(d.price))
			if not alt:IsShown() then A.SlideUp(alt, 20, 0.3, 0.1) end
		else
			alt.key = nil
			alt:Hide()
		end
	end
	return s
end

---------------------------------------------------------------------------
-- Screen: Say thanks (a seller heard in chat, not on Wuber, summoned the rider)
---------------------------------------------------------------------------

-- The Done screen's look: the tick, the place and "You're here" on top, one card with the crest over its edge, and Done.
-- "Say thanks" only fills the player's chat box (W.Heard.SayThanks); the player presses Enter.
local function buildThanks(body)
	local s = { frame = CreateFrame("Frame", nil, body) }
	local f = s.frame
	f:SetAllPoints(body)
	f:Hide()
	local badge = CreateFrame("Frame", nil, f)
	badge:SetSize(32, 32)
	badge:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + 4, -26)
	s.ring = A.Pulse(badge, { size = 56, colour = "magenta", alpha = 0.55, period = 1.4, rings = 1, from = 0.45, start = false })
	local disc = CreateFrame("Frame", nil, badge)
	disc:SetAllPoints(badge)
	disc:SetFrameLevel(s.ring.frame:GetFrameLevel() + 2)
	T.Circle(disc, 32, "accent", "ARTWORK"):SetPoint("CENTER", disc, "CENTER")
	T.Icon(disc, "check", 18, "ink", "OVERLAY"):SetPoint("CENTER", disc, "CENTER")
	s.disc = disc
	s.title = T.Para(f, "heading", "white", 200, "bold")
	s.title:SetPoint("TOPLEFT", badge, "TOPRIGHT", 24, 4)

	local box = T.Card(f, INNER, 220, { colour = "card", radius = 22 })
	s.box = box
	local av = CreateFrame("Frame", nil, box)
	av:SetSize(68, 68)
	av:SetPoint("CENTER", box, "TOP", 0, 0)
	av:SetFrameLevel((N(box:GetFrameLevel()) or 0) + 4)
	T.Circle(av, 68, "panel", "ARTWORK"):SetPoint("CENTER", av, "CENTER")
	av.art = T.Tex(av, "crest", "ARTWORK", 1)
	av.art:SetSize(62, 62)
	av.art:SetPoint("CENTER", av, "CENTER")
	local function para(size, colour, weight)
		local p = T.Para(box, size, colour, INNER - 32, weight)
		p:SetJustifyH("CENTER")
		return p
	end
	s.q = T.Text(box, "title", "white", "CENTER", "bold")
	s.q:SetWidth(INNER - 24)
	Try(s.q, "SetWordWrap", true)
	Try(s.q, "SetMaxLines", 3)
	s.why = para("body", "muted")
	s.say = T.Pill(box, W.L["Say thanks"], "violet", INNER - 32, 40)
	safeScript(s.say, "OnClick", function() call(W.Heard and W.Heard.SayThanks) end)
	T.SetFont(s.say.label, "body", "bold")
	T.Tip(s.say, W.L["Say thanks"], function()
		local words = "\"" .. (W.Heard and W.Heard.THANKS or "") .. "\""
		return W.Lf("Puts %s in your chat box. Nothing is sent until you press Enter.", words) -- (a Tooltip's text)
	end)
	s.hint = para("caption", "muted")
	s.hint:SetPara(W.L["Puts a message in your chat box. You press Enter."])

	local found = T.Card(f, INNER, 40, { colour = "card" })
	found:SetPoint("TOP", box, "BOTTOM", 0, -14)
	s.found = T.Para(found, "caption", "white", INNER - 32, "medium")
	s.found:SetPoint("TOPLEFT", found, "TOPLEFT", 16, -11)

	s.done = T.MainButton(f, W.L["Done"])
	safeScript(s.done, "OnClick", function()
		call(W.Heard and W.Heard.CardDone)
		UI.Refresh(true)
	end)
	T.Tip(s.done, W.L["Done"], W.L["Back to the drivers. Wuber won't ask about this player again."], "ANCHOR_TOP")

	function s.enter()
		A.Pop(disc, 0.45)
		s.ring:Start()
		local token = {}
		s.token = token
		W.After(1.45, function() if s.token == token then s.ring:Stop() end end)
	end

	function s.leaveScreen() s.ring:Stop() end

	function s.update()
		local c = call(W.Heard and W.Heard.Card)
		if not c then return end
		local who = W.ShowName(c.name, "seller")
		-- the words end 8 before the window's round buttons
		local room = math.max(N(UI.HeadRoom()) or 0, N(UI.HeadRoom("plain")) or 0)
		s.title.paraW = INNER + PAD - room - 8 - 60
		s.title:SetWidth(s.title.paraW)
		s.title:SetPara(W.PlaceLabel(c.place) .. "\n" .. W.L["You're here"])
		s.q:SetText(W.Lf("Good summon from %s?", who))
		s.why:SetPara(W.Lf("%s sells summons in chat and isn't on Wuber yet.", who))
		s.found:SetPara(W.Lf("You found %s in \"Heard in chat\"", who))
		-- each part hangs under the real height of the one above it, so a longer language grows the card and cuts nothing
		-- (the question as the game draws it: Korean letters are drawn larger than the size asked for, which T.TextHeight counts with)
		local qH = math.max(T.TextHeight and T.TextHeight(s.q) or 0, math.ceil(N(T.Try(s.q, "GetStringHeight")) or 0))
		local y = 42
		for _, part in ipairs({ { s.q, 10, qH > 0 and qH or nil }, { s.why, 14 }, { s.say, 10, 40 }, { s.hint, 18 } }) do
			local r = part[1]
			r:ClearAllPoints()
			r:SetPoint("TOP", box, "TOP", 0, -y)
			y = y + (part[3] or r.paraH or 20) + part[2]
		end
		box:SetHeight(y)
		box:ClearAllPoints()
		box:SetPoint("TOP", f, "TOP", 0, -math.max(112, 22 + (s.title.paraH or 40) + 44))
		found:SetHeight((s.found.paraH or 18) + 20)
	end
	return s
end

-- internals other modules use (bound at load by later modules, or called late)
Mod.buildThanks = buildThanks
Mod.buildDone = buildDone
Mod.buildSorry = buildSorry
