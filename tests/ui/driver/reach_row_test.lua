-- "Can riders see you?": the row under the Drive slot and its check sheet. Loaded by tests/run.lua with its
-- helper table T. The row shows only while Open (also when the big button is docked over the slot), its disc takes its
-- colour from the level, a tap opens the sheet, Escape closes it; the 5 s ticker runs only while Open. With riders on the page
-- the row is a mark in the header.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function plain(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function has(a, text)
	for _, t in ipairs(a:visibleTexts()) do if plain(t):find(text, 1, true) then return true end end
	return false
end

local FACTS = {
	open = true, listed = true, bstate = "open", seats = 3, price = 10000, maxGroup = 5, groupSize = 2,
	canInvite = true, age = 600, live = "WuberRideH", speaking = "WuberRideH", joinedLive = true, joinedAny = true,
	echoLive = true, echoAge = 100, echoOn = "WuberRideH", othersLive = 60,
}
local LEVELS = {
	ok = {},
	check = { age = 20 },
	warn = { bstate = "paused", auto = "away" },
	bad = { seats = 0, bstate = "busy", groupSize = 5 },
}

-- a driver with the console up and the facts stubbed (the level is what the test picks)
local function console(level, loc)
	local w = T.newWorld()
	if loc then w:setLocale(loc) end
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR, D = a.W, a.W.Drive, a.W.Driver
	local open = { v = true }
	DR.IsOpen = function() return open.v end
	local pick = { level = level or "ok" }
	D.ReachFacts = function()
		local f = {}
		for k, v in pairs(FACTS) do f[k] = v end
		for k, v in pairs(LEVELS[pick.level]) do f[k] = v end
		for k, v in pairs(pick.extra or {}) do f[k] = v end
		f.open = open.v
		return f
	end
	if W.UI.WindowWide then W.UI.WindowWide(false) end
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(1)
	D.RefreshNow()
	w:advance(1)
	D.RefreshNow()
	return w, a, W, DR, D, open, pick
end

test("reach row: shown while Open, hidden when closed", function()
	local w, a, W, DR, D, open = console("ok")
	local v = D.ui.console
	ok(v.reach and v.reach:IsShown(), "the row is there while Open")
	ok(has(a, "Riders can see you"), "its words")
	open.v = false
	D.RefreshNow()
	w:advance(1)
	ok(not (v.reach and v.reach:IsShown()), "closed: no row")
	ok(not has(a, "Riders can see you"), "closed: no words")
	T.clean(w)
end)

test("reach row: shown while the big button is docked over the slot", function()
	local w, a, W, DR, D = console("ok")
	local v = D.ui.console
	DR.Button = DR.Button or {}
	DR.Button.Docked = function() return true end
	DR.button = DR.button or a.env.WuberDriveButton
	T.H.state[DR.button].shown = true
	D.RefreshNow()
	w:advance(1)
	ok(v.reach and v.reach:IsShown(), "the row stays")
	T.clean(w)
end)

test("reach row: the disc takes its colour from the level, and the chip says 'N more'", function()
	local w, a, W, DR, D, open, pick = console("ok")
	local v = D.ui.console
	local seen = {}
	for _, lv in ipairs({ "ok", "check", "warn", "bad" }) do
		pick.level = lv
		D.RefreshNow()
		w:advance(1)
		eq(v.reach.level, lv, lv .. ": the row's level")
		local r, g, b = v.reach.disc:GetVertexColor()
		seen[lv] = { r, g, b }
	end
	local function same(x, y) return math.abs(x[1] - y[1]) < 0.01 and math.abs(x[2] - y[2]) < 0.01 and math.abs(x[3] - y[3]) < 0.01 end
	ok(not same(seen.ok, seen.bad) and not same(seen.ok, seen.warn) and not same(seen.warn, seen.bad), "ok, warn and bad are three colours")
	ok(seen.ok[2] > seen.ok[1] and seen.ok[2] > seen.ok[3], "ok is green")
	ok(seen.bad[1] > seen.bad[2], "bad is red")
	ok(seen.warn[1] > seen.warn[3] and seen.warn[2] > seen.warn[3], "warn is amber")
	pick.level = "bad"
	D.RefreshNow()
	ok(not v.reach.more:IsShown(), "bad on its own: no chip")
	LEVELS.bad.joinedLive, LEVELS.bad.echoLive = false, false
	D.RefreshNow()
	ok(v.reach.more:IsShown(), "a second problem: the chip")
	ok(has(a, "1 more"), "its words")
	LEVELS.bad.joinedLive, LEVELS.bad.echoLive = nil, nil
	T.clean(w)
end)

test("reach row: a tap opens the check sheet, Check again redraws, Escape closes it", function()
	local w, a, W, DR, D = console("bad")
	local v = D.ui.console
	ok(not D.SheetOpen(), "no sheet yet")
	a:clickOn(v.reach)
	w:advance(1)
	ok(D.SheetOpen(), "the tap opens the sheet")
	local s = W.UI.drive.screens.reach
	ok(s and s.frame.open, "it is the check sheet")
	ok(has(a, "Can riders see you?"), "its title")
	ok(has(a, "Wuber only says yes when it has heard proof."), "its caption")
	for _, label in ipairs({ "Listed for riders", "Seats riders see", "Riders' channel", "Your messages come back", "Other Wuber heard", "A rider asked you", "Fix first" }) do
		ok(has(a, label), label)
	end
	ok(has(a, "Check again") and has(a, "Close"), "its two buttons")
	-- Check again: a redraw, nothing sent, nothing joined
	local sent, joins = 0, 0
	local realSend, realJoin = a.env.SendAddonMessage, a.env.JoinChannelByName
	a.env.SendAddonMessage = function(...) sent = sent + 1 if realSend then return realSend(...) end end
	a.env.JoinChannelByName = function(...) joins = joins + 1 if realJoin then return realJoin(...) end end
	a:clickOn(s.again)
	w:advance(0.2)
	eq(sent, 0, "Check again sends nothing")
	eq(joins, 0, "Check again joins nothing")
	a:pressEscape()
	w:advance(1)
	ok(not D.SheetOpen(), "Escape closed the sheet")
	ok(W.UI.IsShown(), "the phone stays")
	T.clean(w)
end)

test("reach row: Close closes the sheet", function()
	local w, a, W, DR, D = console("bad")
	a:clickOn(D.ui.console.reach)
	w:advance(1)
	local s = W.UI.drive.screens.reach
	a:clickOn(s.closeBtn)
	w:advance(1)
	ok(not D.SheetOpen(), "closed")
	T.clean(w)
end)

test("reach row: the spinner is still with effects off, and the 5 s ticker runs only while Open", function()
	local w, a, W, DR, D, open, pick = console("check")
	local v = D.ui.console
	W.db.fx = "full"
	D.RefreshNow()
	w:advance(1)
	ok(v.reach.spinning, "effects on: it turns")
	W.db.fx = "off"
	D.RefreshNow()
	w:advance(1)
	ok(not v.reach.spinning, "effects off: it stands still")
	ok(D.ReachTicking(), "ticking while Open")
	open.v = false
	D.RefreshNow()
	w:advance(6)
	ok(not D.ReachTicking(), "stopped once closed")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Riders come first: with riders on the page the row is a mark in the header, and nothing it says moves a rider
---------------------------------------------------------------------------

-- n riders in the queue from now on (0: nobody)
local function queue(w, W, DR, n)
	local t0 = (w.now and w.now()) or 0
	local cs = {}
	for i, name in ipairs({ "Dan Rider", "Eve Night", "Gus Hill" }) do
		if i <= n then cs[i] = { name = name, key = name:lower(), state = i == 1 and "lead" or "queued", at = t0 - 10 * i, wantsPrice = true } end
	end
	W.db.holdTip = true
	DR.Sorted = function() return cs end
	DR.customers = {}
	for _, c in ipairs(cs) do DR.customers[c.key] = c end
	W.Driver.RefreshNow()
	w:advance(1)
	W.Driver.RefreshNow()
end

local function tops(v, n)
	local out = {}
	for i = 1, n do
		ok(v.rows[i] and v.rows[i]:IsShown(), "rider " .. i .. " is listed")
		out[i] = v.rows[i]:GetTop()
	end
	return out
end

test("reach row: with riders waiting there is no row, and the riders stand exactly where they stand without this feature, whatever it says", function()
	for _, n in ipairs({ 1, 3 }) do
		local w, a, W, DR, D, open, pick = console("ok")
		local v = D.ui.console
		queue(w, W, DR, n)
		local real = D.DrawReach
		D.DrawReach = nil
		v.reach:Hide()
		v.openHeader.markShift = nil
		if v.reachMark then v.reachMark:Hide() end
		D.RefreshNow()
		local want, high = tops(v, n), v.openHeader:GetHeight()
		D.DrawReach = real
		for _, lv in ipairs({ "ok", "check", "warn", "bad", "ok" }) do
			pick.level = lv
			D.RefreshNow()
			w:advance(1)
			ok(not v.reach:IsShown(), lv .. ": no full row")
			ok(v.openHeader:IsShown() and v.reachMark and v.reachMark:IsVisible(), lv .. ": the mark is in the header")
			eq(v.reachMark.level, lv, lv .. ": the mark's level")
			eq(v.openHeader:GetHeight(), high, lv .. ": the header is as high as without the mark")
			local r, g = v.openHeader.title:GetTextColor()
			ok((g > r) == (lv == "ok" or lv == "check"), lv .. ": the header's words are green only when nothing is wrong")
			for i, y in ipairs(tops(v, n)) do eq(y, want[i], lv .. ": rider " .. i .. " of " .. n .. " has not moved") end
			ok(not v.reachMark.spinning, lv .. ": the mark stands still")
		end
		T.clean(w)
	end
end)

test("reach row: the row goes when the first rider comes and returns when the last one has gone", function()
	local w, a, W, DR, D = console("ok")
	local v = D.ui.console
	ok(v.reach:IsShown() and not (v.reachMark and v.reachMark:IsShown()), "nobody: the row, no mark")
	local title = v.openHeader.title:GetLeft()
	queue(w, W, DR, 1)
	ok(not v.reach:IsShown() and v.reachMark:IsShown(), "a rider: the mark, no row")
	ok(v.openHeader.title:GetLeft() > v.reachMark.disc:GetRight(), "the mark stands before the words")
	queue(w, W, DR, 0)
	ok(v.reach:IsShown() and not v.reachMark:IsShown(), "nobody again: the row, no mark")
	eq(v.openHeader.title:GetLeft(), title, "the header's words are back in their place")
	T.clean(w)
end)

test("reach row: cards about a rider who left count as riders: the row does not push their buttons", function()
	local w, a, W, DR, D = console("ok")
	local v = D.ui.console
	DR.LeftEarlyList = function() return { { key = "dan moss", name = "Dan Moss", why = "left" } } end
	D.RefreshNow()
	w:advance(1)
	ok(v.leftEarly and v.leftEarly:IsShown(), "the card shows")
	ok(not v.reach:IsShown() and v.reachMark:IsShown(), "the mark, no row")
	T.clean(w)
end)

test("reach row: a click on the mark opens the check sheet; no rider moves when it opens or closes", function()
	local w, a, W, DR, D, open, pick = console("bad")
	local v = D.ui.console
	queue(w, W, DR, 3)
	local before = tops(v, 3)
	a:clickOn(v.reachMark)
	w:advance(1)
	D.RefreshNow()
	ok(D.SheetOpen() and D.ReachSheetUp(), "the check sheet is open")
	ok(has(a, "Fix first"), "with what to fix")
	for i, y in ipairs(tops(v, 3)) do eq(y, before[i], "sheet open: rider " .. i .. " has not moved") end
	a:pressEscape()
	w:advance(1)
	D.RefreshNow()
	ok(not D.SheetOpen(), "closed")
	for i, y in ipairs(tops(v, 3)) do eq(y, before[i], "sheet closed: rider " .. i .. " has not moved") end
	T.clean(w)
end)

test("reach row: closed, no mark either", function()
	local w, a, W, DR, D, open = console("bad")
	local v = D.ui.console
	queue(w, W, DR, 1)
	ok(v.reachMark:IsShown(), "open: the mark")
	open.v = false
	D.RefreshNow()
	w:advance(1)
	ok(not v.reachMark:IsShown(), "closed: no mark")
	T.clean(w)
end)

for _, loc in ipairs({ "enUS", "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }) do
	test("reach row: " .. loc .. ": the mark takes no height from the header and cuts none of its words", function()
		local w, a, W, DR, D = console("bad", loc)
		local v = D.ui.console
		queue(w, W, DR, 1)
		local card = v.openHeader
		local high, cut, wide = card:GetHeight(), card.title:IsTruncated(), card.title:GetWidth()
		ok(v.reachMark:IsVisible(), "the mark shows")
		local real = D.DrawReach
		D.DrawReach = nil
		card.markShift = nil
		D.RefreshNow()
		eq(high, card:GetHeight(), "the same height")
		eq(cut, card.title:IsTruncated(), "the same words")
		eq(wide, card.title:GetWidth(), "the same room for the words")
		D.DrawReach = real
		T.clean(w)
	end)
end

---------------------------------------------------------------------------
-- Fit: the longest states in every language; nothing is cut, the row and the sheet hold their words
---------------------------------------------------------------------------

local FIT = {
	{ level = "ok" },
	{ level = "check", extra = { age = 20 } },
	{ level = "check", extra = { othersLive = false, age = 7 * 60 } },
	{ level = "bad", extra = { seats = 0, bstate = "busy", groupSize = 5, joinedLive = false, echoLive = false } }, -- the 17 Dec case: Group full + 1 more
	{ level = "bad", extra = { joinedLive = false, echoLive = false, limit = true } },
	{ level = "check", extra = { joinedLive = false, echoLive = false, pending = true } },
	{ level = "warn", extra = { bstate = "paused", auto = "flight", joinedLive = false, echoLive = false } },
	{ level = "warn", extra = { resting = true, restLeft = 40 } },
	{ level = "warn", extra = { paused24 = true, pauseHours = 9 } },
	{ level = "bad", extra = { echoLive = false, doubt = true } },
	{ level = "ok", extra = { most = { name = "WuberLiftH", place = 2 }, lookIn = 289 } },
	{ level = "warn", extra = { bstate = "paused", auto = "away", canInvite = false, joinedLive = false, echoLive = false, limit = true } },
}

-- (the fake game wraps only at spaces; Chinese has none and the real client breaks between any two characters, so for zhCN and
-- zhTW the cut-short answer is not asked: tools/layout-check.lua --locale does the Chinese wrapping on the preview's own text model)
local LOCALES = { "enUS", "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }

local function inside(inner, outer, what)
	local ib, ob, it, ot = inner:GetBottom(), outer:GetBottom(), inner:GetTop(), outer:GetTop()
	local il, ol, ir, or_ = inner:GetLeft(), outer:GetLeft(), inner:GetRight(), outer:GetRight()
	ok(ib >= ob - 0.5 and it <= ot + 0.5 and il >= ol - 0.5 and ir <= or_ + 0.5, what .. " is inside its frame")
end

for _, loc in ipairs(LOCALES) do
	test("reach row: " .. loc .. ": every state fits (row, chip and sheet): nothing cut, nothing outside", function()
		local spaceless = loc == "zhCN" or loc == "zhTW"
		local w, a, W, DR, D, open, pick = console("ok", loc)
		local v = D.ui.console
		for i, case in ipairs(FIT) do
			pick.level, pick.extra = case.level, {}
			for k, val in pairs(case.extra or {}) do pick.extra[k] = val end
			if pick.extra.othersLive == false then pick.extra.othersLive = nil end
			D.RefreshNow()
			w:advance(0.5)
			D.RefreshNow()
			local r = v.reach
			local tag = loc .. " state " .. i .. " (" .. tostring(r.key) .. ")"
			ok(r:IsShown(), tag .. ": the row")
			ok(spaceless or not r.title:IsTruncated(), tag .. ": the title is not cut: " .. tostring(r.title:GetText()))
			if r.cap:IsShown() then
				ok(spaceless or not r.cap:IsTruncated(), tag .. ": the caption is not cut: " .. tostring(r.cap:GetText()))
				inside(r.cap, r, tag .. ": the caption")
			end
			inside(r.title, r, tag .. ": the title")
			if r.more:IsShown() then
				inside(r.more, r, tag .. ": the chip")
				ok(r.more:GetLeft() >= r.title:GetLeft(), tag .. ": the chip is right of the title's start")
				ok(r.more:GetTop() <= r.title:GetBottom() + 0.5 or r.more:GetLeft() >= r.title:GetLeft() + math.min(r.title:GetStringWidth(), r.title:GetWidth()) - 0.5,
					tag .. ": the chip is clear of the title's words")
			end
			-- the sheet
			ok(D.ShowSheet("reach"), tag .. ": the sheet opens")
			w:advance(1)
			local s = W.UI.drive.screens.reach
			s.update()
			for n, row in ipairs(s.rows) do
				ok(spaceless or not row.label:IsTruncated(), tag .. ": sheet label " .. n .. " not cut: " .. tostring(row.label:GetText()))
				ok(spaceless or not row.value:IsTruncated(), tag .. ": sheet value " .. n .. " not cut: " .. tostring(row.value:GetText()))
			end
			if s.card:IsShown() then
				ok(spaceless or not s.card.todo:IsTruncated(), tag .. ": the fix text is not cut: " .. tostring(s.card.todo:GetText()))
				inside(s.card.todo, s.card, tag .. ": the fix text")
				if s.card.next:IsShown() then inside(s.card.next, s.card, tag .. ": the 'then' text") end
			end
			inside(s.again, s.frame.card, tag .. ": Check again")
			inside(s.closeBtn, s.frame.card, tag .. ": Close")
			ok(s.closeBtn:GetLeft() >= s.again:GetRight(), tag .. ": Close starts where Check again ends")
			ok(spaceless or not s.closeBtn.label:IsTruncated(), tag .. ": Close is not cut")
			s.frame:Close(true)
			w:advance(0.5)
		end
		T.clean(w)
	end)
end
