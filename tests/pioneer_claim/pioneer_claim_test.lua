-- 2.6.4 step 04b: the Pioneer Driver claim at the 420th confirmed summon. (3.0.0) The line in the window opens the sheet with the text
-- to copy; the Claim button that stays on the Drive page is in tests/v3_pioneer/claim_test.lua.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local H = T.H
local S = H.state

local function textRegion(c, text, prefix)
	for _, obj in ipairs(c.widgets) do
		local s = S[obj]
		if s.otype == "FontString" and s.text and H.visible(obj) then
			local t = s.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
			if t == text or (prefix and t:sub(1, #text) == text) then return obj, t end
		end
	end
end

local function shownTexts(d, ...)
	local all = table.concat(d:visibleTexts(), " | ")
	for _, t in ipairs({ ... }) do
		ok(textRegion(d, t), "the text " .. t .. " shows (seen: " .. all .. ")")
	end
end

local function driver(n)
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w)
	T.goOnline(d)
	d.W.Char().rank = { n = n or 0, seen = {} }
	w:advance(1)
	return w, d
end

local function sheet(d)
	local f = d.W.UI.Bug.claimFrame
	return d.W.UI.Bug.ClaimShown() and f or nil
end

-- (3.0.0) the open window says it in a line, and a click on the line brings the sheet
local function said(d)
	local line = d.W.UI.state.pop
	return line and H.visible(line) and line.arg.view == "claim" and line or nil
end
local function openCard(w, d)
	eq(d.W.Char().pioneerClaimSeen, nil, "not seen before the player looked")
	ok(not sheet(d), "no sheet by itself")
	if not d.W.UI.IsShown() then d.W.UI.Toggle(true) end
	w:advance(3)
	ok(said(d), "the window says it (seen: " .. table.concat(d:visibleTexts(), " | ") .. ")")
	d:clickOn(said(d))
	w:advance(1)
end

test("pioneer claim card: at the 420th confirmed summon the window says it once per character; the click opens the sheet, sends nothing, and a reload stays silent", function()
	local w, d = driver(419)
	d.W.SetRuleset("EU-PvE")
	d.W.PIONEER_LEFT = 50
	d.W.Char().rank.n = 420
	d.W.Fire("DRIVE_RANK", 420, 6, "Master", false)
	w:advance(1)
	openCard(w, d)
	ok(sheet(d), "the sheet")
	shownTexts(d, "Pioneer Driver", "1. Press Ctrl+C", "2. Paste it at wuber.io/pioneer", "Done")
	local text = sheet(d).copy:Text()
	for _, line in ipairs({ "Name: " .. d.W.Full(d.W.Me()), "Realm type: EU-PvE", "Confirmed summons: 420" }) do ok(text:find(line, 1, true), line .. " in " .. text) end
	eq(d.W.Char().pioneerClaimSeen, true, "pioneerClaimSeen saved")
	eq(#(w.guildPosts or {}), 0, "no guild post")

	local d2 = w:reload(d) or d
	w:advance(5)
	if not d2.W.UI.IsShown() then d2.W.UI.Toggle(true) end
	w:advance(5)
	ok(not said(d2), "the window does not say it again")
	ok(not sheet(d2), "nor does the sheet come by itself")
	T.clean(w)
end)

test("pioneer claim card: never shows below 420 confirmed summons", function()
	local w, d = driver(419)
	d.W.PIONEER_LEFT = 50
	d.W.Fire("DRIVE_RANK", 419, 6, "Master", false)
	w:advance(1)
	d.W.UI.Toggle(true)
	w:advance(5)
	ok(not said(d), "the open window says nothing of it")
	ok(not textRegion(d, "You can claim a Pioneer Driver place."), "does not show at 419")
	eq(d.W.Char().pioneerClaimSeen, nil, "pioneerClaimSeen stays nil at 419")
	T.clean(w)
end)

test("pioneer claim card: never shows when W.PIONEER_LEFT == 0", function()
	local w, d = driver(419)
	d.W.PIONEER_LEFT = 0
	d.W.Char().rank.n = 420
	d.W.Fire("DRIVE_RANK", 420, 6, "Master", false)
	w:advance(1)
	d.W.UI.Toggle(true)
	w:advance(5)
	ok(not said(d), "the open window says nothing of it")
	ok(not textRegion(d, "You can claim a Pioneer Driver place."), "does not show when W.PIONEER_LEFT == 0")
	eq(d.W.Char().pioneerClaimSeen, nil, "pioneerClaimSeen stays nil when no places left")
	T.clean(w)
end)

test("pioneer claim card: DRIVE event at 420 (e.g. pretend count) says it too", function()
	local w, d = driver(420)
	d.W.PIONEER_LEFT = 50
	d.W.Fire("DRIVE")
	w:advance(1)
	openCard(w, d)
	ok(sheet(d), "the sheet")
	T.clean(w)
end)

test("pioneer claim card: already-listed Pioneer Driver without pioneerClaimSeen is not prompted to claim again", function()
	local w, d = driver(419)
	d.W.SetRuleset("EU-PvE")
	local shipped = d.W.PIONEERS
	d.W.PIONEERS = { riders = {}, drivers = { ["EU-PvE"] = { d.W.Me() } } }
	d.W.PIONEER_LEFT = 50
	d.W.Char().rank.n = 420
	d.W.Fire("DRIVE_RANK", 420, 6, "Master", false)
	w:advance(1)
	d.W.UI.Toggle(true)
	w:advance(5)
	ok(not said(d), "the open window says nothing of it")
	ok(not textRegion(d, "You can claim a Pioneer Driver place."), "already-listed Pioneer Driver is not prompted to claim")
	eq(d.W.Char().pioneerClaimSeen, nil, "pioneerClaimSeen stays nil for already-listed Pioneer Driver")
	d.W.PIONEERS = shipped
	T.clean(w)
end)
