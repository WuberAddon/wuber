-- Module: UI.Driver.Mini
-- Purpose: Crew-offer card (UI.CrewOffer), the floating mini console, driver toasts and alerts,
--   UI.ShowDrive / DriveSlot / DriveSummary / DriveWantsClick. the crew offer keeps off the
--   chat frame and the action bars (UI.ClearOfHud, at run time). (round 31) the console shows the
--   rows its place has room for (DR.Button.MiniRows, at run time).
--   (3.0.0) In halves: what it says (Mod.Data), what its buttons do (Mod.Acts), how it is drawn. What a part shows is
--   measured and drawn again only when it says something else.
--   (3.0.0) The names behind Skip and Gift ride, when there are several riders: a small list beside the button (D.ShowNames).
-- API: Mod.Data (views "mini" "offer" "waiting" "names"), Mod.Acts,
--   D.ShowNames(kind, from), D.NamesTook(kind, from) (kind: "skip" "gift"; from: "mini", the console here, or "page", the Drive tab's button),
--   UI.CrewOffer, D.UpdateMini, D.MiniSize, UI.DRIVE_SIZES, UI.DriveScale, UI.DriveSizeChoice, UI.SetDriveSize, UI.ShowDrive, UI.DriveSlot, UI.DriveSummary, UI.DriveWantsClick,
--   D.SyncMini, D.MiniTicking, D.ReplyChip, D.ReplyChipState, D.ReplyChipBlocked, D.PlaceReplyChip,
--   (2.9.0 GLOW UP chip) D.GlowChip, D.PaintGlowChip, D.GlowChipInfo, D.GlowChipSig, D.GlowChipText, D.GlowMeter, D.GlowTipLines
-- Internals: (none)
-- Uses: UI.Driver.Screens
-- Later: UI.Driver.Console (D.CloseSheets), UI.Driver.Reach (Data), UI.Driver.State (RidersHere), Theme.Flow (mark), FX.Moments (GlowSaid), all at run time
-- Events: listens Listen DRIVE_ALERT, Listen DRIVE_BLOCKED, Listen DRIVE_OFFER, Listen DRIVE_REQUEST, Listen DRIVE, Listen
--   DRIVE_PAID, Listen DRIVE_LOG, login, Listen DRIVE, On PLAYER_REGEN_ENABLED, Listen DRIVE_GLOW, Listen WUBER_HOUR_CHANGED, Listen SETTINGS (miniScale, glowMine); fires -
-- Standalone: no
-- Test: tests/ui/driver/mini_test.lua, tests/v3_mini/data_test.lua, tests/v3_mini/bar_test.lua
-- From: UI_Drive.lua 2669-3062 (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("UI.Driver.Mini", { "UI.Driver.Screens" })
local ScreensMod = W.Mod("UI.Driver.Screens")
local call, dr, money, now = ScreensMod.call, ScreensMod.dr, ScreensMod.money, ScreensMod.now
local para, safeScript, setShown, short = ScreensMod.para, ScreensMod.safeScript, ScreensMod.setShown, ScreensMod.short
local st, toast = ScreensMod.st, ScreensMod.toast
local T = W.Theme
local A = T.Animate
local Try = T.Try
local UI = W.UI

local DR = W.Drive
local D = W.Driver

local K = D.kit or {}

local S, N = W.Str, W.Num

local mini, offerCard
-- what came under the mouse less than half a second ago can't have been read yet: a click on it does nothing
local UNREAD = 0.45
local function unread(at) return at ~= nil and now() - at < UNREAD end

local function raidMode() return K.RaidMode ~= nil and K.RaidMode() == true end

-- other(seen, ...) -> true when one of these is not what seen holds from the last call; keeps them there. No table is made.
local function other(seen, ...)
	local changed = false
	for i = 1, select("#", ...) do
		local v = select(i, ...)
		if seen[i] ~= v then seen[i], changed = v, true end
	end
	return changed
end

---------------------------------------------------------------------------
-- Version 3: what the console and the crew offer say, as plain data. One Data, picked by arg.view:
--   "mini"    open, paused, raid; pause (nil while closed), main, skip, gift (offers: Skip and Gift always, off with the reason when
--             they can't be used now), toggle ({ label, act, gold }: Stop driving, Open, or raid summons' Stop and Start; closed with no crew here: what brings the crew), note (what "Can riders see you?" found when riders
--             can't get in or can't see the driver: it stands in the place of "YOU ARE OPEN"), count (riders on the list); who only
--             clicks for a captain (DR.OnlyClicks) has main and stop ("Stop helping") alone; who has not said Yes to them yet (DR.WantedBy)
--             has that Yes in its place
--   "names"   arg.kind ("skip" "gift"), arg.from: the riders that button can be about -> kind, title, items ({ id, offer: their name, what
--             they are at, and the click on it }) and more (words, for those the list has no room for). It is read once, when the list
--             opens: while it is open no name moves and none goes. A click on a rider who left or paid meanwhile does nothing and says so
--   "waiting" the same question as a row; arg.listed: also when no question waits and that driver's list names me
--   "offer"   the crew offer: arg.from and arg.service -> kicker, title, text, raid
-- An offer that is about a rider carries their key: a click on it after the list moved on does nothing (Mod.Acts).
---------------------------------------------------------------------------

-- the crew offer's card is on the screen
local function cardUp() return offerCard ~= nil and offerCard.from ~= nil and W.Plain(Try(offerCard, "IsVisible")) == true end

-- [data]
local RIDER_BUSY = { summoning = true, waiting = true, arrived = true }

-- whom a click on Skip or Gift ride is about -> the rider and their key, when there is one; nil, nil, true: several, the click shows their names
local function meant(kind)
	local all = D.Whom(kind)
	local c = all[1]
	if all[2] or not c then return nil, nil, c ~= nil end
	return c, S(c.key) or S(c.name) or "?", false
end

local function dueOf(c) return math.max(0, N(dr("Due", c)) or 0) end
local function about(c, words) return short(c.name) .. " · " .. words end

-- why Skip can't be used now, or nil (list: a raid's; the big button may be about none of the raiders on it, who are not "nobody")
local function skipOff(c, list)
	local first = type(list) == "table" and list[1]
	if not c then return raidMode() and first and about(first, W.L["not now"]) or W.L["Nobody waiting"] end
	if dr("CanSkip") == true then return nil end
	if c.state == "summoning" then return W.L["Skip works again when this ride is done."] end
	if c.state == "waiting" then return about(c, W.L["has the summon window"]) end
	local due = dueOf(c)
	return due > 0 and about(c, W.Lf("owes %s", money(due))) or W.L["Nobody waiting"]
end

-- why this ride can't be a gift, or nil
local function giftOff(c)
	if raidMode() then return W.L["Raid summon · no charge"] end
	if not c then return W.L["Nobody waiting"] end
	if D.CanGiftTarget(c) == true then return nil end
	if c.crewRide then return about(c, W.L["Crew ride"]) end
	if c.gifted then return W.Lf("%s's ride is a gift", short(c.name)) end
	if c.prepaid or c.state == "paid" then return about(c, W.L["paid"]) end
	if c.state == "lead" then return about(c, W.L["asked in chat"]) end
	return about(c, W.L["not now"])
end

local function skipTip() return D.ActionTip("skip") end
local function giftTip() return D.ActionTip("gift") end
local function pauseTip()
	if raidMode() then return W.L["Pause: no new summons. Resume: summon raiders again."] end
	return W.L["Pause: no new invites, riders in your group are still summoned. Resume: invite again."]
end

local function crewOff(open, raid)
	return not open and not raid and dr("OpenNeedsCrew") == true
end
-- (3.0.0) With no crew here Open would only be grey: in its place stands the one button that brings the crew: who stands here without
-- being in it, my crew when some of them are not here, else the Crew page (DR.CrewRefusalButtons).
local function helpButton()
	local btns = dr("CrewRefusalButtons")
	if type(btns) ~= "table" then return nil end
	local first, page = btns[1], btns[2]
	if first.sig then return first.off and page or first end
	for _, m in ipairs(dr("Crew") or {}) do
		if not m.me and not m.here then return first end
	end
	return page
end
local function closeTip()
	local raid = raidMode()
	if raid then return W.L["Stop or start raid summons. The full console is in Wuber's Drive tab."] end
	-- (2.4.8) Open is disabled until the crew is in the group: the same line as the Drive screen's Open
	if crewOff(dr("IsOpen") == true, raid) then return dr("CrewLine") or D.OPEN_WHY.crew end
	return W.L["Stop driving: take no more riders. Open: take riders again. The full console is in Wuber's Drive tab."]
end

-- an offer in out[field], filled again
local function offerIn(out, field, label, act, key, off, tipTitle, tip)
	local o = out[field]
	if not o then
		o = {}
		out[field] = o
	end
	o.label, o.act, o.off, o.tipTitle, o.tip = label, act, off, tipTitle, tip
	if key then
		o.arg = o.arg or {}
		o.arg.key = key
	else
		o.arg = nil
	end
	return o
end

-- "Can riders see you?" reads the whole list of drivers: it is asked when something it looks at changed, else every 5 seconds
local REACH_EVERY = 5
local MARK, ROW = { view = "mark" }, { view = "row" }
local reachKept, reachSeen, reachAt, reachBad = {}, {}, nil, nil
local function reachNote(riders)
	if dr("IsOpen") ~= true or raidMode() or D.Role() ~= "driver" then
		reachAt = nil
		return nil
	end
	local t = now()
	local moved = other(reachSeen, dr("IsPaused") == true, dr("AutoPauseReason") or false, N(dr("GroupSize")), N(dr("MaxGroup")), N(dr("Count", "invited")), riders)
	if moved or not reachAt or t < reachAt or t - reachAt >= REACH_EVERY then
		reachAt = t
		local here = W.Mod("UI.Driver.State").RidersHere()
		local ask = W.Mod("UI.Driver.Reach").Data -- (not there after /reload in a game that was started with an old Wuber)
		local d = ask and ask(here and MARK or ROW, reachKept)
		reachBad = d and (d.level == "bad" or d.level == "warn") and d or nil
	end
	return reachBad
end

-- Skip or Gift ride: about the one rider there is, or it shows the names
local function actIn(out, kind, label, off, tip)
	local _, key, several = meant(kind)
	local o = offerIn(out, kind, label, several and "names" or kind, key or several and "", off, D.ActionTipTitle(kind), tip)
	if o.arg then o.arg.key, o.arg.kind = key, kind end
end

local offerData -- (below)
local function miniData(out)
	local L = W.L
	local open, paused, raid = dr("IsOpen") == true, dr("IsPaused") == true, raidMode()
	out.open, out.paused, out.raid = open, paused, raid
	offerIn(out, "main", L["Main window"], "main", nil, nil, L["Main window"], L["Open the full Wuber window on the Drive tab."])
	if dr("OnlyClicks") == true then
		offerIn(out, "stop", L["Stop helping"], "leave", dr("CaptainKey"), nil, L["Stop helping"],
			L["You stop helping this driver. Click twice."])
		out.stop.sure, out.stop.style = L["Click again to leave"], "dark"
		out.pause, out.toggle, out.skip, out.gift, out.note, out.count = nil, nil, nil, nil, nil, 0
		return out
	end
	local wants, who = dr("WantedBy")
	if wants then -- (the card's Yes, and nothing of a driver's)
		out.asks = offerData({ from = who }, out.asks or {})
		local yes = offerIn(out, "stop", L["Yes, join"], "answer", wants, nil, out.asks.title, out.asks.text)
		yes.sure, yes.style = nil, "primary"
		yes.arg.from, yes.arg.raid, yes.arg.yes = who, false, true
		out.pause, out.toggle, out.skip, out.gift, out.note, out.count = nil, nil, nil, nil, nil, 0
		return out
	end
	out.stop = nil
	local list = dr(raid and "RaidQueue" or "Sorted")
	out.count = type(list) == "table" and #list or 0
	-- closed or stopped, Pause does nothing: it is not there
	if open then
		local may = D.CanPause()
		offerIn(out, "pause", not may and L["Warlocks pause"] or paused and L["Resume"] or L["Pause"], paused and "resume" or "pause", nil,
			not may and L["Only your crew's Warlocks can pause"] or nil, paused and L["Resume"] or L["Pause"], pauseTip)
	else
		out.pause = nil
	end
	local toggle = out.toggle or {}
	out.toggle = toggle
	toggle.act = open and "close" or "open"
	-- ("Close" on a small window reads as "close this window": it says what it ends)
	if raid then toggle.label = open and L["Stop"] or L["Start"] else toggle.label = open and L["Stop driving"] or W.LC("button", "Open") end
	local help = crewOff(open, raid) and helpButton() or nil
	if help then toggle.act, toggle.label = "helpers", help.label end
	toggle.gold = help ~= nil
	local c, _, several = meant("skip")
	actIn(out, "skip", L["Skip"], not several and skipOff(c, list) or nil, skipTip)
	c, _, several = meant("gift")
	actIn(out, "gift", L["Gift ride"], not several and giftOff(c or dr("SkipTarget")) or nil, giftTip)
	local r = reachNote(out.count)
	if r then
		local note = out.noteKept or {}
		out.noteKept, out.note = note, note
		note.level, note.title, note.sign, note.tone, note.tip = r.level, r.title, r.sign or "!", r.tone, r.sub
	else
		out.note = nil
	end
	return out
end

function offerData(arg, out)
	local from = S(arg.from)
	if not from then return nil end
	local who, svc = ScreensMod.crewName(from), S(arg.service)
	out.raid = svc == "raid"
	-- somebody on my blocked list (DR.BlockedMayAsk): said here, never left out in silence
	local listed = dr("BlockEntry", W.Key(from)) and W.Lf("You blocked %s. Yes unblocks them.", who) .. " " or ""
	if out.raid then
		-- raid summons: a Warlock in the raid is asked to summon for it
		out.kicker = W.L["Wuber · raid summons"]
		out.title = W.Lf("Summon for %s's raid?", who)
		out.text = listed .. W.L["You'll get a big button that summons the next raider. No charge, for your own raid; stop any time."]
		return out
	end
	out.kicker = W.L["Wuber · crew offer"]
	out.title = W.Lf("Join %s's summoning crew?", who)
	if svc and svc ~= "" and svc ~= from then
		out.text = listed .. W.Lf("%s. You'll get a call to click the portal and %s's invites are accepted for you.", svc, who)
	else
		out.text = listed .. W.Lf("You'll get a call to click the portal and %s's invites are accepted for you.", who)
	end
	return out
end

-- (3.0.0) The same question as a row on the Drive page, in the setup and on Ride home (UI.Driver.Draw draws it): there from the moment it
-- comes until it is answered or over, whatever keeps the card away. Not beside the card itself. Several: whoever asked first.
local function waitingData(out, listed)
	if cardUp() then return nil end
	local p
	for _, o in pairs(DR.pendingOffers) do
		if not p or o.at < p.at or o.at == p.at and o.name < p.name then p = o end
	end
	local waits = p ~= nil
	if not p and listed then
		local _, who = dr("WantedBy")
		p = who and { name = who, service = "" }
	end
	if not p then return nil end
	offerData({ from = p.name, service = p.service }, out)
	out.icon = "summon"
	for _, yes in ipairs({ true, false }) do
		local o = yes and out.yes or not yes and out.no or {}
		out[yes and "yes" or "no"] = o
		local a = o.arg or {}
		a.from, a.raid, a.yes, a.waits = p.name, out.raid, yes, waits
		o.act, o.arg = "answer", a
	end
	out.yes.label, out.yes.tip = W.L["Yes"], out.text
	out.no.label, out.no.tip = W.L["No thanks"], W.L["Says no. Nothing changes for you."]
	return out
end

local NAMES = 8 -- the most names the list has room for
-- what a rider is at, in a word or two: what their row says, and what they owe once they are here
local function atWhat(c)
	if c.state == nil then -- (on no row: they left owing, asked for a place we do not go to any more, or are blocked and wait for the word)
		if N(c.price) then return W.Lf("owes %s", money(dueOf(c))) end
		return S(c.from) and W.Lf("asked for %s", W.PlaceLabel(c.from)) or W.L["blocked"]
	end
	if c.state == "lead" and not (c.wantsPrice or c.busy) then return W.L["asked in chat"] end
	local what, right = D.Describe(c)
	if c.state ~= "arrived" or (right or "") == "" then return what end
	return what == W.L["landed"] and what .. " · " .. right or right
end
local function moreNames(left, from)
	return left > 0 and (from == "page" and W.Lf("+%d more", left) or W.Lf("+%d more in Wuber's Drive tab", left)) or nil
end
local function namesData(arg, out)
	local kind, all = arg.kind, D.Whom(arg.kind)
	out.kind, out.title, out.items = kind, D.ActionTipTitle(kind), {}
	for i = 1, math.min(#all, NAMES) do
		local c = all[i]
		out.items[i] = { id = c.key, offer = { label = short(c.name), foot = atWhat(c), act = "pick", arg = { kind = kind, key = c.key },
			tipTitle = out.title, tip = D.ActionTip(kind, c) } }
	end
	out.from, out.left = arg.from, #all - #out.items
	out.more = moreNames(out.left, out.from)
	return out
end

function Mod.Data(arg, out)
	arg, out = arg or {}, out or {}
	if arg.view == "names" then return namesData(arg, out) end
	if arg.view == "offer" then return offerData(arg, out) end
	if arg.view == "waiting" then return waitingData(out, arg.listed) end
	if (arg.view or "mini") ~= "mini" then error("UI.Driver.Mini: no view " .. tostring(arg.view)) end
	return miniData(out)
end

-- the words of the lines whose number the drawing only knows when the rows stand
local function moreWords(n) return W.Lf("+%d more in Wuber's Drive tab", n) end
local function runWords(n) return W.Lf("Run of %d", n) end

-- (2.8.0) the grip shows while the button can be moved by the player (not locked; the console only shows floating)
local function gripWanted()
	local B = DR.Button
	if type(B) ~= "table" or type(B.StartDrag) ~= "function" then return false end
	return not (type(B.Locked) == "function" and B.Locked() == true)
end
local function gripTipSeen() return type(W.db) ~= "table" or W.db.dragTipSeen == true end

-- (2.9.0) GLOW UP: what the chip says.
-- the four tier names (English in every language, as BALLER MODE), by their English name
local TIER_WORDS = W.LWords(function() return { LIT = W.L["LIT"], GLOWING = W.L["GLOWING"], BLAZING = W.L["BLAZING"], SUPERNOVA = W.L["SUPERNOVA"] } end) -- the chip and its Tip title grow to these words
local function tierName(tier)
	local name = type(DR.GlowName) == "function" and S((call(DR.GlowName, tier))) or nil
	name = name or (W.GLOW and W.GLOW.NAMES and W.GLOW.NAMES[tier])
	return name and (TIER_WORDS[name] or W.L[name]) or nil
end
-- D.GlowChipInfo() -> DR.GlowInfo() when the chip shows (tier 1 to 4), else nil
function D.GlowChipInfo()
	if type(W.db) ~= "table" or W.db.glowMine == false or type(DR.GlowInfo) ~= "function" then return nil end
	if raidMode() then return nil end
	if type(DR.Selling) == "function" and DR.Selling() ~= true then return nil end
	local info = call(DR.GlowInfo)
	if type(info) ~= "table" or (N(info.tier) or 0) < 1 or not tierName(N(info.tier)) then return nil end
	return info
end
local function minutesLeft(info)
	local s = N(info.left)
	return s and math.max(0, math.ceil(s / 60)) or nil
end
-- a number that changes when the chip's words would: the console repaints the chip only then
function D.GlowChipSig(info)
	info = info or D.GlowChipInfo()
	if not info then return nil end
	return (N(info.tier) or 0) * 100000 + (minutesLeft(info) or 99999)
end
-- "GLOWING · 41 min" (the tier's name alone when no clock runs)
function D.GlowChipText(info)
	local name = tierName(N(info.tier) or 0) or ""
	local m = minutesLeft(info)
	if m then return W.Lf("%s · %d min", name, m) end
	return name
end
-- the tooltip's lines under the tier's name: the meter, the progress line, the keep line (not at SUPERNOVA: its own
-- line says the minutes left)
function D.GlowTipLines(info)
	local lines = { { D.GlowMeter(info.bars), "white" } }
	local p = type(DR.GlowProgress) == "function" and S((call(DR.GlowProgress, info))) or nil
	if p and p ~= "" then lines[#lines + 1] = { p, "gold" } end
	if not info.nova then
		lines[#lines + 1] = W.Lf("Your bars never fade. SUPERNOVA burns for %d min on the road, then you're BLAZING again.",
			math.floor((N(W.GLOW.NOVA_SECS) or 3600) / 60))
	end
	return lines
end

-- (2.6.3, step 14d) Whisper back: what the chip says
local function replyBlocked()
	local opts = DR.opts and DR.opts() or {}
	if opts.autoReply == false then return false end
	if opts.autoInvite ~= true or opts.watchPublic ~= true then return true end
	if DR.ChatMode and DR.ChatMode() ~= "macro" then return true end
	return false
end
local function replyHeld()
	if D.Role and D.Role() == "helper" then return false end
	if raidMode() then return false end
	return replyBlocked()
end
local function replyState()
	if D.Role and D.Role() == "helper" then return nil end
	if raidMode() then return nil end
	local opts = DR.opts and DR.opts() or {}
	local state = (opts.autoReply ~= false and not replyBlocked()) and "on" or "off"
	if state == "on" and type(W.Advanced) == "function" and not W.Advanced() then return nil end
	return state
end

-- [acts]
local function fromMini() -- may Wuber open its window from here now? (not in a fight or a cinematic)
	local may, why = UI.MayOpen("mini")
	if may then return true end
	toast(why == "cinematic" and W.L["Not during a cinematic."] or W.L["Not in combat."], "warn")
	return false
end
-- the rider the button named is still the only one it can be about
local function stillThere(kind, arg)
	local _, key = meant(kind)
	return key ~= nil and type(arg) == "table" and arg.key == key
end
-- done, or too late: the console says what is true now, at once
local function again(ok, why)
	Mod.Again()
	return ok, why
end
local pausedAt -- (both words stand in one pill: the second half of a double click is no click on the other)
local function setPaused(on)
	if unread(pausedAt) then return false, "soon" end
	if not D.CanPause() or (dr("IsPaused") == true) == on then return again(false, "changed") end
	pausedAt = now()
	return again(D.SetPaused(on))
end
local function setOpen(on)
	if (dr("IsOpen") == true) == on then return again(false, "changed") end
	D.SetOnline(on)
	if not on and dr("IsOpen") ~= true then D.DelistOnOffline() end
	return again(true)
end

Mod.Acts = {
	-- a helper's pause would only pause their own screen (review #17): Warlocks pause
	pause = function() return setPaused(true) end,
	resume = function() return setPaused(false) end,
	open = function() return setOpen(true) end,
	close = function() return setOpen(false) end,
	-- (label: what the button said: another one by now does nothing)
	helpers = function(label)
		local b = crewOff(dr("IsOpen") == true, raidMode()) and helpButton()
		if not b or b.label ~= label then return again(false, "changed") end
		if label ~= W.L["Crew"] then
			b.run()
			return again(true)
		end
		if not fromMini() then return false, "notnow" end
		UI.ShowDrive("crew")
		return true
	end,
	-- the main window: a real click only, and only where Wuber may open by itself
	main = function()
		if not fromMini() then return false, "notnow" end
		if UI.Show and call(UI.Show, "drive") then
			-- (Drive may be the lit tab already, with one of its pages or sheets over the main page: the small window is up then too)
			D.CloseSheets()
			UI.ShowDrive("console")
			return true
		end
		if not UI.NeedsRestart() then toast(W.L["Driving isn't available here"], "info") end
		return false, "none"
	end,
	-- "Can riders see you?": the six checks and what to fix first
	reach = function()
		if not fromMini() then return false, "notnow" end
		UI.ShowDrive("console")
		return D.ShowSheet("reach")
	end,
	skip = function(arg)
		if D.NamesTook("skip", "mini") then return false, "names" end
		if mini and unread(mini.aboutAt.skip) then return false, "soon" end
		if not stillThere("skip", arg) or dr("CanSkip") ~= true then return again(false, "changed") end
		return again(D.SkipClick(arg.key) ~= nil)
	end,
	gift = function(arg)
		if D.NamesTook("gift", "mini") then return false, "names" end
		if mini and unread(mini.aboutAt.gift) then return false, "soon" end
		if not stillThere("gift", arg) then return again(false, "changed") end
		return again(D.GiftClick(arg.key))
	end,
	-- several riders: their names, for the driver to click the one they mean
	names = function(arg) return D.ShowNames(arg.kind, "mini") end,
	-- a name of that list (one click: a second one before the list is gone does nothing)
	pick = function(arg)
		if not D.NamesPicked() then return false, "soon" end
		if arg.kind == "gift" then return again(D.GiftClick(arg.key, true)) end
		return again(D.SkipClick(arg.key, true) ~= nil)
	end,
	-- (stop) the second click of "Stop helping": the crew of the captain it was drawn for
	leave = function(arg)
		if dr("OnlyClicks") ~= true or type(arg) ~= "table" or dr("CaptainKey") ~= arg.key then return again(false, "changed") end
		dr("LeaveCrew")
		toast(W.L["You left the crew"], "info")
		return again(true)
	end,
	-- the grip: the big button moves (not in a fight: the game would refuse it)
	drag = function()
		if W.InCombat() then
			toast(W.L["Not in combat."], "warn")
			return false, "fight"
		end
		if call(DR.Button.StartDrag) ~= true then return false, "locked" end
		if type(W.db) == "table" then W.db.dragTipSeen = true end
		return true
	end,
	drop = function() call(DR.Button.StopDrag) return true end,
	-- Whisper back, from what the chip said ("on" or "off") to the other
	reply = function(said)
		if said ~= replyState() then return again(false, "changed") end
		if replyHeld() then
			if UI.Show then UI.Show("settings") end
			if UI.OpenSettings then UI.OpenSettings("drive") end
			return true
		end
		if type(DR.SetOpt) == "function" then DR.SetOpt("autoReply", said == "off") else DR.opts().autoReply = said == "off" end
		W.Fire("SETTINGS", "drive.autoReply")
		if type(D.RefreshNow) == "function" then D.RefreshNow() end
		return again(true)
	end,
	-- the crew offer: arg = { from, raid, yes, hide }; waits: from the row, which counts only while that offer waits
	answer = function(arg)
		local waits = DR.pendingOffers[W.Key(arg.from) or "?"]
		if arg.waits and not (waits and (waits.service == "raid") == arg.raid) then return again(false, "changed") end
		if arg.hide then
			W.HideDriver(arg.from)
		end
		if dr("AnswerOffer", arg.from, arg.yes) == false then return again(false, "changed") end -- (the offer is over: nobody joined anything)
		if arg.yes then
			local who = ScreensMod.crewName(arg.from)
			toast(arg.raid and W.Lf("You summon for %s's raid", who) or W.Lf("You're in %s's crew", who), "found")
		end
		D.Refresh(true)
		return true
	end,
}

-- [draw]
-- what the words on it are measured with; another theme, look, font or size counts these on
local FlowMod = W.Mod("Theme.Flow")

-- what(b) -> what the button would do now, asked when the mouse goes down and again at the click: a click that began on something else
-- does nothing
local function sameClick(b, what)
	b:HookScript("OnMouseDown", function() b.downOn = what() end)
	return function()
		local was = b.downOn
		b.downOn = nil
		return was == nil or was == what()
	end
end

---------------------------------------------------------------------------
-- The crew offer (the invited side): one card, one tap
---------------------------------------------------------------------------

local OFFER_W, OFFER_H, OFFER_TOP = 330, 168, -120
local OFFER_TITLE, OFFER_TEXT = 39, 72 -- where the title starts, and the words under a title of one line

-- a button that gets its width from what it stands in and never takes more
local function wide(b, w)
	local box = b.label.wuberBox
	if box then box.min, box.keep = w, true end
	if math.abs((tonumber(b:GetWidth()) or 0) - w) > 0.01 then b:SetWidth(w) end
end

-- (text fit) the bottom row: Hide them, No thanks and Yes, each as wide as its words need; Yes takes up to 124 of what is left. Where
-- all three don't fit whole, No thanks takes 108 or less (76 at least) and its words take two lines, as Hide them may.
local function offerRow(f)
	local room = OFFER_W - 18 - 6 - 8 - 16 -- the card's two sides, the gap before No thanks and the one before Yes
	local function need(fs) return math.ceil(T.FitWidth(fs, fs.wuberText)) end
	local never, no, yes = need(f.never.text) + 4, math.max(108, need(f.no.label) + 38), need(f.yes.label) + 38
	if never + no + yes > room then no = math.max(76, math.min(108, need(f.no.label) + 32)) end
	yes = math.max(yes, math.min(124, room - never - no))
	wide(f.no, no)
	wide(f.yes, yes)
	f.never:SetWidth(math.max(1, room - no - yes))
	T.Fit(f.never.text)
end

local function buildOffer()
	local f = CreateFrame("Frame", "WuberCrewOffer", UIParent)
	f:SetSize(OFFER_W, OFFER_H)
	f:SetFrameStrata("FULLSCREEN_DIALOG")
	f:EnableMouse(true)
	T.Tip(f, W.L["Crew offer"], W.L["A Warlock asks you to help with their summons. Yes or No thanks: nothing changes without your click."])
	f.card = T.Card(f, OFFER_W, OFFER_H, { kind = "float" })
	f.card:SetAllPoints(f)
	local host = f.card
	f.disc = T.Circle(host, 44, "accent", "ARTWORK")
	f.disc:SetPoint("TOPLEFT", f, "TOPLEFT", 18, -18)
	f.icon = T.Icon(host, "summon", 24, "ink", "OVERLAY")
	f.icon:SetPoint("CENTER", f.disc, "CENTER")
	f.kicker = T.Text(host, "caption", "link", "LEFT", "bold")
	f.kicker:SetPoint("TOPLEFT", f, "TOPLEFT", 74, -23) -- (with a title of one line: in the middle of the disc)
	f.kicker:SetWidth(OFFER_W - 90) -- (2.8.2) the card's room right of the disc: a longer line shrinks to it (T.Fit), never past the card
	f.title = T.Text(host, "body", "white", "LEFT", "bold")
	f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 74, -OFFER_TITLE)
	f.title:SetWidth(240)
	T.FitOrWrap(f.title) -- (2.8.2) a long name in a longer language shrinks a notch first, then takes more lines; the words below follow
	f.text = para(host, "caption", "quiet", 294, 3)
	f.text:SetPoint("TOPLEFT", f, "TOPLEFT", 18, -72)
	f.yes = T.Pill(host, W.L["Yes"], "primary", 124, 36)
	f.yes:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 14)
	f.no = T.Pill(host, W.L["No thanks"], "dark", 108, 36)
	f.no:SetPoint("RIGHT", f.yes, "LEFT", -8, 0)
	f.never = CreateFrame("Button", nil, host)
	-- (text fit) the button is as tall as the pills (two lines fit) and as wide as the room from its left to 6 before
	-- No thanks (offerRow), so the click area holds every word
	f.never:SetSize(60, 36)
	f.never:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 18, 14)
	f.never:SetPoint("BOTTOMRIGHT", f.no, "BOTTOMLEFT", -6, 0) -- it ends 6 before No thanks, wherever that pill ends up
	f.never.text = T.Text(f.never, "caption", "quiet", "LEFT", "regular")
	f.never.text:SetPoint("LEFT", f.never, "LEFT", 0, 0)
	f.never.text:SetPoint("RIGHT", f.never, "RIGHT", 0, 0)
	T.Box(f.never.text, f.never, { min = 60, pad = 0, lines = 2, grow = false })
	f.never.text:SetText(W.L["Hide them"])
	local function onClick(b, yes, hide)
		local same = sameClick(b, function() return f.token end) -- (another captain's offer took this one's place under the mouse)
		safeScript(b, "OnClick", function()
			if not same() or unread(f.cameAt) then return end
			local who = f.from
			f.from = nil
			A.FadeOut(f, 0.18)
			if who then UI.Act(Mod, "answer", { from = who, raid = f.raid, yes = yes, hide = hide }) end
		end)
	end
	T.Press(f.never)
	onClick(f.yes, true)
	onClick(f.no, false)
	onClick(f.never, false, true)
	T.Tip(f.yes, W.L["Yes, join"], function()
		if f.raid then return W.L["You summon raiders who ask: your big button casts on the next one. Leave any time from Crew."] end
		return W.L["You'll get a call to click their portal, and their group invites are accepted for you. Leave any time from Crew."]
	end)
	T.Tip(f.no, W.L["No thanks"], W.L["Says no. Nothing changes for you."])
	T.Tip(f.never, W.L["Hide them"], W.L["Says no and hides this player in Wuber: no more offers from them."])
	f:Hide()
	return f
end

local function paintOffer(f, d)
	f.raid = d.raid
	f.kicker:SetText(d.kicker)
	f.title:SetText(d.title)
	f.text:SetText(d.text)
	offerRow(f)
	-- (2.8.2) a long title takes the lines it needs and the words under it move down; the card is as tall as both ask for
	local top = f.title.wuberWrapped and math.max(OFFER_TEXT, OFFER_TITLE + math.ceil(T.FitPart(f.title, 240)) + 10) or OFFER_TEXT
	T.PlaceOnce(f.text, "TOPLEFT", f, "TOPLEFT", 18, -top)
	local words = math.ceil(f.text.paraH or 0) -- (three lines, 49, under a title of one line: the card as it always was)
	local h = (top > OFFER_TEXT or words > 49) and math.max(OFFER_H, top + words + 14 + 36 + 14) or OFFER_H
	f:SetHeight(h)
	f.card:SetHeight(h)
end

---------------------------------------------------------------------------
-- The floating mini console: the top four riders and Pause / Close under the big button
---------------------------------------------------------------------------

local PILL_H = 30 -- Pause and Close: a pill keeps half its height clear at each end of its label
local MAIN_H = 24 -- the line under them: Main window, Skip and Gift ride
local MAIN_LINE = PILL_H + 4 + MAIN_H -- the foot's two lines
local FOOT = 8 + MAIN_LINE -- from the foot's top to the console's bottom edge
local GRIP_W = 22 -- (2.8.0) the drag grip left of Main window: the button and its console move by it, no key held
local MIN_W, ROWS, ROW_H = 240, 4, 48 -- never narrower; the most riders listed; one rider's line with its gap
local TALL = 300 -- the console with all its riders, "+N more" and its foot, as a rule
local MINI_GAP = 10 -- clear space between a pill and the shard gauge
local GAP = 4 -- between the buttons of the second line, as between everything that stands under each other
local PICTURE = 19 -- a pill's small picture and the gap to its words (T.Pill, b:SetSign)
-- Skip and Gift ride without their words: as wide as a button; and as narrow as they get before the console grows
local BARE, LEAST = 34, 24

-- the grip: six dots, no words (its tooltip says what it does). A drag moves the big button; the console follows it
local function gripTone(g, tone)
	for _, d in ipairs(g.dots) do d:SetVertexColor(T.RGB(tone)) end
end
local function buildGrip(f)
	local g = CreateFrame("Button", nil, f)
	g:SetSize(GRIP_W, MAIN_H)
	g.dots = {}
	for i = 0, 5 do
		local d = T.Circle(g, 3, "quiet", "ARTWORK")
		d:SetPoint("CENTER", g, "CENTER", (i % 2 == 0) and -3 or 3, 6 - math.floor(i / 2) * 6)
		g.dots[#g.dots + 1] = d
	end
	T.OnTheme(g, function(self) gripTone(self, "quiet") end)
	g:EnableMouse(true)
	g:RegisterForDrag("LeftButton")
	safeScript(g, "OnEnter", function(self) gripTone(self, "white") end)
	safeScript(g, "OnLeave", function(self) gripTone(self, "quiet") end)
	T.Tip(g, W.L["Drag to move"], W.L["Drag here to move the big button and this console anywhere on your screen. It stays where you leave it."])
	-- the first time: a line under it, until the first drag
	f.gripTip = T.Text(f, "caption", "fare", "LEFT", "bold")
	f.gripTip:SetWidth(284)
	f.gripTip:Hide()
	return g
end

-- Skip's picture: "next track", two arrow heads and a bar. It takes what a pill asks of its picture (SetVertexColor).
local function nextSign(parent)
	local g = CreateFrame("Frame", nil, parent)
	g:SetSize(14, 14)
	g.parts = { T.Icon(g, "chevron", 11, "white", "ARTWORK"), T.Icon(g, "chevron", 11, "white", "ARTWORK"), T.Line(g, "white", 1) }
	g.parts[1]:SetPoint("CENTER", g, "CENTER", -4, 0)
	g.parts[2]:SetPoint("CENTER", g, "CENTER", 0.5, 0)
	g.parts[3]:ClearAllPoints()
	g.parts[3]:SetSize(1.5, 9)
	g.parts[3]:SetPoint("CENTER", g, "CENTER", 5, 0)
	function g.SetVertexColor(self, r, gg, b, a)
		for _, p in ipairs(self.parts) do p:SetVertexColor(r, gg, b, a) end
	end
	return g
end
-- Skip and Gift ride: a button with a picture and its word, or the picture alone (b.icon, coloured by the pill). picture(parent): makes one
local function buildAct(f, name, picture)
	local b = T.Pill(f, "", "dark", BARE, MAIN_H)
	b.signs = { [name] = picture(b) }
	b.signs[name]:Hide()
	b.icon = picture(b)
	b.icon:SetPoint("CENTER", b, "CENTER", 0, 0)
	b.signOf, b.shown = name, {}
	b:Repaint()
	return b
end
local function giftSign(parent) return T.Icon(parent, "gift", 14, "white", "ARTWORK") end

-- "! Riders see "Group full"": a strip in the colour of a warning in the place of "YOU ARE OPEN", as high as that line, so no rider
-- moves; a click opens the check sheet
local NOTE = { "title", "sign", "tone", "tip", "level" }
local NOTE_KIND = { warn = "gold", bad = "alert" }
local function buildNote(f)
	local b = CreateFrame("Button", nil, f)
	b:SetSize(284, 22)
	b.surface = T.Surface(b, "gold")
	b.disc = T.Circle(b, 14, "quiet", "ARTWORK", 1)
	b.bang = T.Text(b, "caption", "quiet", "CENTER", "bold")
	b.bang:SetPoint("CENTER", b.disc, "CENTER", 0, 0)
	b.title = T.Text(b, "sub", "white", "LEFT", "bold")
	b.go = T.Icon(b, "chevron", 10, "quiet", "ARTWORK")
	T.Press(b)
	T.Tip(b, function(self) return self.wuberShown and self.wuberShown.title end, function(self) return self.wuberShown and self.wuberShown.tip end)
	safeScript(b, "OnClick", function() UI.Act(Mod, "reach") end)
	b.fitted = {}
	b:Hide()
	return b
end
local function paintNote(b, d, width)
	local changed = T.Changed(b, d, NOTE)
	if changed then
		b.title:SetText(d.title)
		b.surface:SetKind(NOTE_KIND[d.level] or "gold")
		b.bang:SetText(d.sign)
		local seen = W.Mod("UI.Driver.Reach").SignRGB -- (whose words these are)
		b.bang:SetTextColor(seen(d.tone))
		b.disc:SetVertexColor(seen(d.tone, 0.22))
		if b.wuberTipShown then T.RefreshTip(b) end
	end
	if other(b.fitted, width, FlowMod.mark, T.textEpoch, b:GetEffectiveScale()) or changed then
		b:SetWidth(width)
		local h = T.FitPart(b.title, width - 25 - 20)
		T.PlaceOnce(b.title, "TOPLEFT", b, "TOPLEFT", 25, -3)
		T.PlaceOnce(b.disc, "RIGHT", b.title, "LEFT", -4, 0)
		T.PlaceOnce(b.go, "RIGHT", b, "RIGHT", -8, 0)
		b.high = h + 6
		b:SetHeight(b.high)
	end
	b:Show()
	return b.high
end

local function buildMini()
	local f = CreateFrame("Frame", "WuberDriveMini", UIParent)
	f:SetSize(300, 60)
	f:SetFrameStrata("MEDIUM")
	f:SetClampedToScreen(true)
	f.surface = T.Surface(f, "float")
	f.bg = f.surface.fill
	T.OnTheme(f, function(self) self.dirty = true end)
	f.seen, f.kept, f.lay, f.laySeen = {}, {}, {}, {}
	f.about, f.aboutAt = { skip = "", gift = "" }, {} -- whom Skip and Gift ride were about when they were last drawn, and since when
	f.pause = T.Pill(f, W.L["Pause"], "dark", 136, PILL_H)
	f.close = T.Pill(f, W.L["Stop driving"], "dark", 136, PILL_H)
	local same = sameClick(f.close, function() return f.close.label.wuberText end)
	safeScript(f.close, "OnClick", function(self)
		if not same() or not self.act or unread(self.usedAt) then return end -- (Stop driving stands where Open stood: a double click is one click)
		self.usedAt = now()
		UI.Act(Mod, self.act, self.label.wuberText)
	end)
	T.Tip(f.close, function() return f.close.label.wuberText end, closeTip)
	f.stop = T.Pill(f, "", "dark", 136, PILL_H) -- (who only clicks: in the place of Pause and Stop driving)
	f.stop:Hide()
	f.main = T.Pill(f, W.L["Main window"], "dark", 100, MAIN_H)
	f.skip, f.gift = buildAct(f, "next", nextSign), buildAct(f, "gift", giftSign)
	f.more = T.Text(f, "caption", "quiet", "CENTER", "medium")
	f.run = T.Text(f, "caption", "fare", "CENTER", "medium")
	f.run:Hide()
	f.grip = buildGrip(f)
	safeScript(f.grip, "OnDragStop", function() UI.Act(Mod, "drop") end)
	f:Hide()
	return f
end

-- (design 3) The foot holds its words whole in the button's width: two equal pills where both labels fit in them; else each is as
-- wide as its own label needs (the label, half the pill's height clear at each end, 2 spare) and they share what is left. Only when even
-- that is wider than the button does the console (and its rows) take the wider measure, centred on the button (anchorMini).
-- The second line: grip, Main window, Skip, Gift ride. The last two say their words with their pictures where that fits, else their words,
-- else they are pictures; it hangs on the language and the width alone, so nothing moves when a rider comes or goes.
local function layFoot(f, d, base, gripRoom, gw, gap, chipW)
	local lay = f.lay
	local pauseWord = d.pause and d.pause.label or false
	if not other(f.laySeen, base, gripRoom, gw, gap, chipW, pauseWord, d.stop and d.stop.label or d.toggle.label, FlowMod.mark, T.textEpoch, f:GetEffectiveScale()) then return lay end
	local label = f.pause.label
	-- (text fit, rows that flow) each word as the game draws it, with the kit's margin (T.FitWidth): in the client's own
	-- font (Russian, Korean, Chinese) the Latin font table said too little and 'Продолжить' was cut
	local function need(word)
		local n = T.poppins == false and N((T.FitWidth(label, word))) or nil
		return math.ceil(n or N(T.MeasureText(word, label.wuberBase or "sub", label.wuberWeight)) or 0) + PILL_H + 2
	end
	local function small(b, word) return math.ceil(N((T.FitWidth(b.label, word))) or 0) + MAIN_H end
	local w = base
	local pw, cw = 0, 0
	if d.stop then
		w = math.max(w, 16 + math.max(need(d.stop.label), d.stop.sure and need(d.stop.sure) or 0), 16 + gripRoom + small(f.main, d.main.label))
		lay.how, lay.pauseW, lay.skipW, lay.giftW = "none", 0, 0, 0
		lay.closeW, lay.mainW, lay.w, lay.grow = w - 16, w - 16 - gripRoom, w, w - base
		return lay
	end
	if d.pause then
		pw, cw = need(pauseWord), need(d.toggle.label)
		if math.max(pw, cw) > math.floor((w - 16 - 2 * gap - gw) / 2) then w = math.max(w, 16 + 2 * gap + gw + pw + cw) end
	end
	local mainNeed = small(f.main, d.main.label)
	w = math.max(w, 16 + gripRoom + mainNeed + 2 * (GAP + LEAST), chipW + 16)
	local each = math.floor((w - 16 - 2 * gap - gw) / 2)
	lay.pauseW, lay.closeW = each, each
	if not d.pause then
		lay.closeW = w - 16 - gw - gap
	elseif math.max(pw, cw) > each then
		local spare = math.floor((w - (16 + 2 * gap + gw + pw + cw)) / 2)
		lay.pauseW, lay.closeW = pw + spare, cw + spare
	end
	local room = w - 16 - gripRoom - mainNeed - 2 * GAP
	local s, g = small(f.skip, d.skip.label) + 2, small(f.gift, d.gift.label) + 2
	if s + g + 2 * PICTURE <= room then
		lay.how, s, g = "both", s + PICTURE, g + PICTURE
	elseif s + g <= room then
		lay.how = "words"
	else
		lay.how = "picture"
		s = math.max(LEAST, math.min(BARE, math.floor(room / 2)))
		g = s
	end
	lay.skipW, lay.giftW, lay.mainW = s, g, w - 16 - gripRoom - 2 * GAP - s - g
	lay.w, lay.grow = w, w - base
	return lay
end

-- one of the two: its offer, said as there is room for
local function paintAct(b, o, how, w)
	if not o then return b:Offer(nil, Mod) end
	wide(b, w)
	local s = b.shown
	s.label = how ~= "picture" and o.label or ""
	s.icon = how == "both" and b.signOf or nil
	s.act, s.arg, s.off, s.tipTitle, s.tip = o.act, o.arg, o.off, o.tipTitle, o.tip
	setShown(b.icon, how == "picture")
	b:Offer(s, Mod)
end

local ACTS = { "pause", "main", "skip", "gift", "stop", "how", "pauseW", "mainW", "skipW", "giftW" }
local function paintFoot(f, d, lay, y, gripOn, gw)
	d.how, d.pauseW, d.mainW, d.skipW, d.giftW = lay.how, lay.pauseW, lay.mainW, lay.skipW, lay.giftW
	if T.Changed(f, d, ACTS) then
		if d.pause then wide(f.pause, lay.pauseW) end
		f.pause:Offer(d.pause, Mod)
		if d.stop then wide(f.stop, lay.closeW) end
		f.stop:Offer(d.stop, Mod)
		wide(f.main, lay.mainW)
		f.main:Offer(d.main, Mod)
		paintAct(f.skip, d.skip, lay.how, lay.skipW)
		paintAct(f.gift, d.gift, lay.how, lay.giftW)
	end
	setShown(f.close, not d.stop)
	if d.stop then
		setShown(f.grip, gripOn)
		T.PlaceOnce(f.stop, "TOPLEFT", f, "TOPLEFT", 8, -y)
		if gripOn then T.PlaceOnce(f.grip, "TOPLEFT", f, "TOPLEFT", 8, -(y + PILL_H + 4)) end
		T.PlaceOnce(f.main, "TOPRIGHT", f, "TOPRIGHT", -8, -(y + PILL_H + 4))
		return
	end
	f.close.act = d.toggle.act
	wide(f.close, lay.closeW)
	local style = d.toggle.gold and "primary" or "dark"
	if f.close.style ~= style then f.close:SetStyle(style) end
	if f.close.label.wuberText ~= d.toggle.label then
		f.close:SetLabel(d.toggle.label)
		if f.close.wuberTipShown then T.RefreshTip(f.close) end
	end
	T.PlaceOnce(f.pause, "TOPLEFT", f, "TOPLEFT", 8, -y)
	T.PlaceOnce(f.close, "TOPRIGHT", f, "TOPRIGHT", -8, -y)
	-- the gauge stands in the middle of the room between the pills; closed: gauge | Open
	local gx = d.pause and math.floor((8 + lay.pauseW + lay.w - 8 - lay.closeW) / 2 + 0.5) or 8 + math.floor(gw / 2 + 0.5)
	T.PlaceOnce(f.fuel, "CENTER", f, "TOPLEFT", gx, -(y + PILL_H / 2))
	-- (20 Nov hotfix) the gauge draws above the pills, so a pill can never cover the shard count
	local level = (tonumber(f.pause:GetFrameLevel()) or 0) + 3
	if f.fuel:GetFrameLevel() ~= level then f.fuel:SetFrameLevel(level) end
	local under = -(y + PILL_H + 4)
	setShown(f.grip, gripOn)
	if gripOn then T.PlaceOnce(f.grip, "TOPLEFT", f, "TOPLEFT", 8, under) end
	T.PlaceOnce(f.gift, "TOPRIGHT", f, "TOPRIGHT", -8, under)
	T.PlaceOnce(f.skip, "TOPRIGHT", f, "TOPRIGHT", -(8 + lay.giftW + GAP), under)
	T.PlaceOnce(f.main, "TOPRIGHT", f, "TOPRIGHT", -(8 + lay.giftW + lay.skipW + 2 * GAP), under)
end

-- one line of words over the foot -> the y under it
local function line(f, fs, words, y, width, x)
	if not words then
		fs:Hide()
		return y
	end
	fs:SetWidth(width)
	T.PlaceOnce(fs, x and "TOPLEFT" or "TOP", f, x and "TOPLEFT" or "TOP", x or 0, -y)
	if fs.wuberText ~= words then fs:SetText(words) end
	fs:Show()
	return y + 16
end

---------------------------------------------------------------------------
-- (3.0.0) The names behind Skip and Gift ride (when and where they stand: below)
---------------------------------------------------------------------------
local LIST = { air = 6, gap = 4, row = 40, least = 170, most = 320 }

local function buildNames()
	local f = CreateFrame("Frame", "WuberNames", UIParent)
	f:SetSize(LIST.least, 100)
	f:EnableMouse(true)
	T.Surface(f, "float")
	-- (a glass look's fill lets a little through: the words it lies over would shine between its own)
	f.under = T.Wash(f, "card", "float.radius", "BACKGROUND", -8)
	local function paint() f.under:SetColor(T.Look("float.fill"), 1) end
	paint()
	T.OnTheme(f.under, paint)
	f.signs = { skip = nextSign(f), gift = giftSign(f) }
	for _, s in pairs(f.signs) do s:SetPoint("TOPLEFT", f, "TOPLEFT", LIST.air + 8, -(LIST.air + 5)) end
	f.title = T.Text(f, "sub", "white", "LEFT", "bold")
	f.title:SetPoint("LEFT", f.signs.gift, "RIGHT", 7, 0)
	f.more = T.Text(f, "caption", "quiet", "CENTER", "medium")
	f.rows = {}
	f:Hide()
	return f
end

-- (before it is shown: what stands there stays as it is until it closes) most: as many names as there is room for, the rest is counted
local function paintNames(f, d, most)
	local count = math.min(#d.items, most or #d.items)
	local more = moreNames(d.left + #d.items - count, d.from)
	for kind, s in pairs(f.signs) do setShown(s, kind == d.kind) end
	f.title:SetText(d.title)
	f.more:SetText(more or "")
	local function need(fs, words) return N((T.FitWidth(fs, words))) or 0 end
	local w = math.max(LIST.least, need(f.title, d.title) + 2 * LIST.air + 36, need(f.more, more) + 2 * LIST.air + 8)
	for i = 1, count do
		local it = d.items[i]
		local r = f.rows[i] or T.ListButton(f, LIST.least, LIST.row, " ", " ")
		f.rows[i] = r
		r:Offer(it.offer, Mod)
		w = math.max(w, math.max(need(r.label, it.offer.label), need(r.sub, it.offer.foot)) + 30 + 2 * LIST.air)
	end
	w = math.ceil(math.min(LIST.most, w))
	f.title:SetWidth(w - 2 * LIST.air - 30)
	f.more:SetWidth(w - 2 * LIST.air)
	local y = LIST.air + 26
	for i, r in ipairs(f.rows) do
		if i <= count then
			local h = r:Fit(w - 2 * LIST.air)
			T.PlaceOnce(r, "TOPLEFT", f, "TOPLEFT", LIST.air, -y)
			y = y + h + LIST.gap
		else
			r:Offer(nil)
		end
	end
	if more then
		T.PlaceOnce(f.more, "TOP", f, "TOP", 0, -y)
		y = y + 16
	end
	setShown(f.more, more ~= nil)
	f:SetSize(w, y - LIST.gap + LIST.air)
end

-- [end]
D.ReplyChipState, D.ReplyChipBlocked = replyState, replyHeld

---------------------------------------------------------------------------
-- (3.0.0) The list of names behind Skip and Gift ride. A rider was summoned, the next one waits, and the button was about the next one: a
-- gift or a skip went to somebody the driver did not mean. With several riders the click shows their names beside the button, and a click
-- on a name does it. A click elsewhere, Escape or the button again closes the list, and so does whatever takes the button off the screen.
-- It stands clear of the big button, and where it opened: neither the console nor a rider who comes or goes moves a name under the mouse.
-- Nothing in it is secure: it opens and works in a fight.
---------------------------------------------------------------------------
local namesAway
do
	local GONE = 0.45 -- after a click on a name the list still takes the mouse as long: the second half of a double click hits nothing under it
	local OFF = 4 -- between the list and what it stands beside
	local names
	local rank = W.Mod("UI.Kit").StrataRank

	-- left, bottom, right, top on the screen, whatever the frame's scale; nil: it is not there
	local function box(f)
		if type(f) ~= "table" or W.Plain(Try(f, "IsVisible")) ~= true then return nil end
		local l, b, r, t, s = N(Try(f, "GetLeft")), N(Try(f, "GetBottom")), N(Try(f, "GetRight")), N(Try(f, "GetTop")), N(Try(f, "GetEffectiveScale"))
		if l and b and r and t and s then return l * s, b * s, r * s, t * s end
	end
	local function touches(f, l, b, r, t)
		local fl, fb, fr, ft = box(f)
		return fl ~= nil and l ~= nil and l < fr - 0.5 and r > fl + 0.5 and b < ft - 0.5 and t > fb + 0.5
	end

	-- (Escape) The list has a place of its own among what Escape closes, and the window's too while it is open: the first Escape closes the
	-- list, the next one the window. Swapped in place, and given back a moment later: the game walks that table while the frames hide.
	local WINDOWS = { WuberFrame = true, WuberDriveFrame = true }
	local seats = {} -- [place] = the window's name
	local function escapes(on)
		local list = rawget(_G, "UISpecialFrames")
		if type(list) ~= "table" or W.GamepadUI() then return end
		for i, name in pairs(seats) do
			seats[i] = nil
			local there = false
			for k = 1, #list do there = there or list[k] == name end
			if list[i] == "WuberNames" then list[i] = name elseif not there then list[#list + 1] = name end
		end
		if not on then return end
		local known = false
		for i = 1, #list do
			known = known or list[i] == "WuberNames"
			if WINDOWS[list[i]] then seats[i], list[i] = list[i], "WuberNames" end
		end
		if not known then list[#list + 1] = "WuberNames" end
	end

	local function make()
		local f = buildNames()
		f.hooked = {}
		f:HookScript("OnHide", function()
			f.on, f.picked = nil, nil
			f:SetAlpha(1)
			W.After(0, function() if not f:IsShown() then escapes(false) end end)
		end)
		UI.Cover(f, true) -- (an invisible button of the page under it gives way to it)
		return f
	end

	-- Beside the console (big button and all): under it, right, left, over it, whichever side holds the list whole, moved along that side as far
	-- as the screen's edge asks. At the Drive tab's button: right of it, else left of the window. Never on the big button, nor on its own
	-- (the second half of a double click would hit a name). pushed: no place holds it, so the edge may push it over the rest. -> is there one
	local function place(f, on, root, from, pushed)
		local ue, s = N(UIParent:GetEffectiveScale()) or 1, N(f:GetEffectiveScale()) or 1
		local w, h, off = f:GetWidth() * s, f:GetHeight() * s, OFF * (N(Try(on, "GetEffectiveScale")) or 1)
		local wide, high = UIParent:GetWidth() * ue, UIParent:GetHeight() * ue
		local _, _, r, t = box(on)
		local rl, rb, rr, rt = box(root)
		if not r or not rl or not pushed and (w > wide + 0.5 or h > high + 0.5) then return false end
		local spots -- { x, y, along: the way it may move }
		if from == "page" then
			spots = { { r + off, t - h, "y" }, { rl - off - w, t - h, "y" } }
		else
			local bl, bb, br, bt = box(DR.button)
			local l, b = math.min(rl, bl or rl), math.min(rb, bb or rb)
			spots = { { r - w, b - off - h, "x" }, { math.max(rr, br or rr) + off, rb, "y" }, { l - off - w, rb, "y" }, { r - w, math.max(rt, bt or rt) + off, "x" } }
		end
		for _, p in ipairs(spots) do
			local x, y = math.max(0, math.min(p[1], wide - w)), math.max(0, math.min(p[2], high - h))
			local held = (p[3] == "x" or math.abs(x - p[1]) < 0.5) and (p[3] == "y" or math.abs(y - p[2]) < 0.5)
			if (held or pushed) and not touches(on, x, y, x + w, y + h) and not touches(DR.button, x, y, x + w, y + h) then
				f:ClearAllPoints()
				f:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x / s, y / s)
				return true
			end
		end
		return false
	end
	-- Drawn as large as its button. Where that fits on no side (a large window on a small screen) it is drawn smaller, no smaller than the
	-- usual size; only then it holds fewer names.
	local FEWEST = 2
	local function lay(f, d, on, root, from)
		local size = (N(Try(on, "GetEffectiveScale")) or 1) / (N(UIParent:GetEffectiveScale()) or 1)
		local function try(scale, most, pushed)
			if math.abs((N(f:GetScale()) or 1) - scale) > 0.0001 then
				f:SetScale(scale)
				T.Resized(f)
			end
			paintNames(f, d, most)
			return place(f, on, root, from, pushed)
		end
		local least = math.min(1, size)
		for step = 0, 19 do
			local scale = math.max(least, size * (1 - step * 0.05))
			if try(scale) then return true end
			if scale == least then break end
		end
		for most = #d.items - 1, FEWEST, -1 do
			if try(least, most) then return true end
		end
		return try(least, FEWEST, true)
	end

	-- the button the list belongs to: the console's own here, or the one at the end of the Drive tab's status line
	local function owner(kind, from)
		if from == "mini" then return mini and mini[kind] end
		return D.ui and D.ui.console and D.ui.console.skip
	end
	local function up() return names ~= nil and names:IsShown() and not names.picked end

	-- A click on the button whose list is open: it closes the list, whatever the button says by now (the second half of the double click
	-- that opened it: the list stays) -> true. False: no list is open there.
	function D.NamesTook(kind, from)
		if not up() or names.on ~= owner(kind, from) then return false end
		if not unread(names.openedAt) then names:Hide() end
		return true
	end

	function D.ShowNames(kind, from)
		if D.NamesTook(kind, from) then return true end
		local on = owner(kind, from)
		local d = Mod.Data({ view = "names", kind = kind, from = from })
		if not on or not d.items[1] then
			toast(W.L["That has just changed. Look again."], "warn")
			D.Refresh(true)
			Mod.Again()
			return false, "changed"
		end
		names = names or make()
		local f = names
		f:Hide()
		-- whatever takes the button off the screen takes the list with it
		local root, at = on, on
		while at and at ~= UIParent do
			if not f.hooked[at] then
				f.hooked[at] = true
				at:HookScript("OnHide", function() f:Hide() end)
			end
			root, at = at, at:GetParent()
		end
		if not lay(f, d, on, root, from) then return false, "room" end
		f:SetFrameStrata(rank(on:GetFrameStrata()) >= rank("FULLSCREEN_DIALOG") and "TOOLTIP" or "FULLSCREEN_DIALOG")
		f:SetFrameLevel(math.min(9000, on:GetFrameLevel() + 150))
		f.on, f.openedAt = on, now()
		escapes(true)
		A.FadeIn(f, 0.12)
		return true
	end

	-- a name was clicked: the list goes, and takes no other click on its way -> false when one was clicked already
	function D.NamesPicked()
		if not up() then return false end
		local f, token = names, {}
		f.picked = token
		A.FadeOut(f, 0.18, nil, true)
		W.After(GONE, function() if f.picked == token then f:Hide() end end)
		return true
	end

	-- the big button came to stand where the list is
	function namesAway()
		if up() and touches(DR.button, box(names)) then names:Hide() end
	end
	W.On("GLOBAL_MOUSE_DOWN", function()
		if up() and not names:IsMouseOver() and not names.on:IsMouseOver() then names:Hide() end
	end)
end

---------------------------------------------------------------------------
-- (2.9.0) GLOW UP on the console: one chip (the tier's badge, its name, the minutes left on the road) and its tooltip,
-- the whole meter (the tier, ten bars with the four tier marks, the progress line, the fade line). Nothing while the
-- glow is off, closed, the setting "Show my GLOW UP" is off, or the console is in raid mode. Painted by the floating console
-- here (updateMini) and by the Drive tab's console (UI.Driver.Draw D.DrawGlowChip).
---------------------------------------------------------------------------
do
	local CHIP_H, BADGE = 22, 18
	-- one bar of the meter: a flat inline texture, tall at a tier's mark ({ height, r, g, b } 0..255)
	local BAR = "|TInterface\\Buttons\\WHITE8X8:%d:4:0:0:8:8:0:8:0:8:%d:%d:%d|t"
	local function rgb255(token)
		local r, g, b = T.RGB(token)
		return math.floor((N(r) or 1) * 255 + 0.5), math.floor((N(g) or 1) * 255 + 0.5), math.floor((N(b) or 1) * 255 + 0.5)
	end
	-- the ten bars, filled to bars, each tier's mark taller, a gap after each mark
	function D.GlowMeter(bars)
		local G = W.GLOW
		bars = math.max(0, math.min(G.MAX, N(bars) or 0))
		local mark = {}
		for _, b in ipairs(G.TIERS) do mark[b] = true end
		local gr, gg, gb = rgb255("gold")
		local dr_, dg, db_ = rgb255("line")
		local out = {}
		for i = 1, G.MAX do
			if i <= bars then
				out[#out + 1] = BAR:format(mark[i] and 14 or 9, gr, gg, gb)
			else
				out[#out + 1] = BAR:format(mark[i] and 14 or 9, dr_, dg, db_)
			end
			if mark[i] and i < G.MAX then out[#out + 1] = "  " end
		end
		return table.concat(out)
	end
	-- D.GlowChip(parent) -> the chip (hidden); D.PaintGlowChip(chip, info) -> width, height
	function D.GlowChip(parent)
		local b = CreateFrame("Frame", nil, parent)
		b:SetSize(120, CHIP_H)
		b.fill = T.PillFill(b, "raised", CHIP_H, "BACKGROUND", 0) -- a solid panel: the words never sit on a glow
		b.badge = b:CreateTexture(nil, "ARTWORK")
		b.badge:SetSize(BADGE, BADGE)
		b.badge:SetPoint("LEFT", b, "LEFT", 4, 0)
		b.text = T.Text(b, "caption", "gold", "LEFT", "bold")
		b:EnableMouse(true)
		b.painted = {}
		T.Tip(b, function()
			local info = D.GlowChipInfo()
			return info and tierName(N(info.tier) or 0) or nil
		end, function()
			local info = D.GlowChipInfo()
			return info and D.GlowTipLines(info) or nil
		end)
		b:Hide()
		return b
	end
	function D.PaintGlowChip(b, info)
		b.sig = D.GlowChipSig(info)
		if not other(b.painted, b.sig, FlowMod.mark, T.textEpoch, b:GetEffectiveScale()) then return b:GetWidth(), CHIP_H end
		local fx = W.FX
		local badge = false
		if type(fx) == "table" and type(fx.GlowBadge) == "function" then
			local okB, res = pcall(fx.GlowBadge, b.badge, N(info.tier) or 0)
			badge = okB and res ~= false
		end
		setShown(b.badge, badge)
		local words = D.GlowChipText(info)
		local side = badge and 8 or 10
		local left = badge and (side + BADGE + 4) or side
		local tw = math.ceil(N((T.FitWidth(b.text, words))) or N(T.MeasureText(words, "caption", "bold")) or 60) + 2
		-- (the room kept for a wider client font stands on both sides, not all behind the words)
		local spare = math.max(0, math.floor((tw - (N(T.TextWidth(b.text, words)) or tw)) / 2))
		T.PlaceOnce(b.badge, "LEFT", b, "LEFT", side + spare, 0)
		T.PlaceOnce(b.text, "LEFT", b, "LEFT", left + spare, 0)
		b.text:SetWidth(tw)
		b.text:SetText(words)
		local w = left + tw + 10
		b:SetSize(w, CHIP_H)
		if b.wuberTipShown then T.RefreshTip(b) end
		return w, CHIP_H
	end
end

---------------------------------------------------------------------------
-- Whisper back one-click chip (2.6.3, step 14d)
---------------------------------------------------------------------------

local function chipTextWidth(fs, word)
	local w = math.max(N(T.TextWidth(fs, word)) or 0, N(T.FitWidth(fs, word)) or 0)
	return w > 0 and w or T.MeasureText(word, "caption", "medium")
end

function D.ReplyChip(parent)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(120, 20)
	T.Press(b)
	b.fill = T.PillFill(b, "accent", 20, "BACKGROUND", 0)
	local parts = {}
	local coords = { { 0, 0.25 }, { 0.25, 0.75 }, { 0.75, 1 } }
	for i = 1, 3 do
		local t = b:CreateTexture(nil, "BORDER")
		t:SetTexture(T.MEDIA .. "pill_outline")
		t:SetTexCoord(coords[i][1], coords[i][2], 0, 1)
		parts[i] = t
	end
	parts[1]:SetPoint("TOPLEFT", b, "TOPLEFT")
	parts[1]:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT")
	parts[1]:SetWidth(10)
	parts[3]:SetPoint("TOPRIGHT", b, "TOPRIGHT")
	parts[3]:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT")
	parts[3]:SetWidth(10)
	parts[2]:SetPoint("TOPLEFT", parts[1], "TOPRIGHT")
	parts[2]:SetPoint("BOTTOMRIGHT", parts[3], "BOTTOMLEFT")
	b.edge = parts
	b.tick = T.Icon(b, "check", 12, "white", "ARTWORK")
	b.tick:SetPoint("LEFT", b, "LEFT", 7, 0)
	b.label = T.Text(b, "caption", "white", "LEFT", "medium")
	b.painted = {}
	-- on: a tint of violet with a violet edge, as everything that is chosen; off: grey
	function b.Paint(self)
		local state = D.ReplyChipState()
		if not state then
			self:Hide()
			return false
		end
		if not other(self.painted, state, FlowMod.mark, T.textEpoch, self:GetEffectiveScale()) then return true end
		local on = state == "on"
		self.state = state
		local word = on and W.L["Whisper back: on"] or W.L["Whisper back: off"]
		local r, g, bl = T.RGB(on and "accent" or "muted")
		self.fill:SetColor({ r, g, bl, on and 0.2 or 0.1 })
		for _, p in ipairs(self.edge) do p:SetVertexColor(r, g, bl, 0.9) end
		self.tick:SetVertexColor(T.RGB("white"))
		self.tick:SetShown(on)
		self.label:SetText(word)
		self.label:SetTextColor(T.RGB(on and "white" or "quiet"))
		-- (the room kept for a wider client font stands on both sides of the words, not all behind them)
		local wide = math.ceil(chipTextWidth(self.label, word))
		local spare = math.max(0, math.floor((wide - (N(T.TextWidth(self.label, word)) or wide)) / 2))
		T.PlaceOnce(self.tick, "LEFT", self, "LEFT", 7 + spare, 0)
		T.PlaceOnce(self.label, "LEFT", on and self.tick or self, on and "RIGHT" or "LEFT", on and 4 or 10 + spare, 0)
		self:SetWidth(wide + (on and 33 or 20))
		return true
	end
	local same = sameClick(b, function() return b.state end)
	safeScript(b, "OnClick", function(self)
		if same() then UI.Act(Mod, "reply", self.state) end
	end)
	T.Tip(b, W.L["Whisper back to public requests"], W.L["Whispers once to a clear public request for your place. Once an hour per person; never in combat, an instance or a ride."] .. "\n" .. W.L["Click to switch."])
	b:Paint()
	return b
end

function D.PlaceReplyChip(v, c, y, pad, slotW)
	if not v.replyChip then v.replyChip = D.ReplyChip(c) end
	local availW = (N(c:GetWidth()) or (slotW + 2 * pad)) - 2 * pad
	local headText = Try(v.qhead, "GetText") or ""
	local headW = math.ceil(math.max(N(Try(v.qhead, "GetStringWidth")) or 40, N(T.FitWidth(v.qhead, headText)) or 0))
	local countText = Try(v.qcount, "GetText") or ""
	local countNeed = countText ~= "" and math.ceil(math.max(N(Try(v.qcount, "GetStringWidth")) or 0, N(T.FitWidth(v.qcount, countText)) or 0)) or 0
	local chipW, extraY, sameRow = 0, 0, false
	if v.replyChip then
		local chipOn = v.replyChip:Paint()
		if chipOn then
			local rawW = math.ceil(N(v.replyChip:GetWidth()) or 0)
			local needW = 4 + headW + (countNeed > 0 and (8 + countNeed) or 0) + 8 + rawW
			v.replyChip:ClearAllPoints()
			if needW <= availW then
				v.replyChip:SetPoint("TOPRIGHT", c, "TOPRIGHT", -pad, -y)
				chipW = rawW + 8
				sameRow = true
			else
				v.replyChip:SetPoint("TOPLEFT", c, "TOPLEFT", pad + 4, -(y + 22))
				extraY = math.ceil(N(v.replyChip:GetHeight()) or 20) + 6
			end
		end
		v.replyChip:SetShown(chipOn == true)
	end
	local countRoom = math.max(20, availW - 4 - headW - (sameRow and 6 or 8) - chipW)
	v.qcount:ClearAllPoints()
	v.qcount:SetPoint("LEFT", v.qhead, "RIGHT", sameRow and 6 or 8, 0)
	v.qcount:SetWidth(math.min(200, countRoom))
	v.qcount.wuberRoom = math.min(200, countRoom)
	return countRoom, extraY
end

---------------------------------------------------------------------------
-- The crew offer's place and its time on the screen
---------------------------------------------------------------------------

local offerSeq = 0

-- (issue 102, 108) the big summon button, its console, and any full-screen dialog at the same spot,
-- while they show: boxes { left, right, bottom, top } in UIParent units, for the card to keep off
local function addBox(out, ue, g)
	if type(g) == "table" and W.Plain(Try(g, "IsVisible")) then
		local l, r, b, t = N(Try(g, "GetLeft")), N(Try(g, "GetRight")), N(Try(g, "GetBottom")), N(Try(g, "GetTop"))
		local e = N(Try(g, "GetEffectiveScale"))
		if l and r and b and t and e and r > l and t > b then
			local k = e / ue
			out[#out + 1] = { l * k, r * k, b * k, t * k }
		end
	end
end
local function buttonBoxes(icon)
	local out = {}
	local ue = N(Try(UIParent, "GetEffectiveScale"))
	if not (ue and ue > 0) then return nil end
	for _, name in ipairs({ "WuberDriveButton", "WuberDriveMini", "WuberTipCard", "WuberDriveFrame", "WuberFrame" }) do
		addBox(out, ue, rawget(_G, name))
	end
	addBox(out, ue, st.pop)
	addBox(out, ue, rawget(_G, "WuberWeeklyCard"))
	if icon then addBox(out, ue, icon) end
	return #out > 0 and out or nil
end

-- at the top of the screen, unless the chat frame is there (a UI pack moved it);
-- or an action bar or the party frames; (issue 102) or the big button and its console
local function placeOffer(f)
	local x, y = 0, OFFER_TOP
	local OFFER_H = f:GetHeight() or OFFER_H
	local sw, sh = N(Try(UIParent, "GetWidth")), N(Try(UIParent, "GetHeight"))
	local away = UI.ClearOfHud or UI.ClearOfChat
	if sw and sh and type(away) == "function" then
		local l0, b0 = sw / 2 - OFFER_W / 2, sh + OFFER_TOP - OFFER_H
		-- (off the minimap button too, where there is such a place: half of it looked out from behind the card's corner)
		local l, b, moved, clear = away(l0, b0, OFFER_W, OFFER_H, buttonBoxes(UI.state and UI.state.minimap), true)
		if not clear then l, b, moved = away(l0, b0, OFFER_W, OFFER_H, buttonBoxes(), true) end
		if moved then x, y = l + OFFER_W / 2 - sw / 2, b + OFFER_H - sh end
	end
	f:ClearAllPoints()
	f:SetPoint("TOP", UIParent, "TOP", x, y)
end

-- The pages show the question while the card does not (waitingData): drawn again when that changes. (Console draws itself on every DRIVE.)
local rowFor
local function rowChanged()
	local is = not cardUp() and next(DR.pendingOffers) or nil
	if rowFor == is then return end
	rowFor = is
	D.Refresh(true)
	if UI.IsShown and UI.IsShown() then UI.Refresh(true) end
end

function UI.CrewOffer(fromName, service, resume)
	local d = Mod.Data({ view = "offer", from = fromName, service = service })
	if not d then return false end
	offerSeq = offerSeq + 1
	offerCard = offerCard or buildOffer()
	local f = offerCard
	f.from, f.service, f.cameAt = S(fromName), S(service), now()
	paintOffer(f, d)
	placeOffer(f)
	f:SetAlpha(1)
	A.FadeIn(f, 0.2)
	A.Move(f, 0, 30, 0.26)
	if not resume and not (W.db and (W.db.driverSounds == "fares" or W.db.driverSounds == "off")) then W.Sound("found") end
	local token = (f.token or 0) + 1
	f.token = token
	if not resume then f.seen, f.waited = 0, nil end
	W.Log("offer.card", resume and "back-on-the-screen" or "on-the-screen", W.Key(f.from))
	-- it stands until it is answered, or the offer is over (DR.OfferTick: five minutes after they last asked)
	local function tick()
		W.After(1, function()
			if f.token ~= token or not f.from then return end
			local waits = DR.pendingOffers[W.Key(f.from) or "?"]
			if waits then f.seen = 0
			elseif f.waited then f.seen = 60 -- (it waited and does not any more: over, or answered elsewhere)
			elseif W.Plain(Try(f, "IsVisible")) == true then f.seen = (f.seen or 0) + 1 end
			f.waited = waits and true or nil
			if (f.seen or 0) >= 60 then
				W.Log("offer.card", "nobody-answered-in-a-minute", W.Key(f.from))
				f.from = nil
				A.FadeOut(f, 0.3)
				rowChanged() -- (3.0.0: another Warlock's question shows on the page at once)
				return
			end
			tick()
		end)
	end
	tick()
	-- (issue 102) the big button or its console can show after the card does: look again until it is
	-- answered, so the card never sits on them (a place that has not changed is set again, unseen)
	local function keepClear()
		W.After(0.5, function()
			if f.token ~= token or not f.from then return end
			-- not from under the mouse: a card that jumps as the player clicks is a missed click
			if not W.Plain(Try(f, "IsMouseOver")) then placeOffer(f) end
			keepClear()
		end)
	end
	keepClear()
	st.offer = f
	rowChanged()
	return true
end

---------------------------------------------------------------------------
-- The floating console: where it stands and when it is drawn
---------------------------------------------------------------------------

-- (E3) D.MiniSize(rows) -> width, height, most: the room the console needs under the big button (Drive.Button keeps it free),
-- in its own units (UI.DriveScale times the button's). rows: with that many riders and no more; nil: as a rule. most: the
-- most riders it lists. The lines over the riders (the header, the goal, the GLOW UP chip) are not in it: the console leaves out
-- what its place has no room for. Nothing is built or read for it.
function D.MiniSize(rows)
	if not rows then return MIN_W, TALL, ROWS end
	return MIN_W, 8 + ROW_H * rows + 16 + FOOT, ROWS -- (8 above the first; 16 the "+N more" line)
end

local followTick
local function startFollowing()
	if not mini or mini.follows then return end
	mini.follows = true
	mini:SetScript("OnUpdate", followTick)
end

-- placed under the floating button, at its scale (by coordinates, never anchored to it);
-- the last place is kept as numbers on f (no string built 4 times a second, review #27)

-- (design 3, fix wave) the console is as wide as the button (240 at least). Only when its foot's words do not
-- fit that does it take more (f.grow, set by D.UpdateMini), and then evenly on both sides: centred on the button
local function anchorMini(f)
	local grow = N(f.grow) or 0
	local w = (N(f.baseW) or 300) + grow
	f:SetWidth(w)
	-- (2.9.0, any size) wider than its button (Large, or grown for its words) and beside the screen's edge, it steps
	-- back onto the screen itself; the game's clamp would move it too, but then nothing laid out against it knows
	local x = math.max((N(f.ax) or 0) - grow / 2, N(f.least) or 0) -- (least: the open phone's edge, placeMini)
	local sw, s = N(Try(UIParent, "GetWidth")), N(Try(f, "GetScale"))
	if sw and s and s > 0 then x = math.max(0, math.min(x, sw / s - w)) end
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, N(f.ay) or 0)
end

-- (2.9.0) The driving window's own size: Small, Medium (the big button's size, as before) or Large, picked in the size
-- card (UI.Coach) or Settings, Driving. Saved as a factor on the button's scale (W.db.miniScale; none: Medium).
UI.DRIVE_SIZES = { small = 0.8, medium = 1, large = 1.25 }
function UI.DriveScale()
	local m = N((W.db or {}).miniScale)
	if not m or m ~= m then return 1 end
	return math.max(0.5, math.min(2, m))
end
-- UI.DriveSizeChoice() -> "small" | "medium" | "large" | "custom"
function UI.DriveSizeChoice()
	local m = N((W.db or {}).miniScale)
	if not m then return "medium" end
	for _, k in ipairs({ "small", "medium", "large" }) do
		if math.abs(UI.DRIVE_SIZES[k] - m) < 0.001 then return k end
	end
	return "custom"
end
-- UI.SetDriveSize(key): saves it (Medium: none) and the driving window takes it at once; false for a key it does not know
function UI.SetDriveSize(key)
	local db = W.db
	if type(db) ~= "table" or not UI.DRIVE_SIZES[key] then return false end
	db.miniScale = key ~= "medium" and UI.DRIVE_SIZES[key] or nil
	W.Fire("SETTINGS", "miniScale")
	return true
end

-- The open phone's right edge, in UIParent's units, while the phone stands left of l; nil: it does not
local function phoneLeftOf(l)
	local win = W.UI.state and W.UI.state.win
	if type(win) ~= "table" or Try(win, "IsShown") ~= true then return nil end
	local r, e, ue = N(Try(win, "GetRight")), N(Try(win, "GetEffectiveScale")), N(Try(UIParent, "GetEffectiveScale"))
	if not (r and e and ue) or ue <= 0 then return nil end
	r = (r + (N((W.UI.PHONE or {}).bezel) or 8)) * e / ue
	return r <= l + 0.5 and r or nil
end

local function placeMini(f, b)
	local l, bt = N(Try(b, "GetLeft")), N(Try(b, "GetBottom"))
	local bw, be = N(Try(b, "GetWidth")), N(Try(b, "GetEffectiveScale"))
	-- the button's layer too: above the window when it cannot clear it, never under
	local strata = S(Try(b, "GetFrameStrata")) or "MEDIUM"
	local m = UI.DriveScale()
	local ue = N(Try(UIParent, "GetEffectiveScale"))
	-- (wider than the button, Large: its left half must not reach over the phone the button stands beside)
	local wall = m > 1 and l and be and ue and ue > 0 and phoneLeftOf(l * be / ue) or nil
	if f.placed and l == f.pl and bt == f.pb and bw == f.pw and be == f.pe and strata == f.ps and m == f.pm and wall == f.wall then return true end
	f.pl, f.pb, f.pw, f.pe, f.pm, f.wall, f.placed = l, bt, bw, be, m, wall, nil
	if strata ~= f.ps then
		f.ps = strata
		f:SetFrameStrata(strata)
	end
	if not (l and bt and be and ue and bw) or ue <= 0 then return false end
	f.placed = true
	-- (2.9.0) the button's scale times the driving window's own size (UI.DriveScale: Medium is the button's, 1)
	local s = be / ue * UI.DriveScale()
	local was = N(Try(f, "GetScale"))
	f:SetScale(s)
	-- (2.9.0, any size) another size: its labels are fitted again at it (T.Resized), and its rows laid out again
	if was and math.abs(was - s) > 0.0001 and T.Resized then
		T.Resized(f)
		f.dirty = true
	end
	local oldAy = f.ay
	local wide = math.max(MIN_W, bw)
	f.baseW, f.ax, f.ay = wide, (l + bw / 2) * be / (ue * s) - wide / 2, (bt - 4) * be / (ue * s) -- (under the button's middle, at every size)
	f.least = wall and wall / s or nil
	local curH = N(f:GetHeight())
	if oldAy and f.ay ~= oldAy and curH and f.ay and f.ay > 0 and curH > f.ay then f.dirty = true end
	anchorMini(f)
	return true
end

local function mapShown()
	local m = rawget(_G, "WorldMapFrame")
	return type(m) == "table" and type(m.IsShown) == "function" and W.Plain(Try(m, "IsShown")) == true
end

local function miniWanted()
	if dr("Lock") then return nil end
	if mapShown() then return nil end
	local b = DR.button
	if type(b) ~= "table" or type(b.IsShown) ~= "function" or not b:IsShown() then return nil end
	if type(DR.Button) == "table" and type(DR.Button.Floating) == "function" then
		if call(DR.Button.Floating) ~= true then return nil end
	elseif D.Slot and D.Slot() then
		return nil
	end
	if type(DR.Button) == "table" and DR.Button.docked then return nil end
	-- (round 19 review) no room for the console beside the open phone: the button floats alone
	if type(DR.Button) == "table" and type(DR.Button.Solo) == "function" and call(DR.Button.Solo) == true then return nil end
	return b
end

followTick = function(self)
	local btn = DR.button
	if type(btn) == "table" and btn.moving then
		local wb = miniWanted()
		if wb and not placeMini(self, wb) then self:Hide() end
	else
		self.follows = nil
		self:SetScript("OnUpdate", nil)
	end
end

-- the frame, made when it first has a place: with the parts of the other files, and what asks the engine and the window
local function makeMini()
	local f = buildMini()
	f.rows = {}
	for i = 1, ROWS do
		local r = D.Row(f, 284)
		r:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -8 - (i - 1) * ROW_H)
		f.rows[i] = r
	end
	f.fuel = D.FuelGauge(f, 24, 16, "caption") -- (2.3) the small fuel gauge between Pause and Close
	f.openHeader = D.BuildOpenHeader(f, 284)
	if not UI.NeedsRestart() then f.goalBar = D.BuildGoalBar(f, 284) end
	f.reply = D.ReplyChip(f)
	f.reply:Hide()
	safeScript(f.grip, "OnDragStart", function()
		if not UI.Act(Mod, "drag") then return end
		f.dirty = true
		startFollowing()
	end)
	f:HookScript("OnShow", function()
		if D._updatingMini then return end
		local uis = UI and UI.state
		if not (W.InCombat and W.InCombat()) and UI and UI.SyncSecure and uis and ((uis.win and uis.win:IsShown()) or uis.armedPlace) then
			W.Safe("secure", UI.SyncSecure)
		end
	end)
	st.mini = f
	return f
end

local MINI = { view = "mini" }

local function updateMini()
	local b = miniWanted()
	if not b then
		if mini and mini:IsShown() then mini:Hide() end
		return
	end
	mini = mini or makeMini()
	local f = mini
	if type(b) == "table" and b.moving then startFollowing() end
	if not placeMini(f, b) then
		f:Hide()
		return
	end
	-- the rows: when something changed, else once a second (their timers)
	local t = now()
	if f:IsShown() and not f.dirty and t - (f.paintedAt or 0) < 1 then return end
	local wasDirty = f.dirty
	f.dirty, f.paintedAt = nil, t
	local raid, open = raidMode(), dr("IsOpen") == true
	local list = dr(raid and "RaidQueue" or "Sorted")
	list = type(list) == "table" and list or {}
	if not raid then -- (3.0.0) whose ride is over asks for nothing any more: the four rows are for who waits or owes
		local still = {}
		for _, c in ipairs(list) do if c.state ~= "done" then still[#still + 1] = c end end
		list = still
	end
	-- (3.0.0) who only clicks: no riders here in Simple, whose rides these are is the driver's to mind; and nothing of the driver's day
	local wants = S(dr("WantedBy"))
	local clicks = wants ~= nil or dr("OnlyClicks") == true
	if clicks and not (W.Advanced and W.Advanced()) then list = {} end
	local gi = not clicks and D.GlowChipInfo() or nil
	local gripOn = gripWanted()
	-- another rider for Skip or Gift ride, or their names (unread)
	local c = dr("SkipTarget")
	c = type(c) == "table" and c or nil
	for kind in pairs(f.about) do
		local _, key, several = meant(kind)
		key = key or several and "names" or ""
		if f.about[kind] ~= key then f.about[kind], f.aboutAt[kind] = key, t end
	end
	namesAway()
	-- (a new minute or tier on the GLOW UP chip lays the console out again, as does anything Skip and Gift ride go by)
	local help = crewOff(open, raid) and helpButton()
	local moved = other(f.seen, open, dr("IsPaused") == true, D.CanPause(), raid, #list, wants or clicks and "clicks" or help and help.label, gi and D.GlowChipSig(gi), gripOn,
		f.about.skip, f.about.gift, c and c.key, c and c.state, c and c.gifted, c and dr("CanSkip") == true, raid and list[1] and list[1].name)
	if not (moved or wasDirty) and f:IsShown() and f.fullAt and t - f.fullAt < 5 then
		-- only the rows' timers; everything again when one of them changed its height
		local same = true
		for i = 1, f.lastN or 0 do
			local r = f.rows[i]
			local high = N(r:GetHeight()) or 44
			if raid then D.PaintRaidRow(r, list[i], t) else D.PaintRow(r, list[i], t) end
			if (N(r:GetHeight()) or 44) ~= high then same = false end
		end
		if same then return end
	end
	f.fullAt = t
	local d = Mod.Data(MINI, f.kept)
	local room = N(f.ay)
	-- the widths: from the button's, the gauge's (its number and picture never give way) and the foot's words
	call(D.PaintFuel, f.fuel)
	local gaugeOn = not clicks and (f.fuel.shardText or "") ~= "" -- (no count, as in a raid: no gauge, and no room kept for one)
	setShown(f.fuel, gaugeOn)
	local gw = gaugeOn and (N(f.fuel.w) or N(f.fuel:GetWidth()) or 24) or 0
	local chipOn = d.open and D.ReplyChipState() ~= nil and f.reply:Paint()
	local lay = layFoot(f, d, N(f.baseW) or 300, gripOn and (GRIP_W + GAP) or 0, gw, gaugeOn and MINI_GAP or d.open and GAP / 2 or 0, chipOn and math.ceil(N(f.reply:GetWidth()) or 0) or 0)
	if lay.grow ~= (N(f.grow) or 0) then
		f.grow = lay.grow
		anchorMini(f)
	end
	local width = lay.w - 16
	local y = 8
	-- a line stands where the place has room for it above the foot
	local function fits(h) return not room or y + h + FOOT <= room end
	local shown, hh = D.PaintOpenHeader(f.openHeader, width)
	-- "YOU ARE OPEN" only while riders can get in; the crew's own card says more than the line does
	local note = d.note and (not shown or f.openHeader.kind == "open") and d.note or nil
	if note then
		if shown then f.openHeader:Hide() end
		f.note = f.note or buildNote(f)
		shown, hh = true, paintNote(f.note, note, width)
	elseif f.note then
		f.note:Hide()
	end
	if shown then
		local head = note and f.note or f.openHeader
		if fits(hh + 4) then
			T.PlaceOnce(head, "TOPLEFT", f, "TOPLEFT", 8, -y)
			y = y + hh + 4
		else
			head:Hide()
		end
	end
	local goalOn, gh = false, 0
	if open and not raid and not clicks and f.goalBar then goalOn, gh = call(D.PaintGoalBar, f.goalBar, width) end
	if goalOn and fits(gh + 4) then
		T.PlaceOnce(f.goalBar, "TOPLEFT", f, "TOPLEFT", 8, -y)
		y = y + gh + 4
	elseif f.goalBar then
		f.goalBar:Hide()
	end
	-- (2.9.0) GLOW UP: the chip, centred, above the rows (nothing while the glow is off)
	if gi and fits(26) then
		f.glow = f.glow or D.GlowChip(f)
		D.PaintGlowChip(f.glow, gi)
		T.PlaceOnce(f.glow, "TOP", f, "TOP", 0, -y)
		f.glow:Show()
		y = y + 26
	elseif f.glow then
		f.glow:Hide()
	end
	-- (round 31) as many rows as the button's place has room for (B.MiniRows; nil: four)
	local cap = type(DR.Button) == "table" and type(DR.Button.MiniRows) == "function" and N(call(DR.Button.MiniRows)) or nil
	local n = math.min(cap or ROWS, ROWS, #list)
	-- (design 3) a row whose chips need a third line is taller: each row is placed under the one before, and a
	-- row that would pass the room the button's place has (cap rows of 48, or the screen bottom at f.ay) stays
	-- out ("+N more" says so), keeping the Pause/Close foot on screen
	local budget = cap and (8 + cap * ROW_H) or nil
	for i = 1, ROWS do
		local r = f.rows[i]
		if math.abs((N(r:GetWidth()) or 0) - width) > 0.01 then r:SetWidth(width) end
		if i <= n then
			if raid then D.PaintRaidRow(r, list[i], t) else D.PaintRow(r, list[i], t) end
			local rh = N(r:GetHeight()) or 44
			if (budget and i > 1 and y + rh + 4 > budget) or not fits(rh + 4 + (#list > i and 16 or 0)) then
				n = i - 1
				r:Hide()
			else
				T.PlaceOnce(r, "TOPLEFT", f, "TOPLEFT", 8, -y)
				y = y + rh + 4
			end
		else
			r:Hide()
		end
	end
	f.lastN = n
	local run = not clicks and N(W.FX.FareRun()) or 0
	y = line(f, f.more, #list > n and fits(16) and moreWords(#list - n) or nil, y, width)
	y = line(f, f.run, run >= 2 and fits(16) and runWords(run) or nil, y, width)
	local tip = gripOn and not gripTipSeen() and fits(16) and 16 or 0 -- (a line of its own under the grip it is about)
	if chipOn and fits(24 + tip) then
		T.PlaceOnce(f.reply, "TOP", f, "TOP", 0, -y)
		f.reply:Show()
		y = y + 24
	else
		f.reply:Hide()
	end
	paintFoot(f, d, lay, y, gripOn, gw)
	line(f, f.gripTip, tip > 0 and W.L["Drag to move"] or nil, y + MAIN_LINE + 5, width - 8, 12)
	local high = y + FOOT + tip
	if math.abs((N(f:GetHeight()) or 0) - high) > 0.01 then f:SetHeight(high) end
	if not f:IsShown() then f:Show() end
end
-- (a repaint only reads the driver's settings: they are looked up once for it, DR.CharOnce)
function D.UpdateMini()
	D._updatingMini = true
	local once = DR and DR.CharOnce
	local ok, r1, r2
	if type(once) == "function" then
		ok, r1, r2 = pcall(once, updateMini)
	else
		ok, r1, r2 = pcall(updateMini)
	end
	D._updatingMini = nil
	if not ok then error(r1, 0) end
	return r1, r2
end

-- drawn again now, where it shows (Mod.Acts)
function Mod.Again()
	if not mini then return end
	mini.dirty = true
	if mini:IsShown() then W.Safe("drive mini", D.UpdateMini) end
end

---------------------------------------------------------------------------
-- Toasts and alerts
---------------------------------------------------------------------------

W.Listen("DRIVE_ALERT", function(text, kind, data)
	text = S(text)
	if not text then return end
	kind = S(kind) or "info"
	local t = toast(text, kind == "warn" and "trouble" or kind, function() -- (its sound is below)
		if UI.Show then UI.Show("drive") end
	end)
	if type(t) == "table" then t.tip = W.L["Click to open your driver console."] end
	if not (W.db and (W.db.driverSounds == "fares" or W.db.driverSounds == "off")) then
		if data == "hour" then UI.HourBell() else W.Sound("alert", UI.ToastIsNews(kind)) end
	end
	if kind == "portal" and type(UIErrorsFrame) == "table" and type(UIErrorsFrame.AddMessage) == "function" then
		pcall(UIErrorsFrame.AddMessage, UIErrorsFrame, text, 1, 0.36, 0.48)
	end
	D.Refresh(true)
end)

W.Listen("DRIVE_BLOCKED", function(name, reason, auto)
	name = S(name)
	if not name then return end
	local text = auto and W.Lf("%s left without paying: blocked. Click to undo.", short(name))
		or W.Lf("%s is blocked (%s). Click to undo.", short(name), S(reason) or W.L["by hand"])
	local t = toast(text, auto and "nonpayer" or "blocked", function()
		dr("Unblacklist", name)
		toast(W.Lf("%s is unblocked", short(name)), "info")
		D.Refresh(true)
	end)
	if type(t) == "table" then t.tip = W.L["Click within 10 seconds to unblock them (your crew too)."] end
	D.Refresh(true)
end)

-- (may it open now?) the offer waits for the rules every self-opening card waits for (UI.MayOpen("crew"): a fight, a cinematic, the
-- first seconds after login, the world map, another card of ours); a later offer replaces a waiting one
W.Listen("DRIVE_OFFER", function(fromName, service)
	offerSeq = offerSeq + 1
	local waits = DR.pendingOffers[W.Key(fromName) or "?"]
	UI.WhenMayOpen("crew", function()
		if waits and not DR.pendingOffers[W.Key(fromName)] then return end -- (answered or over while it waited to open)
		UI.CrewOffer(fromName, service)
	end, { key = "crew", every = 1 })
end)
-- the game puts it away (a fight, a cinematic): unanswered and not used up; it comes back when UI.MayOpen says so
W.Listen("MAYOPEN_CLOSED", function()
	local f = offerCard
	if not (f and f.from and W.Plain(Try(f, "IsShown")) == true) then return end
	local from, svc = f.from, f.service
	local waits = DR.pendingOffers[W.Key(from) or "?"]
	W.Log("offer.card", "put-away-by-a-fight-or-film", W.Key(from))
	f.token = (f.token or 0) + 1 -- (its timers stop; the seconds it was seen stay in f.seen)
	f:Hide()
	f:SetAlpha(0)
	rowChanged()
	local seq = offerSeq
	-- (a moment later: the fight's flag is not always set yet when the event arrives)
	W.After(0.3, function()
		if offerSeq ~= seq then return end
		UI.WhenMayOpen("crew", function()
			if waits and not DR.pendingOffers[W.Key(from)] then return end -- (answered on the page, or over, meanwhile)
			UI.CrewOffer(from, svc, true)
		end, { key = "crew", every = 1 })
	end)
end)

-- the mini console and the minimap's gold flash follow the engine
W.Listen("DRIVE", function()
	if mini then mini.dirty = true end
	rowChanged()
	if UI.RefreshMinimap then
		local t = now()
		if t - (st.mmAt or 0) >= 0.5 then
			st.mmAt = t
			call(UI.RefreshMinimap)
		end
	end
end)

local function gph(copper)
	copper = N(copper) or 0
	if copper >= 10000 then
		local g = copper / 10000
		return W.Locale.Decimal(g >= 10 and tostring(math.floor(g + 0.5)) or (("%.1f"):format(g):gsub("%.0$", ""))) .. "g"
	end
	return money(copper)
end

-- (3.0.0: true when it stands on the screen)
local function fareToast(name, copper)
	copper = N(copper) or 0
	if copper <= 0 then return false end
	local who = short(S(name) or W.L["Rider"])
	local rides, total = D.Today()
	local sum = dr("ShiftSummary")
	local open = type(sum) == "table" and N(sum.open) or 0
	local shiftTotal = 0
	if type(sum) == "table" then
		local sc = (N(sum.copper) or 0) + (N(sum.crewCopper) or 0)
		local sr = (N(sum.rides) or 0) + (N(sum.crewRides) or 0)
		shiftTotal = sc
		if sc > 0 or sr > 0 then
			total = math.max(total, sc)
			rides = math.max(rides, sr)
		end
	end
	local rideStr = W.Plural(rides, "%d rider", "%d riders")
	local text
	if open >= 1200 and shiftTotal > 0 then
		local rate = gph(shiftTotal / (open / 3600))
		text = W.Lf("+%s from %s. Tonight: %s · %s · %s", money(copper), who, money(total), rideStr, W.Lf("%s an hour", rate))
	else
		text = W.Lf("+%s from %s. Tonight: %s · %s", money(copper), who, money(total), rideStr)
	end
	return toast(text, "paid", function()
		if UI.ShowDrive then UI.ShowDrive("console") end
	end) ~= nil
end

W.Listen("DRIVE_PAID", function(name, copper, tip, cashierKey, mine, how)
	D.Refresh(true)
	if mini then mini.dirty = true end
	if mine and how == "t" and (N(copper) or 0) > 0 then
		-- (3.0.0: a tip that lifted the driver a tier has the GLOW UP toast, with this payment in it. What a toast says, the chat need not)
		local glow = W.Mod("FX.Moments").GlowSaid
		if not (glow and glow(name, copper)) and fareToast(name, copper) then dr("FareTold") end
	end
	local e = st.screens.earnings
	if e and e.frame:IsShown() and e.update then call(e.update) end
end)

-- (2.9.0) the driving window's size changed: placed and painted again at the new size
W.Listen("SETTINGS", function(key)
	if key ~= "miniScale" then return end
	if mini then mini.dirty = true end
	W.Safe("drive mini", D.SyncMini)
end)

W.Listen("DRIVE_LOG", function()
	if mini then mini.dirty = true end
	local e = st.screens.earnings
	if e and e.frame:IsShown() and e.update then call(e.update) end
end)

local lastReqAt

local function requestToast(c)
	if type(c) ~= "table" then return end
	if DR.on == false or (DR.Role and DR.Role() ~= "driver") then return end
	local customers = DR and DR.customers
	if type(customers) == "table" then
		for _, other in pairs(customers) do
			-- (4.2.1: the note is for the first rider on an empty list; one who waits behind the others does not count)
			if other ~= c and other.state ~= "lead" and other.state ~= "done" and not other.asksAgain then return end
		end
	end
	local t = now()
	if lastReqAt and t - lastReqAt < 60 then return end
	lastReqAt = t
	local who = short(S(c.name) or W.L["Rider"])
	local place = S(c.forPlace) or S(c.station)
	if not place and DR and type(DR.ServedPlaces) == "function" then
		local sp = DR.ServedPlaces()
		if type(sp) == "table" then place = S(sp[1]) end
	end
	place = place and W.PlaceLabel(place)
	local price = N(c.price) or 0
	local text
	if place and price > 0 then
		text = W.Lf("%s asked for a summon to %s · %s", who, place, money(price))
	elseif place then
		text = W.Lf("%s asked for a summon to %s", who, place)
	elseif price > 0 then
		text = W.Lf("%s asked for a summon · %s", who, money(price))
	else
		text = W.Lf("%s asked for a summon", who)
	end
	if not (W.db and (W.db.driverSounds == "fares" or W.db.driverSounds == "off")) then
		W.Sound("request")
		if DR.AskHeard then DR.AskHeard(c) end -- (3.0.0: their whisper makes no second sound)
		if type(FlashClientIcon) == "function" then pcall(FlashClientIcon) end
	end
	-- (a rider is waiting: never held back)
	toast(text, "ask", function()
		if UI.ShowDrive then UI.ShowDrive("console") end
	end, true)
end

W.Listen("DRIVE_REQUEST", requestToast)

---------------------------------------------------------------------------
-- Public
---------------------------------------------------------------------------

-- Opens the window on the Drive tab and shows a screen there.
function UI.ShowDrive(screen, arg)
	screen = S(screen) or "console"
	if UI.Show and not (UI.IsShown and UI.IsShown() and UI.state and UI.state.tab == "Drive") then
		call(UI.Show, "drive")
	end
	if UI.state and UI.state.settingsOpen and UI.CloseSettings then call(UI.CloseSettings, true) end
	return D.ShowScreen(screen, arg) == true
end

function UI.DriveSlot() return D.Slot and D.Slot() or nil end

-- "Open · 2 riders · 1g 50s today" (nil when not driving at all)
function UI.DriveSummary()
	if dr("Lock") then return nil end
	local role = D.Role and D.Role() or nil
	if not role then return nil end
	-- the automatic pause (crew not complete, away, in an instance, on a flight) is a pause too
	local open, paused = dr("IsOpen") == true, dr("IsPaused") == true or dr("AutoPauseReason") ~= nil or dr("LedByOther") ~= nil or dr("AloneWhy") == "crew"
	if K.RaidMode and K.RaidMode() then
		local q = dr("RaidQueue")
		local nq = type(q) == "table" and #q or 0
		return W.Lf("Raid summons: %s · %d waiting · %s tonight", open and (paused and W.L["paused"] or W.L["running"]) or W.L["stopped"], nq,
			D.RaidTonight and D.RaidTonight() or 0)
	end
	local list = dr("Sorted")
	local n = type(list) == "table" and #list or 0
	local _, copper = 0, 0
	if D.Today then _, copper = D.Today() end
	local state = open and (paused and W.L["Paused"] or W.L["Open"]) or W.L["Closed"]
	if not open and n == 0 and (copper or 0) == 0 then return W.L["Driving: closed"] end
	return W.Lf("Driving: %s · %s · %s today", state, W.Plural(n, "%d rider", "%d riders"), (copper or 0) > 0 and money(copper) or "0g")
end

-- the big button has a click for you (a summon, a trade, a thanks, the portal)
function UI.DriveWantsClick()
	if dr("Lock") then return false end
	local plan = DR.button and DR.button.plan or dr("Plan")
	if type(plan) ~= "table" or plan.paused then return false end
	if dr("Opt", "thanksAlerts") == false and dr("ThanksOnly", plan) then return false end -- (4.2.1: only a thank-you left to send, and "Thank-you alerts" is off: no glow)
	return plan.type == "macro" or plan.type == "click" or plan.color == "alert"
end

-- The mini console's ticker runs only while the big button floats (review #27): nothing ticks
-- on a rider, or while the button is docked in the Drive tab or hidden. The button's own
-- placing (B.onPlace), its show / hide and the engine's DRIVE event start and stop it.
local miniTicker
function D.SyncMini()
	local want = miniWanted() ~= nil
	if want and not miniTicker then
		miniTicker = W.Every(1, function() W.Safe("drive mini", D.UpdateMini) end)
		if mini then mini.dirty = true end
		W.Safe("drive mini", D.UpdateMini)
	elseif want and miniTicker then
		W.Safe("drive mini", D.UpdateMini)
	elseif not want and miniTicker then
		if type(miniTicker) == "table" and miniTicker.Cancel then pcall(miniTicker.Cancel, miniTicker) end
		miniTicker = nil
		if mini and mini:IsShown() then mini:Hide() end
	end
	return want
end
function D.MiniTicking() return miniTicker ~= nil end

local hooked, hookedMap
local function hookButton()
	local B = DR.Button
	if type(B) == "table" and not B.wuberMiniHook then
		local before = B.onPlace
		B.onPlace = function(...)
			if type(before) == "function" then pcall(before, ...) end
			W.Safe("drive mini", D.SyncMini)
		end
		B.wuberMiniHook = true
	end
	local b = DR.button
	if not hooked and type(b) == "table" and type(b.HookScript) == "function" then
		hooked = true
		pcall(b.HookScript, b, "OnShow", function() W.Safe("drive mini", D.SyncMini) end)
		pcall(b.HookScript, b, "OnHide", function() W.Safe("drive mini", D.SyncMini) end)
		pcall(b.HookScript, b, "OnDragStart", startFollowing)
	end
	local map = rawget(_G, "WorldMapFrame")
	if not hookedMap and type(map) == "table" and type(map.HookScript) == "function" then
		hookedMap = true
		pcall(map.HookScript, map, "OnShow", function() W.Safe("drive mini", D.SyncMini) end)
		pcall(map.HookScript, map, "OnHide", function() W.Safe("drive mini", D.SyncMini) end)
	end
end

W.OnLogin(function()
	W.After(0.5, function()
		hookButton()
		W.Safe("drive mini", D.SyncMini)
	end)
end)
W.Listen("DRIVE", function()
	hookButton()
	if mini then mini.dirty = true end
	W.Safe("drive mini", D.SyncMini)
end)
W.Listen("SETTINGS", function(key)
	if key == nil or key == "advanced" or key == "drive" or key == "drive.autoReply"
		or key == "drive.autoInvite" or key == "drive.watchPublic" or key == "drive.whisperMode" or key == "drive.goal" then
		if mini then
			mini.dirty = true
			if mini:IsShown() then W.Safe("drive mini", D.UpdateMini) end
		end
	end
end)
W.Listen("DRIVE_MODE", function()
	if mini then
		mini.dirty = true
		if mini:IsShown() then W.Safe("drive mini", D.UpdateMini) end
	end
end)
W.On("PLAYER_REGEN_ENABLED", function() W.Safe("drive mini", D.SyncMini) end)

-- (2.9.0) GLOW UP: the chip follows the glow (a tier, a bar, a fade) and the setting "Show my GLOW UP" at once
local function glowRepaint()
	local m = st.mini
	if m then m.dirty = true end
	W.Safe("drive mini", D.UpdateMini)
	if type(D.Refresh) == "function" then D.Refresh(true) end
	if type(D.RefreshNow) == "function" then
		local ui = D.ui
		if ui and ui.root and ui.root:IsVisible() then D.RefreshNow() end
	end
end
W.Listen("DRIVE_GLOW", glowRepaint)
W.Listen("SETTINGS", function(key) if key == "glowMine" then glowRepaint() end end)
W.Listen("WUBER_HOUR_CHANGED", function()
	local m = st.mini
	if m then
		m.dirty = true
		if m:IsShown() then W.Safe("drive mini", D.UpdateMini) end
	end
end)
