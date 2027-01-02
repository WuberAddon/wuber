-- Module: UI.Driver.Console
-- Purpose: Screens, sheets and the big button's dock (D.ShowScreen, D.ShowSheet, D.Slot, D.SyncDock),
--   the big button's place, Skip and the controls under it, built and painted, the scroll warnings, refresh, D.Build, the Drive tab, wiring.
-- API: D.ShowScreen, D.CurrentScreen, D.ShowSheet, D.SheetOpen, D.CloseSheets, D.PageOver, D.Slot, D.SlotWords, D.SyncDock, D.Refresh,
--   D.PillKind, D.PillWord, D.ActionTipTitle, D.PillTipTitle, D.ActionTip, D.SkipTip, D.GiftTip, D.PillTip, D.CanGiftTarget, D.GiveRide (3.0.0),
--   D.Whom(kind) (everybody Skip or Gift ride can be about now), D.SkipClick(key, named), D.GiftClick(key, named) (key: the rider the
--   button was drawn for, or the name the driver clicked; nobody else is skipped or given a ride), D.PillClick,
--   D.DelistOnOffline, D.DecideScrollBanner, D.ScrollKickTarget, D.OnScrollKicked (the scroll warnings: Kick & Block is one button on a bar
--   pinned under the list, for the first Mage who cast; the secure WuberScrollKickButton lies over it and kicks the name beside it),
--   Mod.Data({ view = "place" | "page" | "scroll" }, out), Mod.Acts (gift, skip, the answers to a scroll warning),
--   D.RefreshNow, D.Build, D.Toggle, D.WrapLines, D.WideLayout, D.FOLD.console (its side pane: UI.Driver.Draw), D.DrawReach (chained: the
--   GLOW UP chip under Reach.lua's row)
-- (design 2, N) D.ShowScreen pushes a page in from the right over the console or the page before it (A.Push) and
--   "console" pops it (A.PopPage), inside the Drive tab's body; D.pageMoving is true while one travels (D.Slot then
--   gives no slot) and the dock and the overlays are laid when it ends; in combat the swap is at once.
-- Internals: buildSlot, buildControls, drawSlot, drawControls, drawScrollBanners, drawKick, warnCard, slotStayed
-- Uses: UI.Kit, UI.Driver.State, UI.Driver.Build, UI.Driver.Draw
-- Later: the pages and sheets in D.screens and D.FOLD, run time
-- Events: listens Listen (loop: DRIVE, DRIVE_CREW, DRIVE_LOG, DRIVE_PAID, DRIVE_RANK, SETTINGS, PROVIDER,
--   ADVERT, REQUESTS), Listen WUBER_HOUR_CHANGED, On GROUP_ROSTER_UPDATE, On PLAYER_REGEN_DISABLED, On
--   PLAYER_REGEN_ENABLED, login; fires PAGE (2.3: D.ShowScreen, D.ShowSheet open/close); owns the built tab `ui` (was UI.Driver.State's line 52) and
--   sets D.ui with it
-- Standalone: no
-- Test: tests/v3_slots_console/, tests/ui/driver/console_test.lua
-- From: Driver.lua 2455-2724 (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("UI.Driver.Console", { "UI.Kit", "UI.Driver.State", "UI.Driver.Build", "UI.Driver.Draw" })
local KitMod = W.Mod("UI.Kit")
local StateMod = W.Mod("UI.Driver.State")
local BuildMod = W.Mod("UI.Driver.Build")
local DrawMod = W.Mod("UI.Driver.Draw")
local N, S, call, inCombat = StateMod.N, StateMod.S, StateMod.call, StateMod.inCombat
local IsOpen, IsPaused, List, RaidMode = StateMod.IsOpen, StateMod.IsPaused, StateMod.List, StateMod.RaidMode
local CARD_GAP, HERO_H, PAD, PILL_H = StateMod.CARD_GAP, StateMod.HERO_H, StateMod.PAD, StateMod.PILL_H
local ROW_IN, SLOT_H, SLOT_W, STRIP_H = StateMod.ROW_IN, StateMod.SLOT_H, StateMod.SLOT_W, StateMod.STRIP_H
local TOP_FIXED, advertOn, dr, short, toast = StateMod.TOP_FIXED, StateMod.advertOn, StateMod.dr, StateMod.short, StateMod.toast
local Provider, money = StateMod.Provider, StateMod.money
-- (the redraw counter is StateMod.drawEpoch, read each time: it counts up)
local ensureDrawHooks, shownAt, paintAt, wordsAt = StateMod.ensureDrawHooks, StateMod.shownAt, StateMod.paintAt, StateMod.wordsAt
local now, safeScript, setShown = StateMod.now, StateMod.safeScript, StateMod.setShown
local buildConsole, buildProvider, buildWelcome, paintWelcome = BuildMod.buildConsole, BuildMod.buildProvider, BuildMod.buildWelcome, BuildMod.paintWelcome
local drawConsole, drawProvider, adv = DrawMod.drawConsole, DrawMod.drawProvider, DrawMod.adv
local HERO = BuildMod.HERO
local T = W.Theme
local A = T.Animate
local Try = T.Try

local DR = W.Drive

local D = W.Driver

-- (w4) D.WrapLines(fs, n): the label may take n lines. T.Lines does it where Inter is the font; a client whose language has none
-- (T.poppins false: Russian, Korean, Chinese) has T.Fit off, so the wrap is turned on here.
function D.WrapLines(fs, n)
	T.Lines(fs, n)
	if T.poppins == false then
		fs.wuberLines = n
		Try(fs, "SetWordWrap", true)
		fs.wuberWrapped = true
	end
end

---------------------------------------------------------------------------
-- The big button's place, the pills under it and Skip: built once (UI.Driver.Build's buildConsole), painted
-- each refresh (UI.Driver.Draw's drawConsole)
---------------------------------------------------------------------------

-- (2.7.0) The pill beside the big button, the window's: "gift" once the ride it is about
-- is under way, else "skip"; nil: no pill (Simple mode, nobody, or that ride is a gift already).
-- (2.9.2) Shared helpers (D.ActionTipTitle, D.ActionTip, D.SkipTip, D.GiftTip, D.CanGiftTarget, D.SkipClick, D.GiftClick)
-- are called by both the Drive console's pill here and the floating driving bar's Skip/Gift icon buttons (Mini.lua).
local UNDER_WAY = { summoning = true, waiting = true, arrived = true }
local function isRaid()
	return dr("Mode") == "raid" or (type(D.kit) == "table" and type(D.kit.RaidMode) == "function" and D.kit.RaidMode() == true)
end

-- (3.0.0) Everybody Skip ("skip") or Gift ride ("gift") can be about now, in the order their names are shown (DR.SkipList). One: the click is
-- about them. More: it shows the names, and the driver clicks the one they mean (D.ShowNames, UI.Driver.Mini). The same table every time.
local whom = { skip = {}, gift = {} }
function D.Whom(kind)
	local out = whom[kind]
	for i = #out, 1, -1 do out[i] = nil end
	for _, c in ipairs(dr("SkipList") or {}) do
		if kind == "skip" or D.CanGiftTarget(c) then out[#out + 1] = c end
	end
	return out
end

function D.PillKind()
	if type(W.Advanced) ~= "function" or not W.Advanced() or dr("OnlyClicks") == true then return nil end
	local c = dr("SkipTarget")
	if type(c) ~= "table" then return nil end
	local under = not isRaid() and c.state ~= "paid" and c.state ~= "done" and c.state ~= "lead"
		and (UNDER_WAY[c.state] or (tonumber(c.tries) or 0) > 0)
	if not under or c.crewRide then return "skip" end
	if c.gifted then return D.Whom("gift")[1] and "gift" or nil end -- (another ride can still be one)
	return "gift"
end

function D.PillWord()
	return D.PillKind() == "gift" and W.L["Gift ride"] or W.L["Skip"]
end

function D.ActionTipTitle(kind)
	return kind == "gift" and W.L["Gift this ride"] or W.L["Skip this rider"]
end

function D.PillTipTitle()
	return D.ActionTipTitle(D.PillKind())
end

-- The tip's lines, { words, colour }. A raid has no blocklist: no Shift-click line there. c: the rider it is about; without: whoever the
-- button's click is about, or what the click shows when there are several.
function D.ActionTip(kind, c)
	if not c then
		local all = D.Whom(kind)
		if #all > 1 then return { { W.L["Click to see the names, then click the one you mean."], "white" } } end
		c = all[1] or dr("SkipTarget")
	end
	local who = type(c) == "table" and short(c.name) or W.L["this rider"]
	if kind == "gift" then -- (4.2.1: it also says how the rider hears of the gift: in their Wuber, or by a whisper)
		return {
			{ W.Lf("%s pays no fare for this ride.", who), "white" },
			{ W.L["No pay reminder, nobody is blocked. They're told you gifted it: in Wuber if they booked there, or by whisper if they whispered you."], "white" },
			{ W.L["Adds no earnings. If they use Wuber, it can still count toward your rank."], "muted" },
		}
	end
	local lines = {
		{ W.Lf("Takes %s off your list.", who), "white" },
		{ W.L["No whisper, no charge. If they use Wuber, they see you can't take the ride. They can ask again."], "white" },
	}
	if not isRaid() then lines[3] = { W.L["Shift-click: skip and block them."], "muted" } end
	return lines
end

function D.SkipTip()
	return D.ActionTip("skip")
end

function D.GiftTip()
	return D.ActionTip("gift")
end

function D.PillTip()
	return D.ActionTip(D.PillKind())
end

function D.CanGiftTarget(c)
	if type(c) ~= "table" then c = dr("SkipTarget") end
	if type(c) ~= "table" then return false end
	if isRaid() or c.crewRide then return false end
	return dr("CanGift", c) == true
end

-- The rider this click is about, or nil. named: the driver clicked key's own name. Else the button was drawn for key (nil: the caller drew
-- none), and it only works while they are the only one it can be about: with a second rider there nobody knows whom the driver means.
-- Somebody else by now, or nobody: the click does nothing, and says so.
local function theirs(kind, key, named)
	local all = D.Whom(kind)
	if named then
		for _, c in ipairs(all) do if c.key == key then return c end end
	elseif #all == 1 and (key == nil or all[1].key == key) then
		return all[1]
	end
	if key ~= nil or #all > 1 then
		toast(W.L["That has just changed. Look again."], "warn")
		D.Refresh(true)
	end
	return nil
end

-- Skips a rider -> them, or nil. key, named: as above.
function D.SkipClick(key, named)
	local target = theirs("skip", key, named)
	if not target then return nil end
	local block = call(IsShiftKeyDown) == true
	-- (AUD-196) "and blocked" only when Skip really put them on the blocklist: a rider only owed a
	-- sorry (or a raider) is just skipped, so Shift-click gets the plain Skip's toast
	local list = type(DR.db) == "table" and DR.db.blocklist
	local key = block and W.Key and call(W.Key, target.name)
	local was = key and type(list) == "table" and list[key] ~= nil
	local c = call(DR.Skip, block, named and target or nil)
	if type(c) == "table" then
		local now = key and type(list) == "table" and list[key] ~= nil
		toast((block and now and not was) and W.Lf("%s is skipped and blocked", short(c.name)) or W.Lf("%s is skipped", short(c.name)), "info")
	end
	D.Refresh()
	return c
end

-- (3.0.0) The one click that gives c's ride away, from every place that has a Gift button -> true or false. The row answers at once
-- (UI.Driver.Rows), and the toast has Undo until the rider is told.
function D.GiveRide(c)
	if type(c) ~= "table" or call(DR.GiftRide, c, true) ~= true then return false end
	if D.GiftPop then D.GiftPop(c.key) end
	if W.UI and type(W.UI.Toast) == "function" then
		-- (a trade with them was open: they know already, so there is nothing to take back)
		call(W.UI.Toast, W.Lf("%s's ride is a gift", short(c.name)), "gift", nil, true, c.giftHeld and { label = W.L["Undo"], tip = W.L["Their ride costs what it did."],
			fn = function()
				if call(DR.GiftUndo, c) ~= true and c.gifted then toast(W.Lf("Too late: %s knows about the gift.", short(c.name)), "warn") end
				D.Refresh(true)
			end } or nil)
	end
	D.Refresh(true)
	return true
end

-- Gives a ride away -> true or false. key, named: as above.
function D.GiftClick(key, named)
	local c = theirs("gift", key, named)
	if c and D.GiveRide(c) then return true end
	D.Refresh()
	return false
end

-- what a click on the pill does
function D.PillClick()
	local kind = D.PillKind()
	if kind and #D.Whom(kind) > 1 then return D.ShowNames(kind, "page") end
	if kind == "gift" then return D.GiftClick() end
	return D.SkipClick()
end

-- (Group Finder, B1) Called only from a button's OnClick that has just taken the driver offline, AFTER the offline call,
-- so going offline completes even when the game refuses the removal. Never from D.SetOnline (it may run without a click).
function D.DelistOnOffline()
	local GF = W.GroupFinder
	if type(GF) ~= "table" or type(GF.On) ~= "function" or not GF.On() then return end
	local ok, err = pcall(GF.Delist)
	if not ok then W.Error("GroupFinder delist", err) end
end

-- the slot's own words show only while no big button is docked over it (noLine: idle or closed draws no line)
local function slotWords(v, docked, noLine)
	local slot = v.slot
	if noLine ~= nil then slot.noLine = noLine end -- (the button comes and goes without a redraw: the line stays as the last one had it)
	shownAt(slot, "title", not docked)
	shownAt(slot, "sub", not docked)
	shownAt(slot, "bar", not docked and not slot.noLine)
end
D.SlotWords = slotWords

-- what the big button would say, for the tooltip of its place
local function placeTip()
	local plan = DR.button and DR.button.plan or dr("Plan")
	local say = type(plan) == "table" and S(plan.say)
	return (say and (say .. "\n\n") or "") .. W.L["Its words always say what your next click does: summon, accept the gold, thank. Bind a key to it in Settings."]
end
-- where the slot is: left, bottom, width, height, scale; nil: it has no place yet
local function slotAt(slot)
	local l, b = N(Try(slot, "GetLeft")), N(Try(slot, "GetBottom"))
	local w, h, s = N(Try(slot, "GetWidth")), N(Try(slot, "GetHeight")), N(Try(slot, "GetEffectiveScale"))
	if l and b and w and h and s then return l, b, w, h, s end
end
-- (#204) a fight freezes the button where it was docked: is its slot still there? A window moved away and back is a hair off: within two
-- units it is the same place.
local docked = {} -- where the button was laid
local function dockedAt(slot)
	docked[1], docked[2], docked[3], docked[4], docked[5] = nil, nil, nil, nil, nil
	if slot then docked[1], docked[2], docked[3], docked[4], docked[5] = slotAt(slot) end
end
local function slotStayed(slot)
	local at = { slotAt(slot) }
	for i = 1, 5 do
		if not at[i] or not docked[i] or math.abs(at[i] - docked[i]) > (i == 5 and 0.001 or 2) then return false end
	end
	return true
end
-- the big button lies over its slot now, and its words are the ones to read
local function buttonDocked()
	local B = DR.Button
	if not (type(B) == "table" and call(B.Docked) == true and DR.button ~= nil and DR.button:IsShown()) then return false end
	local slot = inCombat() and D.ui and D.ui.console and D.ui.console.slot
	return not slot or slotStayed(slot)
end
local function redraw() D.RefreshNow() end

---------------------------------------------------------------------------
-- Version 3: what the big button's place, the row under it and the scroll warnings say (Mod.Data) and what the warnings' buttons do
-- (Mod.Acts). The buttons of the row are UI.Driver.State's. Mod.Data({ view = }, out) -> out filled again. Views:
--   "place"   title, sub, size (a T.SIZE name), colour (the plan's), due: the words where the big button lies, seen when it is not there
--   "page"    helper, raid (raid summons are chosen), head ("switch", "room" (a driver in Simple keeps its room), nil)
--   "scroll"  list = { { key, name, kind, tone, eyebrow, title, sub, and the offers ask, block, unblock, dismiss } }, from A to Z;
--             kick = { key, name, who (their name as it is shown), what, may (this player may kick), offer }: Kick & Block, about the Mage who cast first
-- Kick & Block is one button, on a bar of its own at the page's foot: the invisible button that kicks lies on it (UI.Slot), and nothing
-- that scrolls or moves up can bring another Mage under the mouse.
---------------------------------------------------------------------------

-- [data]
local offerIn = StateMod.offerIn

local function placeData(out)
	local plan = dr("Plan")
	plan = type(plan) == "table" and plan or {}
	out.due = plan.type ~= nil
	if inCombat() then
		-- (the fight froze the button where it lay: when it is not on its place, the place says so and promises nothing)
		out.title, out.sub, out.size, out.colour = W.L["Paused during combat"], W.L["the button works again after the fight"], "heading", "off"
		return out
	end
	out.title = S(plan.title) or (IsOpen() and W.L["Open · waiting for riders"] or W.L["Closed"])
	out.sub = S(plan.here) or S(plan.sub) or "" -- (the slot is in the Drive tab)
	if out.sub == DR.CREW_LINE then out.sub = dr("CrewLine") or out.sub end
	out.size, out.colour = S(plan.titleSize) or "display", S(plan.color) or "off"
	return out
end

local function inRaid()
	if type(IsInRaid) ~= "function" then return false end
	local r = W.Plain(call(IsInRaid))
	return r == true or r == 1
end
local function pageData(out)
	out.helper, out.raid = D.Role() == "helper", RaidMode()
	-- the Sell / Raid switch: for the character that runs the service
	local runs = D.Role() == "driver" and (type(DR.SetMode) == "function" or out.raid)
	out.head = runs and ((adv() or out.raid or inRaid()) and "switch" or "room") or nil
	return out
end

-- (2.6.1) Scroll of Liminal Passage anti-abuse & early-arrival banners (Driver Console)
function D.DecideScrollBanner(ev)
	if type(ev) ~= "table" then return nil end
	local who = short(ev.name or ev.key or "?")
	local feeStr = money(tonumber(ev.fee) or 5000)
	if ev.seenCast == true then
		if ev.arrived == true then
			return { kind = "hopped", border = "red", feeStr = feeStr, buttons = { "ask_fee", "block", "dismiss" },
				eyebrow = W.L["Hopped with a scroll"], -- (a card's words: they wrap, the card grows)
				title = who, sub = W.Lf("Hopped with a scroll · Ask hop fee (%s) by trade", feeStr) }
		elseif ev.autoKicked == true then
			local when = ""
			if N(ev.at) then
				local ok, d = pcall(date, "%d %b", N(ev.at))
				when = (W.Locale and W.Locale.ShortDate and W.Locale.ShortDate(N(ev.at))) or (ok and d or "") or ""
			end
			local reason = W.L["Cast Scroll of Liminal Passage during a summon"]
			return { kind = "autokick", border = "red", buttons = { "unblock", "dismiss" },
				eyebrow = W.L["Scroll abuse blocked"],
				title = W.Lf("%s · Mage (Auto-kicked & blocked)", who),
				sub = when ~= "" and (reason .. " · " .. when) or reason }
		end
		return { kind = "casting", border = "red", buttons = { "kick_block", "dismiss" },
			eyebrow = W.L["Scroll cast detected"],
			title = W.Lf("%s · Mage is casting Scroll of Liminal Passage", who),
			sub = W.L["Booked for a summon, not a scroll hop."] }
	elseif ev.arrivedBeforeSummon == true then
		return { kind = "early", border = "amber", buttons = { "block", "dismiss" },
			eyebrow = W.L["Arrived early (warn only)"],
			title = who, sub = W.L["This Mage arrived without a summon (could be a flight or city portal)."] }
	end
	return nil
end

local OFFERS = {
	ask_fee = { "ask", "scrollAsk", "primary" }, block = { "block", "scrollBlock", "danger" }, unblock = { "unblock", "scrollUnblock", "dark" },
	dismiss = { "dismiss", "scrollDismiss", "dark" },
}
local function byKey(a, b) return tostring(a.key) < tostring(b.key) end
local function warningIn(out, key, name, spec, fee)
	local n = #out.list + 1
	local it = out.spare[n] or {}
	out.spare[n], out.list[n] = it, it
	it.key, it.name, it.kind, it.tone = key, name, spec.kind, spec.border == "amber" and "waiting" or "bad"
	it.eyebrow, it.title, it.sub = spec.eyebrow, spec.title, spec.sub
	it.ask, it.block, it.unblock, it.dismiss = nil, nil, nil, nil
	for _, id in ipairs(spec.buttons) do
		local how = OFFERS[id]
		if how then
			local word = id == "ask_fee" and W.Lf("Ask hop fee (%s)", spec.feeStr) or id == "block" and W.L["Block"] or id == "unblock" and W.L["Unblock"] or W.L["Dismiss"]
			local o = offerIn(it, how[1], word, how[2], nil, nil, nil, how[3])
			o.arg = { key = key, name = name, fee = fee }
		end
	end
end
-- the leader takes people out, and an assistant of a raid; a Mage who has left already is only blocked
local function mayKick(name)
	return call(W.InGroupWith, name) ~= true or dr("IsLeader") == true or dr("CanRunRaid") == true
end
local function scrollData(out)
	out.list, out.spare = out.list or {}, out.spare or {}
	for i = #out.list, 1, -1 do out.list[i] = nil end
	local first, at
	local abuse = type(DR.scrollAbuse) == "table" and DR.scrollAbuse or {}
	for key, a in pairs(abuse) do
		if type(a) == "table" and not a.dismissed then
			local arrived = a.status == "hopped with a scroll"
			local blk = dr("BlockEntry", key)
			local spec = D.DecideScrollBanner({ seenCast = true, arrived = arrived, autoKicked = not arrived and a.kickPending == false,
				name = a.name or key, fee = a.hopFeeDue or 5000, at = type(blk) == "table" and N(blk.at) or N(call(time)) })
			if spec then
				warningIn(out, key, a.name or key, spec, a.hopFeeDue or 5000)
				local t = N(a.at) or 0
				if spec.kind == "casting" and (not first or t < at or t == at and tostring(key) < tostring(first)) then first, at = key, t end
			end
		end
	end
	for key, c in pairs(type(DR.customers) == "table" and DR.customers or {}) do
		if type(c) == "table" and c.arrivedWithoutSummon and not c.arrivedWarnDismissed and not c.scrollCastSeen and not abuse[key] then
			local spec = D.DecideScrollBanner({ seenCast = false, arrivedBeforeSummon = true, name = c.name or key, at = c.at })
			if spec then warningIn(out, key, c.name or key, spec) end
		end
	end
	table.sort(out.list, byKey)
	out.kick = nil
	if first then
		local k = out.first or {}
		out.first, out.kick = k, k
		k.key, k.name = first, abuse[first].name or first
		k.who, k.what = short(k.name), W.L["Scroll cast detected"]
		k.may = mayKick(k.name) and true or false
		offerIn(k, "offer", W.L["Kick & Block"], nil, not k.may and W.L["not the group's leader"] or inCombat() and W.L["the button works again after the fight"] or nil,
			k.who, W.L["Kick & Block"], "danger")
	end
	return out
end

local VIEWS = { place = placeData, page = pageData, scroll = scrollData }
function Mod.Data(arg, out)
	local view = VIEWS[arg and arg.view]
	if not view then error("UI.Driver.Console: no view " .. tostring(arg and arg.view)) end
	return view(out or {})
end

-- [acts]
-- Each answers the warning it stands in. The one under it moves up, so the list takes no click for the next half second (settled).
Mod.Acts = {
	scrollAsk = function(who)
		local u = DR.units and DR.units[who.key]
		if u and type(InitiateTrade) == "function" and not (type(W.IsBlocked) == "function" and W.IsBlocked("trade-open")) then
			W.Try("trade-open", InitiateTrade, u)
			return true
		end
		toast(W.Lf("Ask hop fee (%s) by trade", money(who.fee or 5000)), "info")
		return false, "far"
	end,
	scrollBlock = DrawMod.settled(function(who) return dr("ScrollBlock", who.key, who.name) end),
	scrollUnblock = DrawMod.settled(function(who)
		if type(DR.Unblock) == "function" then return dr("Unblock", who.name) end
		return dr("Unblacklist", who.name)
	end),
	scrollDismiss = DrawMod.settled(function(who) return dr("ScrollDismiss", who.key) end),
}

-- [draw]
local UI = W.UI
local offerTo = StateMod.offerTo
local FOOT_AIR = 8 -- over and under the bar at the page's foot
local PLACE, PAGE, SCROLL = { view = "place" }, { view = "page" }, { view = "scroll" }
local said = { place = {}, page = {}, scroll = {} }

-- The hero card: the big button's slot at its top (the secure WuberDriveButton is laid over it) and, under it, the
-- Drive row (buildControls). The card's violet fill, line and glow are drawn here; docked, the button shows only its
-- words and its accent line on top. (3.0.0) The card and its corners are the look's; the line round it has the colour of what the
-- button says.
local function buildSlot(v)
	local hero = CreateFrame("Frame", nil, v)
	hero:SetPoint("TOPLEFT", v.up, "TOPLEFT", PAD, -(STRIP_H + CARD_GAP))
	hero:SetSize(SLOT_W, HERO_H)
	hero.glow = T.StateGlow(hero, "accent", 1, 14) -- (design 1) the big button keeps its state glow until its own redesign
	hero.glow:SetAlpha(0.5) -- strength by region alpha (D.HERO_LOOK)
	hero.surface = T.Surface(hero, "raised")
	hero.bg = hero.surface.fill
	hero.fill = BuildMod.HeroFill(hero, SLOT_W, HERO_H, "raised.radius", -2)
	hero.rim = T.Edge(hero, "glow", nil, "BORDER", 0, 1.5)
	-- a light that sweeps across once when a new click becomes due (moves; never scales)
	hero.shine = T.Tex(hero, "shimmer", "ARTWORK")
	hero.shine:SetSize(90, HERO_H - 6)
	hero.shine:SetPoint("LEFT", hero, "LEFT", 0, 0)
	hero.shine:SetAlpha(0)
	hero.shine:Hide()
	hero:EnableMouse(true)
	v.hero = hero

	local slot = CreateFrame("Frame", nil, v)
	slot:SetPoint("TOPLEFT", hero, "TOPLEFT", 0, 0) -- (2.9.1) the card's top: the row is under it, inside the card
	slot:SetSize(SLOT_W, SLOT_H)
	-- what the button would say (seen only while no button is docked over the slot)
	slot.bar = CreateFrame("Frame", nil, slot)
	slot.bar:SetPoint("BOTTOMLEFT", slot, "BOTTOMLEFT", 16, 0) -- S3: the whole bottom, between the corners
	slot.bar:SetPoint("BOTTOMRIGHT", slot, "BOTTOMRIGHT", -16, 0)
	slot.bar:SetHeight(3)
	slot.barFill = T.PillFill(slot.bar, "off", 3, "ARTWORK", 0)
	slot.title = T.Text(slot, "display", "white", "LEFT", "bold")
	slot.title:SetPoint("BOTTOMLEFT", slot, "LEFT", 20, 2)
	slot.title:SetPoint("BOTTOMRIGHT", slot, "RIGHT", -16, 2)
	slot.title.wuberMin = T.SIZE.heading
	slot.sub = T.Text(slot, "body", "white", "LEFT", "regular")
	slot.sub:SetPoint("TOPLEFT", slot, "LEFT", 20, -6)
	slot.sub:SetPoint("TOPRIGHT", slot, "RIGHT", -16, -6)
	T.Lines(slot.sub, 2)
	slot:EnableMouse(true)
	v.slot = slot
	for _, f in ipairs({ hero, slot }) do T.Tip(f, W.L["The big button"], placeTip) end
end

-- (text fit) the pieces a pill's words may break between onto its second line: words (with their space), and each
-- full-width character (Chinese, Korean) on its own
local function rowPieces(text)
	local out, cur, i = {}, "", 1
	while i <= #text do
		local c = text:byte(i)
		local n = c >= 240 and 4 or (c >= 224 and 3 or (c >= 192 and 2 or 1))
		local ch = text:sub(i, i + n - 1)
		if n >= 3 then
			if cur ~= "" then out[#out + 1] = cur end
			out[#out + 1], cur = ch, ""
		else
			cur = cur .. ch
			if ch == " " then out[#out + 1], cur = cur, "" end
		end
		i = i + n
	end
	if cur ~= "" then out[#out + 1] = cur end
	return out
end

-- (text fit) every word each pill of the Drive row can show fits it at the width it was given: the game's width of the
-- words in the label's full font, times 1.08, within the pill less its height, on one line or two (a tall pill)
local function rowFits(v, words)
	local raw = v:CreateFontString(nil, "OVERLAY")
	raw:Hide()
	pcall(raw.SetWordWrap, raw, false)
	local fits = true
	for _, row in ipairs(words) do
		local pill, fs = row[1], row[1].label
		pcall(T.SetFont, raw, fs.wuberBase, fs.wuberWeight or "medium")
		local room = (tonumber((pill:GetWidth())) or 0) - (tonumber((pill:GetHeight())) or 0)
		local lines = (tonumber((pill:GetHeight())) or 0) >= 34 and 2 or 1
		-- (2.9.1) the wider of the game's width and Inter's own measure (T.TextWidth), as the secure overlays' check reads them:
		-- the compact row is narrower, and a word the game drew 2 px narrower than Inter's measure passed here and not there
		local function wid(s)
			s = s:gsub("%s+$", "")
			raw:SetText(s)
			local got = tonumber((raw:GetStringWidth())) or 0
			if type(T.MeasureText) == "function" and fs.wuberBase then
				got = math.max(got, tonumber((T.MeasureText(s, fs.wuberBase, fs.wuberWeight or "medium"))) or 0)
			end
			return got * 1.08
		end
		for _, t in ipairs(row[2]) do
			t = tostring(t or "")
			if wid(t) > room then
				local used, line = 1, ""
				for _, p in ipairs(rowPieces(t)) do
					if wid(p) > room then used = lines + 1 break end
					if line ~= "" and wid(line .. p) > room then used, line = used + 1, p else line = line .. p end
				end
				if used > lines then fits = false end
			end
		end
	end
	raw:SetText("")
	return fits
end

-- A button of the row that an invisible one lies on at times: the first act it is offered takes its click, so it gets one before
-- UI.Slot hangs its own on it.
local BACK = { label = "", act = "back" }
local function ownClick(b)
	b:Offer(BACK, Mod)
	b:Offer(nil)
end

-- Open / Close, Pause / Resume, Advertise (raid summons: Warlocks): (2.9.1) the hero card's bottom row, ROW_IN inside its sides, 4 under
-- the slot. The pills are above the card (frame level), so the card's own tooltip never takes their clicks.
local function buildControls(v)
	local inner = SLOT_W - 2 * ROW_IN
	local w = math.floor((inner - 12) / 3)
	local lift = v.hero:GetFrameLevel() + 2
	v.open = T.Pill(v, W.LC("button", "Open"), "primary", w, PILL_H)
	v.open:SetPoint("TOPLEFT", v.slot, "BOTTOMLEFT", ROW_IN, -4)
	v.pause = T.Pill(v, W.L["Pause"], "dark", w, PILL_H)
	v.pause:SetPoint("LEFT", v.open, "RIGHT", 6, 0) -- (2.9.1) 6 apart: the compact row's room is its words'
	-- raid summons: who summons (in place of Advertise)
	-- (round 13, I17) "Warlocks": "Summoners" didn't fit its pill ("Summone...")
	v.pick = T.Pill(v, W.L["Warlocks"], "dark", w, PILL_H)
	v.pick:SetPoint("LEFT", v.pause, "RIGHT", 6, 0)
	-- (round 13, I18) its one word has the pill's width, less a small inset (not half its height)
	v.pick.label:SetPoint("LEFT", v.pick, "LEFT", 10, 0)
	v.pick.label:SetPoint("RIGHT", v.pick, "RIGHT", -10, 0)
	v.pick:Hide()
	v.advert = T.Pill(v, W.L["Advertise"], "dark", w, PILL_H)
	v.advert:SetPoint("LEFT", v.pause, "RIGHT", 6, 0)
	for _, p in ipairs({ v.open, v.pause, v.pick, v.advert }) do if p:GetFrameLevel() < lift then p:SetFrameLevel(lift) end end
	ownClick(v.open)
	ownClick(v.advert)
	-- (text fit) Open and Advertise carry the secure Go and Advert overlays, so their size is decided once, here, for every
	-- word each can show, and kept (T.Reserve): in a fight the words change, never the place. The three
	-- pills share the row by those words: each gets what it needs and the rest is shared evenly; when the row is too narrow
	-- for all three, the smaller needs are met first and the widest share what is left. If a word still does not fit its
	-- pill then (the game's own width, the margin 1.08, two lines where a word breaks: rowFits), the row is laid on two
	-- lines, decided here once: Open the whole width, then Pause and Advertise (or Warlocks) half each; the card grows and
	-- the content below moves down by one row (v.rowExtra, read by drawControls). English too (2.6.0): "Advertise!" did not fit a third of the row.
	local words = {
		{ v.open, { W.LC("button", "Open"), W.L["Stop driving"], W.L["Start"], W.L["Stop"] } }, -- (2.9.1) Start and Stop: raid summons' words
		{ v.pause, { W.L["Pause"], W.L["Resume"] } },
		-- (2.8.2) Warlocks (raid summons) takes Advertise's place and width, so its word is counted here too ("Hexenmeister")
		{ v.advert, { W.L["Advertise"], W.L["Advertise!"], W.Lf("Advert %dm", 15), W.L["In combat"], W.L["No channel"], W.L["Warlocks"] } },
	}
	if type(T.FitWidth) == "function" and type(T.FlowShare) == "function" then
		local need, total = {}, inner - 12
		for i, row in ipairs(words) do
			local most = 0
			for _, t in ipairs(row[2]) do most = math.max(most, tonumber((T.FitWidth(row[1].label, t))) or 0) end
			need[i] = math.ceil(most * 1.08) + PILL_H -- (2.9.1) with the fit margin rowFits and the overlays' check read words at
		end
		-- (rows that flow) T.FlowShare: each its need and the rest evenly; too narrow, the small needs first
		local widths = T.FlowShare(need, total)
		widths[3] = math.max(widths[3], total - widths[1] - widths[2]) -- (what the rounding left over: the row ends as far in as it starts)
		for i = 1, 3 do words[i][1]:SetWidth(widths[i]) end
		if not rowFits(v, words) then
			local half = math.floor((inner - 6) / 2) -- (6 apart, as in one line: the pair ends where the button over it does)
			v.open:SetWidth(inner)
			v.pause:ClearAllPoints()
			v.pause:SetPoint("TOPLEFT", v.open, "BOTTOMLEFT", 0, -8)
			v.pause:SetWidth(half)
			v.advert:SetWidth(inner - 6 - half)
			v.rowExtra = PILL_H + 8
			v.up:SetHeight(TOP_FIXED + v.rowExtra)
			v.hero:SetHeight(HERO_H + v.rowExtra)
		end
		v.pick:SetWidth(v.advert:GetWidth()) -- (raid summons: Warlocks stands in Advertise's place)
	end
	if type(T.Reserve) == "function" then
		for _, row in ipairs(words) do T.Reserve(row[1], row[2]) end
		T.Reserve(v.pick, { W.L["Warlocks"] })
	end
	-- the place of Kick & Block at the page's foot (drawKick): what lies here while a Mage comes, changes or goes takes no click
	local foot = CreateFrame("Frame", nil, v)
	foot:SetPoint("BOTTOMLEFT", v, "BOTTOMLEFT", PAD, FOOT_AIR)
	foot:SetSize(SLOT_W, 1)
	foot:SetFrameLevel(v:GetFrameLevel() + 9) -- (its pause lies ten higher: over the list, under what opens over the page)
	v.kickPlace = foot
end

-- one sweep of light across the card (position only, 0.65 s)
local function sweep(hero)
	if T.FxLevel and T.FxLevel() == "off" then return end
	local t0 = now()
	local travel = SLOT_W - 90
	hero.shine:SetVertexColor(T.RGB("white"))
	hero.shine:Show()
	safeScript(hero, "OnUpdate", function(self)
		local p = (now() - t0) / 0.65
		if p >= 1 then
			self.shine:SetAlpha(0)
			self.shine:Hide()
			self:SetScript("OnUpdate", nil)
			return
		end
		self.shine:SetPoint("LEFT", self, "LEFT", travel * p, 0)
		self.shine:SetAlpha(0.25 * math.sin(math.pi * p))
	end)
end

local function drawSlot(v)
	ensureDrawHooks()
	local d = Mod.Data(PLACE, said.place)
	local slot, hero = v.slot, v.hero
	slot.says = d.title -- (UI.Driver.State's strip asks)
	local titleChanged = slot.title.wuberWordsEpoch ~= StateMod.drawEpoch or slot.title.wuberText ~= d.title
	if titleChanged then
		slot.title.wuberWordsEpoch = StateMod.drawEpoch
		slot.title:SetText(d.title)
	end
	local sizeName = T.SIZE[d.size] and d.size or "display"
	if slot.title.wuberBase ~= T.SIZE[sizeName] then
		pcall(T.SetFont, slot.title, sizeName, "bold")
		titleChanged = true
	end
	if titleChanged then pcall(T.Fit, slot.title) end
	wordsAt(slot.sub, d.sub)
	local colour = ({ go = "gold", wait = "amber", alert = "red", off = "off", idle = "off" })[d.colour] or "accent"
	paintAt(slot.barFill, colour)
	local look = HERO[d.colour] or HERO.off
	-- the colours keep alpha 1; how strong each is, is the region's alpha
	paintAt(hero.glow, look[1])
	hero.glow:SetAlpha(look[2])
	paintAt(hero.rim, look[3])
	hero.rim:SetAlpha(look[4])
	hero.fill:Paint(look[5])
	slotWords(v, buttonDocked(), colour == "off") -- S3: no line while idle or closed
	-- a new click is due: one sweep of light
	if d.due and not hero.wasDue and hero:IsVisible() then sweep(hero) end
	hero.wasDue = d.due
end

-- A button that has just come to mean something else takes no click for half a second (UI.Driver.Draw's Shows), and the invisible one
-- that belongs to it stays away as long; then the page is drawn once more, which brings it back.
local function resting(v, place, b, what)
	if not DrawMod.Shows(place, b, what) then return false end
	if not v.wakes then
		v.wakes = true
		W.After(0.62, function()
			v.wakes = nil
			redraw()
		end)
	end
	return true
end
-- o: the offer. on: the click on it is the game's (the slot's invisible button lies there), so it carries no act of ours.
local function slotOffer(name, b, o, on, waits, shown)
	offerTo(b, o, on)
	if on and not waits then UI.Slot(name, b, shown or {}) else UI.Slot(name, b, nil, o and o.off or "off") end
end

local function buildKick(v)
	local bar = T.Card(v, SLOT_W, 60, { kind = "alert" })
	bar:SetPoint("BOTTOMLEFT", v.kickPlace, "BOTTOMLEFT", 0, 0)
	local c = T.Column(bar, { pad = "pad.card" })
	local words = CreateFrame("Frame", nil, c.body)
	words:SetSize(100, 1)
	local wc = T.Column(words, { pad = 0, gap = 2 })
	bar.who = wc:Add(T.Text(wc.body, "body", "white", "LEFT", "bold"))
	bar.what = wc:Add(T.Text(wc.body, "caption", "bad", "LEFT", "medium"))
	bar.kick = T.Pill(c.body, "", "danger", nil, PILL_H)
	bar.kick:Stands()
	c:Row({ words, bar.kick }, { fill = words, align = "RIGHT" })
	ownClick(bar.kick)
	return bar
end
local KICK = { "who", "what" }
-- Kick & Block at the page's foot -> the room it takes there
local function drawKick(v, d)
	local k, bar = d.kick, v.kickBar
	if k and not bar then
		bar = buildKick(v)
		v.kickBar = bar
	end
	local h = 0
	if k then
		bar.name = k.name
		if T.Changed(bar, k, KICK) then
			bar.who:SetText(k.who)
			bar.what:SetText(k.what)
		end
		bar:Show()
	end
	local waits = resting(v, "kick", v.kickPlace, k and k.key or "nobody")
	if bar then
		slotOffer("kick", bar.kick, k and k.offer, k ~= nil and k.may, waits, k) -- (a fight dims it; the invisible one stays, and says so at a click)
		if k then
			h = T.FitPart(bar, SLOT_W)
			if v.kickPlace:GetHeight() ~= h then v.kickPlace:SetHeight(h) end
			h = h + 2 * FOOT_AIR
		else
			bar:Hide()
		end
	end
	return h
end

local function drawControls(v)
	ensureDrawHooks()
	local p, row = Mod.Data(PAGE, said.page), v.row or StateMod.Offers()
	v.warned = Mod.Data(SCROLL, said.scroll)
	local bar = p.head == "switch"
	shownAt(v, "modeBar", bar)
	if bar and v.modeBar.value ~= (p.raid and "raid" or "sell") then v.modeBar:SetValue(p.raid and "raid" or "sell") end
	-- (design 2, P2) the switch is in the header zone, left of the window's buttons (D.PlaceModeBar, looked at on
	-- every draw: the fold button comes and goes): it takes 2 more than the buttons do. Only when its words do not
	-- fit there is it a row of its own under them (36).
	local hdr = 0
	-- (#23) in Simple a driver keeps the 2 the switch takes in Advanced (the switch itself is only hidden there), so the
	-- Drive tab, and the big summon button docked in its slot, do not move when the mode is switched in a fight.
	-- The one case that still moves: Advanced needing the row of its own (36, its words do not fit the header zone):
	-- a switch to Simple in a fight then moves the slot, and the button follows it when the fight ends.
	if bar then hdr = StateMod.placeModeBar(v) and 2 or 36 elseif p.head then hdr = 2 end
	-- (design 2, C) the status strip is full width: it starts under the window's buttons (UI.HEAD_ROW)
	local head = N(UI.HEAD_ROW) or 44
	if v.hdr ~= hdr then
		v.hdr = hdr
		v.up:ClearAllPoints()
		v.up:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -(hdr + head))
		v.up:SetPoint("TOPRIGHT", v, "TOPRIGHT", 0, -(hdr + head))
	end
	-- (text fit) v.rowExtra: the Drive row laid on two lines when its words do not fit one (buildControls); nil else
	-- (2.9.1) the Drive row is the card's bottom row: a crew helper has none, so the card is just the slot there
	local heroH = p.helper and SLOT_H or (HERO_H + (v.rowExtra or 0))
	if v.heroH ~= heroH then
		v.heroH = heroH
		v.hero:SetHeight(heroH)
		v.hero.fill:Fit(SLOT_W, heroH)
	end
	local top, foot = TOP_FIXED - HERO_H + heroH + hdr + head, drawKick(v, v.warned)
	if v.scrollTop ~= top or v.scrollFoot ~= foot then
		v.scrollTop, v.scrollFoot = top, foot
		v.scroll:ClearAllPoints()
		v.scroll:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -top)
		v.scroll:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", 0, foot)
	end
	local first, third = row.go or row.close, row.pick or row.advert
	slotOffer("go", v.open, first, row.posts, resting(v, "go", v.open, first and first.act))
	offerTo(v.pause, row.pause)
	resting(v, "pause", v.pause, row.pause and row.pause.act)
	offerTo(v.pick, row.pick)
	StateMod.paintAdvert(v, row, resting(v, "third", row.pick and v.pick or v.advert, third and third.act))
end

-- A scroll warning. (3.0.0) A card of the look whose words are measured: a title of two lines pushes the next one down.
local WARN = { "kind", "tone", "eyebrow", "title", "sub", "ask", "block", "unblock", "dismiss" }
local ANSWERS = { "ask", "block", "unblock", "dismiss" }
local function warnCard(v)
	local card = T.Card(v.scroll.content, SLOT_W, 90, { kind = "alert" })
	local c = T.Column(card, { pad = "pad.card", gap = 4 })
	card.eyebrow = c:Add(T.Text(c.body, "caption", "bad", "LEFT", "bold"))
	card.title = c:Add(T.Text(c.body, "body", "white", "LEFT", "bold"))
	card.sub = c:Add(T.Text(c.body, "caption", "quiet", "LEFT", "medium"))
	card.btns = {}
	local pills = {}
	for i, id in ipairs(ANSWERS) do
		local b = T.Pill(c.body, "", "dark", nil, 28)
		b:Stands()
		b:Hide()
		card.btns[id], pills[i] = b, b
	end
	c:Add(c:Row(pills, { gap = "gap.usual" }), { gap = "gap.usual" })
	return card
end
local function drawScrollBanners(v, y)
	local list = (v.warned or Mod.Data(SCROLL, said.scroll)).list
	v.scrollCards = v.scrollCards or {}
	for i, it in ipairs(list) do
		local card = v.scrollCards[i]
		if not card then
			card = warnCard(v)
			v.scrollCards[i] = card
		end
		card.key = it.key .. " " .. it.kind
		if T.Changed(card, it, WARN) then
			card:SetKind(it.tone == "waiting" and "warn" or "alert")
			card.eyebrow:SetTextColor(T.RGB(it.tone))
			card.eyebrow:SetText(it.eyebrow)
			card.title:SetText(it.title)
			card.sub:SetText(it.sub)
			for _, id in ipairs(ANSWERS) do card.btns[id]:Offer(it[id], Mod) end
		end
		card:Show()
		StateMod.placeAt(card, "TOPLEFT", v.scroll.content, PAD, -y)
		y = y + T.FitPart(card, SLOT_W) + 10
	end
	for i = #list + 1, #v.scrollCards do
		v.scrollCards[i]:Hide()
		v.scrollCards[i].key = nil
	end
	return y
end
-- [end]

-- (tests and the secure layer ask these) The drawn Kick & Block while it may be used, and the Mage it is about.
function D.ScrollKickTarget()
	local v = D.ui and D.ui.console
	local bar = v and v.kickBar
	if not bar or D.sub or D.pageMoving or D.SheetOpen() or Provider() or inCombat() then return nil end
	if not bar.kick:IsVisible() or bar.kick.inactive or DrawMod.Rest(v.kickPlace) then return nil end
	return bar.kick, bar.name
end

-- The click on Kick & Block has gone to the game (sent false: the name was none it may be told). The server takes them out a moment later
-- or not at all, so the kick is only written down when they are out of the group; still in it after two seconds, the driver hears so.
function D.OnScrollKicked(name, sent)
	local tries = sent == false and 1 or 9
	local function look()
		tries = tries - 1
		if call(W.InGroupWith, name) ~= true then
			if dr("ScrollKicked", name) then D.Refresh(true) end
		elseif tries > 0 then
			W.After(0.25, look)
		else
			toast(W.Lf("%s is still in the group. Right-click their portrait to remove them.", short(name)), "warn")
			D.Refresh(true)
		end
	end
	look()
end

local ui -- the built tab (D.ui for tests)
local refreshNow -- (below)

-- (2.3) the Drive tab's page may have changed: UI.Fold works it out
local function pageChanged() W.Fire("PAGE") end

---------------------------------------------------------------------------
-- Screens (UI_Drive.lua's), the sheets, and the big button's dock
---------------------------------------------------------------------------

-- (design 2, N) the console, the welcome or the provider page: whichever shows under the pushed pages
local function baseView()
	if ui.mode == "setup" and ui.setup then return ui.setup end
	for _, f in ipairs({ ui.console, ui.welcome, ui.provider }) do
		if f and f:IsShown() then return f end
	end
	return ui[ui.mode or "console"] -- hidden by the push before: the one the page's mode shows
end

-- (design 2, N) A pushed page comes in from the right over 'under' (push) or leaves that way while 'under' comes
-- back (pop), cut off by the Drive tab's body (360 wide in the wide window too). While it travels D.Slot gives no
-- slot; only one of the two is on screen during the move, opts.single: no frame level is touched (the big button never sits where its slot is not) and the Advertise overlays stay away (the window's
-- animUntil); both are laid again when the move ends. In combat nothing travels (opts.secure): a swap at once.
local function pageMove(page, under, push)
	local U = W.UI
	local wst = U and U.state
	if not (ui.root:IsVisible() and wst) then
		A.StopPage(ui.parent)
		if push then
			if under and under ~= page then under:Hide() end
			page:Show()
		else
			page:Hide()
			if under and under ~= page then under:Show() end
		end
		return
	end
	local opts = { clip = ui.parent, width = N(Try(ui.parent, "GetWidth")) or 360, secure = true, single = true, onDone = function()
		D.pageMoving = nil
		if wst.animUntil and wst.animUntil > now() then wst.animUntil = now() end
		D.SyncDock()
		if type(U.SyncSecure) == "function" then call(U.SyncSecure) end
	end }
	D.pageMoving = true
	local until_ = now() + T.MOTION.page + 0.02
	if (N(wst.animUntil) or 0) < until_ then wst.animUntil = until_ end
	local moves
	if push then moves = A.Push(page, under, opts) else moves = A.PopPage(page, under, opts) end
	if not moves then
		D.pageMoving = nil
		wst.animUntil = now()
	end
end

-- Shows a screen over the console ("console" goes back to it). Returns true when it shows.
function D.ShowScreen(name, arg)
	if not ui and W.UI and type(W.UI.EnsureTab) == "function" then W.UI.EnsureTab("Drive") end
	if not ui then return false end
	name = S(name) or "console"
	-- (3.0.0) the setup is what the tab itself shows now (D.Mode): it is not pushed over itself
	if name == "wizard" and D.Mode() == "setup" then
		if D.sub then D.ShowScreen("console") end
		refreshNow()
		if ui.setup then ui.subs.wizard.enter(arg) end
		D.Refresh(true)
		return true
	end
	if name == "messages" and type(W.db) == "table" then W.db.msgSeen = true end -- the footer glow stops
	if name == "sheet" or name == "menu" then return D.ShowSheet(name, arg) end
	if name == "console" then
		local old = D.sub and ui.subs[D.sub]
		D.sub = nil
		-- (design 2, N) the back route: the page leaves to the right and the console comes back from the left
		if old then pageMove(old.frame, baseView(), false) end
		D.Refresh()
		D.SyncDock()
		-- (round 32, HUNT-110) the Advertise overlay lies over its pill again at once, not at the next tick
		if W.UI and type(W.UI.SyncSecure) == "function" then call(W.UI.SyncSecure) end
		pageChanged()
		return true
	end
	local maker = D.screens[name]
	if type(maker) ~= "function" then return false end
	local scr = ui.subs[name]
	if not scr then
		local ok, s = pcall(maker, ui.root)
		if not ok or type(s) ~= "table" or not s.frame then
			W.Error("drive screen " .. name, ok and W.L["no frame"] or s)
			return false
		end
		scr = s
		scr.frame:SetFrameLevel(ui.root:GetFrameLevel() + 20)
		ui.subs[name] = scr
	end
	-- (design 2, N) the page comes in from the right over what is there: the page before it, else the console
	A.StopPage(ui.parent)
	local under = D.sub and D.sub ~= name and ui.subs[D.sub] and ui.subs[D.sub].frame or nil
	if not (under and under:IsShown()) then under = baseView() end
	for n, s in pairs(ui.subs) do
		if n ~= name and s.frame ~= under and s.frame:IsShown() then s.frame:Hide() end
	end
	local was = D.sub
	D.sub = name
	if scr.enter then call(scr.enter, arg) end
	if scr.update then call(scr.update) end
	if was == name and scr.frame:IsShown() then scr.frame:Show() else pageMove(scr.frame, under, true) end
	D.SyncDock()
	-- (round 47, AUD-213) the Advertise overlay leaves its pill at once, not at the next tick (UI.SyncSecure does nothing in combat)
	if W.UI and type(W.UI.SyncSecure) == "function" then call(W.UI.SyncSecure) end
	pageChanged()
	return true
end

function D.CurrentScreen() return D.sub or "console" end

-- the bottom sheets (the price/place sheet "sheet", the row menu "menu"), UI_Drive.lua's
function D.ShowSheet(name, arg)
	if not ui and W.UI and type(W.UI.EnsureTab) == "function" then W.UI.EnsureTab("Drive") end
	if not ui then return false end
	local maker = D.screens[name]
	if type(maker) ~= "function" then return false end
	local sh = ui.sheets[name]
	if not sh then
		local ok, s = pcall(maker, ui.root)
		if not ok or type(s) ~= "table" or not s.frame then
			W.Error("drive sheet " .. name, ok and W.L["no frame"] or s)
			return false
		end
		sh = s
		ui.sheets[name] = sh
		-- (2.3) a sheet's page is nil (folded): closing it gives the page back
		local before = sh.frame.onClose
		sh.frame.onClose = function(self)
			if type(before) == "function" then pcall(before, self) end
			-- (round 47, AUD-213) the overlays dock back at once (UI.SyncSecure does nothing in combat)
			if W.UI and type(W.UI.SyncSecure) == "function" then call(W.UI.SyncSecure) end
			pageChanged()
			if ui and ui.console and (ui.console.openHeader or ui.console.qglass) then D.Refresh(true) end
		end
	end
	for n, s in pairs(ui.sheets) do
		if n ~= name and s.frame.open then s.frame:Close(true) end
	end
	if sh.enter then call(sh.enter, arg) end
	-- (round 9, C2) open, then draw: a sheet's share pill (UI.Share) only has a line while its
	-- sheet is open, so drawing first hid "Post to party" and stretched Nice under it until the
	-- next tick; then the secure overlays dock at once (no 1 s wait for the share button)
	-- (whole: the sheet's enter has drawn it, and nothing on it waits for the sheet to be open)
	sh.frame:Open()
	if sh.update and not sh.whole then call(sh.update) end
	if ui.console and ui.console.openHeader then ui.console.openHeader:Hide() end
	if ui.console and ui.console.qglass then ui.console.qglass:Hide() end
	D.SyncDock() -- the button leaves its slot while the sheet is over it
	if W.UI and type(W.UI.SyncSecure) == "function" then call(W.UI.SyncSecure) end
	pageChanged()
	return true
end

-- (fix round j) true while Settings, a sheet or a page other than `name` (nil: the console and the raid page
-- on it) is open over that page: its list's "more below" cue and soft edges must not be drawn then, whatever
-- frame level the page above has.
function D.PageOver(name)
	if D.sub and D.sub ~= name then return true end
	if D.SheetOpen() then return true end
	local U = W.UI
	return U and type(U.SettingsShown) == "function" and U.SettingsShown() and true or false
end

function D.SheetOpen()
	if not ui then return false end
	for _, s in pairs(ui.sheets) do
		if s.frame.open then return true end
	end
	return false
end

-- Whatever sheet is open is put away at once, as when the tab goes.
function D.CloseSheets()
	for _, s in pairs(ui and ui.sheets or {}) do
		if s.frame.open then s.frame:Close(true) end
	end
end

-- The big button's slot while the console is really on screen, else nil.
function D.Slot()
	if not ui or not ui.console then return nil end
	local U = W.UI
	local st = U and U.state
	if not st or not st.win then return nil end
	if st.tab ~= "Drive" or st.settingsOpen or st.moving or st.closing or st.splashing then return nil end
	if D.sub or D.pageMoving then return nil end -- (design 2, N) nor while a page is on its way
	-- an open price / place sheet lies over the slot: the secure button must not sit above it
	if D.SheetOpen() then return nil end
	-- the game is asked last: the tests above are plain Lua and answer most calls
	if not ui.console:IsVisible() or not st.win:IsShown() then return nil end
	if type(U.Covered) == "function" and U.Covered(ui.console.slot) then return nil end -- (3.0.0) a sheet or a card lies over it
	return ui.console.slot
end

-- The button's placing tells the slot at once whether its own words should show under it
-- (docked, the button's words are the ones on the card).
local function hookPlace()
	local B = DR.Button
	if type(B) ~= "table" or B.wuberSlotHook then return end
	local before = B.onPlace
	B.onPlace = function(isDocked, ...)
		if type(before) == "function" then pcall(before, isDocked, ...) end
		if not (ui and ui.console) then return end
		if isDocked == true then dockedAt(ui.console.slot) end -- (a fight that begins in a drag of the window lays it where the window is now)
		W.Safe("drive slot", slotWords, ui.console, isDocked == true)
	end
	B.wuberSlotHook = true
end

-- Docks the big button over the slot, or lets it float (out of combat only; a fight freezes it).
function D.SyncDock(force)
	hookPlace()
	if inCombat() then
		-- (#204) a fight freezes the button where it was docked: when its slot is gone (or moved) the paused look is
		-- taken off (alpha only), and put back when the slot is back where it was
		local B = DR.Button
		if type(B) == "table" and type(B.CombatView) == "function" then
			local slot = D.Slot()
			call(B.CombatView, slot ~= nil and slotStayed(slot))
		end
		return
	end
	-- (r54 C) a drag of the window changes nothing here: D.Slot answers nil while it moves, which used to let the
	-- big button float (and its mini console open) on every tick of the drag; the drop's UI.SyncSecure docks it again
	local st = W.UI and W.UI.state
	if st and st.moving then return end
	local B = DR.Button
	if type(B) ~= "table" or type(B.Dock) ~= "function" then return end
	local slot = D.Slot()
	local sig = "float"
	if slot then
		local l, b, w, h, s = slotAt(slot)
		if not l then
			slot, sig = nil, "float"
		else
			sig = ("%.1f:%.1f:%.1f:%.1f:%.3f"):format(l, b, w, h, s)
		end
	end
	if sig == D.dockSig and not force then return end
	D.dockSig = sig
	dockedAt(slot)
	call(B.Dock, slot)
end

---------------------------------------------------------------------------
-- (2.3) The unfolded console: UI.Driver.Draw builds and draws the side pane; its page and the hook under "Can riders see you?"
---------------------------------------------------------------------------

-- (2.9.0) GLOW UP: D.DrawGlowChip (UI.Driver.Draw) under Reach.lua's row. Chained here, because Reach.lua loads after Draw.lua
do
	local reach = D.DrawReach
	function D.DrawReach(v, y)
		if type(reach) == "function" then y = reach(v, y) or y end
		local ok, ny = pcall(D.DrawGlowChip, v, y)
		if ok and type(ny) == "number" then return ny end
		return y
	end
end

-- a page's layout: remember the state and redraw now (makes nothing after its build)
local function wideLayout(page)
	return function(unfolded)
		D.wide[page] = unfolded == true
		if ui then
			ui.dirty = true
			W.Safe("drive refresh", refreshNow)
		end
	end
end
D.WideLayout = wideLayout

D.FOLD.console = { build = DrawMod.buildConsoleSide, layout = wideLayout("console") }

-- the pages register with UI.Fold once, at login (or when the Drive tab is first built)
local function registerFold()
	local F = W.UI and W.UI.Fold
	if D.foldRegistered or type(F) ~= "table" or type(F.Register) ~= "function" then return end
	D.foldRegistered = true
	-- (design 2, C) the window's buttons are over the side pane's top right while it is wide: each driver page's
	-- side content is built in a frame that starts under them (UI.HEAD_ROW), down to the pane's bottom
	local head = N(W.UI.HEAD_ROW) or 44
	local function under(spec)
		local inner = {}
		return {
			build = function(holder)
				local f = CreateFrame("Frame", nil, holder)
				f:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -head)
				f:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", 0, 0)
				inner[holder] = f
				if spec.build then spec.build(f) end
			end,
			layout = function(unfolded, holder)
				if spec.layout then spec.layout(unfolded, inner[holder] or holder) end
			end,
		}
	end
	for _, page in ipairs({ "console", "raid", "earnings", "messages", "customers" }) do
		local spec = D.FOLD[page]
		if type(spec) == "table" then call(F.Register, page, under(spec)) end
	end
end

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------
-- (3.0.0) The setup page (UI.Driver.Wizard) as the Drive tab's own page, until there is a crew: the same page the Crew page pushes. Once
-- it is up it stays until the first Open or the way back (D.settingUp): a friend's Yes must not take it away under the player's hand.
local function showSetup(on)
	if on then D.settingUp = true elseif IsOpen() or RaidMode() then D.settingUp = nil end -- (who has gone over to raid summons is through with it)
	local scr = ui.subs.wizard
	if not scr then
		if not on then return end
		local ok, s = pcall(D.screens.wizard, ui.root)
		if not ok then W.Error("drive screen wizard", s) return end
		scr, ui.subs.wizard = s, s
		scr.frame:SetFrameLevel(ui.root:GetFrameLevel() + 20)
	end
	ui.setup = scr.frame
	if on == scr.frame:IsShown() then return end
	if on then call(scr.enter) end
	setShown(scr.frame, on)
end

refreshNow = function()
	if not ui or not ui.root:IsVisible() then return end
	ui.dirty, ui.calm = false, nil
	ui.at = now()
	local mode = D.Mode()
	ui.mode = mode
	if not D.pageMoving then
		local sub = D.sub and ui.subs[D.sub]
		local baseShown = not (sub and sub.frame and sub.frame:IsShown())
		setShown(ui.console, baseShown and mode == "console")
		setShown(ui.welcome, baseShown and mode == "welcome")
		setShown(ui.provider, baseShown and mode == "provider")
		if D.sub ~= "wizard" then showSetup(baseShown and mode == "setup") end
	end
	if mode == "setup" and ui.setup and D.sub ~= "wizard" then call(ui.subs.wizard.update) end
	if mode == "welcome" then paintWelcome(ui.welcome) end
	if mode == "console" then
		drawConsole(ui.console)
	elseif mode == "provider" then
		drawProvider(ui.provider)
	end
	if D.sub then
		local scr = ui.subs[D.sub]
		if scr and scr.update then call(scr.update) end
	end
	for _, sh in pairs(ui.sheets) do
		if sh.frame.open and sh.update then call(sh.update) end
	end
	D.SyncDock()
end

-- Something changed: redraws within a quarter of a second (now when `soon`).
function D.Refresh(soon)
	if not ui then return end
	ui.dirty = true
	if soon then ui.at = 0 end
end

-- (3.0.3) Something changed that only the numbers of the page follow (a driver heard, a rider asking somewhere): with the next redraw,
-- a second after the last one at most.
function D.RefreshCalm()
	if ui then ui.calm = true end
end

-- (a redraw only reads the driver's settings: they are looked up once for it, DR.CharOnce)
do
	local draw = refreshNow
	refreshNow = function()
		local once = DR and DR.CharOnce
		if type(once) == "function" then return once(draw) end
		return draw()
	end
end
function D.RefreshNow() W.Safe("drive refresh", refreshNow) end

local function idleRefreshGap()
	if DR and type(DR.customers) == "table" and next(DR.customers) ~= nil then return 1 end
	-- (raiders who wait and "Just 10 more minutes" have a clock on the page too)
	if RaidMode() and type(DR.raidRows) == "table" and next(DR.raidRows) ~= nil or D.TenMoreCounting() then return 1 end
	return 30
end

local noteAt, lastNote = 0, nil
local function onUpdate()
	if not ui then return end
	local t = now()
	if t - noteAt >= 1 then
		noteAt = t
		local note, why = nil, nil
		if W.ChannelNote then note, why = W.ChannelNote() end
		note = note or why -- (4.2.1: "refused" has no words any more, and still changes what the pages say: they are drawn anew for it)
		if note ~= lastNote then
			lastNote = note
			ui.dirty = true
		end
	end
	if (ui.dirty and t - (ui.at or 0) >= 0.25) or (ui.calm and t - (ui.at or 0) >= 1) or t - (ui.at or 0) >= idleRefreshGap() then
		W.Safe("drive refresh", refreshNow)
	end
end

function D.Build(parent)
	if ui and ui.parent == parent then return ui.root end
	local root = CreateFrame("Frame", nil, parent)
	root:SetAllPoints(parent)
	ui = { parent = parent, root = root, subs = {}, sheets = {}, dirty = true, at = 0 }
	D.ui = ui
	ui.console = buildConsole(root)
	ui.welcome = buildWelcome(root)
	ui.provider = buildProvider(root)
	-- compat names for older tests and tools
	ui.drive, ui.go = ui.console, ui.console.open
	safeScript(root, "OnShow", function()
		ui.dirty = true
		refreshNow()
	end)
	safeScript(root, "OnHide", function()
		D.CloseSheets()
		D.SyncDock()
	end)
	safeScript(root, "OnUpdate", onUpdate)
	W.Safe("drive fold", registerFold)
	W.Safe("drive build", refreshNow)
	return root
end

---------------------------------------------------------------------------
-- The tab, and a window of its own (only if the Wuber window offers no tabs)
---------------------------------------------------------------------------

local tabbed = false

local function AddTab()
	if tabbed then return true end
	if not (W.UI and type(W.UI.AddTab) == "function") then return false end
	local ok = W.Safe("drive tab", W.UI.AddTab, "Drive", function(parent)
		local okb, root = W.Safe("drive build", D.Build, parent)
		return okb and root or nil
	end)
	tabbed = ok and true or false
	return tabbed
end

function D.Toggle()
	if tabbed and W.UI and type(W.UI.Show) == "function" then
		W.UI.Show("drive")
		return
	end
	local f = D.window
	if not f then
		f = CreateFrame("Frame", "WuberDriveFrame", UIParent)
		f:SetSize(KitMod.WIN_W, KitMod.WinH())
		f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
		f:SetFrameStrata("DIALOG")
		f:SetMovable(true)
		f:EnableMouse(true)
		f:RegisterForDrag("LeftButton")
		f:SetClampedToScreen(true)
		f:SetScript("OnDragStart", function(self) self:StartMoving() end)
		f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
		f.bg = T.Rounded(f, "black", 16, "BACKGROUND", 0)
		local close = T.RoundButton(f, "close", 28, "card")
		close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -10)
		close:SetScript("OnClick", function() f:Hide() end)
		T.Tip(close, W.L["Close"], W.L["Hide the driver window."])
		local title = T.Text(f, "heading", "white", "LEFT", "bold")
		title:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -16)
		title:SetText(W.L["Wuber Drive"])
		local body = CreateFrame("Frame", nil, f)
		body:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -56)
		body:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
		D.Build(body)
		if type(UISpecialFrames) == "table" and not W.GamepadUI() then table.insert(UISpecialFrames, "WuberDriveFrame") end -- (PST-01 B)
		f:Hide()
		D.window = f
	end
	if f:IsShown() then f:Hide() else f:Show() end
end

---------------------------------------------------------------------------
-- Wiring
---------------------------------------------------------------------------

AddTab()

-- (2.3: BOUNTY, DRIVE_CUT and DRIVE_DANGER need no listener here: the console and its
-- open screen redraw once a second anyway, and the behaviour transcript keeps its wiring)
for _, ev in ipairs({ "DRIVE", "DRIVE_CREW", "DRIVE_LOG", "DRIVE_PAID", "DRIVE_RANK", "SETTINGS", "PROVIDER", "ADVERT", "REQUESTS" }) do
	W.Listen(ev, function() D.Refresh() end)
end
W.Listen("WUBER_HOUR_CHANGED", function()
	D.Refresh(true)
	if ui and ui.root and ui.root:IsVisible() then D.RefreshNow() end
end)
W.Listen("RESIZE", function()
	if D.window then D.window:SetHeight(KitMod.WinH()) end
	if ui then
		if ui.console and ui.console.scroll and ui.console.scroll.Refit then ui.console.scroll:Refit() end
		if ui.subs then
			for _, sub in pairs(ui.subs) do
				if sub and sub.scroll and sub.scroll.Refit then sub.scroll:Refit() end
				if sub and sub.side and sub.side.scroll and sub.side.scroll.Refit then sub.side.scroll:Refit() end
			end
		end
	end
	D.Refresh(true)
end)
W.On("GROUP_ROSTER_UPDATE", function() D.Refresh() end)
W.On("PLAYER_REGEN_DISABLED", function() D.Refresh(true) end)
W.On("PLAYER_REGEN_ENABLED", function()
	D.Refresh(true)
	W.After(0.2, function() D.SyncDock(true) end)
end)

W.OnLogin(function()
	AddTab()
	W.Safe("drive fold", registerFold)
	-- the dock follows the window even when the tab isn't redrawn (moved, opened, closed)
	W.Every(1, function() D.SyncDock() end)
end)

-- for other modules: UI.Driver.Build's buildConsole and UI.Driver.Draw's drawConsole call these at run time (both load before this file)
Mod.buildSlot, Mod.buildControls = buildSlot, buildControls
Mod.drawSlot, Mod.drawControls, Mod.drawScrollBanners = drawSlot, drawControls, drawScrollBanners
