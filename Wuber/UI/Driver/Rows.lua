-- Module: UI.Driver.Rows
-- Purpose: Queue rows: what a row says (D.Describe, D.RowTip), what its clicks do (D.RowAction,
--   D.RowClick, D.OpenMenu, raid rows), D.Row / D.PaintRow.
-- API: D.STATE, D.Describe, D.RowTip, D.RowAction, D.RowClick, D.CopyName, D.OpenMenu, D.RaidAction,
--   D.RaidRowClick, D.DescribeRaid, D.RaidTip, D.Row, D.FlatRow, D.LayRow, D.RideCount, D.PaintAgain, D.HookAgainTip,
--   D.PaintRaidRow, D.PaintRow, D.RowArcane, D.Passphrase, D.RaincheckRide, D.GiveRaincheck, D.ToggleGetApp,
--   Mod.Data (views "row" "raid" "queue" "raids"), Mod.FIELDS, Mod.Acts, Mod.Rider (3.0.0: the rows as plain data and named acts),
--   D.CanAddRider, D.AddRider (the "Add rider" pill on a "came with Dan?" row: the menu's first choice in one click)
-- Internals: paintOwes (look 2.6: "owes 50s" as a gold-tinted tag after the state words, console rows only), paintCoupon (#766: lazy "Coupon available" / "Coupon redeemed" chip), layRow (design 3: the chips flow onto more lines and the row grows, r.grown / r.laidH; lists place
--   the next row by its height), textW, paintGetApp (the "Invite to Wuber" pill on a chat rider's row, made
--   on first use; a tap only queues or cancels the whisper, the big button's next click sends it),
--   SUMMON (forms), summonSays (2.4: the game's word on a rider's summon, DR.SummonSeen: "has the summon
--   window", "summon accepted", "declined: summon again?", or a shorter form where the row is narrow)
-- Uses: UI.Driver.State
-- Later: UI.Driver.Mini (UI.ShowDrive, when D.OpenMenu finds the Drive page hidden)
-- Events: listens Listen DRIVE_PAID, Listen DRIVE_LOG, Listen DRIVE_STATE; fires -; reads D.ui (UI.Driver.Console's ui)
-- Standalone: no
-- Test: tests/ui/driver/rows_test.lua
-- From: Driver.lua 438-855 (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("UI.Driver.Rows", { "UI.Driver.State" })
local StateMod = W.Mod("UI.Driver.State")
local N, Price, ROW_H, S = StateMod.N, StateMod.Price, StateMod.ROW_H, StateMod.S
local call, dr, money, now = StateMod.call, StateMod.dr, StateMod.money, StateMod.now
local safeScript, setShown, short, toast = StateMod.safeScript, StateMod.setShown, StateMod.short, StateMod.toast
local T = W.Theme

local DR = W.Drive

local D = W.Driver

local function adv()
	return type(W.Advanced) ~= "function" or W.Advanced() == true
end

---------------------------------------------------------------------------
-- The queue: what a row says, and what its clicks do (RR's rules, unchanged)
---------------------------------------------------------------------------

-- the state colours (RR's STATE table, in the Wuber palette)
D.STATE = {
	lead = "off", queued = "muted", invited = "muted", joined = "white", summoning = "glow",
	waiting = "glow", arrived = "white", paid = "glow", done = "off",
}

-- (round 13, I17) a wait as a stopwatch, "0:30" / "4:05", from 10 minutes "17 min" (not a time of
-- day): "30s" read as 30 silver next to "owes 50s"
local function secs(n)
	n = math.max(0, math.floor(n or 0))
	if n >= 600 then return W.Lf("%d min", math.floor(n / 60)) end
	return ("%d:%02d"):format(math.floor(n / 60), n % 60)
end

local function due(c)
	local d = N(dr("Due", c))
	if d then return d end
	return math.max(0, (N(c.price) or Price()) - (N(c.paid) or 0))
end

-- (2.4) What the game itself says about this rider's summon (DR.SummonSeen, Drive.Cast: only for a rider without
-- Wuber, only an answer newer than the latest cast): the row's words, right-hand text and colour, or nil = the
-- row says what it always said. A summon that is waiting is the fact the rows already call "has the summon
-- window", so it keeps those words; accepted and declined are new. The declined words end in the question the
-- driver answers with a click on the row (its tooltip: "Click: summon this one next"). Each has shorter forms,
-- longest first: the row shows the first that fits (as a lead's chat line does), never a cut one. (The study's
-- "summon declined: summon again?" needs 214 px at the smallest size; the widest row has 217 for a three-letter
-- name, so it would never show: the rider is the subject here, as in "has the summon window" and "landed".)
-- (the forms are one words table: SUMMON_FORMS is keyed by the shown first form, so it is rebuilt with them; read at use)
local SUMMON = W.LWords(function(t)
	t.accepted = { W.L["summon accepted"], W.L["accepted"] }
	t.declined = { W.L["declined: summon again?"], W.L["summon declined"], W.L["declined"] }
	t.forms = { [t.accepted[1]] = t.accepted, [t.declined[1]] = t.declined }
end)
local function summonSays(c, t, right)
	local seen, since = dr("SummonSeen", c)
	if seen == "waiting" then return W.L["has the summon window"], right or secs(t - (N(since) or t)), "glow" end
	if seen == "accepted" then return SUMMON.accepted[1], right or "", "glow" end
	if seen == "declined" then return SUMMON.declined[1], right or "", "red" end
	return nil
end

-- What a row says about its rider, the right-hand text and its colour (RR's describe()).
local function describe(c, t)
	t = t or now()
	local s = c.state
	if S(c.helperOf) then return W.Lf("came with %s?", short(c.helperOf)), "", "muted" end
	if s == "lead" then
		local age = secs(t - (N(c.at) or t))
		if c.busy then return W.L["already in a group"], age, "muted" end
		if c.wantsPrice then return c.priceTold and W.L["asked the price - answered"] or W.L["asks the price"], age, "muted" end
		local msg = W.Clean(S(c.msg) or "", 40)
		return msg ~= "" and ("\"" .. msg .. "\"") or W.L["asked in chat"], age, "muted"
	elseif s == "queued" then
		return W.L["in the queue"], secs(t - (N(c.at) or t)), "muted"
	elseif s == "invited" then
		return W.L["invited"], secs(t - (N(c.invitedAt) or N(c.at) or t)), "muted"
	elseif s == "joined" then
		-- (#394) dead: the big button says "no summon can reach them", so the row does not call them ready (the words it has for who they are)
		local unit = DR.units and DR.units[c.key]
		if unit and dr("Dead", unit) == true then return W.L["in your group"], "", "muted" end
		if c.summonFailed then return W.L["summon again"], "", "red" end
		local what, right, colour = summonSays(c, t)
		if what then return what, right, colour end
		return (N(c.tries) or 0) > 0 and W.L["summon again"] or W.L["ready to summon"], "", "white"
	elseif s == "summoning" then
		local who = c.caster == W.myKey and W.L["you"] or (S(dr("WhoShown", c.caster)) or "?")
		return W.Lf("summoning (%s)", who), "", "glow"
	elseif s == "waiting" then
		local what, right, colour = summonSays(c, t)
		if what and what ~= W.L["has the summon window"] then return what, right, colour end
		return W.L["has the summon window"], secs(t - (N(c.endAt) or N(c.at) or t)), "glow"
	elseif s == "arrived" then
		if c.walked then return W.L["is here (no ride)"], "", "muted" end
		-- (#792) a ride given as a gift: nothing to collect, so no price words
		-- (2.8.2) a guild ride says so; one whose rider went BALLER shows the +5g tip owed (the line below)
		if c.gifted and not (c.guildHouse and c.baller) then return c.guildHouse and W.L["Guildie: on the house"] or W.L["Gifted"], "", "glow" end
		-- they pay the summoner who cast them; one without Wuber can't see the trade
		local payee = D.PayeeName(c)
		if c.baller then
			local btip = W.BallerTipFor(c)
			return D.BallerLine(c), W.Lf("owes %s", money(due(c) + btip)), "gold"
		end
		if c.payeeBlind and payee then return W.Lf("paid? ask %s", payee), W.Lf("owes %s", money(due(c))), "gold" end
		if (N(c.paid) or 0) > 0 then return W.Lf("paid %s", money(c.paid)), W.Lf("owes %s", money(due(c))), "gold" end
		return payee and W.Lf("landed · pays %s", payee) or W.L["landed"], W.Lf("owes %s", money(due(c))), "gold"
	elseif s == "paid" then
		return c.gone and W.L["paid, left"] or W.L["paid"], (N(c.paid) or 0) > 0 and money(c.paid) or "", "glow"
	end
	return W.L["done"], (N(c.paid) or 0) > 0 and money(c.paid) or "", "muted"
end

function D.BallerLine(c)
	if type(c) ~= "table" or not c.baller then return nil end
	local btip = W.BallerTipFor(c)
	if btip ~= (W.BALLER_TIP or 50000) then
		return W.Lf("%s went BALLER: +%s", short(c.name), money(btip))
	end
	return W.Lf("%s went BALLER: +5g", short(c.name))
end

-- (2.7.0) a crew ride says so in place of the waiting words (queued, ready to summon, landed); a row with news of
-- the summon itself keeps its words, and the tooltip says "Crew ride" at every step
function D.Describe(c, t)
	local what, right, colour = describe(c, t)
	if c.crewRide and (c.state == "queued" or (c.state == "joined" and what == W.L["ready to summon"])
		or (c.state == "arrived" and not c.walked)) then
		what = W.L["Crew ride"]
	end
	return what, right, colour
end

local SOURCE_TEXT = W.LWords(function() return { whisper = W.L["whisper"], public = W.L["in chat"], manual = W.L["added by you"], group = W.L["in your group"] } end)

-- (2.3) The two words an app rider sees on their Found screen ("Violet Otter"), from
-- the ride id (W.Passphrase, Net.Portal). Only for riders who booked through the app; nil
-- otherwise, or while the network can't say. (Round 9, C4) A crew window knows the ride only from
-- ST field 9 (c.rideId, its row's source "group" or "relay"): it shows the words only while the
-- passphrase setting is on (W.PassphraseOn, which follows the captain); with that setting off,
-- no window shows them (the rider doesn't see them either).
function D.Passphrase(c)
	if type(c) ~= "table" or type(W.Passphrase) ~= "function" then return nil end
	local ride = S(c.wuberRide) or S(c.rideId)
	if not ride then return nil end
	local on = type(W.PassphraseOn) == "function" and call(W.PassphraseOn) or nil
	if type(W.PassphraseOn) == "function" and on ~= true then return nil end
	if not (c.source == "wuber" or c.wuberRide) and on ~= true then return nil end
	local who = W.Key(S(c.wuberBuyer) or S(c.name) or "")
	if not who then return nil end
	local words = S(call(W.Passphrase, ride, who))
	if not words or words == "" then return nil end
	return W.Clean(words, 32)
end

-- the row's tooltip lines (all four actions, in this order)
function D.RowTip(c)
	if type(c) ~= "table" then return "" end
	local lines = {}
	local look = T.PioneerLook(S(c.name)) -- a Pioneer: the shipped list only
	if look then lines[#lines + 1] = T.PioneerTip(S(c.name), look) or T.PIONEER[look].tip end
	local label = S(c.wuberLabel)
	if label then lines[#lines + 1] = label end
	if S(c.msg) then lines[#lines + 1] = "\"" .. W.Clean(S(c.msg), 120) .. "\"" end
	local replyTip = dr("ReplyTip", c)
	if S(replyTip) then lines[#lines + 1] = replyTip end
	if c.source == "wuber" then lines[#lines + 1] = W.L["Booked through the Wuber app."] end
	if c.crewRide then lines[#lines + 1] = W.L["Crew ride"] end
	local pass = D.Passphrase(c)
	if pass then lines[#lines + 1] = W.Lf("Passphrase: %s (the rider sees the same words).", pass) end
	if D.CustomerTip then D.CustomerTip(c, lines) end -- round 9: the note and the Gifted stamp
	if S(c.station) and #D.Stations() >= 2 then lines[#lines + 1] = W.Lf("Summoned at %s.", W.PlaceLabel(S(c.station))) end
	local payee = not c.gifted and D.PayeeName(c) or nil
	if payee and c.payeeBlind then
		lines[#lines + 1] = W.Lf("%s has no Wuber, so nobody sees the trade: ask %s if they paid, then Mark as paid.", payee, payee)
	elseif payee then
		lines[#lines + 1] = W.Lf("Pays %s (the Warlock who summons them).", payee)
	end
	lines[#lines + 1] = " "
	if S(c.helperOf) then
		lines[#lines + 1] = W.L["Click: options."] -- (r46 AUD-124) same order as D.RowClick: a helper row opens the menu
	elseif c.state == "lead" or (c.state == "queued" and dr("ClickInvites", c) == true) then
		lines[#lines + 1] = W.L["Click: invite them."]
	elseif c.state == "joined" or c.state == "waiting" then
		lines[#lines + 1] = W.L["Click: summon this one next."]
	else
		lines[#lines + 1] = W.L["Click: options."]
	end
	if not c.crewRide then lines[#lines + 1] = W.L["Ctrl-click: mark as paid."] end
	lines[#lines + 1] = W.L["Shift-click: copy the name."] -- RowTip
	lines[#lines + 1] = W.L["Right-click: take off the list."]
	lines[#lines + 1] = W.L["Shift-right-click: block (never serve again)."]
	lines[#lines + 1] = W.L["Hold, or the Options button: all options."]
	return table.concat(lines, "\n")
end

-- is this still the engine's customer (not a stale row)?
local function live(c)
	if type(c) ~= "table" then return false end
	local cs = DR.customers
	if type(cs) ~= "table" or not c.key then return true end
	return cs[c.key] == c
end

-- what = "invite" | "next" | "paid" | "oops" | "falselead" | "drop" | "block" | "helper"
function D.RowAction(c, what, reason)
	if not live(c) then return false end
	local name = S(c.name)
	if not name then return false end
	if what == "invite" then
		if type(DR.Invite) == "function" then call(DR.Invite, c) else call(DR.Request, name, "manual", c.msg) end
	elseif what == "next" then
		if type(DR.SetPriority) == "function" then
			call(DR.SetPriority, c)
		else
			c.priority = true
			call(DR.SetState, c, "joined")
		end
	elseif what == "paid" then
		if type(DR.MarkPaid) == "function" then call(DR.MarkPaid, c) else call(DR.Do, "PAID", name, 0, "m") end
	elseif what == "oops" then
		if type(DR.Oops) ~= "function" or call(DR.Oops, c) ~= true then return false end
	elseif what == "falselead" then -- (#1131) a lead that was no ride request: gone, and its words stay hidden this session
		if type(DR.MarkFalseLead) ~= "function" or call(DR.MarkFalseLead, c) ~= true then return false end
	elseif what == "drop" then
		call(DR.Do, "DROP", name)
	elseif what == "block" then
		call(DR.Blacklist, name, S(reason) or "blocked by hand")
		toast(W.Lf("%s won't be served again. Undo it in Blocked.", W.ShowName(S(name) or "?", "rider", "full")), "info")
	elseif what == "helper" then
		call(DR.NotRider, c)
	else
		return false
	end
	call(DR.Changed)
	D.Refresh()
	return true
end

-- A "came with Dan?" row whose person is in the group (DR.SyncRoster): one click may make them a rider.
function D.CanAddRider(c)
	return type(c) == "table" and c.state == "lead" and S(c.helperOf) ~= nil and not c.iouOnly and live(c)
		and S(c.key) ~= nil and type(DR.units) == "table" and DR.units[c.key] ~= nil and dr("Mode") ~= "raid"
end

-- The "Add rider" pill: exactly the row menu's first choice (D.RowAction "invite": they are in the group, so DR.Request
-- lists them as ready to summon and nobody is invited). The list moves up after a click, so the second click of a
-- double-click would land on the next friend's pill: it is ignored.
local ADD_GAP = 0.5
local addedAt
function D.AddRider(c)
	local t = now()
	if addedAt and t >= addedAt and t - addedAt < ADD_GAP then return false end
	if not D.CanAddRider(c) then
		D.Refresh() -- they left, or somebody served them meanwhile
		return false
	end
	addedAt = t
	return D.RowAction(c, "invite")
end

local copyFrame

local function buildCopyName()
	local boxW, boxH = 230, 38
	local f = CreateFrame("Frame", "WuberCopyName", UIParent)
	f:SetSize(boxW, boxH)
	f:SetFrameStrata("DIALOG")
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f.card = T.Card(f, boxW, boxH, { colour = { 0.09, 0.08, 0.17, 0.98 }, radius = 12, border = "accent", solid = true })
	f.card:SetAllPoints(f)
	local box = T.Field(f.card, boxW - 38, 26, {
		max = 128,
		size = "body",
		get = function() return f.copyText or "" end,
		onEnter = function() f:Hide() end,
		onEscape = function() f:Hide() end,
	})
	box:SetPoint("LEFT", f, "LEFT", 6, 0)
	local eb = box.edit
	eb:SetAutoFocus(false)
	local function selectName(self)
		local want = f.copyText or ""
		if (S(self:GetText()) or "") ~= want then self:SetText(want) end
		pcall(self.HighlightText, self)
	end
	pcall(eb.HookScript, eb, "OnEditFocusGained", function(self) pcall(selectName, self) end)
	pcall(eb.HookScript, eb, "OnMouseUp", function(self) pcall(selectName, self) end)
	pcall(eb.HookScript, eb, "OnTextChanged", function(self, userInput)
		if userInput then pcall(selectName, self) end
	end)
	pcall(eb.HookScript, eb, "OnEditFocusLost", function() f:Hide() end)
	T.Tip(f, function() return f.copyText or "" end, W.L["Press Ctrl+C to copy."])
	T.Tip(eb, function() return f.copyText or "" end, W.L["Press Ctrl+C to copy."])
	local close = CreateFrame("Button", nil, f.card)
	close:SetSize(22, 22)
	close:SetPoint("RIGHT", f, "RIGHT", -6, 0)
	close:RegisterForClicks("LeftButtonUp")
	close.glyph = T.Icon(close, "close", 9, "muted", "ARTWORK")
	close.glyph:SetPoint("CENTER", close, "CENTER")
	T.Press(close)
	safeScript(close, "OnClick", function() f:Hide() end)
	f.box = box
	f.edit = eb
	f.close = close
	f:Hide()
	return f
end

local function placeCopyName(f, anchor)
	f:ClearAllPoints()
	if type(anchor) == "table" and type(anchor.GetRight) == "function" then
		local right, left = N(anchor:GetRight()), N(anchor:GetLeft())
		local sw = UIParent and N(UIParent:GetWidth()) or 0
		local bw = N(f:GetWidth()) or 230
		if right and sw > 0 and right + 6 + bw <= sw then
			f:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 6, 0)
		elseif left and left - 6 - bw >= 0 then
			f:SetPoint("TOPRIGHT", anchor, "TOPLEFT", -6, 0)
		else
			f:SetPoint("TOP", anchor, "BOTTOM", 0, -4)
		end
	else
		f:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
	end
end

-- (2.6.3 17f) Plain copy box for a row's full name: made on first use, never in UISpecialFrames,
-- never calls /who or sends chat, works in combat.
function D.CopyName(c, anchor)
	local name = type(c) == "table" and S(c.name) or nil
	if not name then return nil end
	-- (2.7.1) the copy box shows the whole real name: never while names are hidden
	if W.StreamOn() then toast(W.L["Names are hidden while Streaming is on."], "info") return nil end
	copyFrame = copyFrame or buildCopyName()
	copyFrame.copyText = name
	placeCopyName(copyFrame, anchor)
	copyFrame.edit:SetText(name)
	copyFrame:Show()
	pcall(copyFrame.edit.SetFocus, copyFrame.edit)
	pcall(copyFrame.edit.HighlightText, copyFrame.edit)
	T.RefreshTip(copyFrame)
	T.RefreshTip(copyFrame.edit)
	return copyFrame
end

-- a click on a row (button "LeftButton"/"RightButton"; ctrl/shift read from the game)
function D.RowClick(c, button, anchor)
	if not live(c) then return end
	local shift = call(IsShiftKeyDown) == true
	local ctrl = call(IsControlKeyDown) == true
	if button == "RightButton" then
		if shift then return D.RowAction(c, "block") end
		return D.RowAction(c, "drop")
	end
	if ctrl then return D.RowAction(c, "paid") end
	if shift and (button == nil or button == "LeftButton") then return D.CopyName(c, anchor) end
	if S(c.helperOf) then return D.OpenMenu(c) end
	if c.state == "lead" then return D.RowAction(c, "invite") end
	-- (r30 HUNT-12) "Invite riders who whisper me" off: the click invites a queued rider
	if c.state == "queued" and dr("ClickInvites", c) == true then return D.RowAction(c, "invite") end
	if c.state == "joined" or c.state == "waiting" then return D.RowAction(c, "next") end
	return D.OpenMenu(c)
end

-- (2.3) A raincheck for this rider's failed paid ride: the ride id when the book
-- (DR.RaincheckEligible, Drive.Raincheck) says it may have one, else nil and why. The driver's
-- click gives it (DR.GiveRaincheck); it counts only once the rider accepts.
function D.RaincheckRide(c)
	if type(c) ~= "table" then return nil end
	local ride = S(c.wuberRide) or S(c.rideId)
	if not ride then return nil end
	local yes, why = dr("RaincheckEligible", ride)
	if yes ~= true then return nil, S(why) end
	return ride
end

function D.GiveRaincheck(c)
	local ride = D.RaincheckRide(c)
	local who = short(type(c) == "table" and c.name or nil)
	if not ride then
		toast(W.Lf("No raincheck for this ride: only a ride paid by trade that failed before %s arrived", who), "warn")
		return false
	end
	if dr("GiveRaincheck", ride) ~= true then
		toast(W.Lf("Couldn't offer a raincheck to %s", who), "warn")
		return false
	end
	toast(W.Lf("Raincheck offered to %s. It counts once they accept.", who), "info")
	D.Refresh()
	return true
end

-- "Get Wuber" for a chat rider without the app: queued for the big button's next
-- click (DR.AskGetApp; the whisper only ever leaves on that secure click), or cancelled when it
-- already is. The row's pill and the row menu both call this. Returns true when it changed.
function D.ToggleGetApp(c)
	if not live(c) then return false end
	local queued = dr("GetAppState", c) == "queued"
	local changed = dr("AskGetApp", c, not queued) == true
	if changed then
		toast(queued and W.L["\"Get Wuber\" won't be sent"]
			or W.Lf("Your next big-button click tells %s how to get Wuber", short(c.name)), "info")
	end
	D.Refresh(true)
	return changed
end

function D.OpenMenu(c)
	local f = D.screens and D.screens.menu
	if type(f) ~= "function" then return false end
	-- (round 33, AUD-121) from the floating mini console the Drive page is hidden: open the window on
	-- the Drive tab first (UI.ShowDrive, as the raincheck toast does), or the menu opens unseen
	local root = D.ui and D.ui.root
	if not (root and root:IsVisible()) and W.UI and type(W.UI.ShowDrive) == "function" then
		call(W.UI.ShowDrive, "console")
	end
	if not D.ui then return false end
	call(D.ShowSheet, "menu", c)
	return true
end

-- Raid summon rows (DR.RaidQueue(): name, asked, state, claimedBy, tries). what = "top" | "drop"
function D.RaidAction(row, what)
	local name = type(row) == "table" and S(row.name)
	if not name then return false end
	if what == "top" then
		if type(DR.RaidTop) ~= "function" then return false end
		call(DR.RaidTop, name)
		toast(W.Lf("%s is summoned next", short(name)), "info")
	elseif what == "drop" then
		call(DR.RaidDrop, name, "hand")
		toast(W.Lf("%s is off the list", short(name)), "info")
	else
		return false
	end
	D.Refresh(true)
	return true
end

-- left: summon this one next (unless a Warlock already has them), right: off the list
function D.RaidRowClick(row, button)
	if type(row) ~= "table" then return end
	if button == "RightButton" then return D.RaidAction(row, "drop") end
	if S(row.claimedBy) then return D.OpenMenu(row) end
	return D.RaidAction(row, "top")
end

function D.DescribeRaid(row, t)
	t = t or now()
	local asked = N(row.asked)
	local ago = asked and secs(t - asked) or ""
	local by = S(row.claimedBy)
	-- (2.4) the game's word on this raider's summon; a raider who is being summoned keeps "summoning (...)"
	local seenWhat, _, seenColour = summonSays(row, t, ago)
	if row.state == "waiting" then
		if seenWhat then return seenWhat, ago, seenColour end
		return W.L["has the summon window"], ago, "glow"
	end
	if by then
		local who = by == W.myKey and W.L["you"] or StateMod.crewName(S(dr("WhoIs", by)) or by)
		return W.Lf("summoning (%s)", who), ago, "glow"
	end
	if seenWhat then return seenWhat, ago, seenColour end
	local tries = N(row.tries) or 0
	if tries > 0 then return W.Lf("summon again (try %d)", tries + 1), ago, "red" end
	return W.L["asked for a summon"], ago, "white"
end

function D.RaidTip(row)
	if type(row) ~= "table" then return "" end
	local lines = {}
	local what = D.DescribeRaid(row)
	local look = T.PioneerLook(S(row.name))
	if look then lines[#lines + 1] = T.PioneerTip(S(row.name), look) or T.PIONEER[look].tip end
	lines[#lines + 1] = (what:gsub("^%l", string.upper)) .. "."
	lines[#lines + 1] = " "
	lines[#lines + 1] = W.L["Click: summon this one next."]
	lines[#lines + 1] = W.L["Right-click: take off the list (nothing is said)."]
	lines[#lines + 1] = W.L["Hold, or the Options button: all options."]
	return table.concat(lines, "\n")
end

-- (design 1 J) the row menu button says "Options" (a small raised (card2) pill, white words), not three dots.
-- optW() is its width; the row keeps optW() + 12 free at its right end (layRow).
-- (text fit) as wide as its word needs, the game's own measure with the kit's margin (T.FitWidth, in every language and
-- font), 60 at least; measured once, when the first row is made (the language does not change in a session)
local OPT_MIN = 60
local optWidth
local function optW()
	if not optWidth then
		local need = type(T.FitWidth) == "function" and N((T.FitWidth(nil, W.L["Options"], "caption", "medium"))) or 0
		optWidth = math.max(OPT_MIN, math.ceil((need or 0) + 8))
	end
	return optWidth
end
local OPT_H, OPT_LOW = 22, 20 -- its height; OPT_LOW in a 44-high row with a chip under its column (layRow)
local function optionsLook(b)
	b.fill = T.Rounded(b, "raised", 11, "BACKGROUND", 0) -- "raised" is card2 once group C sets the values
	b.label = T.Text(b, "caption", "white", "CENTER", "medium")
	b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
	b.label:SetWidth(optW() - 4)
	b.label:SetText(W.L["Options"])
end

-- the width a label's words take (Inter's own measure when the addon's fonts are on)
local function textW(fs)
	local t = fs.wuberText or ""
	if t == "" then return 0 end
	if T.poppins ~= false and fs.wuberPx then
		local w = math.ceil(T.MeasureText(t, fs.wuberPx, fs.wuberWeight)) + 1
		-- (2.9.0, any size) the callers add 6 or 7 per cent for the game's wider drawing. At a small window size the game draws
		-- the words wider than that (each letter lands on whole screen pixels): then the width is the game's own at this size
		-- (T.GameWidth) less that 6 per cent, so with the caller's spare the words are whole at every size and take no more
		-- room than they need ("Last ride: 2 riders to go" was cut at 60%)
		local game = type(T.GameWidth) == "function" and tonumber((T.GameWidth(fs, t))) or 0
		if game > w * 1.06 then w = math.ceil(game / 1.06) end
		return w
	end
	return math.ceil(T.TextWidth(fs, t)) + 1
end

-- A queue row (used by the console and the floating mini console): a ringed initial, then one
-- calm line "Dan · ready to summon", the time or what they owe on the right, and "...". The
-- repeat-rider and station chips sit on a second line only when there is one.
function D.Row(parent, w)
	local r = CreateFrame("Button", nil, parent)
	r:SetSize(w, ROW_H)
	r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	r.bg = T.Rounded(r, "card", 14, "BACKGROUND", 0)
	r.disc = T.Circle(r, 32, "panel", "ARTWORK")
	r.disc:SetPoint("LEFT", r, "LEFT", 10, 0)
	r.ring = T.Tex(r, "ring", "ARTWORK", 1)
	r.ring:SetSize(34, 34)
	r.ring:SetPoint("CENTER", r.disc, "CENTER")
	r.initial = T.Text(r, "body", "white", "CENTER", "bold")
	r.initial:SetPoint("CENTER", r.disc, "CENTER", 0, 0)
	r.app = T.Tex(r, "portal", "OVERLAY", 2)
	r.app:SetSize(15, 15)
	r.app:SetPoint("CENTER", r.disc, "BOTTOMRIGHT", -2, 3)
	r.name = T.Text(r, "body", "white", "LEFT", "bold")
	-- (design round 3) the status words are one size under the name, as they always were (13 under 14 once):
	-- sub under body. At body the words box (242 at the usual console width) lost " · in your group"
	r.what = T.Text(r, "sub", "muted", "LEFT", "regular")
	r.right = T.Text(r, "body", "white", "RIGHT", "bold")
	r.right:SetPoint("RIGHT", r, "RIGHT", -(optW() + 10), 0)
	r.right:SetWidth(68)
	r.more = CreateFrame("Button", nil, r)
	r.more:SetSize(optW(), OPT_H)
	r.more:SetPoint("RIGHT", r, "RIGHT", -6, 0)
	r.more:RegisterForClicks("LeftButtonUp")
	optionsLook(r.more)
	T.Press(r.more, { fill = r.more.fill })
	safeScript(r.more, "OnClick", function() D.OpenMenu(r.c) end)
	T.Tip(r.more, W.L["Options"], function() return W.Lf("Everything you can do for %s.", short(r.c and r.c.name)) end)
	-- the long press (0.4 s held = the menu): the OnUpdate runs only while the button is down,
	-- never on an idle row (review #27)
	local function holdStop(self)
		self.downAt = nil
		self:SetScript("OnUpdate", nil)
	end
	local function holdTick(self)
		if self.downAt and now() - self.downAt >= 0.4 then
			holdStop(self)
			self.held = true
			D.OpenMenu(self.c)
		elseif not self.downAt then
			holdStop(self)
		end
	end
	r.holdTick = holdTick
	safeScript(r, "OnEnter", function(self)
		self.bg:SetColor("hover")
		if self.flat then self.bg:SetShown(true) end
	end)
	safeScript(r, "OnLeave", function(self)
		self.bg:SetColor("card")
		if self.flat then self.bg:SetShown(false) end
		holdStop(self)
	end)
	safeScript(r, "OnMouseDown", function(self, button)
		if button == "LeftButton" or button == nil then
			self.downAt, self.held = now(), nil
			safeScript(self, "OnUpdate", holdTick)
		end
	end)
	safeScript(r, "OnMouseUp", holdStop)
	safeScript(r, "OnHide", holdStop)
	T.Press(r, { fill = r.bg })
	safeScript(r, "OnClick", function(self, button)
		if self.held then
			self.held = nil
			return
		end
		if self.raidRow then return D.RaidRowClick(self.c, button or "LeftButton") end
		D.RowClick(self.c, button or "LeftButton", self)
	end)
	T.Tip(r, function(self) local n = self.c and S(self.c.name) return n and W.ShowName(n, "rider", "as") or W.L["Rider"] end, function(self)
		if self.raidRow then return D.RaidTip(self.c) end
		return D.RowTip(self.c)
	end)
	-- a returning rider (review #19): "3rd ride with you", on the second line
	r.again = T.Chip(r, "", "muted")
	r.again:Hide()
	D.HookAgainTip(r)
	-- the station this rider is summoned at (only with 2+ stations)
	r.station = T.Chip(r, "", "glow")
	r.station:Hide()
	-- (2.3) the app rider's passphrase, "· Violet Otter", made the first time one shows
	r:Hide()
	return r
end

-- (look 2.6) A row that sits in its list's own card (the console's queue, UI.Driver.Draw): no card of its own at
-- rest, only the hover fill under the mouse (the press still paints that fill). D.FlatRow(r, false): its own card
-- again (the raid list reuses the console's rows).
function D.FlatRow(r, flat)
	flat = flat ~= false
	if (r.flat == true) == flat then return end
	r.flat = flat or nil
	r.bg:SetColor(flat and "hover" or (r.wuberOver and "hover" or "card"))
	r.bg:SetShown(not flat or r.wuberOver == true)
end

-- room for the right-hand text before it is set, so T.Fit measures it at its base size, not
-- at the width the last (shorter) text left behind
local function roomRight(r, wdt)
	wdt = wdt or N(r:GetWidth()) or 300
	r.right:SetWidth(math.max(68, wdt * 0.5))
	return wdt -- the row's width, for layRow in the same paint
end

-- Lays a row out: the name and what on one line (with the chips under them when shown).
-- (design 3) The chips flow: one that does not fit its line (beside the Options button when that sits on the
-- second line, else the row's width) starts the next line,
-- (design 3 R1) With the button on the name's line its 22-high box still reaches 1 into the 20-high chips'
-- line, so a chip that would lie under the button's column must be clear of it: a row of 52 or more (the
-- console's) lifts the button 2 and lowers the chip lines 1 (2 clear, 4 to the row's edges).
-- (design 3 R3) A lower row (the mini console's 44) has no height for that, and a third line for one unit is
-- too dear over the game world: there the button is OPT_LOW (20) high and the chips stay. Under it is nearly
-- always the 18-high Invite pill: the button sits 1 higher (2 to the row's top, 2 clear, 2 to its foot:
-- 2 + 20 + 2 + 18 + 2 = 44). Over a 20-high chip it sits 2 higher (1 + 20 + 2 + 20 + 1). The button is OPT_H
-- again in every other layout. The row grows CHIP_LINE for each line past the
-- second (r.grown; base height = what the list gave the row). Lists place the next row by r:GetHeight().
local CHIP_LINE = 22 -- an 18-high chip and 4 clear
local RowsTextW = textW
-- (2.9.0, any size) the width a label's words take, as the game draws them: T.TextWidth, and in the client's own font (which the
-- width table cannot measure) the kit's probe as well (T.GameWidth). A label made a moment ago answers with narrower widths
-- until the game has its font: a row that chose its line by that answer kept the long words beside the button and cut them
local function wordsW(fs)
	local w = N(T.TextWidth(fs)) or 0
	if T.poppins == false and type(T.GameWidth) == "function" then w = math.max(w, N((T.GameWidth(fs))) or 0) end
	return w
end
local function layRow(r, wdt, hRead) -- wdt, hRead: the row's width and height when this paint has read them already
	-- (#260, #272) the room a row gives its name and its right-hand words: textW (the font table's width) plus 7%, as the game
	-- draws them (Build.lua, State.lua and Mini.lua use textW as it is, with their own spare)
	local function textW(fs) return math.ceil(RowsTextW(fs) * 1.07) end
	wdt = wdt or N(r:GetWidth()) or 300
	-- the height the list gave the row: ours less what we added, unless the list has set it again since
	local hNow = hRead or N(r:GetHeight()) or ROW_H
	local base = (r.laidH and math.abs(hNow - r.laidH) < 0.5) and (hNow - (r.grown or 0)) or hNow
	local x0 = 52
	local rw = textW(r.right)
	r.right:SetWidth(math.max(1, rw))
	-- (design 1 J) the words keep their room: when they do not fit beside the Options button, the
	-- button drops to the row's second line (right end) and the words take the full width
	local gap = rw > 0 and rw + 10 or 0
	-- (#260) the 7% spare is for the width each word gets, not for the choice of line: that choice is made on the font table's own
	-- widths, as before #260, so a narrow row does not tip into a third chip line only because of the spare
	local rwRaw = RowsTextW(r.right)
	local gapRaw = rwRaw > 0 and rwRaw + 10 or 0
	-- (the same measure as fits() below, T.TextWidth: with a narrower one the words were judged to fit beside the
	-- button, then failed the stricter check and stepped down to a shorter form)
	local beside = wdt - x0 - (optW() + 12) - gapRaw
	local nameBeside = math.min(RowsTextW(r.name), math.floor(beside * 0.6))
	local need = wordsW(r.what)
	local stacked = need > math.max(20, beside - nameBeside) + 1
	local reserve = stacked and 10 or (optW() + 12)
	local room = wdt - x0 - reserve - gap
	-- (text fit group 6) the name as the game draws it (T.FitWidth: also in the client's font), never less than before
	local nameW = math.max(textW(r.name), math.ceil(N((T.FitWidth(r.name, r.name.wuberText))) or 0))
	local nw = math.min(nameW, math.floor(room * 0.6))
	r.name:SetWidth(math.max(20, nw))
	r.what:SetWidth(math.max(20, room - nw))
	-- (2.9.1) if the game still cuts r.what beside Options (e.g. deDE/esES/esMX at small or large scales where
	-- gap/nameW or pixel-snapped drawing leaves room - nw narrower than beside - nameBeside), drop Options to
	-- line 2 so r.what gets the full width without shortening player text or colliding with chips
	if not stacked and type(r.what.IsTruncated) == "function" then
		local okc, cut = pcall(r.what.IsTruncated, r.what)
		if okc and cut == true then
			stacked = true
			reserve = 10
			room = wdt - x0 - reserve - gap
			nw = math.min(nameW, math.floor(room * 0.6))
			r.name:SetWidth(math.max(20, nw))
			r.what:SetWidth(math.max(20, room - nw))
		end
	end
	-- (look 2.6) the "owes" tag (paintOwes): right after the state words on the name's line when it fits there whole,
	-- clear of the Options button; else first in the chip flow under them. Never cut.
	local owes = r.owes ~= nil and r.owes:IsShown()
	local owesIn, owesX = false, 0
	local owesW
	if owes then
		owesW = N(r.owes:GetWidth()) or 60
		local ww = math.ceil(need * 1.07)
		local nameBox = math.max(20, nw)
		if not stacked and nameBox + ww + 6 + owesW <= room then
			owesIn, owesX = true, x0 + nameBox + ww + 6
			r.what:SetWidth(math.max(20, ww))
		end
	end
	local owesFlow = owes and not owesIn and r.owes or false
	local pass = r.pass ~= nil and r.pass:IsShown()
	-- the chip lines first (their count is the row's height): line 1 is the row's second line
	local line, x = 1, x0
	local full = wdt - 8
	local column = wdt - 6 - optW() - 8 -- where the Options button's column starts, less a gap of 8
	local places
	local function flow(limit) -- limit: where the first chip line ends
		line, x, places = 1, x0, {}
		for _, chip in ipairs({ owesFlow, r.addBtn or false, r.coupon or false, r.heard or false, r.reply or false, r.replyBtn or false, r.station, r.again, r.getapp or false }) do
			-- (the owes tag is in the list only when shown, and its width is read above)
			if chip and (chip == owesFlow or chip:IsShown()) then
				local cw = chip == owesFlow and owesW or N(chip:GetWidth()) or 60
				if x + cw > limit and (x > x0 or limit < full) then
					line, x, limit = line + 1, x0, full
				end
				places[#places + 1] = { chip, x, line, cw }
				x = x + cw + 5
			end
		end
	end
	flow(stacked and column or full)
	-- the "Add rider" pill never makes its row taller: the rides chip gives way where the two do not share a line
	if line > 1 and r.addBtn and r.addBtn:IsShown() and r.again:IsShown() then
		r.again:Hide()
		flow(stacked and column or full)
	end
	local chips = #places > 0 or pass -- every shown chip has a place
	local lift = 0 -- the button up 2 and the chip lines down 1: only for a chip under the button's column
	local low = 0 -- a 44-high row: the button OPT_LOW high and up 1 (over an 18-high pill) or 2 instead
	if not stacked then
		local under, underH = false, 0
		for _, pl in ipairs(places) do
			if pl[3] == 1 and pl[2] + pl[4] > column then
				under = true
				underH = math.max(underH, N(pl[1]:GetHeight()) or 20)
			end
		end
		if under and base >= 52 then
			lift = 1
		elseif under then
			low = underH > 18 and 2 or 1
		end
	end
	local passX, passLine, passW
	if pass then
		local pw = textW(r.pass)
		local plimit = line == 1 and (wdt - (optW() + 12)) or full
		if x + pw > plimit and (x > x0 or plimit < full) then
			line, x, plimit = line + 1, x0, full
		end
		passX, passLine, passW = x, line, math.max(20, plimit - x)
	end
	local grown = (line - 1) * CHIP_LINE
	r.grown, r.laidH = grown, base + grown
	if math.abs(hNow - r.laidH) > 0.01 then r:SetHeight(r.laidH) end
	-- a place by the row's left or right edge, dy from the middle of its base height (a grown row hangs
	-- its lines from the top, so the first two stay where an ungrown row has them)
	-- A region already there is left alone: only this function anchors these regions, always to r, so the four
	-- values kept on the region are its whole anchor.
	local function put(region, side, dx, dy)
		local top = grown > 0
		if top then dy = dy - base / 2 end
		if region.laySide == side and region.layTop == top and region.layX == dx and region.layY == dy then return end
		region.laySide, region.layTop, region.layX, region.layY = side, top, dx, dy
		region:ClearAllPoints()
		region:SetPoint(side, r, top and ("TOP" .. side) or side, dx, dy)
	end
	put(r.disc, "LEFT", 10, 0)
	local moreH = low > 0 and OPT_LOW or OPT_H
	-- (only D.Row and this line size the Options button)
	if (r.moreH or OPT_H) ~= moreH then
		r.moreH = moreH
		r.more:SetHeight(moreH)
	end
	put(r.more, "RIGHT", -6, stacked and -11 or (chips and 9 + 2 * lift + low or 0))
	local two = chips or stacked
	-- (HUNT-119) with a chip line under, the right text rides the name's line, clear of the pill
	put(r.right, "RIGHT", -(stacked and 8 or (optW() + 10)), two and 9 or 0)
	put(r.name, "LEFT", x0, two and 9 or 0)
	if not r.whatPlaced then -- always after the name: it follows the name by itself
		r.whatPlaced = true
		r.what:ClearAllPoints()
		r.what:SetPoint("LEFT", r.name, "RIGHT", 0, 0)
	end
	if owesIn then put(r.owes, "LEFT", owesX, two and 9 or 0) end
	for _, p in ipairs(places) do put(p[1], "LEFT", p[2], -11 - lift - (p[3] - 1) * CHIP_LINE) end
	if pass then
		put(r.pass, "LEFT", passX, -11 - lift - (passLine - 1) * CHIP_LINE)
		r.pass:SetWidth(passW)
	end
end
D.LayRow = layRow

-- (look 2.6) "owes 50s" (D.Describe's right-hand words for a rider who landed and has not paid) as a small tag with a
-- low gold fill and gold words, at the state words' size, made on first use: only on a row in the console's queue
-- card (D.FlatRow); the floating mini console keeps the words at the row's right end. nil hides it.
local function paintOwes(r, words)
	if not words then
		if r.owes then r.owes:Hide() end
		return
	end
	if not r.owes then
		r.owes = T.Tag(r, words, { fill = "gold", text = "gold", size = "sub", weight = "medium", h = 18, pad = 7 })
		r.owes.fill:SetColor("gold", 0.18)
	end
	r.owes:SetTag(words)
	r.owes:Show()
end

-- (#766) lazy coupon chip ("Coupon available" teal / "Coupon redeemed" gold)
local function couponTag(c)
	if type(c) ~= "table" or S(c.helperOf) or c.iouOnly then return nil end
	if c.coupon == "available" or c.coupon == "redeemed" then return c.coupon end
	if S(c.name) and type(DR.CouponEntry) == "function" and type(DR.CouponDecide) == "function" then
		local rec = dr("CouponEntry", c.name)
		if type(rec) == "table" then
			local reqId = dr("CouponReqId", c)
			local d = dr("CouponDecide", rec, {
				surface = "queue",
				service = "summon",
				reqId = reqId,
				raid = dr("RaidMode") == true,
				helper = S(c.helperOf) ~= nil,
			})
			return type(d) == "table" and d.tag or nil
		end
	end
	return nil
end

local function paintCoupon(r, c)
	local tag = couponTag(c)
	if not tag then
		if r.coupon then r.coupon:Hide() end
		return
	end
	if not r.coupon then r.coupon = T.Chip(r, "", "teal") end
	if tag == "redeemed" then
		r.coupon:SetChip(W.L["Coupon redeemed"], "gold")
	else
		r.coupon:SetChip(W.L["Coupon available"], "teal")
	end
	r.coupon:Show()
end

-- the station chip (2+ stations only)
local function paintStation(r, place)
	if place then
		r.station:SetChip(W.Clean(W.PlaceLabel(place), 14), "glow")
		r.station:Show()
	else
		r.station:Hide()
	end
end

-- How many rides this rider took with you before (B's DR.RideCount, from the log), cached
-- per name until the next payment or log change: rows repaint often, the log is long.
local againCache = {}
function D.RideCount(name)
	name = S(name)
	if not name or type(DR.RideCount) ~= "function" then return 0 end
	local k = W.Key(name) or name
	local n = againCache[k]
	if n == nil then
		n = math.max(0, math.floor(N(call(DR.RideCount, name)) or 0))
		againCache[k] = n
	end
	return n
end
W.Listen("DRIVE_PAID", function() againCache = {} end)
W.Listen("DRIVE_LOG", function() againCache = {} end)
-- (#61) a rider who leaves the queue or comes back is a new record: the 0 counted while their first ride was
-- still going on must not outlive it
W.Listen("DRIVE_REMOVED", function() againCache = {} end)
W.Listen("DRIVE_STATE", function(_, was) if was == nil then againCache = {} end end)

-- (#837) the chip's tooltip: the rider's last rides with you, read from the log only on hover
local function rideDay(at)
	local shown = W.Locale and type(W.Locale.ShortDate) == "function" and call(W.Locale.ShortDate, at)
	if shown then return shown end
	local ok, text = pcall(date, "%b %d", at)
	return ok and type(text) == "string" and (text:gsub(" 0", " ")) or ""
end

local function rideLine(ride)
	local parts = { rideDay(ride.at) }
	if ride.dest ~= "" then
		local place = W.ExactPlace and W.ExactPlace(ride.dest)
		parts[#parts + 1] = place and place.short or W.Clean(W.PlaceLabel(ride.dest), 14)
	end
	local paid = money(ride.paid)
	if (ride.tip or 0) > 0 then paid = paid .. " " .. W.Lf("(%s Tip)", money(ride.tip)) end
	parts[#parts + 1] = paid
	return table.concat(parts, " · ")
end

function D.HookAgainTip(r)
	local chip = r.again
	-- the mouse is noticed, clicks and holds still reach the row under the chip
	if type(chip.SetMouseMotionEnabled) ~= "function" or type(chip.SetMouseClickEnabled) ~= "function" then return end
	call(chip.SetMouseMotionEnabled, chip, true)
	call(chip.SetMouseClickEnabled, chip, false)
	local history
	T.Tip(chip, function()
		history = r.c and type(DR.RecentRides) == "function" and call(DR.RecentRides, S(r.c.name)) or nil
		if not history or #history.rides == 0 then return nil end
		return W.Lf("Recent rides (%d of %d)", #history.rides, history.total)
	end, function()
		local lines = {}
		for i, ride in ipairs(history.rides) do lines[i] = rideLine(ride) end
		if (history.avgTip or 0) > 0 then
			lines[#lines + 1] = " "
			lines[#lines + 1] = W.Lf("Average tip: %s", money(history.avgTip))
		end
		return table.concat(lines, "\n")
	end)
end

-- the "3rd ride with you" chip (none for a first ride, or a raid row); a lead's row says "2 rides with you"
local function paintAgain(r, c)
	if not adv() then
		r.again:Hide()
		return
	end
	local before = c and D.RideCount(c.name) or 0
	if before < 1 then
		r.again:Hide()
		return
	end
	-- (playtest) a lead is a whisper, not a ride yet: it shows the rides so far ("1 ride with you"), never "2nd"
	if c.state == "lead" then
		r.again:SetChip(W.Plural(before, "%d ride with you", "%d rides with you"), "muted")
		r.again:Show()
		return
	end
	local nth = before + 1
	r.again:SetChip(W.Lf("%s ride with you", W.UI.Ordinal(nth)), "muted")
	r.again:Show()
end
D.PaintAgain = paintAgain

-- the passphrase on the second line (made on first use: idle rows keep their 2.2 widgets)
local function paintPass(r, words)
	if not words then
		if r.pass then r.pass:Hide() end
		return
	end
	if not r.pass then
		r.pass = T.Text(r, "caption", "glow", "LEFT", "medium")
	end
	r.pass:SetText("· " .. words)
	r.pass:Show()
end

local function paintHeard(r, words)
	if words then
		if not r.heard then r.heard = T.Chip(r, "", "muted") end
		r.heard:SetChip(words, "muted")
	end
	if r.heard then r.heard:SetShown(words ~= nil) end
end

-- the whisper-back chip on a lead's second line (made on first use)
local function paintReply(r, c)
	local on = c and dr("ReplyStatus", c) == "sent"
	if on then
		if not r.reply then r.reply = T.Chip(r, "", "glow") end
		r.reply:SetChip(W.L["whispered"], "glow")
	end
	if r.reply then r.reply:SetShown(on == true) end
end

-- the manual Reply pill on a chat lead's second line (made on first use, plain Button)
local function replyPill(r)
	local b = CreateFrame("Button", nil, r)
	b:SetSize(56, 18)
	b:RegisterForClicks("LeftButtonUp")
	b.fill = T.PillFill(b, { T.RGB("glow", 0.16) }, 18, "BACKGROUND", 1)
	b.muted = T.PillFill(b, { T.RGB("muted", 0.12) }, 18, "BACKGROUND", 1)
	b.muted:SetShown(false)
	b.label = T.Text(b, "caption", "glow", "CENTER", "medium")
	b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
	T.Press(b, { fill = function(self) return self.live and self.fill or self.muted end })
	safeScript(b, "OnClick", function()
		if not b.live or not r.c then return end
		if type(DR.ManualReply) == "function" then
			DR.ManualReply(r.c)
		end
		D.Refresh()
	end)
	T.Tip(b, function() return W.L["Reply"] end, function()
		local _, tip = dr("ManualReplyState", r.c)
		return tip or ""
	end)
	return b
end

local function paintReplyBtn(r, c)
	local state = c and dr("ManualReplyState", c) or nil
	if state ~= "live" and state ~= "grey" then
		if r.replyBtn then r.replyBtn:Hide() end
		return
	end
	if not r.replyBtn then r.replyBtn = replyPill(r) end
	local b, live = r.replyBtn, state == "live"
	local text = W.L["Reply"]
	if b.live ~= live or b.label:GetText() ~= text then
		b.live = live
		b.fill:SetShown(live)
		b.muted:SetShown(not live)
		b.label:SetText(text)
		b.label:SetTextColor(T.RGB(live and "glow" or "muted"))
		local width = T.TextWidth(b.label, text)
		if width <= 0 then width = #text * 6 end
		b:SetWidth(math.floor(width + 14))
		T.RefreshTip(b)
	end
	b:Show()
end

-- the "Add rider" pill on the second line of a "came with Dan?" row (made on first use)
local ADD_H = 22 -- as high as the Options button beside it (OPT_H), higher than the row's other pills
local function addPill(r)
	local b = T.Pill(r, W.L["Add rider"], "dark", 60, ADD_H)
	T.SetFont(b.label, "caption", "medium") -- the size of the row's other pills
	T.GrowPill(b) -- as wide as its words need, in every language
	b:RegisterForClicks("LeftButtonUp")
	safeScript(b, "OnClick", function() D.AddRider(r.c) end)
	T.Tip(b, W.L["Add rider"], W.L["They want a summon too: puts them in your queue."])
	return b
end

local function paintAdd(r, c)
	local on = c ~= nil and D.CanAddRider(c)
	if on and not r.addBtn then r.addBtn = addPill(r) end
	if r.addBtn then r.addBtn:SetShown(on) end
end

-- the "Invite to Wuber" pill on the second line: offered (teal tint) or queued (violet,
-- a tick, "Next click sends"); a tap toggles it. Made the first time a row offers it.
local GETAPP_TIP = W.LWords(function() return {
	ok = W.L["%s asked without the app. Tap: your next big-button click whispers them how to get Wuber (edit it in Messages). At most once a day per rider."],
	queued = W.L["Queued: your next big-button click whispers %s how to get Wuber. Tap again to cancel."],
} end)

local function getAppPill(r)
	local b = CreateFrame("Button", nil, r)
	b:SetSize(100, 18)
	b:RegisterForClicks("LeftButtonUp")
	-- two fills, each at the alpha it keeps, shown or hidden: soft (Invite) and solid (Next click sends)
	b.fill = T.PillFill(b, { T.RGB("glow", 0.16) }, 18, "BACKGROUND", 1)
	b.solid = T.PillFill(b, "accent", 18, "BACKGROUND", 1)
	b.solid:SetShown(false)
	b.icon = T.Icon(b, "chat", 10, "glow", "OVERLAY")
	b.icon:SetPoint("LEFT", b, "LEFT", 7, 0)
	b.label = T.Text(b, "caption", "glow", "LEFT", "medium")
	b.label:SetPoint("LEFT", b.icon, "RIGHT", 4, 0)
	T.Press(b, { fill = function(self) return self.queued and self.solid or self.fill end })
	safeScript(b, "OnClick", function() D.ToggleGetApp(r.c) end)
	T.Tip(b, function() return b.queued and W.L["Next click sends"] or W.L["Invite to Wuber"] end, function()
		return GETAPP_TIP[b.queued and "queued" or "ok"]:format(short(r.c and r.c.name))
	end)
	return b
end

local function paintGetApp(r, c)
	if not adv() then
		if r.getapp then r.getapp:Hide() end
		return
	end
	local state = c and dr("GetAppState", c, true) or nil -- read only: painting writes no saved data
	local on = state == "ok" or state == "queued"
	if not on then
		if r.getapp then r.getapp:Hide() end
		return
	end
	if not r.getapp then r.getapp = getAppPill(r) end
	local b, queued = r.getapp, state == "queued"
	local text = queued and W.L["Next click sends"] or W.L["Invite to Wuber"]
	if b.queued ~= queued or b.label:GetText() ~= text then
		b.queued = queued
		local colour = queued and "accent" or "glow"
		b.fill:SetShown(not queued)
		b.solid:SetShown(queued)
		b.label:SetText(text)
		b.label:SetTextColor(T.RGB(queued and "white" or colour))
		T.SetIcon(b.icon, queued and "check" or "chat")
		b.icon:SetVertexColor(T.RGB(queued and "white" or colour))
		local width = T.TextWidth(b.label, text)
		if width <= 0 then width = #text * 6 end
		b:SetWidth(math.floor(width + 27))
		T.RefreshTip(b)
	end
	b:Show()
end

-- the ring and initial in a state's colour
local function paintDisc(r, name, colour)
	-- the first whole UTF-8 character (a lead byte and its continuation bytes); only ASCII is upper-cased
	local ch = name:match("^[%z\1-\127\194-\244][\128-\191]*") or "?"
	r.initial:SetText(#ch == 1 and ch:upper() or ch)
	r.initial:SetTextColor(T.RGB(colour == "white" and "muted" or colour))
	local cr, cg, cb = T.RGB(colour == "white" and "off" or colour)
	r.disc:SetVertexColor(T.RGB("panel"))
	r.ring:SetVertexColor(cr, cg, cb, 0.9)
end

-- the Pioneer badge on the initial's top-left (made only for a listed rider)
local function paintPioneer(r, name)
	local b = T.ShowPioneer(r, "pioneer", T.PioneerLook(S(name)), 14)
	if b then
		b:ClearAllPoints()
		b:SetPoint("CENTER", r.disc, "TOPLEFT", 3, -3)
	end
end

-- whether a label's text fits its width (the game's own answer, and the measure)
local function fits(fs)
	local room = N(fs:GetWidth()) or 0
	if room <= 0 then return true end
	if type(fs.IsTruncated) == "function" then
		local okc, cut = pcall(fs.IsTruncated, fs)
		if okc and cut == true then return false end
	end
	return wordsW(fs) <= room + 1
end

-- a raider's words, longest first: the short form of "summon again (try 2)" is "summon again" (the colour still says it failed)
local function raidForms(what)
	local forms = SUMMON.forms[what]
	if forms then return forms end
	if what ~= W.L["summon again"] and what:find(W.L["summon again"], 1, true) == 1 then return { what, W.L["summon again"] } end
	return { what }
end

local function pioneerOf(name) return T.PioneerLook and T.PioneerLook(S(name)) or nil end

function D.PaintRaidRow(r, row, t)
	r.c, r.raidRow, r.rowSig = row, true, nil
	paintOwes(r, nil)
	paintCoupon(r, nil)
	paintAgain(r, nil)
	paintAdd(r, nil)
	paintGetApp(r, nil)
	if D.RowArcane then D.RowArcane(r, nil) end -- (arcane fx) a raid row has no summoning circle
	local what, right, rc = D.DescribeRaid(row, t)
	local name = short(row.name)
	r.name:SetText(name)
	r.name:SetTextColor(T.RGB("white"))
	r.what:SetText(" · " .. what)
	local wdt = roomRight(r)
	r.right:SetText(right or "")
	r.right:SetTextColor(T.RGB("muted"))
	paintDisc(r, name, rc)
	paintPioneer(r, row.name)
	r.app:Hide()
	paintStation(r, nil)
	paintPass(r, nil)
	paintHeard(r, nil)
	paintReply(r, nil)
	paintReplyBtn(r, nil)
	if D.PaintMarks then D.PaintMarks(r, nil) end -- round 9 (UI.Driver.Customers)
	layRow(r, wdt)
	-- (2.4) the game's word on the summon gives way to a shorter form where the row is too narrow (never cut)
	-- (2.9.1) "summon again (try 2)" has a short form too: the bare "summon again" (the red colour still says it failed)
	local forms = raidForms(what)
	for i = 2, #forms do
		if fits(r.what) then break end
		r.what:SetText(" · " .. forms[i])
	end
	r:Show()
end

-- A lead's line, longest first: the row shows the first that fits, so a chat line is
-- the whole quote or a shorter form ("asked for Loch Modan"), never cut ('"Any summons to loch modan?" · in...').
-- The whole line is in the row's tooltip.
local SHORT_SRC = W.LWords(function() return { public = W.L["asked in chat"], relay = W.L["asked in chat"], whisper = W.L["whispered you"], manual = W.L["added by you"], group = W.L["in your group"] } end)
local function leadForms(c, what, src)
	local forms = {}
	local function add(s) if s and s ~= "" then forms[#forms + 1] = s end end
	local via = S(c.heardVia) ~= nil
	local msg = not S(c.helperOf) and not c.busy and not c.wantsPrice and S(c.msg)
	if not msg then
		if src then add(what .. " · " .. src) end
		if via and src and not S(c.helperOf) and not c.busy and not c.wantsPrice then add(src) end
		local inline = via and src and #forms or nil
		add(what)
		return forms, inline
	end
	local q = "\"" .. W.Clean(msg, 120) .. "\""
	if src then add(q .. " · " .. src) end
	if not via then add(q) end
	local place = S(c.askedFor) or S(dr("DestIn", msg))
	if place then
		if src then add(W.Lf("asked for %s · %s", W.PlaceLabel(place), src)) end
		if not via then add(W.Lf("asked for %s", W.PlaceLabel(place))) end
	end
	local inline
	if via then
		if src then add(src) end
		inline = src and #forms or nil
		add(q)
		if place then add(W.Lf("asked for %s", W.PlaceLabel(place))) end
	end
	add(SHORT_SRC[c.source or ""] or W.L["asked for a summon"])
	return forms, inline
end

-- (arcane fx) on a rider's row, made the first time it is wanted, each a plain click-through frame with no text over the
-- ringed initial (W.FX: Light / Off / Reduce motion hold still): the summoning circle while the summon is cast or the
-- rider has the summon window (it draws itself on Full, then turns); and, once, when the rider takes the summon and
-- lands, the dimensional rift tearing open over the initial with the portal key turning for a moment (Full only,
-- never in combat). landedAt: rider key -> when DRIVE_STATE said they landed from a summon.
local ARC_CIRCLE = { summoning = true, waiting = true }
local ARC_FROM = { summoning = true, waiting = true, joined = true }
local landedAt = {}
W.Listen("DRIVE_STATE", function(c, was)
	if type(c) == "table" and c.state == "arrived" and ARC_FROM[was] and not c.walked and S(c.key) then
		landedAt[c.key] = now()
	end
end)
local function rowArcane(r, c)
	local FXm = W.FX
	if not (FXm and type(FXm.Flipbook) == "function" and type(FXm.Mode) == "function") then return end
	local key = type(c) == "table" and S(c.key) or nil
	local want = key ~= nil and ARC_CIRCLE[c.state] == true
	-- every accent goes in a box that clips to the row (it grows with the row), so none hangs over the row's edge
	if not r.arcClip and type(FXm.Clip) == "function" then
		r.arcClip = FXm.Clip(r)
		r.arcClip:SetAllPoints(r)
	end
	local host = r.arcClip or r
	if want and not r.arcCircle then
		local ok, b = pcall(FXm.Flipbook, host, "summon_loop", 40)
		if ok and b then
			b:SetPoint("CENTER", r.disc, "CENTER", 0, 0)
			b:SetAlpha(0.85)
			b:Hide()
			b.onDone = function(self) pcall(self.SetBook, self, "summon_loop") end
			r.arcCircle = b
		end
	end
	if r.arcCircle then
		if want then
			if not r.arcCircle:IsShown() or r.arcFor ~= key then
				r.arcCircle.done = false
				r.arcCircle:SetBook(FXm.Mode() == "full" and "summon_build" or "summon_loop")
				r.arcCircle:Show()
			end
		else
			r.arcCircle:Hide()
		end
	end
	r.arcFor = key
	if r.arcKey and (r.arcKeyFor ~= key or now() > (r.arcKeyUntil or 0)) then r.arcKey:Hide() end
	local at = key and landedAt[key]
	if not at then return end
	landedAt[key] = nil
	if now() - at > 4 or FXm.Mode() ~= "full" or StateMod.inCombat() then return end
	if not r.arcHost then
		r.arcHost = CreateFrame("Frame", nil, host)
		r.arcHost:SetSize(1, 1)
		r.arcHost:SetPoint("CENTER", r.disc, "CENTER", 0, 0)
		T.Try(r.arcHost, "EnableMouse", false)
	end
	if type(FXm.Play) == "function" then pcall(FXm.Play, "dimensional_rift", r.arcHost, { size = 48, level = 4 }) end
	if not r.arcKey then
		local ok, k = pcall(FXm.Flipbook, host, "portal_key", 22)
		if ok and k then
			k:SetPoint("CENTER", r.disc, "TOPRIGHT", -2, -6)
			r.arcKey = k
		end
	end
	if r.arcKey then
		r.arcKeyFor, r.arcKeyUntil = key, now() + 2.5
		r.arcKey:Show()
		if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
			pcall(C_Timer.After, 2.6, function()
				if r.arcKey and now() >= (r.arcKeyUntil or 0) then r.arcKey:Hide() end
			end)
		end
	end
end
D.RowArcane = rowArcane

local paintEpoch, themeHooked = 0, false
local function bumpPaintEpoch() paintEpoch = paintEpoch + 1 end
W.Listen("FONT_READY", bumpPaintEpoch)
W.Listen("TEXT_SCALE", bumpPaintEpoch) -- (2.9.0, any size) a window drawn at another size
W.Listen("THEME", bumpPaintEpoch)
W.Listen("THEME_CHANGED", bumpPaintEpoch)
W.Listen("SETTINGS", bumpPaintEpoch)
W.Listen("DRIVE_PAID", bumpPaintEpoch)
W.Listen("DRIVE_LOG", bumpPaintEpoch)
W.Listen("DRIVE_REMOVED", bumpPaintEpoch)
W.On("UI_SCALE_CHANGED", bumpPaintEpoch)
W.On("DISPLAY_SIZE_CHANGED", bumpPaintEpoch)

local sigParts = {}
local function rowBaseSig(r, c, what, owes, wdt, hNow)
	local FXm = W.FX
	local fxMode = FXm and type(FXm.Mode) == "function" and FXm.Mode() or ""
	local key = S(c.key) or ""
	local via = c.state ~= "done" and not S(c.helperOf) and S(c.heardVia) or nil
	local viaWho = via and (S(dr("WhoIs", via)) or via) or ""
	local book = S(c.name) and dr("BookEntry", c.name) or nil
	local hasNote = type(book) == "table" and S(book.note) ~= nil
	local hasGift = type(book) == "table" and N(book.gift) ~= nil
	local db = W.db
	local stream = (type(db) == "table" and (db.streaming and "1" or "0") .. (db.streamHide and "1" or "0")) or ""
	sigParts[1] = tostring(c)
	sigParts[2] = key
	sigParts[3] = tostring(c.name or "")
	sigParts[4] = tostring(c.state or "")
	sigParts[5] = tostring(c.helperOf or "")
	sigParts[6] = tostring(D.CanAddRider(c))
	sigParts[7] = tostring(via or "")
	sigParts[8] = tostring(viaWho)
	sigParts[9] = tostring(c.source or "")
	sigParts[10] = tostring(c.station or "")
	sigParts[11] = tostring(c.busy == true)
	sigParts[12] = tostring(c.wantsPrice == true)
	sigParts[13] = tostring(c.priceTold == true)
	sigParts[14] = tostring(c.msg or "")
	sigParts[15] = tostring(c.askedFor or "")
	sigParts[16] = tostring(c.walked == true)
	sigParts[17] = tostring(c.gifted == true)
	sigParts[18] = tostring(c.baller == true) .. ":" .. tostring(c.ballerTip or "") .. ":" .. tostring(c.wuberHour == true)
	sigParts[19] = tostring(c.payeeBlind == true)
	sigParts[20] = tostring(c.paid or "")
	sigParts[21] = tostring(c.price or "")
	sigParts[22] = tostring(c.gone == true)
	sigParts[23] = tostring(c.summonFailed == true)
	sigParts[24] = tostring(c.tries or "")
	sigParts[25] = tostring(c.caster or "")
	sigParts[26] = tostring(couponTag(c) or "")
	sigParts[27] = tostring(c.again or "")
	sigParts[28] = tostring(c.reply or "")
	sigParts[29] = tostring(c.note or "")
	sigParts[30] = tostring(c.gift or "")
	sigParts[31] = tostring(what or "")
	sigParts[32] = owes and "1" or "0"
	sigParts[33] = tostring(wdt)
	sigParts[34] = tostring(hNow)
	sigParts[35] = tostring(r.flat == true)
	sigParts[36] = tostring(#D.Stations() >= 2)
	sigParts[37] = tostring(D.Passphrase(c) or "")
	sigParts[38] = stream
	sigParts[39] = tostring(adv())
	sigParts[40] = tostring(fxMode)
	sigParts[41] = tostring(landedAt[key] or "")
	sigParts[42] = tostring(D.RideCount(c.name))
	sigParts[43] = tostring(dr("ReplyStatus", c) or "")
	sigParts[44] = tostring(dr("ManualReplyState", c) or "")
	sigParts[45] = tostring(dr("GetAppState", c, true) or "")
	sigParts[46] = tostring(hasNote)
	sigParts[47] = tostring(hasGift)
	sigParts[48] = tostring(T.PioneerLook and T.PioneerLook(S(c.name)) or "")
	sigParts[49] = tostring(T.textEpoch or 0)
	sigParts[50] = tostring(paintEpoch)
	return table.concat(sigParts, "\31", 1, 50)
end

function D.PaintRow(r, c, t)
	if not themeHooked then
		themeHooked = true
		if type(T.OnTheme) == "function" then T.OnTheme(Mod, bumpPaintEpoch) end
	end
	r.c, r.raidRow, r.paintH = c, nil, nil
	local what, right, rc = D.Describe(c, t)
	local wdt = N(r:GetWidth()) or 300
	local hNow = N(r:GetHeight()) or ROW_H
	local arcShown = r.arcKey and r.arcKey:IsShown()
	local owes = r.flat and c.state == "arrived" and rc == "gold" and S(right) ~= nil and right ~= "" -- (look 2.6) the tag
	local baseSig
	if not arcShown and not r.wuberTipShown then
		baseSig = rowBaseSig(r, c, what, owes, wdt, hNow)
		if r.rowSig == baseSig then
			local rightStr = owes and "" or (right or "")
			if r.rowRight == rightStr and r.rowRc == rc then
				if not r:IsShown() then r:Show() end
				r.paintH = hNow -- (2.8.2) the row was not touched: its height is what was read above (the list reads it from here)
				return
			end
			if not owes and rightStr ~= "" and r.rowRight and r.rowRight ~= "" and #rightStr == #r.rowRight then
				r.right:SetText(rightStr)
				if r.rowRc ~= rc then
					r.right:SetTextColor(T.RGB(rc == "white" and "muted" or (rc or "muted")))
				end
				r.rowRight, r.rowRc = rightStr, rc
				if not r:IsShown() then r:Show() end
				r.paintH = hNow
				return
			end
		end
	end
	local colour = D.STATE[c.state] or "white"
	if S(c.helperOf) then colour = "off" end
	local name = short(c.name)
	r.name:SetText(name)
	r.name:SetTextColor(T.RGB(colour == "off" and "muted" or "white"))
	local via
	if c.state ~= "done" and not S(c.helperOf) then via = S(c.heardVia) end
	-- (2.7.1 whole names: full crew name without realm, masked via W.ShowName when Streaming is on; falls onto its own chip when narrow)
	local heard = via and W.Lf("heard by %s", StateMod.crewName(S(dr("WhoIs", via)) or via)) or nil
	local src = heard or SOURCE_TEXT[c.source or ""]
	local forms, inlineHeard
	if c.state == "lead" then
		forms, inlineHeard = leadForms(c, what, src)
	else
		local base = SUMMON.forms[what] or { what }
		if heard then
			forms, inlineHeard = {}, #base
			for _, f in ipairs(base) do forms[#forms + 1] = f .. " · " .. heard end
			for _, f in ipairs(base) do forms[#forms + 1] = f end
		else
			forms = base
		end
	end
	r.what:SetText(" · " .. forms[1])
	paintHeard(r, nil)
	roomRight(r, wdt)
	paintOwes(r, owes and right or nil)
	local rightStr = owes and "" or (right or "") -- the Options button keeps the right end
	r.right:SetText(rightStr)
	r.right:SetTextColor(T.RGB(rc == "white" and "muted" or (rc or "muted")))
	paintDisc(r, name, (c.state == "joined") and "accent" or colour)
	paintPioneer(r, c.name)
	setShown(r.app, c.source == "wuber")
	paintStation(r, S(c.station) and #D.Stations() >= 2 and S(c.station) or nil)
	paintCoupon(r, c)
	paintAgain(r, c)
	paintAdd(r, c)
	paintGetApp(r, c)
	paintPass(r, D.Passphrase(c))
	paintReply(r, c)
	paintReplyBtn(r, c)
	if D.PaintMarks then D.PaintMarks(r, c) end -- round 9: note and gift marks
	layRow(r, wdt, hNow)
	local picked = 1
	for i = 2, #forms do
		if fits(r.what) then break end
		picked = i
		r.what:SetText(" · " .. forms[i])
	end
	if inlineHeard and picked > inlineHeard then
		paintHeard(r, heard)
		layRow(r, wdt)
		for i = picked + 1, #forms do
			if fits(r.what) then break end
			r.what:SetText(" · " .. forms[i])
		end
	elseif not fits(r.what) then
		layRow(r, wdt)
	end
	rowArcane(r, c)
	r:SetAlpha((c.state == "lead" and c.busy) and 0.5 or 1)
	r.rowSig, r.rowRight, r.rowRc = baseSig, rightStr, rc
	r:Show()
end

-- for other modules (REFACTOR-MAP section 2): set at the end, when every local holds its final value
Mod.textW = textW

---------------------------------------------------------------------------
-- Version 3: the queue as plain data and named actions. One Data for every view of this file, picked by arg.view:
--   "row"    one rider's row        { key = the rider's, or c = the queue's own record, at = now }
--   "raid"   one raider's row       { key = the raider's, or row = the raid queue's own record, at = now }
--   "queue"  every rider's row      { at =, list = the riders to show (none: all, as the engine sorts them) } -> out.rows
--   "raids"  every raider's row     { at =, list = } -> out.rows
-- What a row (an item of out.rows) holds: id, key, raid; name (the real one), title (the shown one); state;
--   words   what it says, longest form first, one a line ("\n"): the row shows the first that fits
--   heard   "heard by Mia"; inline = how many of the forms say so themselves (nil: none)
--   tone    of the words; right, rightTone: the time, or what is owed; mark: "idle" "ready" "portal" "owes" "paid" "trouble"
--   dim     somebody else serves them already; app (booked in the app), pioneer, note, gift: true or nil
--   notes   small words under the row, as chips { id, text, icon, tone }: coupon, whispered, station, rides, pass
--   add, reply, invite   offers (the small buttons), their acts take the rider's key; does: what a click does ("invite" "next" "menu")
-- Mod.FIELDS is all of it for T.Changed and T.List.
---------------------------------------------------------------------------

-- [data]
Mod.FIELDS = { "id", "key", "raid", "name", "title", "state", "words", "heard", "inline", "tone", "right", "rightTone", "mark", "dim",
	"app", "pioneer", "note", "gift", "notes", "add", "reply", "invite", "does" }

local TONES = { muted = "quiet", white = "white", glow = "good", gold = "fare", red = "warn" }

local function setNote(list, n, id, text, tone, icon)
	if not text or text == "" then return n end
	n = n + 1
	local it = list[n] or {}
	list[n] = it
	it.id, it.text, it.tone, it.icon = id, text, tone, icon
	return n
end

local function setOffer(o, label, act, arg, tip, off)
	o = o or {}
	o.label, o.act, o.arg, o.tip, o.off = label, act, arg, tip, off
	return o
end

-- "3rd ride with you"; a lead is a whisper, not a ride yet: it says the rides so far
local function ridesWords(c)
	local before = adv() and D.RideCount(c.name) or 0
	if before < 1 then return nil end
	if c.state == "lead" then return W.Plural(before, "%d ride with you", "%d rides with you") end
	return W.Lf("%s ride with you", W.UI.Ordinal(before + 1))
end

local function doesOf(c)
	if S(c.helperOf) then return "menu" end
	if c.state == "lead" or (c.state == "queued" and dr("ClickInvites", c) == true) then return "invite" end
	if c.state == "joined" or c.state == "waiting" then return "next" end
	return "menu"
end

local function markOf(c, colour)
	if c.state == "summoning" or c.state == "waiting" then return colour == "red" and "trouble" or "portal" end
	if colour == "red" then return "trouble" end
	if c.state == "paid" then return "paid" end
	if colour == "gold" then return "owes" end
	return c.state == "joined" and not S(c.helperOf) and "ready" or "idle"
end

local function notesOf(it, c)
	local list, n = it.notes or {}, 0
	it.notes = list
	local coupon = couponTag(c)
	n = setNote(list, n, "coupon", coupon and (coupon == "redeemed" and W.L["Coupon redeemed"] or W.L["Coupon available"]), "coupon")
	n = setNote(list, n, "whispered", dr("ReplyStatus", c) == "sent" and W.L["whispered"] or nil, "good", "check")
	n = setNote(list, n, "station", S(c.station) and #D.Stations() >= 2 and W.PlaceLabel(S(c.station)) or nil, "crossing", "pin")
	n = setNote(list, n, "rides", ridesWords(c), "quiet")
	n = setNote(list, n, "pass", D.Passphrase(c), "crossing")
	for i = #list, n + 1, -1 do list[i] = nil end
end

local function offersOf(it, c)
	local key, name = it.key, short(c.name)
	it.add = D.CanAddRider(c) and setOffer(it.add, W.L["Add rider"], "add", key, W.L["They want a summon too: puts them in your queue."]) or nil
	local state, tip = dr("ManualReplyState", c)
	-- (a reply that can't go now has no words for why in two cases: then it is only dim)
	it.reply = (state == "live" or state == "grey") and setOffer(it.reply, W.L["Reply"], "reply", key, S(tip), state == "grey" and (S(tip) or true) or nil) or nil
	local app = adv() and dr("GetAppState", c, true) or nil
	local queued = app == "queued"
	it.invite = (app == "ok" or queued) and setOffer(it.invite, queued and W.L["Next click sends"] or W.L["Invite to Wuber"], "invite", key,
		GETAPP_TIP[queued and "queued" or "ok"]:format(name)) or nil
	if it.invite then it.invite.on = queued end
end

local function riderRow(it, c, t)
	local what, right, colour = D.Describe(c, t)
	it.key = S(c.key) or W.Key(S(c.name) or "") or S(c.name)
	it.id, it.raid, it.name, it.title, it.state = it.key, nil, S(c.name), short(c.name), c.state
	local via = c.state ~= "done" and not S(c.helperOf) and S(c.heardVia) or nil
	it.heard = via and W.Lf("heard by %s", StateMod.crewName(S(dr("WhoIs", via)) or via)) or nil
	local forms, inline
	if c.state == "lead" then
		forms, inline = leadForms(c, what, it.heard or SOURCE_TEXT[c.source or ""])
	else
		forms = SUMMON.forms[what] or { what }
		if it.heard then
			local both = {}
			for i, f in ipairs(forms) do both[i] = f .. " · " .. it.heard end
			inline = #both
			for _, f in ipairs(forms) do both[#both + 1] = f end
			forms = both
		end
	end
	it.words, it.inline = table.concat(forms, "\n"), it.heard and inline or nil
	it.mark = markOf(c, colour)
	-- (what is owed is said in gold at the right: the words beside it stay calm)
	it.tone = colour == "gold" and "quiet" or TONES[colour] or "quiet"
	it.right = right ~= "" and right or nil
	it.rightTone = colour == "gold" and "fare" or c.state == "paid" and "good" or "quiet"
	it.dim = c.state == "lead" and c.busy and true or nil
	it.app = c.source == "wuber" or nil
	it.pioneer = pioneerOf(c.name)
	local book = S(c.name) and dr("BookEntry", c.name) or nil
	it.note = type(book) == "table" and S(book.note) ~= nil or nil
	it.gift = type(book) == "table" and N(book.gift) ~= nil or nil
	notesOf(it, c)
	offersOf(it, c)
	it.does = doesOf(c)
	return it
end

local function raidRow(it, row, t)
	local what, right, colour = D.DescribeRaid(row, t)
	it.key = S(row.key) or W.Key(S(row.name) or "") or S(row.name)
	it.id, it.raid, it.name, it.title, it.state = it.key, true, S(row.name), short(row.name), row.state
	it.words = table.concat(raidForms(what), "\n")
	it.mark = (S(row.claimedBy) or row.state == "waiting") and colour ~= "red" and "portal" or colour == "red" and "trouble" or "ready"
	it.tone, it.right, it.rightTone = TONES[colour] or "quiet", right ~= "" and right or nil, "quiet"
	it.pioneer = pioneerOf(row.name)
	it.does = S(row.claimedBy) and "menu" or "next"
	it.heard, it.inline, it.dim, it.app, it.note, it.gift, it.notes, it.add, it.reply, it.invite = nil, nil, nil, nil, nil, nil, nil, nil, nil, nil
	return it
end

-- the record a key means now: a rider in the queue, or one on the raid's list
function Mod.Rider(key, raid)
	if not key then return nil end
	if not raid then return type(DR.customers) == "table" and DR.customers[key] or nil end
	for _, row in ipairs(StateMod.List("RaidQueue")) do
		if (S(row.key) or W.Key(S(row.name) or "")) == key then return row end
	end
	return nil
end

local rowsById = {} -- (scratch) last time's rows by id: a row's table stays with its rider
local function rowsInto(out, list, fill, t)
	local rows = out.rows or {}
	out.rows = rows
	for i = #rows, 1, -1 do rowsById[rows[i].id], rows[i] = rows[i], nil end
	for _, c in ipairs(list) do
		if type(c) == "table" and S(c.name) then
			local id = S(c.key) or W.Key(c.name) or c.name
			rows[#rows + 1] = fill(rowsById[id] or {}, c, t)
			rowsById[id] = nil
		end
	end
	for id in pairs(rowsById) do rowsById[id] = nil end
end

function Mod.Data(arg, out)
	arg, out = arg or {}, out or {}
	local view, t = arg.view or "queue", N(arg.at) or now()
	if view == "queue" then
		rowsInto(out, arg.list or StateMod.Queue(), riderRow, t)
	elseif view == "raids" then
		rowsInto(out, arg.list or StateMod.List("RaidQueue"), raidRow, t)
	elseif view == "row" then
		local c = arg.c or Mod.Rider(arg.key)
		return c and riderRow(out, c, t) or nil
	elseif view == "raid" then
		local row = arg.row or Mod.Rider(arg.key, true)
		return row and raidRow(out, row, t) or nil
	else
		error("UI.Driver.Rows: no view " .. tostring(view))
	end
	return out
end

-- [acts]
Mod.Acts = {}
local Acts = Mod.Acts

-- the rider a drawn row meant is gone: nothing is done, the list is drawn again
local function gone()
	D.Refresh(true)
	return false, "gone"
end

function Acts.add(key)
	local c = Mod.Rider(key)
	if not c then return gone() end
	return D.AddRider(c)
end
-- one whisper; only this button may send it
function Acts.reply(key)
	local c = Mod.Rider(key)
	if not c then return gone() end
	if dr("ManualReplyState", c) ~= "live" then
		D.Refresh(true)
		return false, "changed"
	end
	dr("ManualReply", c)
	D.Refresh()
	return true
end
-- queues or cancels: the whisper leaves on the big button's next click
function Acts.invite(key)
	local c = Mod.Rider(key)
	if not c then return gone() end
	return D.ToggleGetApp(c)
end
function Acts.menu(key)
	local c = Mod.Rider(key) or Mod.Rider(key, true)
	if not c then return gone() end
	return D.OpenMenu(c)
end
-- [end]
