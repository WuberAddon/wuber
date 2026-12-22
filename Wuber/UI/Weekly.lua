-- Module: UI.Weekly
-- Purpose: the weekly recap card (2.6.0): once a week, on the first login after Monday 00:00 (local time), a pop-up (its
--   title, [See my week], [Not now]; the What's new card's two steps) that opens to the week before: for riders the rides taken, time saved, top driver and medals earned; for drivers the summons done, riders
--   served and title progress. Never in combat, in an instance, on a ride, on a flight or while summoning. The Trips tab's
--   Show my week button opens the same card for this week so far. Settings, Riding, "Weekly recap" (on by default) turns
--   the pop-up off; the button still works.
-- API: Mod.Lines, Mod.Due, Mod.Show, Mod.Expand, Mod.Hide, Mod.Card, Mod.Shown, Mod.Block, Mod.Note, Mod.Button, Mod.Data, Mod.Acts, Mod.KEEP
--   Lines(week, rank) -> the card's lines (headings and rows; only what Wuber can back). Due() -> the time inside the week
--   whose card is due now, or nil (an empty week is marked seen quietly). Show(which[, demo[, expanded]]) shows the card:
--   "last" (the week before this one: the pop-up, unless expanded) or "this" (this week so far, opened at once: the
--   player asked); demo = { week, rank } gives the numbers instead (the layout sweep's scenes); true when it shows.
--   Expand(): [See my week] opens the pop-up to the lines and one button, [Got it]. [Not now], [Got it] and the x all count
--   as seen. Block() -> the first rule that holds the pop-up back.
--   Data(arg, out), Acts: what the card shows, what its clicks do.
--   Note() records this character's verified summon count for this week (the per-week bucket). Button(parent) -> the
--   Show my week button (UI.Rider.Trips places it).
-- Internals: rankFor, bucket, prune, buildCard, layout, place, close, try, schedule
-- Uses: UI.Kit
-- Later: Core.Wrapped (the week's numbers), UI.WhatsNew (PlaceBeside), Drive.Rank (DR.RankInfo), all through W.Mod / W.Drive at run time
-- Events: listens On PLAYER_REGEN_DISABLED, Listen RIDE, Listen MAYOPEN_CLOSED, login; fires (none)
-- Standalone: no
-- Test: tests/look260/weekly_recap_test.lua
-- From: new in Wuber 2.6.0
--
-- Saved: W.db.weekly = { seen = "2026-11-30" } (the Monday of the newest week whose pop-up the player closed, or that had
-- nothing to show) and, per character, W.Char().weeks = { ["2026-11-30"] = verified summons at the first login that week },
-- only for a character with a verified summon, at most Mod.KEEP (8) weeks, oldest dropped first. Nothing is sent.

local _, W = ...
local Mod = W.Module("UI.Weekly", { "UI.Kit" })
local KitMod = W.Mod("UI.Kit")
local call = KitMod.call
local duration = KitMod.duration
local rideActive = KitMod.rideActive
local safeScript = KitMod.safeScript
local T = W.Theme
local N, S = W.Num, W.Str

local K = { W = 300, PAD = 16, TOP = 56, FOOT = 70, LINK = 30, MINH = 120, FIRST = 4, RETRY = 10, SLOW = 30, TRIES = 60 }
Mod.KEEP = 8

local st = { pending = nil, popped = false, which = nil, tries = 0, waiting = false }
local card

local function now()
	if type(time) ~= "function" then return nil end
	local ok, t = pcall(time)
	return ok and N(t) or nil
end

local function core() return W.Mod("Core.Wrapped") end

---------------------------------------------------------------------------
-- The per-week bucket: this character's verified summons at its first login of each week
---------------------------------------------------------------------------

local function bucket(make)
	local ch = type(W.Char) == "function" and W.Char() or nil
	if type(ch) ~= "table" then return nil end
	if type(ch.weeks) ~= "table" then
		if not make then return nil end
		ch.weeks = {}
	end
	return ch.weeks
end

-- keeps the newest Mod.KEEP weeks ("2026-11-30" keys sort by date)
local function prune(b)
	local keys = {}
	for k in pairs(b) do
		if type(k) == "string" and k:match("^%d%d%d%d%-%d%d%-%d%d$") and N(b[k]) then keys[#keys + 1] = k else b[k] = nil end
	end
	table.sort(keys)
	for i = 1, #keys - Mod.KEEP do b[keys[i]] = nil end
end

-- this character's verified summon count, or nil when it has none (a character that never drove keeps no bucket)
local function rankCount()
	local DR = W.Drive
	if type(DR) ~= "table" or type(DR.RankCount) ~= "function" then return nil end
	local n = N(call(DR.RankCount))
	if not n or n <= 0 then return nil end
	return n
end

function Mod.Note()
	local CW, t = core(), now()
	if type(CW) ~= "table" or not t then return nil end
	local key = CW.WeekKey(t)
	local n = rankCount()
	if not (key and n) then return nil end
	local b = bucket(true)
	if not b then return nil end
	if N(b[key]) == nil then b[key] = n end
	prune(b)
	return b[key]
end

-- the title progress: { label, n, nextAt, nextLabel, gained } (gained: verified summons in the week, when the bucket
-- knows both ends) or nil for a character that never drove
local function rankFor(which, weekKey)
	local DR = W.Drive
	local info = type(DR) == "table" and type(DR.RankInfo) == "function" and call(DR.RankInfo) or nil
	if type(info) ~= "table" or (N(info.n) or 0) <= 0 then return nil end
	local ranks = type(W.RANKS) == "table" and W.RANKS or {}
	local rung = N(info.rung) or 1
	local out = { label = ranks[rung] and ranks[rung].label or S(info.title), n = info.n, nextAt = N(info.nextAt),
		nextLabel = ranks[rung + 1] and ranks[rung + 1].label or nil }
	local b = bucket(false)
	local CW, t = core(), now()
	if b and type(CW) == "table" and t then
		local thisKey = CW.WeekKey(t)
		local startN = N(b[weekKey])
		if which == "this" and startN then
			out.gained = math.max(0, info.n - startN)
		elseif which == "last" and startN and thisKey and N(b[thisKey]) then
			out.gained = math.max(0, N(b[thisKey]) - startN)
		end
	end
	return out
end

---------------------------------------------------------------------------
-- The words
---------------------------------------------------------------------------

-- The card's lines from a week (Core.Wrapped.Week) and the title progress (rankFor): { { text, heading = true|nil } }.
function Mod.Lines(wk, rank)
	local out = {}
	if type(wk) ~= "table" then return out end
	local rides, medals = N(wk.rides) or 0, type(wk.medals) == "table" and wk.medals or {}
	if rides > 0 or #medals > 0 then
		out[#out + 1] = { text = W.L["As a rider"], heading = true }
		out[#out + 1] = { text = W.Lf("Rides taken: %s", rides) }
		local saved = N(wk.saved) or 0
		if saved >= 60 then
			out[#out + 1] = { text = wk.about and W.Lf("Time saved: about %s", duration(saved)) or W.Lf("Time saved: %s", duration(saved)) }
		end
		if S(wk.topDriver) then out[#out + 1] = { text = W.Lf("Top driver: %s", W.ShowName(wk.topDriver, "driver", "as")) } end
		if #medals > 0 then out[#out + 1] = { text = W.Lf("Medals earned: %s", table.concat(medals, ", ")) } end
	end
	local summons = N(wk.summons) or 0
	local gold = N(wk.gold) or 0
	local gained = type(rank) == "table" and N(rank.gained) or nil
	if summons > 0 or (gained and gained > 0) then
		out[#out + 1] = { text = W.L["As a driver"], heading = true }
		out[#out + 1] = { text = W.Lf("Summons done: %s", summons) }
		if summons > 0 then out[#out + 1] = { text = W.Lf("Riders served: %s", N(wk.riders) or 0) } end
		if gold > 0 then out[#out + 1] = { text = W.Lf("Gold earned: %s", W.Money(gold)) } end
		if gained and gained > 0 then out[#out + 1] = { text = W.Lf("Verified summons: %s", gained) } end
		if type(rank) == "table" and S(rank.label) then
			if N(rank.nextAt) and S(rank.nextLabel) then
				out[#out + 1] = { text = W.Lf("Title: %s (%s of %s verified summons for %s)", rank.label, rank.n, rank.nextAt, rank.nextLabel) }
			else
				out[#out + 1] = { text = W.Lf("Title: %s (the top title)", rank.label) }
			end
		end
	end
	if #out == 0 then out[1] = { text = W.L["Nothing yet this week. Your rides, summons and medals show up here."] } end
	return out
end

local function weekFor(which)
	local CW, t = core(), now()
	if type(CW) ~= "table" or not t then return nil end
	local a = CW.WeekRange(t)
	if not a then return nil end
	local at = which == "last" and (a - 3600) or t -- an hour before this Monday is last week, whatever the clocks did
	local wk = CW.Week(at)
	if not wk then return nil end
	return wk, rankFor(which, wk.key)
end

---------------------------------------------------------------------------
-- When
---------------------------------------------------------------------------

local function wdb()
	if type(W.db) ~= "table" then return nil end
	if type(W.db.weekly) ~= "table" then W.db.weekly = {} end
	return W.db.weekly
end

-- The pop-up's week (a time inside it) when it is due now: the setting on, last week not seen yet, something to show. A
-- week with nothing in it (a new player, a quiet week) is marked seen at once.
function Mod.Due()
	if type(W.db) ~= "table" or W.db.weeklyRecap == false or W.db.onlyWhenOpened == true then return nil end
	local CW, t = core(), now()
	if type(CW) ~= "table" or not t then return nil end
	local thisKey = CW.WeekKey(t)
	if not thisKey then return nil end
	local seen = type(W.db.weekly) == "table" and S(W.db.weekly.seen) or nil
	if seen and seen >= thisKey then return nil end
	local wk, rank = weekFor("last")
	if not wk then return nil end
	if wk.empty and not (rank and (N(rank.gained) or 0) > 0) then
		wdb().seen = thisKey
		return nil
	end
	return thisKey
end

-- the first rule that holds the pop-up back, or nil: the common rules (UI.MayOpen: combat, a cinematic, the first
-- seconds after login, the map, another card up) and this card's own (an instance, a ride, a flight, summoning)
function Mod.Block()
	local UI = W.UI
	local okGate, gate = UI.MayOpen("weekly")
	if not okGate then return gate or "other" end
	if type(W.InInstance) == "function" and W.InInstance() then return "instance" end
	if rideActive() then return "ride" end
	if type(W.OnTaxi) == "function" and W.OnTaxi() == true then return "flight" end
	if type(UI.ToastShowing) == "function" and UI.ToastShowing() == true then return "toast" end
	local DR = W.Drive
	if type(DR) == "table" and type(DR.Busy) == "function" and DR.Busy() == true then return "summoning" end
	return nil
end

-- [data]
-- "30 Nov - 6 Dec" as the shown language writes its days; nil for a week without its bounds (the demo weeks)
local function dayText(at)
	local ok, text = pcall(date, "%d %b", at)
	return W.Locale.ShortDate(at) or (ok and type(text) == "string" and (text:gsub("^0", ""))) or nil
end
local function rangeOf(wk)
	if not (N(wk.from) and N(wk.to)) then return nil end
	local a, b = dayText(wk.from), dayText(wk.to - 3600) -- (an hour before the next Monday is Sunday, whatever the clocks did)
	return a and b and (a .. " - " .. b) or nil
end

-- the id of a medal the week names (Core.Wrapped.Week gives names)
local function medalId(name)
	for _, m in ipairs(type(W.MILESTONES) == "table" and W.MILESTONES or {}) do if m.name == name then return m.id end end
	for i = 1, #(type(W.TIERS) == "table" and W.TIERS or {}) do
		local info = W.MilestoneInfo("tier" .. i)
		if type(info) == "table" and info.name == name then return "tier" .. i end
	end
	return nil
end

-- "Rides taken: 14" -> what stands large and the words under it (UI.Rider.Wrapped splits its own the same way)
local function split(key, value)
	local v, label = W.Mod("UI.Rider.Wrapped").Split(W.Lf(key, value), value)
	return v, label
end

-- Mod.Data({ which = "last" | "this", opened =, demo = { week, rank } }, out): the card, nil when there is no week to show:
--   which, opened, title, range ("9 Nov - 15 Nov"), lines (Mod.Lines, the same words as ever), empty (its one sentence, or nil),
--   hero = { value, label, icon }: the week's largest number, groups = { { id, title, tiles = { { id, value, label } }, rank = { line,
--   share } | nil } }, medals = { { id, name } }, medalsTitle
function Mod.Data(arg, out)
	out = out or {}
	local which = arg.which == "last" and "last" or "this"
	local wk, rank
	if type(arg.demo) == "table" then wk, rank = arg.demo.week, arg.demo.rank else wk, rank = weekFor(which) end
	if type(wk) ~= "table" then return nil end
	out.which, out.opened = which, which == "this" or arg.opened == true
	out.title = which == "last" and W.L["Your week on Wuber"] or W.L["This week so far"]
	out.range = rangeOf(wk)
	out.lines = Mod.Lines(wk, rank)
	local rides, summons, saved, gold = N(wk.rides) or 0, N(wk.summons) or 0, N(wk.saved) or 0, N(wk.gold) or 0
	local medals = type(wk.medals) == "table" and wk.medals or {}
	local gained = type(rank) == "table" and N(rank.gained) or 0
	out.groups, out.medals, out.hero, out.empty, out.medalsTitle = {}, {}, nil, nil, nil
	local drove, rode = summons > 0 or gained > 0, rides > 0 or #medals > 0
	if not (drove or rode) then
		out.empty = out.lines[1].text
		return out
	end
	local tiles
	local function group(id, title)
		tiles = {}
		out.groups[#out.groups + 1] = { id = id, title = title, tiles = tiles }
	end
	local function tile(id, value, label) if label then tiles[#tiles + 1] = { id = id, value = value, label = label } end end
	-- the largest number of the week stands over all, and once: not among the tiles again
	local lead = (summons >= rides and summons > 0) and "summons" or rides > 0 and "rides" or gained > 0 and "gained" or "medals"
	if rode then
		group("rider", W.L["As a rider"])
		if lead ~= "rides" and rides > 0 then tile("rides", split("Rides taken: %s", rides)) end
		if saved >= 60 then tile("saved", wk.about and W.Lf("about %s", duration(saved)) or duration(saved), W.L["Time saved"]) end
		if S(wk.topDriver) then tile("driver", split("Top driver: %s", W.ShowName(wk.topDriver, "driver", "as"))) end
		for i, name in ipairs(medals) do out.medals[i] = { id = medalId(name) or "", name = name } end
		if #medals > 0 then out.medalsTitle = select(2, split("Medals earned: %s", #medals)) end
	end
	if drove then
		group("driver", W.L["As a driver"])
		if lead ~= "summons" and summons > 0 then tile("summons", split("Summons done: %s", summons)) end
		if summons > 0 then tile("riders", split("Riders served: %s", N(wk.riders) or 0)) end
		if gold > 0 then tile("gold", split("Gold earned: %s", W.Money(gold))) end
		if gained > 0 and lead ~= "gained" then tile("gained", split("Verified summons: %s", gained)) end
		if type(rank) == "table" and S(rank.label) then
			local last = out.lines[#out.lines].text -- (the title's line is always the last)
			local share = 1
			if N(rank.nextAt) and rank.nextAt > 0 and S(rank.nextLabel) then share = math.min(1, (N(rank.n) or 0) / rank.nextAt) end
			out.groups[#out.groups].rank = { line = last, share = share }
		end
	end
	local value, label
	if lead == "summons" then value, label = split("Summons done: %s", summons)
	elseif lead == "rides" then value, label = split("Rides taken: %s", rides)
	elseif lead == "gained" then value, label = split("Verified summons: %s", gained)
	else value, label = split("Medals earned: %s", #medals) end
	out.hero = { value = value, label = label, icon = (lead == "summons" or lead == "gained") and "summon" or lead == "rides" and "ride" or "trophy" }
	return out
end

-- [acts]
Mod.Acts = {
	-- the Show my week row: this week so far
	week = function() return Mod.Show("this") end,
	-- the player closed the pop-up of this week (its key), whichever view was open: not again before the next one
	seen = function(key)
		local d = wdb()
		if not d then return false end
		d.seen = key
		return true
	end,
}
-- [end]

---------------------------------------------------------------------------
-- The card (the What's new card's look: a sheet with a title, the lines and one button)
---------------------------------------------------------------------------

local function layout(c)
	local texth = c.expanded and (tonumber(c.text.paraH) or N(c.text:GetHeight()) or 0) or 0
	local foot = c.expanded and K.FOOT or (K.FOOT + K.LINK) -- the pop-up has the link "Not now" under its button
	local h = math.max(K.MINH, K.TOP + (c.titleExtra or 0) + texth + (c.expanded and 8 or 0) + foot)
	c:SetSize(K.W, h)
	c.sheet:SetSize(K.W, h)
	c.sheet:ClearAllPoints()
	c.sheet:SetPoint("TOPLEFT", c, "TOPLEFT", 0, 0)
	c.text:ClearAllPoints()
	c.text:SetPoint("TOPLEFT", c.sheet.body, "TOPLEFT", K.PAD, 0)
	return K.W, h
end

-- top centre, else beside a window of Wuber's (the What's new card's rule); false when there is no room
local function place(c)
	local w, h = layout(c)
	local WN = W.Mod("UI.WhatsNew")
	if type(WN) == "table" and type(WN.PlaceBeside) == "function" and WN.PlaceBeside(c, w, h) then return true end
	-- no free room beside Wuber's windows (a small screen, the window open in the middle): the pop-up waits for room, but the
	-- card the player asked for (Show my week) shows anyway, at the top centre, above the window
	if c.which ~= "this" and type(WN) == "table" and type(WN.PlaceBeside) == "function" then return false end
	c:ClearAllPoints()
	c:SetPoint("TOP", UIParent, "TOP", 0, -120)
	return true
end

local function hideNow()
	if not card then return end
	card.sheet:Close(true)
	card:Hide()
end

-- the player's own close: the pop-up's week counts as seen once the pop-up has shown, whichever view is open
local function close()
	if st.pending and st.popped then
		local d = wdb()
		if d then d.seen = st.pending end
		st.pending = nil
		st.popped = false
	end
	if card then
		if card:IsShown() then card.sheet:Close() else hideNow() end
	end
end

local function buildCard()
	if card then return card end
	local c = CreateFrame("Frame", "WuberWeeklyCard", UIParent)
	c:SetFrameStrata("FULLSCREEN_DIALOG")
	c:SetSize(K.W, K.MINH)
	c:SetClampedToScreen(true)
	local sc = T.SheetCard(c, K.W, K.MINH, "")
	sc:SetPoint("TOPLEFT", c, "TOPLEFT", 0, 0)
	c.sheet = sc
	c.title, c.close = sc.title, sc.close
	c.text = T.Para(sc.body, "sub", "white", K.W - 2 * K.PAD)
	-- the pop-up is a title and two buttons: [See my week] opens the lines, [Not now] closes it as seen; opened, the one button is
	-- [Got it]. c.got is the main button in both.
	c.got = sc:MainButton(W.L["See my week"], function() Mod.Expand() end, W.L["Show your rides, summons and medals of last week."])
	c.notNow = sc:Link(W.L["Not now"], close, W.L["Hide this card until next week."])
	c.linkSlot = sc.card.linkBtn
	T.Press(c.close)
	safeScript(c.close, "OnClick", close)
	T.Tip(c.close, W.L["Close"], W.L["Hide this card."])
	sc:HookScript("OnHide", function() c:Hide() end)
	c:HookScript("OnHide", function()
		if not (W.InCombat and W.InCombat()) and W.UI and W.UI.SyncSecure then W.Safe("secure", W.UI.SyncSecure) end
	end)
	c:Hide()
	card = c
	return c
end
function Mod.Card() return card or buildCard() end

-- the title on one line when it fits, else on two (a long language: never cut); the body starts that much lower
local function fitTitle(c, t)
	c.sheet:SetTitle(t)
	local room = K.W - 16 - 56 -- the sheet's title: 16 from the left, 56 clear of the close button
	local wide = (N(T.TextWidth(c.title, t)) or 0) > room - 1
	pcall(c.title.SetWordWrap, c.title, wide)
	pcall(c.title.SetMaxLines, c.title, wide and 2 or 1)
	if wide and not c.titleLine then c.titleLine = math.ceil(N(c.title:GetStringHeight()) or 0) end
	c.titleExtra = wide and ((c.titleLine and c.titleLine > 0 and c.titleLine or 20) + 2) or 0
	c.sheet.card.topPad = 56 + c.titleExtra
	if c.sheet.card.layFoot then c.sheet.card.layFoot() end
end

-- the card as the pop-up (title, [See my week], [Not now]) or opened (the lines, [Got it])
local function setMode(c, expanded)
	c.expanded = expanded and true or false
	if c.expanded then
		c.text:Show()
		c.got:SetLabel(W.L["Got it"])
		safeScript(c.got, "OnClick", close)
		T.Tip(c.got, W.L["Got it"], W.L["Hide this card."])
		if c.linkSlot then c.linkSlot:Hide() end
		c.sheet.card.linkBtn = nil
	else
		c.text:Hide()
		c.got:SetLabel(W.L["See my week"])
		safeScript(c.got, "OnClick", function() Mod.Expand() end)
		T.Tip(c.got, W.L["See my week"], W.L["Show your rides, summons and medals of last week."])
		c.sheet.card.linkBtn = c.linkSlot
		if c.linkSlot then c.linkSlot:Show() end
	end
	if c.sheet.card.layFoot then c.sheet.card.layFoot() end
end
function Mod.Shown() return card ~= nil and card:IsShown() == true end

-- the lines as the card's words: each heading starts a block, its rows under it, a blank line between blocks
local function words(lines)
	local parts, block = {}, nil
	for _, l in ipairs(lines) do
		if l.heading then
			if block then parts[#parts + 1] = table.concat(block, "\n") end
			block = { l.text }
		else
			block = block or {}
			block[#block + 1] = l.text
		end
	end
	if block then parts[#parts + 1] = table.concat(block, "\n") end
	return table.concat(parts, "\n\n")
end

-- Show("last" | "this"): the card for the week before this one, or for this week so far (no rules checked: the button
-- and the tests use it); true when it shows
function Mod.Show(which, demo, expanded)
	which = which == "last" and "last" or "this"
	local wk, rank
	if type(demo) == "table" then wk, rank = demo.week, demo.rank else wk, rank = weekFor(which) end
	if not wk then return false end
	local c = buildCard()
	st.which = which
	c.which = which
	fitTitle(c, which == "last" and W.L["Your week on Wuber"] or W.L["This week so far"])
	c.lines = Mod.Lines(wk, rank)
	c.words = words(c.lines)
	c.text:SetPara(c.words)
	setMode(c, which == "this" or expanded == true)
	if not place(c) then
		hideNow()
		return false
	end
	if which == "last" and st.pending then st.popped = true end
	if not c:IsShown() then
		c.sheet:Open()
		c:Show()
	end
	return true
end

-- [See my week]: the same card, now with the lines and one button, [Got it]
function Mod.Expand()
	if not (card and card:IsShown()) or card.expanded then return false end
	setMode(card, true)
	place(card)
	return true
end

function Mod.Hide() hideNow() end

local schedule
local function try()
	st.waiting = false
	if not st.pending or (W.db and (W.db.weeklyRecap == false or W.db.onlyWhenOpened == true)) then return end
	if card and card:IsShown() then
		if not st.popped then schedule(K.RETRY) end
		return
	end
	if Mod.Block() then
		st.tries = st.tries + 1
		schedule(st.tries < K.TRIES and K.RETRY or K.SLOW)
		return
	end
	if not Mod.Show("last") then
		st.tries = st.tries + 1
		schedule(K.RETRY)
	end
end

schedule = function(secs)
	if st.waiting then return end
	st.waiting = true
	W.After(secs, try)
end

W.OnLogin(function()
	W.Safe("weekly", Mod.Note)
	st.pending = Mod.Due()
	st.popped = false
	st.tries = 0
	if st.pending then schedule(K.FIRST) end
end)

-- the game hides the pop-up (combat, a ride, a cinematic): not seen, it comes back when the rules allow; the card
-- opened by the button just closes
local function gameHid()
	if card and card:IsShown() then
		hideNow()
		if st.which == "last" and st.pending then
			st.popped = false
			st.tries = 0
			schedule(K.RETRY)
		end
	end
end
W.On("PLAYER_REGEN_DISABLED", gameHid)
W.Listen("MAYOPEN_CLOSED", function(reason) if reason == "cinematic" then gameHid() end end)
W.Listen("RIDE", function() if card and card:IsShown() and rideActive() then gameHid() end end)

---------------------------------------------------------------------------
-- The Show my week button (on the Trips tab)
---------------------------------------------------------------------------

function Mod.Button(parent, width)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(width or 280, 44)
	b.bg = T.Rounded(b, "card", 14, "BACKGROUND", 0)
	b.disc = T.Circle(b, 30, { 0.53, 0.25, 0.85, 0.28 }, "ARTWORK")
	b.disc:SetPoint("LEFT", b, "LEFT", 10, 0)
	b.icon = T.Icon(b, "ms_calendar", 15, "glow", "OVERLAY")
	b.icon:SetPoint("CENTER", b.disc, "CENTER")
	b.text = T.Text(b, "sub", "white", "LEFT", "medium")
	b.text:SetPoint("LEFT", b, "LEFT", 50, 0)
	b.text:SetPoint("RIGHT", b, "RIGHT", -12, 0)
	b.text:SetText(W.L["Show my week"])
	b:RegisterForClicks("LeftButtonUp")
	T.Press(b)
	safeScript(b, "OnClick", function() Mod.Show("this") end)
	T.Tip(b, W.L["Show my week"], W.L["Your week so far: rides, time saved, top driver and medals, and for drivers summons, riders served and title progress."])
	return b
end
