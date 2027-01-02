-- Module: UI.Rider.Done
-- Purpose: the page after a ride: Done (paid, a crew ride, not paid; 3.0.0: it asks for no stars any more), Sorry (a no, no answer, cancelled, nobody could take it) and
--   "Say thanks" (after a summon from a seller heard in chat, Net.Heard).
-- API: Mod.Data, Mod.Acts, Mod.NextBest (4.2.1), Mod.buildDone, Mod.buildSorry, Mod.buildThanks
-- Internals: offer, mustLeave, unpaidInto, paidInto, doneInto, nextBest, nobodyInto, whyInto, sorryInto,
--   giftInto, thanksInto, buildPage, centred, say, quietLine, sayLines
-- Uses: UI.Kit
-- Later: UI.Share (the share pill's registration, InGuild), UI.Gift (Is, Saved, Told, Near: a gifted ride), Drive.Chat (DR.ChatBox), UI.Rider.Trips (Mod.Scrolling), UI.Rider.Pay (TwoLines), UI.Rider.Confirm (Acts.pinFor, leaveGroup), Drive.Mail
--   (Mod.RiderLine: the unpaid end's "Send 5g to Anita Lift by mail, subject Wuber."), Net.Heard (W.Heard.Card, SayThanks, CardDone):
--   all at run time
-- Events: listens On TRADE_SHOW, On TRADE_ACCEPT_UPDATE, On UI_INFO_MESSAGE, On PLAYER_MONEY (a fare traded after an unpaid end);
--   fires (none)
-- Standalone: no
-- Test: tests/ui/rider/done_test.lua
-- Also tested in: tests/v3_done/data_test.lua (all it says), tests/v3_done/nobody_test.lua (the wish is pinned once),
--   tests/v3_done/late_fare_test.lua (a fare traded after the end), tests/v3_done/screen_test.lua (the pages themselves)
-- From: UI.lua 3673-4039 (Wuber 2.2.1); drawn anew in 3.0.0
--
local _, W = ...
local Mod = W.Module("UI.Rider.Done", { "UI.Kit" })

local KitMod = W.Mod("UI.Kit")
local N, S = KitMod.N, KitMod.S
local call = KitMod.call
local duration, money = KitMod.duration, KitMod.money
local myKey, rideView = KitMod.myKey, KitMod.rideView
local safeScript = KitMod.safeScript
local inCombat, inGroup = KitMod.inCombat, KitMod.inGroup
local ui = KitMod.ui
local T = W.Theme
local A = T.Animate
local UI = W.UI

-- [data]
-- Mod.Data({ view = "done", "sorry" or "thanks", place = }, out) -> all that page shows, or nil: there is nothing to say.
-- place: the page was opened for a place no driver is open to. Every button is an offer (b:Offer) in the field of its name.
--   done    kind "paid", "crew" or "unpaid"; title, paidLine, thanksLine,
--           habit, glowTier and glowLine, saved, flight, unpaidLines; done, leave, block, shareLine and shareTip; gift: the driver's own gift
--           (what it saved and who gave it stand in place of the fare and the thanks), tell: its line for the player's guild
--   sorry   kind "no" or "nobody"; title, sub, glyph, nextHead, next (a T.ItemRow's item with the driver's key), told (what
--           Acts.nobody wants, with an id and its result: say it until it answers true), own (it ended by the player's own hand), first (3.0.0: the offer, leave or same, that is
--           the main button; again is then the second one), again (nobody: the quiet way back to the list), leave, same, unpin, watch (nobody: the main button)
--   thanks  title, here, question, why, hint, found; say, done
local REASON_TEXT = W.LWords(function() return {
	busy = W.L["They're busy with another ride."],
	full = W.L["Their group is full right now."],
	closed = W.L["They've just closed for now."],
	unreached = W.L["They can't be reached from here right now."], -- (2.9.14: the game knew no such player; they closed nothing)
	blocked = W.L["They can't take your request."],
	price = W.L["Their price has just changed."],
	helper = W.L["Leave their group first, then ask for a ride."],
	crew = W.L["You're on their crew, so they can't take you as a rider."],
	hold = W.L["Try again a little later."],
	invite = W.L["Their group invite wasn't accepted. Ask again, then accept the invite."],
	otherAddon = W.L["Another addon turned the invite down. Switch off its invite blocking, then ask again."], -- (3.0.0: W.ride.otherDeclined)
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
local function goesTo(dest, place) return S(dest) and S(place) and W.GoesTo(dest, place) == true or false end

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

-- (3.0.0) the driver gave this ride away: what it would have cost, and who gave it. A guild ride on the house is no gift.
-- tellLine(r) -> the line for the player's own guild: English, as every line of Wuber's for a chat
local function giftMod() return W.modules["UI.Gift"] and W.Mod("UI.Gift") or nil end
local function giftOf(r)
	local G = giftMod()
	return G ~= nil and G.Is(r)
end
local function tellLine(r)
	local copper = giftMod().Saved(r.id)
	return copper and ("Just got a free summon, saved %s!"):format(W.Money(copper)) or "Just got a free summon!"
end
local function giftInto(out, rv, r)
	local copper = giftMod().Saved(r.id)
	out.gift = true
	out.paidLine = copper and W.Lf("You saved %s", money(copper)) or nil
	out.thanksLine = W.Lf("%s gave you this ride", rv.short)
end

local PAID_ONLY = { "gift", "paidLine", "thanksLine", "habit", "glowTier", "glowLine", "saved", "flight" }
local function paidInto(out, rv, r, adv)
	-- what was really paid (the tip included) when the trades said so, also when it was less than the fare; the fare only when no gold was seen
	local paid = N(r.paid) or N(r.paidSoFar)
	paid = (paid and paid > 0) and paid or rv.price
	out.paidLine = (paid and paid > 0) and W.Lf("Paid %s to %s", money(paid), rv.payto or rv.short) or nil
	out.thanksLine = W.Lf("Thank you for\nriding with %s", rv.short):gsub("%s*\n%s*", " ")
	if giftOf(r) then giftInto(out, rv, r) end
	out.habit = adv and UI.HabitLine(rv.driverKey, nil, out.gift) or nil -- (a gift: "You saved" is the one sum on the page)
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

-- (3.0.0) "Block driver" when a ride is over: the driver who was booked, whoever of the crew cast. Not after a crew ride, which is no fare.
local function blockInto(out, rv, kind)
	out.block = kind ~= "crew" and W.Mod("UI.Rider.Cards").ToBlock(rv.driverKey, out.block, rv.short) or nil
end

local function doneInto(out)
	local rv = rideView()
	if not rv then return nil end
	local r, adv = rv.raw or {}, W.Advanced()
	local kind = r.unpaid and "unpaid" or r.crewRide and "crew" or "paid"
	local ended = kind == "unpaid"
	out.id, out.kind = rv.id, kind
	out.title = ended and W.L["Ride ended"] or W.PlaceLabel(rv.dest)
	for _, field in ipairs(PAID_ONLY) do out[field] = nil end
	if kind == "unpaid" then unpaidInto(out, r) else out.unpaidLines, out.mailLine = nil, nil end
	if kind == "crew" then out.thanksLine = W.L["Crew ride"] elseif kind == "paid" then paidInto(out, rv, r, adv) end
	-- one button beside Done, the first that fits: leave the group, share the arrival (UI.Share shows that one)
	local leave = kind == "paid" and mustLeave(r)
	-- (a gift is told first: then sharing waits for it; leaving the group stays, it is in the way of the next ride)
	local tell = out.gift and UI.Share.InGuild() and not giftMod().Told(r.id)
	local tellTip = tell and W.Lf("Puts %s in your chat box. Nothing is sent until you press Enter.", "\"" .. tellLine(r) .. "\"") or nil
	offer(out, "tell", tell, W.L["Tell your guild"], W.L["Tell your guild"], tellTip)
	local leaveTip = W.L["Leaves the driver's group for you."]
	offer(out, "leave", leave, W.L["Leave group"], W.L["Leave group"], leaveTip)
	local line = adv and not ended and not tell and not (ui.flexShared and ui.flexShared[rv.id]) and UI.FlexText(rv) or nil
	out.shareLine, out.shareTipTitle = line, W.L["Share"]
	out.shareTip = line and W.Lf("Posts to your group: \"%s\"", line) or W.L["Posts one line to your party."]
	local doneTip = W.L["Back to the drivers. This trip is saved in Trips."]
	if kind == "crew" then doneTip = W.L["Back to the list of drivers."] end
	if kind == "unpaid" then doneTip = W.L["Back to the drivers. An unpaid ride isn't saved in Trips."] end
	offer(out, "done", true, W.L["Done"], W.L["Done"], doneTip)
	blockInto(out, rv, kind)
	return out
end

-- The next driver to the same place, never the one who said no: in the order Wuber picks by ("best"), whatever the list on Home is
-- sorted by. One with a very low fare, or (2.9.14) not known yet to be reached, only when there is no other. (4.2.1) All that for the
-- drivers in the place itself, then for those at an entrance in or near it (W.DriverList.PlaceFirst): there the rider would land at the entrance.
local function nextBest(rv)
	if not rv then return nil end
	local quiet, low, list = W.DriverList.Quiet, nil, {}
	for _, d in ipairs(UI.Drivers(nil, "best")) do
		if d.key ~= rv.driverKey and d.state ~= "paused" and d.key ~= myKey() and goesTo(d.dest, rv.dest) then list[#list + 1] = d end
	end
	for _, d in ipairs(W.DriverList.PlaceFirst(list, rv.dest)) do
		-- (4.2.1: the drivers at an entrance come now. One in the place itself, passed over for a very low fare, still goes before them when that driver is
		-- open and known to be reached; but not before a guild ride on the house)
		if low and low.state == "open" and not W.LetDown(low.key) and not W.Unchecked(low.key) and W.AtEntrance(d.dest, rv.dest)
			and not W.GuildRideWith(d) and not W.AtEntrance(low.dest, rv.dest) then return low end
		if not (quiet and call(quiet, W.drivers[d.key]) == true) and not W.Unchecked(d.key) then return d end
		low = low or d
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
	local mine = UI.BountyMine()
	local pinned = mine and samePlace(mine.place, place) or false
	told.place, told.list, told.ride, told.id = place, asked, rv and rv.id or nil, (rv and rv.id or "") .. "/" .. place
	-- (every booking has a list of its own, also an empty one: the same place without a ride again is another result)
	told.result, told.pinned = bs and bs.list or nil, pinned
	out.sub = pinned and W.L["Drivers see you want it."] or nil
	local unpinTipTitle, unpinTip = W.L["Remove"], W.L["Drivers stop seeing it."]
	offer(out, "unpin", pinned, W.L["Remove"], unpinTipTitle, unpinTip)
	local on = UI.IsWatching(place)
	local watchTip = W.Lf("Get a note the moment a driver to %s comes online.", label)
	if on then watchTip = W.Lf("You'll get a note when a driver to %s comes online. Click to stop.", label) end
	local watchTipTitle = W.L["Tell me when a driver comes online"]
	offer(out, "watch", true, on and W.L["We'll tell you when one's online"] or W.L["Tell me when a driver opens"], watchTipTitle, watchTip, place)
	-- (3.0.0) nobody is there to try, so the bell is the page's main button; once it is on, a quiet one that takes it back
	out.watch.icon, out.watch.on, out.watch.style = "bell", on, on and "dark" or "primary"
	return true
end

local OUT_OF = W.LWords(function() return {
	left = W.L["You left the group"],
	removed = W.L["Removed from the group"],
	disbanded = W.L["The group broke up"],
} end)
local function whyInto(out, rv)
	local who, state = rv and rv.short or W.L["The driver"], rv and rv.state
	out.kind, out.glyph = "no", state == "timeout" and "ride" or "close"
	if state == "timeout" then
		out.title, out.sub = W.Lf("No answer from %s", who), W.L["Drivers sometimes step away. Try another one."]
	elseif state == "cancelled" and rv.raw and rv.raw.refused then
		out.title, out.sub = W.L["You said no to the summon"], W.L["Nothing to pay."]
	elseif state == "cancelled" then
		-- (AUD-190) a fare paid by trade: "Nothing to pay" would be wrong
		out.title, out.sub = W.L["Ride cancelled"], (N(rv.raw and rv.raw.paid) or 0) > 0 and W.L["Pick another driver when you're ready."]
			or W.L["Nothing to pay. Pick another driver when you're ready."]
	elseif rv and OUT_OF[state == "failed" and rv.raw.outOf or rv.reason or ""] and not KitMod.inGroupWith(rv.driverKey) then
		-- (3.0.0) out of the driver's group before the summon: that ended the ride, whatever the driver answered
		out.title = OUT_OF[state == "failed" and rv.raw.outOf or rv.reason]
		out.sub = (N(rv.raw.paid) or 0) > 0 and W.L["Pick another driver when you're ready."] or W.L["Nothing to pay."]
	elseif state == "failed" then
		out.title, out.sub = W.L["This ride didn't work out"], W.L["Something went wrong along the way. Try another driver."]
	else
		local reason = rv and rv.reason or ""
		-- (told to leave a group, and out of it by now: that is done, and what is left is to ask again)
		if (reason == "group" or reason == "helper") and not inGroup() then
			out.title, out.sub = W.Lf("%s can't take this one", who), W.L["You left your group"]
			return
		end
		out.title = reason == "helper" and W.Lf("You're helping %s right now", who) or W.Lf("%s can't take this one", who)
		-- (in a group without the driver their invite can't reach us: what to do, not "busy")
		out.sub = reason == "group" and W.Lf("You're in a group. Leave it so %s can invite you.", who)
			or REASON_TEXT[rv and rv.unreached and "unreached" or reason == "invite" and W.Plain(rv.raw.otherDeclined) == true and "otherAddon" or reason] or W.L["They can't take your ride right now."]
	end
end

-- What the words of a no ask the player to do, as a button of its own: leave the group they are in, or ask the same driver once more.
-- After a ride that ended by the player's own hand, maybe a slip (a no to the summon, the group left), it is the page's main button.
local AGAIN = { group = true, helper = true, invite = true }
local function helpInto(out, rv)
	local r = rv and rv.raw or {}
	local reason = rv and rv.state == "declined" and rv.reason or nil
	local gone = rv and (rv.state == "failed" and r.outOf or reason) or nil -- (left the group before the summon, or it broke up)
	local own = (r.refused or gone == "left" or gone == "disbanded") and not ((N(r.paid) or 0) > 0)
	local grouped = AGAIN[reason] and reason ~= "invite" and inGroup() or reason == "price" and KitMod.inGroupWith(rv.driverKey) or own and inGroup() and not KitMod.inGroupWith(rv.driverKey)
	offer(out, "leave", grouped, W.L["Leave group"], W.L["Leave group"], W.L["Leave your group so the driver can invite you to theirs."])
	local d = (AGAIN[reason] or own) and not grouped and UI.Driver(rv.driverKey) or nil
	offer(out, "same", d ~= nil and d.state ~= "paused", W.L["Ask again"], W.L["Ask again"], d and W.Lf("%s summons you to %s.", d.who or d.name, W.PlaceLabel(d.dest)), d and d.key)
	out.own = own or nil
	out.first = out.leave or out.same or nil -- (3.0.0) what helps is the gold button: another driver would say no for the same reason
end

local nextShown -- (what the row of the next best driver says: Mod.Shown of UI.Rider.Cards)
local function sorryInto(out, place)
	local rv = rideView()
	local againTip = W.L["Back to the list of drivers."]
	offer(out, "again", true, W.L["Try another driver"], W.L["Try another driver"], againTip)
	if nobodyInto(out, rv, place) then
		out.next, out.leave, out.same, out.first, out.own = nil, nil, nil, nil, nil
		-- (nobody is there to try: the quiet way back, which the lit tab is not. Who asked somebody can ask again from the list)
		local back = out.told and #(out.told.list or {}) > 0 and W.L["Ask again"] or W.L["See all drivers"]
		out.again.label, out.again.tipTitle = back, back
		return out
	end
	out.told, out.unpin, out.watch = nil, nil, nil
	whyInto(out, rv)
	helpInto(out, rv)
	local d = not out.own and nextBest(rv) or nil
	local item = d and (out.next or {}) or nil
	out.next = item
	if d then
		out.nextHead = W.L["Next best to the same place"]
		local nextTip = W.L["Another driver going to the same place. Click to book them."]
		out.again.act, out.again.arg, out.again.tip = "tryNext", d.key, nextTip -- (3.0.0: the button opens whom the row shows)
		nextShown = W.Mod("UI.Rider.Cards").Shown(nextShown, d)
		item.key, item.title, item.who, item.price = d.key, d.service .. " · " .. d.short, d.short, nextShown.house and W.L["On the house"] or money(d.price)
			item.tipTitle, item.tip = W.L["Next best driver"], nextTip
	elseif rv and rv.state == "timeout" and not out.first then
		out.again.label, out.again.tipTitle = W.L["Ask again"], W.L["Ask again"] -- (3.0.0: they gave no answer and nobody else goes there: the list has only them)
		out.sub = W.L["Try again a little later."]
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

-- [acts]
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
	cheer = function()
		if giftMod() and giftMod().Near() then return false end -- (the gift has the sound)
		W.Sound("found")
		return true
	end,
	-- fills the player's own guild chat box, nothing more: the player presses Enter
	tell = function()
		local r = W.ride
		if not giftOf(r) then return false, "gone" end
		if call(W.Drive.ChatBox, "/g " .. tellLine(r)) ~= true then return false end -- (3.0.0: no chat box came: the button stays)
		giftMod().Told(r.id, true)
		UI.Refresh(true)
		return true
	end,
	-- the arrival went to the group: once a ride
	shared = function(id)
		ui.flexShared = ui.flexShared or {}
		ui.flexShared[id] = true
		UI.Refresh(true)
		return true
	end,
	-- (what changed since the row was drawn is said before Request counts)
	next = function(key)
		local Cards = W.Mod("UI.Rider.Cards")
		local d = UI.Driver(key)
		if not (d and d.state == "paused") then UI.Dismiss(true) end -- (paused: a word, and this page stays)
		return Cards.Acts.open(Cards.StillShown(nextShown, d or { key = key }))
	end,
	-- the same from the big button. Request on their page lies where it was, so for half a second a pane is over it: the second press of a
	-- double-click asks nobody
	tryNext = function(key)
		local ok, why = Mod.Acts.next(key)
		if ok and UI.state.screen == "confirm" then W.Mod("UI.Rider.Cards").ReadFirst("moved") end
		return ok, why
	end,
	-- the same driver once more. The same ride at the fare it had, or less: that asks at once. Dearer now, another place, or a request that
	-- goes by chat only: their page, as it is now, and Request there asks.
	same = function(key)
		local Cards = W.Mod("UI.Rider.Cards")
		local d, rv = UI.Driver(key), rideView()
		if d and rv and rv.driverKey == key and d.state ~= "paused" and not rv.raw.noAddon and not W.net.cantSend and samePlace(d.dest, rv.dest)
			and (call(W.GuildRideWith, d) == true or (N(d.price) or math.huge) <= (N(rv.raw.fareToCome) or N(rv.price) or 0)) then -- (fareToCome: the most they had read)
			local ride, why = call(W.RequestRide, key, call(W.GuildRideWith, d) == true and 0 or nil)
			if ride then
				ui.manual = "home"
				UI.Refresh(true)
				return true
			end
			UI.Toast(W.Mod("UI.Secure").BLOCK_TEXT[why or ""] or W.L["Can't request right now"], "warn")
			return false, why
		end
		if not (d and d.state == "paused") then UI.Dismiss(true) end
		return Cards.Acts.open(d and Cards.Shown(nil, d) or { key = key })
	end,
	block = function(key) return W.Mod("UI.Rider.Cards").Acts.block(key) end,
	unblock = function(key) return W.Mod("UI.Rider.Cards").Acts.unblock(key) end,
	unpin = function()
		UI.CancelBounty()
		return true
	end,
	watch = function(place)
		UI.ToggleWatch(place)
		return true
	end,
	-- Nobody took the ride (told: Data's). The wish is pinned for the player, by the rules of UI.Rider.Confirm's Acts.pinFor -> true:
	-- it is up, and this result is not said again (a wish taken down on the page stays down). Refused (a fight, an instance, a driver
	-- there still shown as open) -> false: say it again at the next redraw.
	nobody = function(told)
		if told.list then seen.list, seen.ride = told.list, told.ride end
		if told.pinned then return true end
		if W.InCombat() or W.InInstance() then return false end
		return W.Mod("UI.Rider.Confirm").Acts.pinFor(told.place) == true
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

-- [draw]
-- One page for all three: a portal that shows how it went, the words under it in the middle, and the buttons in the foot.
-- ring: the portal's size. It takes what the words leave, from least to most, in steps; medal: the disc in it, a part of that size;
-- rise: how much of the room that is still left stands over it
local HERO = { most = 168, least = 72, step = 12, medal = 0.44, glyph = 0.5, rise = 0.4, over = 1.4 }
local LOOKS = {
	won = { open = 0.9, rune = 0.85, spin = 0.8, dim = 0 }, -- (the portal as the ride left it: you came through)
	shut = { open = 0, rune = 0.5, spin = 0.15, dim = 0.5 },
}
local LIT, DARK = { 1, 1, 1 }, { 0, 0, 0 } -- (a shut portal is dark in every theme, and the theme's own white is dark in a light one)

-- s.frame, s.column (s.view: where it scrolls), s.hero, s.place(): everything stands where its words need it
local function buildPage(body)
	local s = { frame = CreateFrame("Frame", nil, body) }
	local f = s.frame
	f:SetAllPoints(body)
	f:Hide()
	s.view = CreateFrame("Frame", nil, f)
	s.view:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	s.view:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	local c = W.Mod("UI.Rider.Trips").Scrolling(s.view, { scroll = true, foot = true, cue = true, gap = "gap.usual" })
	s.column = c

	local h = CreateFrame("Frame", nil, c.body)
	h.ring, h.high, h.look = HERO.least, HERO.least, "won"
	function h.Fit(self, width)
		self:SetSize(width, self.high)
		return self.high
	end
	c:Add(h)
	s.hero = h
	h.portal = W.FX.Portal(h, HERO.least, { ring = true })
	if h.portal then
		h.portal:SetPoint("BOTTOM", h, "BOTTOM", 0, 0)
		h.portal:Set(LOOKS.shut)
	end
	h.medal = CreateFrame("Frame", nil, h)
	h.medal:SetPoint("CENTER", h, "BOTTOM", 0, HERO.least / 2)
	h.medal:SetFrameLevel((N(h:GetFrameLevel()) or 0) + 6) -- (over the portal's own lights)
	h.disc = T.Circle(h.medal, 10, "accent", "ARTWORK")
	h.disc:SetPoint("CENTER", h.medal, "CENTER")
	h.mark = CreateFrame("Frame", nil, h.medal)
	h.mark:SetPoint("CENTER", h.medal, "CENTER")
	h.glyph = T.Icon(h.mark, "check", 10, "ink", "OVERLAY")
	h.glyph:SetPoint("CENTER", h.mark, "CENTER")

	local function size(ring)
		if h.portal then h.portal:SetSize(ring, ring) end
		local medal = math.floor(ring * HERO.medal / 2) * 2
		local glyph = math.floor(medal * HERO.glyph / 2) * 2
		h.medal:SetSize(medal, medal)
		h.disc:SetSize(medal, medal)
		h.mark:SetSize(glyph, glyph)
		h.glyph:SetSize(glyph, glyph)
		h.medal:SetPoint("CENTER", h, "BOTTOM", 0, ring / 2)
	end
	size(h.ring)

	local function top(y)
		if s.top == y then return end
		s.top = y
		s.view:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -y)
	end
	top(0)
	-- The words first: the portal gets what they leave. Where even the smallest finds no room the page scrolls, and begins under the
	-- window's own buttons.
	function s.place()
		local _, full = c:Layout()
		local room = N(f:GetHeight()) or 0
		if room <= 0 then return end
		local left = room - (full - h.high) - HERO.least
		local ring = HERO.least + math.max(0, math.min(HERO.most - HERO.least, math.floor(left / HERO.step) * HERO.step))
		local high = ring + math.max(0, math.floor((left - (ring - HERO.least)) * HERO.rise))
		top(left < 0 and UI.HEAD_ROW + 2 or 0)
		if ring ~= h.ring then
			h.ring = ring
			size(ring)
		end
		h.high = high
		c:Layout()
		c:Soften()
	end

	-- how it went: a look of the portal, the glyph in its middle
	function h.Say(self, look, glyph)
		self.look, self.says = look, glyph
		if self.portal then self.portal:Set(LOOKS[look]) end
		local won = look == "won"
		self.disc:SetVertexColor(T.RGB(won and "accent" or DARK, won and 1 or 0.35))
		T.SetIcon(self.glyph, glyph)
		self.glyph:SetVertexColor(T.RGB(won and "ink" or LIT))
	end
	T.OnTheme(h, function() if h.says then h:Say(h.look, h.says) end end)
	-- it opens in front of the player, with one burst of light
	function h.Celebrate(self)
		A.Pop(self.medal, 0.45)
		A.Pop(self.mark, 0.35, 0.22)
		if not self.portal then return end
		local token = {}
		self.token = token
		self.portal:Set({ open = 0, hot = false })
		self.portal:Set({ open = LOOKS.won.open, hot = 1 })
		W.After(HERO.over, function() if self.token == token then self:Calm() end end)
	end
	function h.Calm(self)
		if not self.token then return end
		self.token = nil
		if self.portal then self.portal:Set({ hot = false }) end
	end
	return s, f, c, h
end

-- Words in the middle of the page, in a frame of their own (they slide in one after the other): on as many lines as they need, all
-- about as long, never one word alone on the last; in the small text two sentences get a line each.
local EVEN = 1.16
-- parts: the words are parts with " · " between them ("5-day ride streak · 5 rides with Mia"): a line that is too long breaks between
-- two parts only, never inside one, and no line starts with the dot.
local function brokenParts(fs, words, width)
	local out, line, breaks = "", nil, 0
	for part in (words .. " · "):gmatch("(.-) · ") do
		local longer = line and (line .. " · " .. part) or part
		if line and T.FitWidth(fs, longer) > width then
			out, line, breaks = out .. line .. "\n", part, breaks + 1
		else
			line = longer
		end
	end
	return out .. (line or ""), breaks
end
local function centred(s, size, tone, weight, gap, parts)
	local c = s.column
	local row = CreateFrame("Frame", nil, c.body)
	local fs = T.Text(row, size, tone, "CENTER", weight)
	fs:SetPoint("TOP", row, "TOP", 0, 0)
	function row.Fit(self, width)
		if parts then
			local words, breaks = brokenParts(fs, ((fs.wuberText or ""):gsub("\n", " · ")), width)
			if words ~= fs.wuberText then fs:SetText(words) end
			local high = math.max(T.FitPart(fs, width), T.TextHeight(fs, 1 + breaks))
			self:SetSize(width, high)
			return high
		end
		if fs.wuberText ~= self.drawn then self.whole = fs.wuberText or "" end
		self.drawn = weight == "regular" and W.Mod("UI.Rider.Pay").TwoLines(fs, self.whole, width) or self.whole
		if self.drawn ~= self.whole then
			if self.drawn ~= fs.wuberText then fs:SetText(self.drawn) end
			local high = math.max(T.FitPart(fs, width), T.TextHeight(fs, 2))
			self:SetSize(width, high)
			return high
		end
		if self.whole ~= fs.wuberText then fs:SetText(self.whole) end
		local need, room = T.FitWidth(fs, fs.wuberText or ""), width
		if need > width then room = math.min(width, math.ceil(need / math.ceil(need / width) * EVEN)) end
		local high = T.FitPart(fs, room)
		self:SetSize(width, high)
		return high
	end
	fs.row = c:Add(row, { gap = gap })
	c.soft[#c.soft + 1] = row
	return fs
end
-- (words that are not there take no room, their row's gap neither)
local function say(fs, words)
	fs:SetText(words or "")
	fs.row:SetShown((words or "") ~= "")
end

-- Quiet lines at the end of the page: a small picture and its words, a hairline between two. row.text, row.icon; row.words: what it
-- says. Words of two halves ("Flying: 87s · this summon saved you 27s") that are too long for one line break between the halves.
local LINE = { icon = 16, pic = 22, x = 34, air = 7, gap = 14 }
local function linesOf(s)
	local f = CreateFrame("Frame", nil, s.column.body)
	f.column = T.Column(f, { pad = 0, gap = 0 })
	s.column:Add(f, { gap = LINE.gap })
	s.lines = f
	return f
end
local function quietLine(s, icon)
	local row = CreateFrame("Frame", nil, s.lines.column.body)
	row.text = T.Text(row, "sub", "white", "LEFT", "medium")
	row.text:SetPoint("LEFT", row, "LEFT", LINE.x, 0)
	row.icon = T.Icon(row, icon, LINE.icon, "quiet", "ARTWORK")
	row.icon:SetPoint("CENTER", row, "LEFT", LINE.pic / 2, 0)
	row.line = T.Line(row, "white", 0.1)
	row.line:SetHeight(1)
	row.line:SetPoint("TOPLEFT", row, "TOPLEFT", LINE.x, 0)
	row.line:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, 0)
	function row.Fit(self, width)
		local room, words = width - LINE.x, self.words or ""
		local halves = 0
		if T.FitWidth(self.text, words) > room then words, halves = words:gsub(" · ", "\n") end
		if words ~= self.text.wuberText then self.text:SetText(words) end
		local high = math.max(LINE.pic, T.FitPart(self.text, room), T.TextHeight(self.text, 1 + halves)) + 2 * LINE.air
		self:SetSize(width, high)
		return high
	end
	row:EnableMouse(true)
	s.lines.column:Add(row)
	s.column.soft[#s.column.soft + 1] = row
	return row
end
-- shows those that have words; the first shown has no hairline over it
local function sayLines(s, rows)
	local first = true
	for _, one in ipairs(rows) do
		local row, words = one[1], one[2]
		row:SetShown(words ~= nil)
		if words then
			row.words = words
			row.text:SetText(words)
			row.line:SetShown(not first)
			first = false
		end
	end
	s.lines:SetShown(not first)
end

local function mainButton(s, gap)
	return s.column:Foot(T.MainButton(s.column.foot, ""), { gap = gap })
end
local function secondButton(s)
	return s.column:Foot(T.Pill(s.column.foot, "", "dark"))
end

-- a card in the page: a column of its own in a frame with a surface
local function card(s, gap)
	local f = CreateFrame("Frame", nil, s.column.body)
	T.Surface(f, "plain")
	f.column = T.Column(f, { pad = "pad.card", gap = "gap.usual" })
	s.column:Add(f, { gap = gap })
	s.column.soft[#s.column.soft + 1] = f
	return f
end

---------------------------------------------------------------------------
-- Screen: Done
---------------------------------------------------------------------------

local DONE = { view = "done" }
local DONE_FIELDS = { "kind", "gift", "title", "paidLine", "thanksLine", "habit", "glowTier", "glowLine", "saved", "flight" }
local function buildDone(body)
	local s, f, c, h = buildPage(body)
	local still = UI.Still(Mod) -- (3.0.0: the page comes by itself; a click meant for what was there blocks nobody)
	s.title = centred(s, "display", "white", "bold", "gap.big")
	s.paid = centred(s, "body", "fare", "bold", 6)

	s.thanks = centred(s, "heading", "white", "bold", 22)
	s.habit = centred(s, "caption", "quiet", "medium", "gap.usual", true)

	-- not paid: one calm card
	s.unpaidCard = card(s, 22)
	s.unpaidText = T.Text(s.unpaidCard.column.body, "body", "white", "CENTER", "regular")
	s.unpaidCard.column:Add(s.unpaidText)

	-- what the ride was worth
	linesOf(s)
	s.glowPill = quietLine(s, "star")
	s.glowPill.icon:Hide()
	s.glowPill.badge = UI.GlowBadgeFrame(s.glowPill, LINE.pic)
	s.glowPill.badge:SetPoint("LEFT", s.glowPill, "LEFT", 0, 0)
	s.savedPill = quietLine(s, "clock")
	s.saved = s.savedPill.text
	T.Tip(s.savedPill, W.L["Saved to your trips"], W.L["Every paid ride goes into Trips: time saved, places, milestones."])
	s.flightPill = quietLine(s, "coin")
	s.flight = s.flightPill.text
	T.Tip(s.flightPill, W.L["Against flying"], W.L["The flight master's price for the same trip (as you, or one of your characters, saw it), against what you paid."])

	-- (small and quiet, the last of the page's words, away from Done; the same button takes it back)
	s.block = T.Pill(c.body, "", "ghost", nil, 28) -- (as quiet as Favourite on their page)
	s.blockRow = c:Add(c:Row({ s.block }, { align = "CENTER" }), { gap = "gap.big" })

	-- the foot: at most one of share and leave over Done (over them, after a gift, the line for the guild). UI.Share shows and names its pill by itself, after the page was drawn; its size is
	-- set once for both things it says, the secure button lies on it.
	s.tell = secondButton(s)
	s.share, s.leave = secondButton(s), secondButton(s)
	s.done = mainButton(s)
	s.share:SetLabel(W.L["Share"])
	T.Reserve(s.share, { W.L["Share"], W.L["Share after combat"] })
	safeScript(s.share, "OnClick", function()
		UI.Toast(inCombat() and W.L["Share after combat"] or W.L["Join a group to share"], "info")
	end)
	T.Tip(s.share, function() return s.data and s.data.shareTipTitle end, function() return s.data.shareTip end, "ANCHOR_TOP")
	s.share:Hide()
	UI.Share.Register(s.share, function() return not s.leaveShown and s.shareLine or nil end, { label = W.L["Share"], onShared = function()
		s.shareLine = nil
		UI.Act(Mod, "shared", s.data.id)
	end })
	local function moved()
		if s.shareStands ~= s.share:IsShown() and f:IsVisible() then
			s.shareStands = s.share:IsShown()
			s.place()
		end
	end
	s.share:HookScript("OnShow", moved)
	s.share:HookScript("OnHide", moved)

	-- The ride was marked as not paid, or not: the page can open a moment before that is known.
	local function repaint(d)
		s.unpaid, s.crew = d.kind == "unpaid", d.kind == "crew"
		h:Say(s.unpaid and "shut" or "won", s.unpaid and "coin" or d.gift and "gift" or "check")
		say(s.title, d.title)
		say(s.paid, d.paidLine)
		say(s.thanks, d.thanksLine)
		say(s.habit, d.habit)
		s.unpaidCard:SetShown(s.unpaid)
		local badge = d.glowLine and s.glowPill.badge:SetTier(d.glowTier)
		sayLines(s, { { s.glowPill, badge and d.glowLine or nil }, { s.savedPill, d.saved }, { s.flightPill, d.flight } })
		if s.unpaid then h:Calm() end
	end

	function s.update()
		local d = Mod.Data(DONE, s.data)
		if not d then return end
		s.data, s.shareLine, s.leaveShown, s.mailLine = d, d.shareLine, d.leave ~= nil, d.mailLine
		if T.Changed(s, d, DONE_FIELDS) then repaint(d) end
		if d.unpaidLines then
			local lines = {}
			for i, line in ipairs(d.unpaidLines) do -- (what it risks is said quietly, how to pay still is not)
				lines[i] = (i == 1 or line == d.mailLine) and line or T.Code("quiet") .. line .. "|r"
			end
			s.unpaidText:SetText(table.concat(lines, "\n\n"))
		end
		s.done:Offer(d.done, Mod)
		s.tell:Offer(d.tell, Mod)
		s.leave:Offer(d.leave, Mod)
		if s.blockSays ~= (d.block and d.block.act) then still:Moved() end
		s.blockSays = d.block and d.block.act
		s.block:Offer(d.block, still)
		if s.leaveShown then s.share:Hide() end
		s.shareStands = s.share:IsShown()
		s.place()
	end

	function s.enter()
		local d = s.data
		still:Moved()
		-- an unpaid end is no victory: no pop, no light, no fanfare
		if not d or d.kind == "unpaid" then return end
		h:Celebrate()
		local coming = {}
		for _, row in ipairs({ s.title.row, s.paid.row, s.thanks.row }) do
			if row:IsShown() then coming[#coming + 1] = row end -- (a slide shows what it moves)
		end
		A.Stagger(coming, 0.05, "SlideUp")
		UI.Act(Mod, "cheer")
	end
	function s.leaveScreen() h:Calm() end
	return s
end

---------------------------------------------------------------------------
-- Screen: Sorry (declined, no answer, cancelled, failed, nobody)
---------------------------------------------------------------------------

local SORRY_FIELDS = { "kind", "title", "sub", "glyph", "nextHead" }
local function buildSorry(body)
	local s, _, c, h = buildPage(body)
	local still = UI.Still(Mod) -- (3.0.0: the second half of a double-click on Cancel presses nothing here)
	s.title = centred(s, "title", "white", "bold", "gap.big")
	s.sub = centred(s, "body", "quiet", "regular", 14)
	-- (a small button in the middle, as wide as its word)
	s.unpin = T.Pill(c.body, "", "ghost", nil, 32)
	s.unpinRow = c:Add(c:Row({ s.unpin }, { align = "CENTER" }), { gap = "gap.small" })
	s.nextHead = centred(s, "sub", "quiet", "bold", 24)
	local alt = T.ItemRow(c.body, { left = "avatar", right = { "price", "chevron" } })
	c:Add(alt)
	c.soft[#c.soft + 1] = alt
	alt.name = alt.title
	T.Tip(alt, function(self) return self.wuberShown and self.wuberShown.tipTitle end, function(self) return self.wuberShown.tip end)
	alt.onClick = function(self)
		UI.Act(still, "next", self.key)
	end
	s.alt = alt
	s.help = secondButton(s) -- (Leave group, and Ask again once that is done)
	s.again = mainButton(s)

	local arg = { view = "sorry" }
	function s.update()
		arg.place = s.nobodyOpenPlace
		local d = Mod.Data(arg, s.data)
		s.data = d
		if d.told and (s.told ~= d.told.id or s.toldResult ~= d.told.result) and UI.Act(Mod, "nobody", d.told) then
			s.told, s.toldResult = d.told.id, d.told.result
			d = Mod.Data(arg, d) -- (the wish is up now)
		end
		if T.Changed(s, d, SORRY_FIELDS) then
			h:Say("shut", d.glyph)
			say(s.title, d.title)
			say(s.sub, d.sub)
		end
		s.unpin:Offer(d.unpin, still)
		s.help:Offer((d.watch or d.first) and d.again or d.leave or d.same, still)
		local main = d.watch or d.first or d.again
		s.again:Offer(main, still)
		s.watch = d.watch and s.again or nil -- (the button that is the bell now)
		local does = main.act .. (main.on and " on" or "") -- (the second half of a double-click on the bell does not switch it off again)
		if s.does ~= does then still:Moved() end
		s.does = does
		local came = d.next and not alt:IsShown()
		alt.key = d.next and d.next.key or nil
		alt:SetShown(d.next ~= nil)
		say(s.nextHead, d.next and d.nextHead)
		if d.next then
			alt:Set(d.next)
			alt.price = alt.controls[1].frame
		end
		s.place()
		if came then A.SlideUp(alt, 20, 0.3, 0.1) end
	end
	function s.enter(place)
		s.nobodyOpenPlace = S(place)
		still:Moved()
		A.Pop(h.medal, 0.4)
	end
	function s.leaveScreen()
		if s.nobodyOpenPlace then s.nobodyOpenPlace, s.told, s.toldResult = nil, nil, nil end -- (opened for that place again: another result)
		UI.Act(Mod, "left")
	end
	return s
end

---------------------------------------------------------------------------
-- Screen: Say thanks (a seller heard in chat, not on Wuber, summoned the rider)
---------------------------------------------------------------------------

local THANKS = { view = "thanks" }
local THANKS_FIELDS = { "title", "here", "question", "why", "hint", "found" }
local function buildThanks(body)
	local s, _, _, h = buildPage(body)
	s.title = centred(s, "display", "white", "bold", "gap.big")
	s.here = centred(s, "body", "quiet", "medium", 6)
	s.q = centred(s, "heading", "white", "bold", 26)
	s.why = centred(s, "body", "quiet", "regular", 12)
	linesOf(s)
	s.foundLine = quietLine(s, "chat")
	s.found = s.foundLine.text
	s.say = secondButton(s)
	s.hint = T.Text(s.column.foot, "caption", "quiet", "CENTER", "regular")
	s.column:Foot(s.hint, { gap = 6 })
	s.done = mainButton(s, "gap.big")
	h:Say("won", "check")

	function s.update()
		local d = Mod.Data(THANKS, s.data)
		if not d then return end
		s.data = d
		if T.Changed(s, d, THANKS_FIELDS) then
			say(s.title, d.title)
			say(s.here, d.here)
			say(s.q, d.question)
			say(s.why, d.why)
			s.hint:SetText(d.hint)
			sayLines(s, { { s.foundLine, d.found } })
		end
		s.say:Offer(d.say, Mod)
		s.done:Offer(d.thanked, Mod)
		s.place()
	end
	function s.enter() h:Celebrate() end
	function s.leaveScreen() h:Calm() end
	return s
end

-- [end]
Mod.buildThanks = buildThanks
Mod.buildDone = buildDone
Mod.buildSorry = buildSorry
Mod.NextBest = nextBest -- (4.2.1: the ride's own page offers the same next driver when a wait leads nowhere: no invite, or no summon. UI.Rider.Ride)
