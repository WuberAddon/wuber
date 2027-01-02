-- Module: UI.Driver.Rows
-- Purpose: Queue rows: what a row says (D.Describe, D.RowTip), what its clicks do (D.RowAction,
--   D.RowClick, D.OpenMenu, raid rows), D.Row / D.PaintRow.
-- API: D.STATE, D.Describe, D.RowTip, D.RowAction, D.RowClick, D.CopyName, D.OpenMenu, D.RaidAction,
--   D.RaidRowClick, D.DescribeRaid, D.RaidTip, D.Row, D.FlatRow, D.LayRow, D.RideCount, D.HookAgainTip,
--   D.PaintRaidRow, D.PaintRow, D.RowArcane, Mod.NewRow, Mod.Paint (3.0.0: the same row in a T.List), D.Passphrase, D.ToggleGetApp,
--   Mod.Data (views "row" "raid" "queue" "raids"), Mod.FIELDS, Mod.Acts, Mod.Rider (3.0.0: the rows as plain data and named acts), D.TakeClicker (4.2.1: "Clicker" on the row of who never asked for a ride),
--   D.GiftPop (3.0.0: the row's answer to a gift), D.CanAddRider, D.AddRider (the "Add rider" pill on a "came with Dan?" row: the menu's first choice in one click)
-- Internals: Mod.Paint writes what changed, choose picks the words that fit, fitRow places everything and says the height (a row grows for
--   what finds no room beside its words), the "Get Wuber" button only takes back a whisper that waits (the big button's next click sends it),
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
local FlowMod = W.Mod("Theme.Flow")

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
	t.refused = { W.L["said no to the summon"], W.L["said no"] } -- (3.0.0: a rider with Wuber; the ride is over)
	t.ready = { W.L["ready to summon"], W.L["ready"] } -- (3.0.0: the short one only where the place stands beside it)
	t.forms = { [t.accepted[1]] = t.accepted, [t.declined[1]] = t.declined, [t.refused[1]] = t.refused }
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
	-- (3.0.0) they named a place we do not go to since: no summon is offered for them until the driver clicks the row
	local wants = (s == "queued" or s == "invited" or s == "joined") and S(dr("WantsElsewhere", c))
	if wants then return W.Lf("asked for %s", W.PlaceLabel(wants)), "", "red" end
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
		if unit and dr("Online", unit) == false then return W.L["offline"], "", "muted" end -- (the big button passes them over)
		if c.summonFailed then return W.L["summon again"], "", "red" end
		local what, right, colour = summonSays(c, t)
		if what then return what, right, colour end
		return (N(c.tries) or 0) > 0 and W.L["summon again"] or W.L["ready to summon"], "", "white"
	elseif s == "summoning" then
		if c.cancelled == "app" then return W.L["Ride cancelled"], "", "red" end -- (3.0.0: they called off during the cast)
		local who = c.caster == W.myKey and W.L["you"] or (S(dr("WhoShown", c.caster)) or "?")
		return W.Lf("summoning (%s)", who), "", "glow"
	elseif s == "waiting" then
		local what, right, colour = summonSays(c, t)
		if what and what ~= W.L["has the summon window"] then return what, right, colour end
		if c.cancelled == "app" then return W.L["Ride cancelled"], secs(t - (N(c.endAt) or N(c.at) or t)), "red" end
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
	if c.refused then return SUMMON.refused[1], "", "muted" end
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
		if not call(DR.Blacklist, name, S(reason) or "blocked by hand") then return false end -- (one of the crew is never blocked)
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
	return type(c) == "table" and c.state == "lead" and S(c.helperOf) ~= nil and live(c)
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

-- (4.2.1) "Clicker": they came to click the portal and are no rider, though the list took them for one. Off the list and into the crew with one click, and
-- the note about it has Undo. The list moves up after it, as after "Add rider".
function D.TakeClicker(c)
	local t = now()
	if addedAt and t >= addedAt and t - addedAt < ADD_GAP then return false end
	local done = call(DR.MakeClicker, c) == true
	if done then
		addedAt = t
		if W.UI and type(W.UI.Toast) == "function" then
			call(W.UI.Toast, W.Lf("%s added as a clicker", short(c.name)), "info", nil, true, { label = W.L["Undo"], tip = W.L["Takes them out of your crew and puts them back on your list."],
				fn = function()
					call(DR.UndoClicker, c)
					D.Refresh(true)
				end })
		end
	end
	D.Refresh(true) -- (not done: they asked, paid or left meanwhile, and the row says so)
	return done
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
-- does (3.0.0): what the row said the click does (Mod.Data) when it was pressed: a rider who moved on meanwhile is only drawn again
local doesOf -- (in the data half)
function D.RowClick(c, button, anchor, does)
	if not live(c) then return end
	local shift = call(IsShiftKeyDown) == true
	local ctrl = call(IsControlKeyDown) == true
	if button == "RightButton" then
		if shift then return D.RowAction(c, "block") end
		return D.RowAction(c, "drop")
	end
	-- (3.0.0) not on a lead: nobody was invited yet, so there is nothing to have been paid for
	if ctrl then return c.state ~= "lead" and D.RowAction(c, "paid") or nil end
	if shift and (button == nil or button == "LeftButton") then return D.CopyName(c, anchor) end
	if does == "menu" then return D.OpenMenu(c) end
	if does and does ~= doesOf(c) then return D.Refresh(true) end
	if S(c.helperOf) then return D.OpenMenu(c) end
	if c.state == "lead" then return D.RowAction(c, "invite") end
	-- (r30 HUNT-12) "Invite riders who whisper me" off: the click invites a queued rider
	if c.state == "queued" and dr("ClickInvites", c) == true then return D.RowAction(c, "invite") end
	if c.state == "joined" or c.state == "waiting" then return D.RowAction(c, "next") end
	return D.OpenMenu(c)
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
	-- the Drive tab first (UI.ShowDrive), or the menu opens unseen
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
function D.RaidRowClick(row, button, does)
	if type(row) ~= "table" then return end
	if button == "RightButton" then return D.RaidAction(row, "drop") end
	if does == "menu" or S(row.claimedBy) then return D.OpenMenu(row) end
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

local GETAPP_TIP = W.LWords(function() return {
	ok = W.L["%s asked without the app. Click: your next big-button click whispers them how to get Wuber (edit it in Messages). At most once a day per rider."],
	queued = W.L["Queued: your next big-button click whispers %s how to get Wuber. Click again to cancel."],
} end)

-- a raider's words, longest first: the short form of "summon again (try 2)" is "summon again" (the colour still says it failed)
local function raidForms(what)
	local forms = SUMMON.forms[what]
	if forms then return forms end
	if what ~= W.L["summon again"] and what:find(W.L["summon again"], 1, true) == 1 then return { what, W.L["summon again"] } end
	return { what }
end

local function pioneerOf(name) return T.PioneerLook and T.PioneerLook(S(name)) or nil end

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
--   dim     somebody else serves them already; app (booked in the app); pioneer, note, gift: what the book says, or nil
--   notes   small words under the row, as chips { id, text, icon, tone }: guildie, whispered, station, rides, pass
--   give    the Gift button's offer, for every rider whose ride can be given away; glow: they are worth a gift (DR.GiftDue)
--   given   this ride is the driver's gift: the picture stays where the button was; struck: right is the fare that went
--   final   (4.2.1) the gift can't be taken back any more: the whole row says so
--   add, clicker, reply, invite   offers (the small buttons), their acts take the rider's key; does: what a click does ("invite" "next" "menu")
-- Mod.FIELDS is all of it for T.Changed and T.List.
---------------------------------------------------------------------------

Mod.FIELDS = { "id", "key", "raid", "name", "title", "state", "words", "heard", "inline", "tone", "right", "rightTone", "mark", "dim",
	"app", "pioneer", "note", "gift", "notes", "give", "glow", "given", "final", "struck", "add", "clicker", "reply", "invite", "does" }

local popAt = {} -- [rider's key] = when their ride was given away in this window: the picture on their row jumps up once
function D.GiftPop(key) popAt[key or ""] = now() end

-- [data]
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

function doesOf(c)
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

-- the place they want, where more than one is served
local function stationOf(c) return S(c.station) and #D.Stations() >= 2 and W.PlaceLabel(S(c.station)) or nil end

local function notesOf(it, c)
	local list, n = it.notes or {}, 0
	it.notes = list
	n = setNote(list, n, "guildie", S(dr("GuildHouseHint", c)), "coupon") -- (3.0.0) of my guild and not booked through Wuber: a customer who could ride free
	n = setNote(list, n, "whispered", dr("ReplyStatus", c) == "sent" and W.L["whispered"] or nil, "good", "check")
	n = setNote(list, n, "station", stationOf(c), "crossing", "pin")
	n = setNote(list, n, "rides", ridesWords(c), "quiet")
	n = setNote(list, n, "pass", D.Passphrase(c), "crossing")
	for i = #list, n + 1, -1 do list[i] = nil end
end

local function offersOf(it, c)
	local key, name = it.key, short(c.name)
	local addTip = W.L["They want a summon too: puts them in your queue."]
	it.add = D.CanAddRider(c) and setOffer(it.add, W.L["Add rider"], "add", key, addTip) or nil
	-- (4.2.1) only for somebody of whom nothing says that they want a ride (DR.CanBeClicker)
	local clickTip = W.L["They came to click the portal: off your rider list, nothing to pay, and in your crew. Wrong player? Click Undo, or Remove on the Crew page."]
	it.clicker = dr("CanBeClicker", c) == true and setOffer(it.clicker, W.L["Clicker"], "clicker", key, clickTip) or nil
	local state, tip = dr("ManualReplyState", c)
	-- (a reply that can't go now has no words for why in two cases: then it is only dim)
	it.reply = (state == "live" or state == "grey") and setOffer(it.reply, W.L["Reply"], "reply", key, S(tip), state == "grey" and (S(tip) or true) or nil) or nil
	local queued = adv() and dr("GetAppState", c, true) == "queued"
	-- (3.0.0) "Get Wuber" is asked for in Options; the row shows it only while it waits for the next click, to be taken back here
	it.invite = queued and setOffer(it.invite, W.L["Next click sends"], "invite", key, GETAPP_TIP.queued:format(name)) or nil
	if it.invite then it.invite.on, it.invite.style, it.invite.icon = true, "violet", "check" end
end

-- (3.0.0) One click gives the ride away, in Simple too. A given ride keeps the picture, so nothing moves under the mouse, and says
-- which fare went: beside a clock only while the click can still be taken back.
local function giftOf(it, c)
	it.given = c.gifted and not c.guildHouse and not c.guildGift and not c.crewRide and c.state ~= "done" and c.state ~= "paid" and true or nil -- (paid all the same: the row says so)
	it.final = it.given and not c.giftHeld and true or nil -- (4.2.1: the seconds in which the click can be taken back are over)
	local fare = it.given and N(c.price) or 0
	it.struck = fare > 0 and (c.giftHeld or not it.right) and true or nil
	if it.struck then it.right, it.rightTone = money(fare), "quiet" end
	it.glow = nil
	if dr("CanGift", c) ~= true then
		it.give = nil
		return
	end
	local n, before = dr("GiftDue", c)
	local tip = W.Lf("Gift %s's ride: no fare, no reminder, nobody is blocked.", short(c.name))
	if n then
		it.glow = true
		tip = (before and W.Plural(n, "%d ride with you since the last gift", "%d rides with you since the last gift")
			or W.Plural(n, "%d ride with you and no gift yet", "%d rides with you and no gift yet")) .. "\n" .. tip
	end
	it.give = setOffer(it.give, W.L["Gift ride"], "give", it.key, tip)
	it.give.tipTitle = W.L["Gift ride"]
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
		forms = SUMMON.forms[what] or what == SUMMON.ready[1] and stationOf(c) and SUMMON.ready or { what }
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
	it.note = type(book) == "table" and S(book.note) or nil
	it.gift = type(book) == "table" and N(book.gift) or nil
	giftOf(it, c)
	if it.given then it.gift = nil end -- (one gift on a row is enough)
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
	it.clicker = nil -- (4.2.1: a row of the raid has no "Clicker" and no gift)
	it.give, it.glow, it.given, it.final, it.struck = nil, nil, nil, nil, nil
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
-- (4.2.1) they click the portal, and never pay: one click, with Undo for a moment
function Acts.clicker(key)
	local c = Mod.Rider(key)
	if not c then return gone() end
	return D.TakeClicker(c)
end
-- the ride is theirs for nothing: one click, with Undo for a moment (D.GiveRide)
function Acts.give(key)
	local c = Mod.Rider(key)
	if not c then return gone() end
	if not D.GiveRide(c) then
		D.Refresh(true)
		return false, "changed"
	end
	return true
end
-- one whisper; only this button may send it
function Acts.reply(key)
	local c = Mod.Rider(key)
	if not c then return gone() end
	if dr("ManualReplyState", c) ~= "live" then
		D.Refresh(true)
		return false, "changed"
	end
	DR.ManualReply(c)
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
-- [draw]
-- One row for every list of riders: the console's queue (in the list's own card, D.FlatRow), the raid list and the small console
-- over the game. From the left: the rider's initial in a disc whose ring says how it stands (a small portal while a summon is on
-- its way, a tick once paid), the name with the time or what is owed, what the rider is doing, and Options. What is only told
-- (rides, station) is words; a box is always a button.
local LINE = { x = 52, disc = 32, pad = 10, gap = 8, options = 22, gift = 22, giftGap = 6, optionsMin = 60, small = 20, note = 14, least = 5, tight = 50, air = 8, withButton = 48, withTwo = 56, oneLine = 24, edge = 8 }

-- the width a label's words take (Inter's own measure when the addon's fonts are on): Build, State and Mini add their own spare
local function textW(fs)
	local t = fs.wuberText or ""
	if t == "" then return 0 end
	if T.poppins ~= false and fs.wuberPx then
		local w = math.ceil(T.MeasureText(t, fs.wuberPx, fs.wuberWeight)) + 1
		-- (2.9.0, any size) the callers add 6 or 7 per cent for the game's wider drawing. At a small window size the game draws
		-- the words wider than that: then the width is the game's own at this size (T.GameWidth) less that 6 per cent
		local game = type(T.GameWidth) == "function" and tonumber((T.GameWidth(fs, t))) or 0
		if game > w * 1.06 then w = math.ceil(game / 1.06) end
		return w
	end
	return math.ceil(T.TextWidth(fs, t)) + 1
end

local optWidth -- as wide as the word needs, measured once: the language does not change in a session
local function optW()
	if not optWidth then optWidth = math.max(LINE.optionsMin, math.ceil(T.FitWidth(nil, W.L["Options"], "caption", "medium") + LINE.options)) end
	return optWidth
end

local function say(fs, text)
	if fs.wuberText ~= text then fs:SetText(text) end
end

-- a colour by name, written when it is another one (or the theme is)
local function tint(fs, colour)
	if fs.rowTint == colour and fs.rowMark == FlowMod.mark then return end
	fs.rowTint, fs.rowMark = colour, FlowMod.mark
	fs:SetTextColor(T.RGB(colour))
end

-- the rider or raider a row stands for now: the list's own record, or (in a T.List) the one its key means
local function recordOf(r)
	if r.c then return r.c end
	local it = r.wuberShown
	return it and Mod.Rider(it.key, it.raid) or nil
end

---------------------------------------------------------------------------
-- What a row is made of
---------------------------------------------------------------------------

-- words with a small picture and no box: they are only told
local NOTE_FIELD = { guildie = "guildie", heard = "heard", whispered = "reply", station = "station", rides = "again", pass = "pass" }
local function noteAt(r, id)
	local field = NOTE_FIELD[id]
	local n = r[field]
	if n then return n end
	n = CreateFrame("Frame", nil, r)
	n:SetSize(10, LINE.note)
	n.label = T.Text(n, "caption", "quiet", "LEFT", "medium")
	n.label:SetPoint("LEFT", n, "LEFT", 0, 0)
	n:Hide()
	r[field] = n
	if id == "rides" then Mod.RidesTip(r) end
	return n
end
-- first: it starts its line, so no dot stands before it -> its width
local function putNote(n, note, first)
	local lead = note.icon and 14 or 0
	if note.icon and not n.icon then
		n.icon = T.Icon(n, note.icon, 11, "quiet", "ARTWORK")
		n.icon:SetPoint("LEFT", n, "LEFT", 0, 0)
	end
	if n.icon then n.icon:SetShown(note.icon ~= nil) end
	say(n.label, (first or note.icon) and note.text or "· " .. note.text)
	T.PlaceOnce(n.label, "LEFT", n, "LEFT", lead, 0)
	local wide = lead + math.ceil(T.FitWidth(n.label, n.label.wuberText))
	n:SetWidth(wide)
	return wide
end

local BUTTONS = { { "add", "addBtn" }, { "clicker", "clickBtn" }, { "reply", "replyBtn" }, { "invite", "getapp" } } -- (4.2.1: "clicker")
-- How wide a button's words are, asked once for all the rows drawn in one moment: twenty riders may ask at once, and their
-- buttons say the same. Kept no longer than that moment, so another size, font or language is always measured anew.
local needs = {}
local function needKey(r, offer)
	local t = now()
	if needs.at ~= t or needs.mark ~= FlowMod.mark then needs = { at = t, mark = FlowMod.mark } end
	return offer.label .. "\1" .. (offer.icon or "") .. "\1" .. tostring(r:GetEffectiveScale())
end
local function needOf(r, pill, offer)
	local key = needKey(r, offer)
	if not needs[key] then needs[key] = math.ceil(pill:flowNeed()) end
	return needs[key]
end

local LEAST = 40
-- a button on the row: as high as made, so that a row over the game holds one under its middle; its width is the layout's
local function buttonAt(r, field, offer)
	local b = r[field]
	if b then return b end
	b = T.Pill(r, "", offer.style or "dark", needs[needKey(r, offer)] or LEAST, LINE.small)
	b.ownStyle, b.askW = "dark", LEAST
	T.SetFont(b.label, "caption", "medium")
	b:RegisterForClicks("LeftButtonUp")
	b:Stands()
	r[field] = b
	return b
end

local RING = { idle = { "quiet", 0.35 }, ready = { "accent", 0.9 }, portal = { "accent", 0 }, owes = { "fare", 0.95 }, paid = { "good", 0.9 }, trouble = { "warn", 0.95 } }
local FILL = { idle = 0.10, ready = 0.30, portal = 0, owes = 0.14, paid = 0.22, trouble = 0.14 }

local function portalOf(r, open)
	local p = r.portal
	if not p then
		if not open or type(W.FX) ~= "table" or type(W.FX.Portal) ~= "function" then return nil end
		p = W.FX.Portal(r, LINE.disc + 2, { disc = true, turn = 4 })
		if not p then return nil end
		p:SetPoint("CENTER", r.disc, "CENTER", 0, 0)
		r.portal = p
	end
	setShown(p, open ~= nil)
	if open then p:Set({ open = open }) end
	return open and p or nil
end

-- the first whole character of a name (a letter may be several bytes)
local function initialOf(name)
	local ch = name:match("^[%z\1-\127\194-\244][\128-\191]*") or "?"
	return #ch == 1 and ch:upper() or ch
end

-- a light over the row, a little inside it: in the list's own card its round corners would else cut notches between two rows
local function wash(r, colour, sub)
	local f = CreateFrame("Frame", nil, r)
	f:SetPoint("TOPLEFT", r, "TOPLEFT", 3, -3)
	f:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -3, 3)
	f:SetFrameLevel(r:GetFrameLevel())
	return T.Wash(f, colour, 10, "BACKGROUND", sub)
end

local function paintMark(r, it)
	local mark = it.mark or "idle"
	local open = mark == "portal" and (it.state == "summoning" and 0.65 or 1) or nil
	local portal = portalOf(r, open)
	local ring = RING[mark] or RING.idle
	r.ring:SetVertexColor(T.RGB(ring[1], portal and 0 or math.max(ring[2], mark == "portal" and 0.9 or 0)))
	r.disc:SetVertexColor(T.RGB(mark == "owes" and "fare" or mark == "trouble" and "warn" or "accent", portal and 0 or math.max(FILL[mark] or 0.1, 0.1)))
	local tick = mark == "paid"
	if tick and not r.tick then
		r.tick = T.Icon(r, "check", 15, "good", "OVERLAY")
		r.tick:SetPoint("CENTER", r.disc, "CENTER", 0, 0)
	end
	if r.tick then
		r.tick:SetShown(tick)
		if tick then r.tick:SetVertexColor(T.RGB("good")) end
	end
	say(r.initial, initialOf(it.title or "?"))
	r.initial:SetShown(not tick and not portal)
	tint(r.initial, mark == "idle" and "quiet" or "white")
	if mark == "portal" and not r.live then
		r.live = wash(r, "accent", 1)
	end
	if r.live then
		r.live:SetShown(mark == "portal" and not it.final) -- (4.2.1: a gift's own light is there then: gold over violet is grey)
		r.live:SetColor("accent", 0.12)
	end
end

-- the small pictures round the disc
local function paintBadges(r, it)
	setShown(r.app, it.app == true)
	local b = T.ShowPioneer(r, "pioneer", it.pioneer, 14)
	if b then T.PlaceOnce(b, "CENTER", r.disc, "TOPLEFT", 3, -3) end
	for _, m in ipairs({ { "noteMark", "note", it.note, "TOPRIGHT", -3, -4 }, { "giftMark", "gift", it.gift, "BOTTOMLEFT", 3, 4 } }) do
		local mark = r[m[1]]
		if m[3] and not mark then
			mark = T.Icon(r, m[2], 12, "good", "OVERLAY")
			mark:SetPoint("CENTER", r.disc, m[4], m[5], m[6])
			mark.under = T.Circle(r, 18, "well", "OVERLAY", -1) -- (as the portal badge: the ring does not run through it)
			mark.under:SetPoint("CENTER", mark, "CENTER", 0, 0)
			r[m[1]] = mark
		end
		if mark then
			setShown(mark, m[3] ~= nil)
			setShown(mark.under, m[3] ~= nil)
		end
	end
end

-- under the mouse and pressed, over the list's card or the row's own
local function paintOver(r)
	local how = r.wuberPressed and "ghost.press" or r.wuberOver and "ghost.hover" or nil
	if how and not r.bg then r.bg = wash(r, "hover", 2) end -- (made when the mouse first comes)
	if how then r.bg:SetColor(T.Look(how)) end
	if r.bg then r.bg:SetShown(how ~= nil) end
end

local BODY = {} -- every field but the right-hand words: a clock that only moved on writes only the clock
for _, f in ipairs(Mod.FIELDS) do if f ~= "right" then BODY[#BODY + 1] = f end end
Mod.BODY = BODY

-- another rider stands in this row since less than half a second: who clicks now can't have read that and means the one before
local UNREAD = 0.45
local function unread(r) return r.newAt ~= nil and now() - r.newAt < UNREAD end
-- the small buttons' acts, of a row that has been read
local function readActs(r)
	r.read = r.read or { Acts = setmetatable({}, { __index = function(_, name)
		return function(arg)
			if unread(r) then return false, "soon" end
			if name == "invite" then r.newAt = now() end -- (the button goes with its click: the second one of a double click means nothing on the row)
			return Mod.Acts[name](arg)
		end
	end }) }
	return r.read
end

-- The Gift button stands left of Options, a picture in a ring: there is no room for its word in nine languages. For a rider worth a gift the
-- ring and the picture are gold, and a warm light behind them comes and goes (still with Reduce motion). Once given there is no ring: a
-- golden gift with a tick on it, and as soon as the gift is final a golden light over the whole row (4.2.1: it was a pale gift and no light before.
-- Now the driver sees at a glance which rides they gave away).
local function lightOf(b)
	local t = b:CreateTexture(nil, "BACKGROUND", nil, -1)
	t:SetTexture(T.MEDIA .. "glow")
	t:SetSize(LINE.gift * 2.2, LINE.gift * 2.2)
	t:SetPoint("CENTER", b, "CENTER") -- (laid over the glass, not added to it: gold light added to violet is grey)
	local ag = t:CreateAnimationGroup()
	T.Try(ag, "SetLooping", "BOUNCE")
	local fade = ag:CreateAnimation("Alpha")
	fade:SetDuration(1.3)
	T.Try(fade, "SetFromAlpha", 0.45)
	T.Try(fade, "SetToAlpha", 0.95)
	T.Try(fade, "SetSmoothing", "IN_OUT")
	t.breath = ag
	return t
end
local function paintLight(b, on)
	local t = b.light
	if on and not t then
		t = lightOf(b)
		b.light = t
	end
	if not t then return end
	setShown(t, on)
	T.Try(t.breath, "Stop")
	if not on then return end
	t:SetVertexColor(T.RGB("gold"))
	t:SetAlpha(0.7)
	if not T.ReduceMotion() then T.Try(t.breath, "Play") end
end
-- the picture where the button was; it jumps up once, right after the click (4.2.1: golden, and a little larger)
local function givenAt(r)
	local g = r.given
	if g then return g end
	g = CreateFrame("Frame", nil, r)
	g:SetSize(LINE.gift, LINE.gift)
	T.Try(g, "EnableMouse", false)
	g.icon = T.Icon(g, "gift", 16, "gold", "ARTWORK")
	g.icon:SetPoint("CENTER", g, "CENTER", -2, 1)
	g.tick = T.Icon(g, "check", 13, "good", "OVERLAY")
	g.tick:SetPoint("CENTER", g, "CENTER", 6, -5)
	local ag = g:CreateAnimationGroup()
	for i, s in ipairs({ { 0.5, 1.5, 0.14 }, { 1.5, 1, 0.22 } }) do
		local grow = ag:CreateAnimation("Scale")
		grow:SetOrder(i)
		grow:SetDuration(s[3])
		T.Try(grow, "SetScaleFrom", s[1], s[1])
		T.Try(grow, "SetScaleTo", s[2], s[2])
		T.Try(grow, "SetOrigin", "CENTER", 0, 0)
	end
	g.pop = ag
	r.given = g
	return g
end
local function paintGift(r, it)
	if it.give then
		local b = r.give
		if not b then
			b = T.RoundButton(r, "gift", LINE.gift, "raised")
			b:RegisterForClicks("LeftButtonUp")
			b.ring = T.Tex(b, "ring", "ARTWORK", -1)
			b.ring:SetSize(LINE.gift + 2, LINE.gift + 2)
			b.ring:SetPoint("CENTER", b, "CENTER")
			r.give = b
		end
		b:Offer(it.give, readActs(r))
		b.glyph:SetVertexColor(T.RGB(it.glow and "gold" or "white"))
		b.ring:SetVertexColor(T.RGB(it.glow and "gold" or "accent"))
		paintLight(b, it.glow == true)
	elseif r.give and r.give:IsShown() then
		paintLight(r.give, false)
		r.give:Offer(nil)
		r.give:Hide()
	end
	if it.given or r.given then setShown(givenAt(r), it.given == true) end
	-- (4.2.1) the gift in the gold of the look that is on now, and the light over the row once it is final
	if it.given then r.given.icon:SetVertexColor(T.RGB("gold")) end
	if it.final and not r.gold then r.gold = wash(r, "gold", 1) end
	if r.gold then
		r.gold:SetShown(it.final == true)
		r.gold:SetColor("gold", 0.16)
	end
	local at = it.given and popAt[it.key]
	if at then
		popAt[it.key] = nil
		if now() - at < 1 and not T.ReduceMotion() then T.Try(r.given.pop, "Play") end
	end
	if it.struck and not r.strike then
		r.strike = T.Line(r, "quiet", 1, "OVERLAY")
		r.strike:SetHeight(1.5)
		r.strike:SetPoint("RIGHT", r.right, "RIGHT", 1, 0)
	end
	if r.strike then setShown(r.strike, it.struck == true) end
end

local function paintButtons(r, it)
	paintGift(r, it)
	for _, b in ipairs(BUTTONS) do
		local offer = it[b[1]]
		if offer then
			buttonAt(r, b[2], offer):Offer(offer, readActs(r))
		elseif r[b[2]] and r[b[2]]:IsShown() then
			r[b[2]]:Offer(nil)
			r[b[2]]:Hide()
		end
	end
end

-- Mod.Paint(row, item): an item of Mod.Data on a row; T.Changed (or the T.List it stands in) has kept it in row.wuberShown.
-- all: whether more than the right-hand words changed, from who knows it already (paintInto); a T.List does not say
function Mod.Paint(r, it, all)
	if not r.flat and not r.surface then r.surface = T.Surface(r, "plain") end
	if all == nil then all = T.Changed(r.body, it, BODY) end
	if all then
		r.raidRow = it.raid
		say(r.name, it.title or "")
		tint(r.name, (it.does == "menu" and it.state == "lead" or it.state == "done") and "quiet" or "white")
		tint(r.what, it.tone or "quiet")
		local money = it.rightTone ~= "quiet"
		if r.money ~= money then
			r.money = money
			T.SetFont(r.right, money and "body" or "sub", money and "bold" or "regular")
		end
		tint(r.right, it.rightTone or "quiet")
		paintMark(r, it)
		paintBadges(r, it)
		paintButtons(r, it)
		local dim = it.dim and 0.5 or 1
		if r.dimNow ~= dim then
			r.dimNow = dim
			r:SetAlpha(dim)
		end
		Mod.Landing(r, not it.raid and it or nil)
		r.layout = (r.layout or 0) + 1
	end
	say(r.right, it.right or "")
	if r.wuberTipShown then T.RefreshTip(r) end
end

---------------------------------------------------------------------------
-- Where it stands
---------------------------------------------------------------------------

local function formsOf(words)
	local out = {}
	for f in (words or ""):gmatch("[^\n]+") do out[#out + 1] = f end
	return out
end

-- what the item asks for under its words: notes, then buttons -> { { part, width, height, note = } ... }
local function extrasOf(r, it, picked, less, rightW)
	local out, n = {}, 0
	if rightW then out[1], n = { part = r.right, w = rightW, h = LINE.small }, 1 end
	local function note(id, text, tone, icon)
		n = n + 1
		out[n] = { part = noteAt(r, id), note = { text = text, icon = icon }, h = LINE.note, tone = tone, id = id }
	end
	if it.heard and it.inline and picked > it.inline then note("heard", it.heard, "quiet") end
	for _, x in ipairs(it.notes or {}) do if not (less and less[x.id]) then note(x.id, x.text, x.tone, x.icon) end end
	for _, b in ipairs(BUTTONS) do
		if it[b[1]] and not (less and less[b[1]] and not it[b[1]].on) then
			local pill = r[b[2]]
			n = n + 1
			out[n] = { part = pill, w = needOf(r, pill, it[b[1]]), h = LINE.small }
		end
	end
	return out
end
local function widthOf(list, from, first)
	local w = 0
	for i = from, #list do
		local x = list[i]
		if x.note then x.w = putNote(x.part, x.note, first and i == from) end
		w = w + LINE.least + x.w
	end
	return w
end

-- the place a rider wants, where more than one is served: never left out, a summon to the wrong place costs a shard
local function placeOf(it)
	for _, x in ipairs(it.notes or {}) do if x.id == "station" then return x end end
	return nil
end

-- which of the words' forms, with what beside them: the longest that fits. A row over the game (44 high) first goes without the
-- invite, which Options offers as well, then tries every shorter form, then leaves out what its tooltip says too, before it grows
local SPARE = { "rides" }
local function choose(r, it, room, tight, rightW)
	local forms, widths = formsOf(it.words), {}
	local function wide(i)
		widths[i] = widths[i] or T.FitWidth(r.what, forms[i])
		return widths[i]
	end
	local function whole(less, last)
		for i = 1, last or #forms do
			local list = extrasOf(r, it, i, less, rightW)
			if wide(i) + widthOf(list, 1, false) <= room then return forms[i], list, #list end
		end
	end
	local best = #forms
	for i = 1, #forms do if wide(i) <= room then best = i break end end
	local text, list, beside
	-- (with the invite there is seldom room beside the words: seen at once, before the notes are measured)
	if tight or not it.invite or wide(best) + LINE.least + needOf(r, r.getapp, it.invite) <= room then text, list, beside = whole(nil, best) end
	if text then return text, list, beside end
	local less = nil
	if tight then
		less = { invite = true }
		text, list, beside = whole(less)
		if text then return text, list, beside, less end
		for _, id in ipairs(SPARE) do
			less[id] = true
			text, list, beside = whole(less)
			if text then return text, list, beside, less end
		end
		-- (it grows for its words alone, or for the place: then for nothing that is said elsewhere)
		if wide(best) <= room and not placeOf(it) then less = nil end
	end
	list, beside = extrasOf(r, it, best, less, rightW), 0
	-- the notes beside the words and the buttons under them, or everything under them
	local notes, w = 0, wide(best)
	for i, x in ipairs(list) do if x.note or x.part == r.right then notes = i end end
	for i = 1, notes do
		if list[i].note then list[i].w = putNote(list[i].part, list[i].note, false) end
		w = w + LINE.least + list[i].w
	end
	if w <= room then beside = notes end
	return forms[best], list, beside, less
end

local function isButton(r, e) return not e.note and e.part ~= r.right end
-- where the buttons from..to of a line start, so that the last one ends where Options does
local function buttonsFrom(r, list, from, to, width)
	local x = width - LINE.gap + LINE.least
	for i = from, to do x = x - LINE.least - list[i].w end
	return x
end

-- (T.List and a column ask this) row:Fit(width) -> its height. r.base: 52, or what the list that draws it gave it
local function fitRow(r, width)
	local it, m = r.wuberShown, r.laid
	if not it then return r.base end
	local clock = (it.right or ""):gsub("%d", "0") -- (a clock that ticks moves nothing)
	if m.width == width and m.base == r.base and m.layout == r.layout and m.clock == clock and m.height then return m.height end
	m.width, m.base, m.layout, m.clock = width, r.base, r.layout, clock
	local x0, base = LINE.x, r.base
	-- (a friend's row is never taller for its button, nor for the rides without it: it moves no rider under the mouse)
	local tight = base < LINE.tight or it.does == "menu" and it.state == "lead"
	local gift = (it.give or it.given) and LINE.gift + LINE.giftGap or 0
	local rightW = it.right and math.ceil(T.FitWidth(r.right, clock)) or 0
	-- the name and, at the end of its line, the time or what is owed; a long name sends that to the line under it
	local aside, room, up, text, list, beside, less
	local function try(with)
		aside = optW() + with -- (Options, and the gift left of it)
		room = width - x0 - LINE.pad - aside - LINE.gap
		up = rightW == 0 or T.FitWidth(r.name, it.title) + LINE.gap + rightW <= room
		text, list, beside, less = choose(r, it, room, tight, not up and rightW + 2 or nil)
		return beside == #list
	end
	-- (in the small console the gift makes room for the place, if that is enough for it: Options has the gift too)
	local kept = try(gift) or gift == 0 or not tight or not placeOf(it)
	if not kept and not try(0) then
		kept = true
		try(gift)
	end
	if r.give then setShown(r.give, kept and it.give ~= nil) end
	if r.given then setShown(r.given, kept and it.given == true) end
	local nameH = T.FitPart(r.name, up and rightW > 0 and room - rightW - LINE.gap or room)
	local beforeOptions = room -- (the name's own line ends there, also when the line under it goes on to the row's end)
	local lift, after = 0, 0 -- after: the words stand behind the name, this far in
	-- (long words: Options goes up beside the name, and the button has the line to the row's end. 4.2.1: "Clicker" gets its room in the same way, and a row
	-- that has both, "Add rider" and "Clicker", keeps them side by side)
	if (it.add or it.clicker) and beside < #list then
		local whole = width - x0 - LINE.pad
		local text2, list2, beside2, less2 = choose(r, it, whole, true, not up and rightW + 2 or nil)
		local nameW = math.ceil(T.FitWidth(r.name, it.title)) + LINE.least
		local forms = formsOf(it.words)
		local last, pills, pillsW = forms[#forms], {}, -LINE.least
		for _, b in ipairs({ it.add and r.addBtn or r.clickBtn, it.add and it.clicker and r.clickBtn or nil }) do
			pills[#pills + 1] = { part = b, w = math.ceil(b:flowNeed()), h = LINE.small }
			pillsW = pillsW + LINE.least + pills[#pills].w
		end
		if beside2 == #list2 then
			text, list, beside, less, room, lift = text2, list2, beside2, less2, whole, LINE.small / 2
		elseif it.add and tight and (base < LINE.tight or it.clicker) and not placeOf(it) and nameW <= room and pillsW <= whole then
			local fits = nameW + T.FitWidth(r.what, last) <= room
			text, beside, lift, after = fits and last or "", #pills, LINE.small / 2, nameW -- (no room at all: the tooltip says it)
			list = pills
			less = { invite = true, rides = true, whispered = true, pass = true, words = not fits and last or nil }
		end
	elseif it.invite and not tight and beside < #list then -- (the invite saves its own line the same way, where everything the row says fits)
		local whole, w = width - x0 - LINE.pad, T.FitWidth(r.what, text)
		for _, e in ipairs(list) do w = w + LINE.least + (e.w or whole) end
		if w <= whole then beside, room, lift = #list, whole, LINE.small / 2 end
	elseif aside > optW() and #list == 0 and T.FitWidth(r.what, text) > room then -- (the gift took the room of a word too long to be parted: the same way)
		local whole, longest = width - x0 - LINE.pad, 0
		for word in text:gmatch("%S+") do longest = math.max(longest, T.FitWidth(r.what, word)) end
		if longest > room and T.FitWidth(r.what, text) <= whole then room, lift = whole, LINE.small / 2 end
	end
	-- (on the page the buttons stand at the row's right edge, under Options, so that those of a list make one column)
	local page = base >= LINE.tight
	-- (4.2.1) column: with "Clicker" on it a row in the small console does the same: right beside the words the button would lie against the gift
	local column = page or it.clicker ~= nil
	if column then
		for i = 1, beside do if isButton(r, list[i]) then lift = LINE.small / 2 end end
		if page and lift > 0 and not tight then base = math.max(base, LINE.withTwo) end -- (two buttons over each other keep clear of the card's edge)
	end
	r.less = less
	say(r.what, text)
	local whatH = T.FitPart(r.what, beside > 0 and math.min(room, math.ceil(T.FitWidth(r.what, text))) or room)
	-- a small row with a button beside its words is a little higher, so that the button keeps clear of the row's middle and of its
	-- edge. Not a friend's: the click on its button would move the riders under the mouse
	if base < LINE.withButton and not (it.state == "lead" and it.does == "menu") then
		for i = 1, beside do if isButton(r, list[i]) then base = LINE.withButton end end
	end
	local block = after > 0 and nameH + 2 + LINE.note or nameH + 2 + whatH
	local mid = math.max(base, block + (whatH > LINE.oneLine and base >= LINE.tight and 2 * LINE.edge or 8)) / 2 -- (on the page, words of two lines keep the air of a row with one)
	local top = math.floor(mid - block / 2)
	local low = top + nameH + 2 + whatH / 2 -- the middle of the second line
	-- (a small row: the words come down the little that their button needs to keep clear of the row's middle, so both stand on one line)
	local down = 0
	if not page and after == 0 and whatH <= LINE.oneLine then
		for i = 1, beside do if isButton(r, list[i]) then down = math.max(0, mid + 1 + LINE.small / 2 - low) end end
		low = low + down
	end
	T.PlaceOnce(r.disc, "CENTER", r, "TOPLEFT", LINE.pad + LINE.disc / 2, -mid)
	local spread = lift > 0 and mid >= LINE.tight / 2 and 2 or 0 -- (Options over the button: some air between the two where the row has it)
	T.PlaceOnce(r.more, "RIGHT", r, "TOPRIGHT", -LINE.gap, lift + spread - mid)
	if r.give then T.PlaceOnce(r.give, "RIGHT", r.more, "LEFT", -LINE.giftGap, 0) end
	if r.given then T.PlaceOnce(r.given, "RIGHT", r.more, "LEFT", -LINE.giftGap, 0) end
	T.PlaceOnce(r.name, "TOPLEFT", r, "TOPLEFT", x0, -top)
	T.PlaceOnce(r.what, "TOPLEFT", r, "TOPLEFT", x0 + after, -(after > 0 and top + (nameH - whatH) / 2 or top + nameH + 2 + down))
	r.right:SetWidth(math.max(1, rightW + 2))
	if it.struck and r.strike then r.strike:SetWidth(math.max(1, T.TextWidth(r.right, clock) + 2)) end
	r.right:SetJustifyH(up and "RIGHT" or "LEFT")
	if up then T.PlaceOnce(r.right, "RIGHT", r, "TOPLEFT", x0 + beforeOptions, -(top + nameH / 2)) end
	-- the notes and buttons: beside the words, the rest in lines under everything, where the whole width is theirs
	for _, field in pairs(NOTE_FIELD) do if r[field] then r[field].keep = nil end end
	for _, b in ipairs(BUTTONS) do if r[b[2]] then r[b[2]].keep = nil end end
	local x, y, bottom = after > 0 and x0 - LINE.least or x0 + math.ceil(T.FitWidth(r.what, text)), nil, mid * 2
	for i = 1, beside do
		local e = list[i]
		x = x + (e.note and not e.note.icon and 1 or LINE.least)
		if column and isButton(r, e) then x = math.max(x, buttonsFrom(r, list, i, beside, width)) end -- (4.2.1, column: also for a row with "Clicker")
		-- (a button keeps clear of the row's middle: a click there is the row's)
		T.PlaceOnce(e.part, "LEFT", r, "TOPLEFT", x, -(e.note and low or math.max(low, mid + 1 + spread + e.h / 2)))
		x = x + e.w
	end
	if #list > beside then
		y = math.max(top + block + LINE.air - 1, mid + LINE.options / 2 + 1)
		local i, fill = beside + 1, x0 - LINE.least + widthOf(list, beside + 1, true)
		while i <= #list do
			local at, high, last = x0, 0, i
			-- (more than one line: the notes have theirs, so that a click in the row's middle finds no button)
			local apart = fill > width - LINE.pad
			for k = i, #list do
				local e = list[k]
				if e.note then e.w = putNote(e.part, e.note, k == i) end
				if k > i and (at + LINE.least + math.min(e.w, width - x0 - LINE.pad) > width - LINE.pad or apart and not e.note and list[k - 1].note) then break end
				at, high, last = at + (k > i and LINE.least or 0) + e.w, math.max(high, e.h), k
			end
			at = x0
			for k = i, last do
				local e = list[k]
				if e.note then e.w = putNote(e.part, e.note, k == i) end
				if k > i and e.note and not e.note.icon then at = at - LINE.least + 1 end -- (its dot is the space)
				if column and isButton(r, e) then at = math.max(at, buttonsFrom(r, list, k, last, width)) end -- (4.2.1, column: as above)
				T.PlaceOnce(e.part, "LEFT", r, "TOPLEFT", at, -(y + high / 2))
				at = at + e.w + LINE.least
			end
			y, i = y + high + LINE.least, last + 1
		end
		bottom = math.max(bottom, y - LINE.least + LINE.air)
	end
	for _, e in ipairs(list) do
		if e.note then
			e.part.keep = true
			tint(e.part.label, e.tone or "quiet")
			if e.part.icon then e.part.icon:SetVertexColor(T.RGB(e.tone or "quiet")) end
		else
			e.part.keep = true
			local w = math.min(e.w, width - x0 - LINE.pad)
			if e.part ~= r.right and math.abs((N(e.part:GetWidth()) or 0) - w) > 0.01 then e.part:SetWidth(w) end
		end
	end
	for _, field in pairs(NOTE_FIELD) do if r[field] then setShown(r[field], r[field].keep == true) end end
	for _, b in ipairs(BUTTONS) do if r[b[2]] then setShown(r[b[2]], r[b[2]].keep == true) end end
	m.height = math.ceil(bottom)
	r:SetSize(width, m.height)
	return m.height
end

-- [end]

---------------------------------------------------------------------------
-- The row, its clicks and its tooltips: what the drawing above asks the rest of the addon
---------------------------------------------------------------------------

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
		local it = r.wuberShown
		history = it and type(DR.RecentRides) == "function" and call(DR.RecentRides, S(it.name)) or nil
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

-- The rider lands: the rift tears open over their initial once, with the portal key turning for a moment (Full only, never in a
-- fight). landedAt: rider key -> when DRIVE_STATE said they landed from a summon.
local ARC_FROM = { summoning = true, waiting = true, joined = true }
local landedAt = {}
W.Listen("DRIVE_STATE", function(c, was)
	if type(c) == "table" and c.state == "arrived" and ARC_FROM[was] and not c.walked and S(c.key) then
		landedAt[c.key] = now()
	end
end)
function D.RowArcane(r, c)
	local FXm = W.FX
	if not (FXm and type(FXm.Flipbook) == "function" and type(FXm.Mode) == "function") then return end
	local key = type(c) == "table" and S(c.key) or nil
	if r.arcKey and (r.arcKeyFor ~= key or now() > (r.arcKeyUntil or 0)) then r.arcKey:Hide() end
	local at = key and landedAt[key]
	if not at then return end
	landedAt[key] = nil
	if now() - at > 4 or FXm.Mode() ~= "full" or StateMod.inCombat() then return end
	-- every accent goes in a box that clips to the row (it grows with the row), so none hangs over the row's edge
	if not r.arcClip and type(FXm.Clip) == "function" then
		r.arcClip = FXm.Clip(r)
		r.arcClip:SetAllPoints(r)
	end
	local host = r.arcClip or r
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
		W.After(2.6, function() if now() >= (r.arcKeyUntil or 0) then r.arcKey:Hide() end end)
	end
end
function Mod.RidesTip(r) return D.HookAgainTip(r) end
function Mod.Landing(r, c) return D.RowArcane(r, c) end

local function rowTip(r)
	local c = recordOf(r)
	local text = r.raidRow and D.RaidTip(c) or D.RowTip(c)
	if not r.less then return text end
	-- what the small row over the game had no room for
	local more = { r.less.words }
	for _, x in ipairs(r.wuberShown.notes or {}) do if r.less[x.id] then more[#more + 1] = x.text end end
	return #more > 0 and table.concat(more, " · ") .. "\n" .. text or text
end

-- whether another rider came into the row since the mouse went down on the one with this key: then nothing is done, for nobody
local function otherNow(r, key)
	local it = r.wuberShown
	return key ~= nil and not (it and it.key == key)
end

-- the long press (0.4 s held: the menu). Its script runs only while the button is down
local function holdStop(r)
	r.downAt = nil
	r:SetScript("OnUpdate", nil)
end
local function holdTick(r)
	if not r.downAt then return holdStop(r) end
	if now() - r.downAt < 0.4 then return end
	holdStop(r)
	if otherNow(r, r.downOn) then return end
	r.held = true
	local c = recordOf(r)
	if c then D.OpenMenu(c) end
end

local function rowClicked(r, button)
	local it, from = r.wuberShown, r.downOn
	r.downOn = nil
	if r.held then
		r.held = nil
		return
	end
	if otherNow(r, from) or unread(r) then return end
	local c = recordOf(r)
	if not c then return D.Refresh(true) end
	button = button or "LeftButton"
	if r.raidRow then return D.RaidRowClick(c, button, it and it.does) end
	return D.RowClick(c, button, r, it and it.does)
end

local function cleanRow(r)
	if r.wuberTipShown then T.TipHide(r) end
	holdStop(r)
	r.held, r.downOn, r.c, r.wuberOver, r.wuberPressed = nil, nil, nil, nil, nil
	for _, b in ipairs(BUTTONS) do
		if r[b[2]] then
			r[b[2]]:Offer(nil)
			r[b[2]]:Hide()
		end
	end
	paintGift(r, {})
	T.Forget(r.body)
	paintOver(r)
end

-- Mod.NewRow(parent) -> a row for Mod.Paint: T.List(parent, { build = Rows.NewRow, paint = Rows.Paint, fields = Rows.FIELDS })
function Mod.NewRow(parent)
	local r = CreateFrame("Button", nil, parent)
	r.base, r.body, r.laid = ROW_H, {}, {}
	r:SetSize(tonumber(parent:GetWidth()) or 1, ROW_H)
	r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	r.disc = T.Circle(r, LINE.disc, "accent", "ARTWORK")
	r.ring = T.Tex(r, "ring", "ARTWORK", 1)
	r.ring:SetSize(LINE.disc + 2, LINE.disc + 2)
	r.ring:SetPoint("CENTER", r.disc, "CENTER")
	r.initial = T.Text(r, "body", "white", "CENTER", "bold")
	r.initial:SetPoint("CENTER", r.disc, "CENTER", 0, 0)
	r.app = T.Tex(r, "portal", "OVERLAY", 2)
	r.app:SetSize(15, 15)
	r.app:SetPoint("CENTER", r.disc, "BOTTOMRIGHT", -2, 3)
	r.name = T.Text(r, "body", "white", "LEFT", "bold")
	r.what = T.Text(r, "sub", "quiet", "LEFT", "regular")
	r.right = T.Text(r, "sub", "quiet", "RIGHT", "regular")
	for fs, colour in pairs({ [r.initial] = "white", [r.name] = "white", [r.what] = "quiet", [r.right] = "quiet" }) do
		fs.rowTint, fs.rowMark = colour, FlowMod.mark -- (as made)
	end
	r.more = T.Pill(r, W.L["Options"], "dark", optW(), LINE.options)
	T.SetFont(r.more.label, "caption", "medium")
	r.more:RegisterForClicks("LeftButtonUp")
	r.more:HookScript("OnMouseDown", function(self) self.downOn = r.wuberShown and r.wuberShown.key end) -- (added to the pill's own press)
	safeScript(r.more, "OnClick", function(self)
		local from = self.downOn
		self.downOn = nil
		if otherNow(r, from) or unread(r) then return end
		local c = recordOf(r)
		if c then D.OpenMenu(c) end
	end)
	T.Tip(r.more, W.L["Options"], function() return W.Lf("Everything you can do for %s.", r.wuberShown and r.wuberShown.title or "?") end)
	safeScript(r, "OnEnter", function(self) self.wuberOver = true paintOver(self) end)
	safeScript(r, "OnLeave", function(self)
		self.wuberOver = nil
		paintOver(self)
		holdStop(self)
	end)
	safeScript(r, "OnMouseDown", function(self, button)
		self.held, self.downOn = nil, self.wuberShown and self.wuberShown.key
		if button == "LeftButton" or button == nil then
			self.downAt = now()
			safeScript(self, "OnUpdate", holdTick)
		end
	end)
	safeScript(r, "OnMouseUp", holdStop)
	safeScript(r, "OnHide", function(self)
		self.wuberOver = nil
		holdStop(self)
	end)
	safeScript(r, "OnClick", rowClicked)
	T.Press(r, { paint = paintOver })
	T.Tip(r, function(self)
		local it = self.wuberShown
		return it and it.name and W.ShowName(it.name, "rider", "as") or W.L["Rider"]
	end, rowTip)
	T.OnTheme(r.laid, function()
		if not (r.wuberShown and r.wuberShown.key) then return end
		Mod.Paint(r, r.wuberShown)
		if r.laid.width then fitRow(r, r.laid.width) end
	end)
	r.Fit, r.Clean, r.holdTick = fitRow, cleanRow, holdTick
	r:Hide()
	return r
end

---------------------------------------------------------------------------
-- The same rows for the pages that draw their riders one by one (Draw, Raid, Mini)
---------------------------------------------------------------------------

-- the row knows its size from who sets it (these pages do, by number), so a refresh never has to ask for it
local function sized(r)
	local high, wide, both = r.SetHeight, r.SetWidth, r.SetSize
	function r.SetHeight(self, h)
		self.high = h
		return high(self, h)
	end
	function r.SetWidth(self, w)
		self.wide = w
		return wide(self, w)
	end
	function r.SetSize(self, w, h)
		self.wide, self.high = w, h
		return both(self, w, h)
	end
end

function D.Row(parent, w)
	local r = Mod.NewRow(parent)
	sized(r)
	r:SetSize(w, ROW_H)
	return r
end

-- lays a painted row out again, at its own width or another
function D.LayRow(r, w) return fitRow(r, N(w) or N(r.wide) or 300) end

-- a row that stands in its list's own card has no card of its own; D.FlatRow(r, false): its own card again
function D.FlatRow(r, flat)
	flat = flat ~= false
	if (r.flat == true) == flat then return end
	r.flat = flat or nil
	if r.surface then r.surface:SetShown(not flat) elseif not flat then r.surface = T.Surface(r, "plain") end -- (its card is made when it first needs one)
end

-- (a tooltip on this row follows a note or a stamp saved under it, also when nothing drawn changed)
local function followTip(r)
	if not r.wuberTipShown then
		r.shownTip = nil
		return
	end
	local ran, tip = pcall(rowTip, r)
	if ran and tip ~= r.shownTip then
		r.shownTip = tip
		T.RefreshTip(r)
	end
end

local BODY, RIGHT = Mod.BODY, { "right" }
local function paintInto(r, it)
	if r.who ~= it.key then
		if r.who ~= nil then r.newAt = now() end
		r.who = it.key
	end
	if not r:IsShown() then r:Show() end -- (first: every shape in a row is fitted again when it is shown, and a new row has few yet)
	local wide, high = N(r.wide) or 300, N(r.high) or ROW_H
	-- the height the list gave the row: its own less what it grew, unless the list has set it again since
	if not (r.laid.height and math.abs(high - r.laid.height) < 0.5) then r.base = high end
	local all, clock = T.Changed(r, it, BODY), T.Changed(r, it, RIGHT)
	if all or clock then Mod.Paint(r, it, all) end
	r.paintH = fitRow(r, wide)
	if math.abs((N(r.high) or 0) - r.paintH) > 0.01 then r:SetHeight(r.paintH) end
	followTip(r)
end

function D.PaintRow(r, c, t)
	r.c, r.data = c, r.data or {}
	paintInto(r, Mod.Data({ view = "row", c = c, at = t }, r.data))
end

function D.PaintRaidRow(r, row, t)
	r.c, r.data = row, r.data or {}
	paintInto(r, Mod.Data({ view = "raid", row = row, at = t }, r.data))
end

-- for other modules (REFACTOR-MAP section 2)
Mod.textW = textW
