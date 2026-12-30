-- Tests of UI.Driver.Messages (round 13, A). Loaded by tests/run.lua with its helper table T.
--   I6: in the editor every placeholder chip is as wide as its word: none reads '{pric...' or
--   '{guil...' (7 of 13 did in a reviewer's shots), folded and unfolded, and none is shrunk to fit.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

test("ui.driver.messages r13 I6: every placeholder chip is sized to its word, folded and unfolded", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local W = d.W
	local UI = W.UI
	W.db.coach = true
	W.Char().wizard = true
	UI.Toggle(true)
	w:advance(3)
	UI.SelectTab("Drive")
	w:advance(1)
	W.Drive.SetMode("sell")
	w:advance(1)
	local bad, looked = {}, 0
	for _, wide in ipairs({ false, true }) do
		d.wide = wide
		W.db.fold = (not wide) and { v = 1, pages = {}, narrow = true } or nil
		UI.Fold.Apply()
		w:advance(1)
		W.Driver.ShowScreen("messages")
		w:advance(1)
		local D = W.Driver
		local s = (D.ui.subs and D.ui.subs.messages) or UI.drive.screens.messages
		ok(s and s.edit, "the Messages screen")
		s.edit("greet")
		w:advance(1)
		local e = s.editor
		ok(e and H.visible(e), (wide and "unfolded" or "folded") .. ": the editor shows")
		for _, b in ipairs(e.chips) do
			if H.visible(b) then
				looked = looked + 1
				local lab = b.label
				local text = lab:GetText()
				local need = W.Theme.MeasureText(text, lab.wuberBase or 11, lab.wuberWeight)
				if H.truncation(lab) then bad[#bad + 1] = text .. " is cut short" end
				-- the game's own width for a Wuber font can run past our measure (a font loads late): a
				-- chip's word is never held to a width that only just fits
				local room = H.textRoom(lab)
				if room and room < need * 1.08 then bad[#bad + 1] = ("%s: held to %d px, its word needs %d (no spare)"):format(text, room, need) end
				if lab.wuberPx ~= lab.wuberBase then bad[#bad + 1] = text .. " is shrunk to fit (" .. tostring(lab.wuberPx) .. " px)" end
				if b:GetWidth() < need + 16 then bad[#bad + 1] = ("%s: the chip is %d wide, its word needs %d and some room"):format(text, b:GetWidth(), need) end
				local br, er = H.rect(b), H.rect(e)
				if br.l + br.w > er.l + er.w + 0.5 then bad[#bad + 1] = text .. " runs off the editor" end
			end
		end
	end
	ok(looked >= 20, "chips looked at (" .. looked .. ")")
	eq(#bad, 0, "chips:\n  " .. table.concat(bad, "\n  "))
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

test("ui.driver.messages 2.3.2 S5: the tip preview is never below the fare; Greeting reads the same in the list and the editor", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local W = d.W
	local UI = W.UI
	W.db.coach = true
	W.Char().wizard = true
	UI.Toggle(true)
	w:advance(3)
	UI.SelectTab("Drive")
	w:advance(1)
	W.Drive.SetMode("sell")
	w:advance(1)
	W.Driver.ShowScreen("messages")
	w:advance(1)
	local s = (W.Driver.ui.subs and W.Driver.ui.subs.messages) or UI.drive.screens.messages
	ok(s and s.rows, "the Messages screen")
	local price = (W.Driver.kit.Price and W.Driver.kit.Price()) or W.MIN_PRICE
	-- (2.4, the word rule) a list card shows its title and when only; the words it sends are in its tooltip
	local gt = d.env.GameTooltip
	local function row(kind)
		for _, r in ipairs(s.rows) do
			if r.id == kind then
				H.state[r].scripts.OnEnter(r)
				local all = table.concat(H.state[gt].tipLines or {}, "\n")
				H.state[r].scripts.OnLeave(r)
				return (all:match("Click to change it%.%s*(.*)$") or "")
			end
		end
	end
	local function say(kind, paid)
		return W.Drive.Text(kind, { name = "Dan Rider", key = "dan rider", price = price, paid = paid, state = "arrived" })
	end
	s.list()
	w:advance(1)
	eq(row("thanks"), say("thanks", price), "Thanks says the fare")
	eq(row("tip"), say("tip", math.floor(price * 1.2)), "the tip says more than the fare")
	eq(row("short"), say("short", math.floor(price * 0.6)), "Paid too little says less")
	local listed = row("greet")
	s.edit("greet")
	w:advance(1)
	eq(s.editor.prev.wuberText or s.editor.prev:GetText(), listed, "Greeting: the editor reads as the list")
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

-- (BRIEF20 B6, design round 4) a chip's tip never covers the "118 / 190" counter above the row; since Wuber's own tip
-- card (design 4, I2) the chip asks for no side and the card's own order applies (beside the chip, never over it)
test("ui.driver.messages BRIEF20 B6: a placeholder chip's tooltip never covers the counter or the chip", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local W = d.W
	local UI = W.UI
	W.db.coach = true
	W.Char().wizard = true
	UI.Toggle(true)
	w:advance(3)
	UI.SelectTab("Drive")
	w:advance(1)
	W.Drive.SetMode("sell")
	w:advance(1)
	W.Driver.ShowScreen("messages")
	w:advance(1)
	local sc = (W.Driver.ui.subs and W.Driver.ui.subs.messages) or UI.drive.screens.messages
	sc.edit("greet")
	w:advance(1)
	local e = sc.editor
	local S = H.state
	local chip
	for _, b in ipairs(e.chips) do if b.code == "{price}" then chip = b end end
	ok(chip, "the {price} chip exists")
	S[chip].scripts.OnEnter(chip)
	local card = d.env.WuberTip
	ok(card and card:IsShown() and W.Theme.TipOwner() == chip, "its tip card shows")
	eq(chip.wuberTip.anchor, nil, "the chip asks for no side")
	local m = e.meter
	ok(card:GetTop() <= m:GetBottom() or card:GetBottom() >= m:GetTop() or card:GetRight() <= m:GetLeft() or card:GetLeft() >= m:GetRight(), "the card is clear of the counter")
	ok(card:GetBottom() >= chip:GetTop() or card:GetTop() <= chip:GetBottom() or card:GetLeft() >= chip:GetRight() or card:GetRight() <= chip:GetLeft(), "and of the chip")
	S[chip].scripts.OnLeave(chip)
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

-- the texts of a page the view's bottom edge slices at the top of the page (what the layout
-- checker calls "clipped": partly in, partly out)
local function slicedAtBottom(sc, content)
	local out, bottom = {}, sc:GetBottom()
	local function walk(f)
		for _, r in ipairs({ f:GetRegions() }) do
			local tx = r:GetObjectType() == "FontString" and r:IsVisible() and r:GetText()
			if type(tx) == "string" and tx:match("%S") then
				local t, b = r:GetTop(), r:GetBottom()
				if t and b and t > bottom + 0.5 and b < bottom - 0.5 then out[#out + 1] = ("%q (%.0f below the edge)"):format(tx:sub(1, 24), bottom - b) end
			end
		end
		for _, ch in ipairs({ f:GetChildren() }) do if ch:IsVisible() then walk(ch) end end
	end
	walk(content)
	return out
end

test("ui.driver.messages BRIEF22 L2: narrow Messages, no card's text is sliced by the bottom edge at the top of the list", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local W = d.W
	local UI = W.UI
	W.db.coach = true
	W.Char().wizard = true
	UI.Toggle(true)
	w:advance(3)
	UI.SelectTab("Drive")
	w:advance(1)
	W.Drive.SetMode("sell")
	w:advance(1)
	d.wide = false
	W.db.fold = { v = 1, pages = {}, narrow = true }
	UI.Fold.Apply()
	w:advance(1)
	W.Driver.ShowScreen("messages")
	w:advance(1)
	local s = UI.drive.screens.messages
	local sc = s.cards.scroll -- (3.0.0: the list scrolls by itself, on whole rows; its clip is the edge a player sees)
	-- the phone at several heights (the view's height decides which card the edge would cut)
	for _, cut in ipairs({ 0, 30, 60, 90, 130 }) do
		s.frame:ClearAllPoints()
		s.frame:SetPoint("TOPLEFT", s.frame:GetParent(), "TOPLEFT", 0, 0)
		s.frame:SetPoint("BOTTOMRIGHT", s.frame:GetParent(), "BOTTOMRIGHT", 0, cut)
		s.list()
		w:advance(0.5)
		sc:ScrollTo(0, true)
		local bad = slicedAtBottom(sc.clip, sc.content)
		ok(#bad == 0, "phone " .. cut .. " shorter: nothing sliced at the bottom: " .. table.concat(bad, ", "))
		ok((sc.max or 0) > 0, "phone " .. cut .. " shorter: the list still scrolls to the rest")
		ok(sc.clip:GetHeight() >= s.frame:GetHeight() - 56 - 70, "phone " .. cut .. " shorter: the view gives up at most a card's height")
	end
	-- the editor (folded): the whole page again
	s.frame:SetAllPoints(s.frame:GetParent())
	s.edit("greet")
	w:advance(0.5)
	-- (Design 2) the editor keeps the room for its main button (Save) and the Reset link under the view: 12 + 46 + 6 + 34 + 6
	ok(H.visible(s.editor.save) and H.visible(s.editor.reset), "the editor: Save and Reset show")
	ok(s.scroll:GetBottom() >= s.editor.reset:GetTop() - 0.5, "the editor: the view ends over Reset, which stands over Save")
	ok(s.editor.reset:GetBottom() >= s.editor.save:GetTop() - 0.5, "Save is the lowest")
	ok(s.scroll:GetBottom() - s.editor.reset:GetTop() < 20, "and the view goes down to them")
	T.clean(w)
end)

test("ui.driver.messages E1-16: Drive console and its Business rows stay hidden while Messages is open across refreshes", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local W = d.W
	local UI = W.UI
	W.db.coach = true
	W.Char().wizard = true
	UI.Toggle(true)
	w:advance(3)
	UI.SelectTab("Drive")
	w:advance(1)
	W.Drive.SetMode("sell")
	w:advance(1)
	ok(W.Driver.ui.console:IsVisible(), "console is visible before pushing Messages")
	W.Driver.ShowScreen("messages")
	w:advance(1.5)
	W.Driver.RefreshNow()
	local s = UI.drive.screens.messages
	ok(s and s.frame:IsVisible(), "Messages screen is visible")
	ok(not W.Driver.ui.console:IsShown(), "console stays hidden while Messages is open after refresh")
	for i, link in ipairs(W.Driver.ui.console.links or {}) do
		ok(not link:IsVisible(), "console Business row " .. i .. " is not visible under Messages")
	end
	W.Driver.ShowScreen("console")
	w:advance(1)
	ok(W.Driver.ui.console:IsVisible(), "console is visible again after returning from Messages")
	ok(not s.frame:IsShown(), "Messages screen is hidden after returning to console")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- (#748) Blocked list: search by player name and newest-first date sorting
---------------------------------------------------------------------------

local function plainText(s)
	return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local function openBlockedDriver(w, name, opts)
	opts = opts or {}
	local d = w:addClient(name or T.ANITA, {
		spot = "Undercity",
		class = "WARLOCK",
		money = 100000,
		shards = 12,
		saved = { Wuber = { coach = true, chars = { ["anita lift"] = { wizard = true } } } },
		screenW = opts.screenW,
		screenH = opts.screenH,
		physW = opts.physW,
		physH = opts.physH,
		locale = opts.locale,
		languageOn = opts.languageOn,
	})
	T.settle(w)
	d.W.UI.WindowWide(false)
	T.openDrive(d)
	w:advance(1)
	d.W.Driver.ShowScreen("blocked")
	w:advance(1)
	return d, d.W.UI.drive.screens.blocked
end

test("ui.driver.messages: (#748) Blocked list sorts newest blocked first, ties and undated entries last in alphabetical order, including year rollover", function()
	local w = T.newWorld()
	local d, s = openBlockedDriver(w)
	local DR = d.W.Drive

	-- Pin clock to 05 Jan 2027 12:00 UTC so Dec/Nov dates without an explicit year resolve to 2026
	local jan5 = os.time({ year = 2027, month = 1, day = 5, hour = 12, min = 0, sec = 0 })
	local realTime, realDate = d.env.time, d.env.date
	d.env.time = function(tbl)
		if tbl then return realTime(tbl) end
		return jan5
	end
	d.env.date = function(fmt, at)
		return os.date(fmt, at or jan5)
	end

	DR.db.blocklist = {
		["zed undated"] = { reason = "old", at = "" },
		["ben undated"] = "legacy string",
		["november guy"] = { reason = "spam", at = "17 Nov" },
		["iso october"] = { reason = "rude", at = "2026-10-20" },
		["zoe same"] = { reason = "no pay", at = "12 Dec" },
		["ada same"] = { reason = "no pay", at = "12 Dec" },
		["january newest"] = { reason = "left unpaid", at = "05 Jan" },
	}
	d.W.Driver.RefreshNow()
	w:advance(0.5)

	local wantKeys = {
		"january newest",
		"ada same",
		"zoe same",
		"november guy",
		"iso october",
		"ben undated",
		"zed undated",
	}
	local list = DR.BlockedList()
	eq(#list, #wantKeys, "all blocked entries returned")
	for i, k in ipairs(wantKeys) do
		eq(list[i] and list[i].key, k, "DR.BlockedList order #" .. i)
	end

	local wantNames = {
		"January Newest",
		"Ada Same",
		"Zoe Same",
		"November Guy",
		"Iso October",
		"Ben Undated",
		"Zed Undated",
	}
	for i, nm in ipairs(wantNames) do
		local r = s.rows.list[i]
		ok(r and r:IsShown(), "row #" .. i .. " is shown")
		eq(r and plainText(r.name:GetText()), nm, "Blocked screen row #" .. i .. " name")
	end

	d.env.time, d.env.date = realTime, realDate
	T.clean(w)
end)

test("ui.driver.messages: (#748) Blocked list search filters by player name, ignores reason text, shows Nobody by that name vs Nobody blocked, and Unblock works while filtered", function()
	local w = T.newWorld()
	local d, s = openBlockedDriver(w)
	local W, DR = d.W, d.W.Drive

	-- Empty list with empty search: search field exists, Nobody blocked card shows
	ok(s.search and H.visible(s.search), "search field is visible on empty Blocked screen")
	eq(plainText(s.search.hint and s.search.hint:GetText()), W.L["Type a name"], "the box looks for a name, and takes one for the list")
	ok(s.empty and s.empty:IsShown(), "Nobody blocked card shows when nobody is blocked and search is empty")
	ok(not (s.noMatch and s.noMatch:IsShown()), "Nobody by that name is hidden when search is empty")

	-- Add 3 blocked players on distinct dates; Eve's reason mentions 'dan' to prove reason text is not matched
	DR.db.blocklist["dan miller"] = { reason = "rude", at = "10 Dec" }
	DR.db.blocklist["dana stone"] = { reason = "spam", at = "12 Dec" }
	DR.db.blocklist["eve rider"] = { reason = "dan owes 50s", at = "11 Dec" }
	d.W.Driver.RefreshNow()
	w:advance(0.5)

	eq(plainText(s.small:GetText()), "3 players", "unfiltered header count")
	ok(not s.empty:IsShown(), "empty card hidden when players are blocked")
	eq(plainText(s.rows.list[1].name:GetText()), "Dana Stone", "newest (12 Dec) first")
	eq(plainText(s.rows.list[2].name:GetText()), "Eve Rider", "middle (11 Dec) second")
	eq(plainText(s.rows.list[3].name:GetText()), "Dan Miller", "oldest (10 Dec) third")

	-- Filter by player name (case-insensitive, trimmed): matches Dana Stone and Dan Miller, NOT Eve Rider
	d:type(s.search.edit, "  DAN ", false)
	w:advance(0.2)
	eq(plainText(s.small:GetText()), "2 players", "filtered header count")
	ok(s.rows.list[1]:IsShown() and s.rows.list[2]:IsShown(), "two matching rows shown")
	ok(not (s.rows.list[3] and s.rows.list[3]:IsShown()), "non-matching row hidden even though reason mentions dan")
	eq(plainText(s.rows.list[1].name:GetText()), "Dana Stone", "filtered row 1 newest first")
	eq(plainText(s.rows.list[2].name:GetText()), "Dan Miller", "filtered row 2 second")
	ok(not s.empty:IsShown(), "Nobody blocked card stays hidden while filtered with matches")
	ok(not (s.noMatch and s.noMatch:IsShown()), "Nobody by that name hidden while matches exist")

	-- Click the real Unblock button on Dana Stone while filtered
	d:clickOn(s.rows.list[1].btn)
	w:advance(0.5)
	eq(DR.BlockEntry("dana stone"), nil, "Dana Stone unblocked")
	ok(DR.BlockEntry("dan miller") ~= nil and DR.BlockEntry("eve rider") ~= nil, "other blocked players remain")
	eq(s.search:Text(), "  DAN ", "search text preserved across Unblock")
	eq(plainText(s.small:GetText()), "1 player", "filtered header updates to 1 player")
	eq(plainText(s.rows.list[1].name:GetText()), "Dan Miller", "remaining match stays visible")
	ok(not (s.rows.list[2] and s.rows.list[2]:IsShown()), "second row hidden after unblock")

	-- Search matching nobody while players are still blocked -> shows 'Nobody by that name.', NOT 'Nobody blocked'
	d:type(s.search.edit, "zzz", false)
	w:advance(0.2)
	eq(plainText(s.small:GetText()):match("%S"), nil, "header count blank when 0 matches")
	ok(not (s.rows.list[1] and s.rows.list[1]:IsShown()), "no rows shown for 0-match query")
	ok(not s.empty:IsShown(), "Nobody blocked card stays hidden when filter has 0 matches")
	ok(s.noMatch and s.noMatch:IsShown(), "Nobody by that name paragraph is shown")
	eq(plainText(s.noMatch:GetText()), W.L["Nobody by that name."], "reuses Customers Nobody by that name text")

	-- Clear search -> remaining 2 blocked players appear again
	d:type(s.search.edit, "", false)
	w:advance(0.2)
	eq(plainText(s.small:GetText()), "2 players", "clearing search restores remaining 2 players")
	ok(not (s.noMatch and s.noMatch:IsShown()), "Nobody by that name hides when search is cleared")
	eq(plainText(s.rows.list[1].name:GetText()), "Eve Rider", "11 Dec before 10 Dec")
	eq(plainText(s.rows.list[2].name:GetText()), "Dan Miller", "10 Dec second")

	-- Unblock remaining two -> Nobody blocked card comes back
	d:clickOn(s.rows.list[1].btn)
	w:advance(0.6) -- (3.0.0: for half a second the next row, now under the mouse, takes no click)
	d:clickOn(s.rows.list[1].btn)
	w:advance(0.6)
	ok(s.empty:IsShown(), "Nobody blocked card returns once all blocked players are removed")
	ok(not (s.noMatch and s.noMatch:IsShown()), "Nobody by that name stays hidden when list is empty and unfiltered")

	T.clean(w)
end)

test("ui.driver.messages: (#748) Blocked list caps drawn rows at 100 with search cue, shows Scroll for N more, and passes layout across EN, deDE, ruRU, zhCN", function()
	-- 1. 105 blocked entries: 100 drawn, '%d more: search by name', and 'Scroll for %d more' cue
	local w = T.newWorld()
	local d, s = openBlockedDriver(w)
	local W, DR = d.W, d.W.Drive
	for i = 1, 105 do
		local k = string.format("rider %03d", i)
		DR.db.blocklist[k] = { reason = "rude", at = "12 Dec" }
	end
	d.W.Driver.RefreshNow()
	w:advance(0.5)

	eq(plainText(s.small:GetText()), "105 players", "header shows total matching count 105")
	-- (3.0.0: one line under the list, T.List's: how many are further down, and at the end what to do about the rest)
	local line, scroll = s.rows.line, s.rows.scroll
	eq(#s.rows.list, 100, "at most 100 rows drawn")
	ok(H.visible(line), "Scroll for N more cue is shown on a long list")
	ok((plainText(line:GetText()):find("Scroll for ", 1, true)) ~= nil, "cue text says Scroll for N more")

	-- clicks never hit an invisible Unblock pill: no row lies under the line, none is half in sight
	local cutRow = s.rows.list[100]
	for i, r in ipairs(s.rows.list) do
		local under = r:GetBottom() < scroll.clip:GetBottom() - 0.5
		if under then ok(d:topAt(r.btn) ~= r.btn, "row " .. i .. " is under the edge: its Unblock is out of reach") end
		ok(under or r:GetBottom() >= line:GetTop() - 0.5, "row " .. i .. " is clear of the line")
	end
	ok(d:topAt(cutRow.btn) ~= cutRow.btn, "the last row's Unblock button can't be clicked yet")

	-- at the bottom the last row is whole and works, and the line says how to find the rest
	scroll:ScrollTo(scroll.max or 9999, true)
	w:advance(0.5)
	eq(plainText(line:GetText()), W.Lf("%d more: search by name", 5), "more line reuses Customers key")
	ok(H.visible(cutRow.btn) and cutRow:GetBottom() >= scroll.clip:GetBottom() - 0.5, "last row becomes visible at the bottom")
	d:clickOn(cutRow.btn)
	w:advance(0.5)
	eq(plainText(s.small:GetText()), "104 players", "and its Unblock button works")
	T.clean(w)

	-- 2. Layout check with shipped font metrics across enUS, deDE, ruRU, zhCN on a long list + search + empty search match
	local TL = dofile(H.root .. "/tools/preview/textlayout.lua")
	local FitKnown = assert(loadfile(H.root .. "/tools/layout-check.lua"))("--fit-lib")
	local E = assert(loadfile(H.root .. "/tests/layout/engine.lua"))(H)

	for _, loc in ipairs({ false, "deDE", "ruRU", "zhCN" }) do
		local was = { H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH }
		H.textMetrics = TL
		TL.PX = 1080 / 768
		TL.SNAP, TL.SIZE_SNAP = "round", "round"
		TL.STRETCH = loc and FitKnown.STRETCH[loc] and (1 + FitKnown.STRETCH[loc] / 100) or 1
		if loc then TL.LF.installCaseModel() end
		if TL.resetCache then TL.resetCache() end

		local wl = T.newWorld()
		local dl, sl = openBlockedDriver(wl, T.ANITA, {
			screenW = 1920 / 1080 * 768,
			screenH = 768,
			physW = 1920,
			physH = 1080,
			locale = loc or nil,
			languageOn = loc ~= false,
		})
		wl:advance(35)
		dl.W.Drive.SetOpt("autoBlock", true)
		dl.W.Drive.NonPayer({ name = "Wolfgangbert-Everlook", key = "wolfgangbert-everlook", state = "arrived", price = 5000, paid = 0, at = 0, tries = 1, caster = dl.W.myKey })
		for i = 1, 14 do
			dl.W.Drive.Blacklist(string.format("BlockedRider%02d", i), "blocked by hand", true, string.format("%02d Dec", (i % 12) + 1))
		end
		dl.W.Driver.RefreshNow()
		wl:advance(1)

		local tag = loc or "enUS"
		local function checkNoLayoutHits(stateName)
			local hits = E.check(dl, { TL = TL })
			local bad = {}
			for _, p in ipairs(hits) do
				if p.kind ~= "words" then
					bad[#bad + 1] = p.kind .. ": " .. tostring(p.key) .. " (" .. tostring(p.detail) .. ")"
				end
			end
			eq(#bad, 0, tag .. " (" .. stateName .. ") layout problems: " .. table.concat(bad, "; "))
		end

		ok(H.visible(sl.rows.line), tag .. ": long list shows scroll cue")
		checkNoLayoutHits("long list")

		dl:type(sl.search.edit, "Wolf", false)
		wl:advance(0.5)
		eq(#sl.rows.list, 1, tag .. ": Wolf search matches 1 row")
		checkNoLayoutHits("search match")

		dl:type(sl.search.edit, "zzzz", false)
		wl:advance(0.5)
		ok(sl.noMatch and sl.noMatch:IsShown(), tag .. ": zzzz search shows noMatch")
		checkNoLayoutHits("search no match")

		T.clean(wl)
		H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH = was[1], was[2], was[3], was[4], was[5]
		TL.LF.removeCaseModel()
	end
end)
