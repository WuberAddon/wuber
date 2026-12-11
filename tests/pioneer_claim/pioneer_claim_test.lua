-- 2.6.4 step 04b: Pioneer Drivers claim card at the 420th confirmed summon.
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

local function showClaimBtn(d)
	local fs = textRegion(d, "Show my claim")
	return fs and fs:GetParent() or nil
end

test("pioneer claim card: 420th confirmed summon shows card once per character, Show my claim reveals details with known ruleset, sends nothing, reload stays silent", function()
	local w, d = driver(419)
	d.W.SetRuleset("EU-PvE")
	d.W.PIONEER_LEFT = 50
	d.W.Char().rank.n = 420
	d.W.Fire("DRIVE_RANK", 420, 6, "Master", false)
	w:advance(1)

	shownTexts(d, "Pioneer Driver", "420 confirmed summons.", "You can claim a Pioneer Driver place.", "Show my claim")
	eq(d.W.Char().pioneerClaimSeen, true, "pioneerClaimSeen saved")
	eq(#(w.guildPosts or {}), 0, "no guild post when card opens")
	eq(d.env.WuberShareButton and d.env.WuberShareButton:IsVisible() or false, false, "no WuberShareButton overlay on claim card")

	local btn = showClaimBtn(d)
	ok(btn and btn:IsVisible(), "Show my claim button is visible")
	d:clickOn(btn)
	w:advance(0.2)

	local rs = d.W.Ruleset()
	ok(type(rs) == "string" and rs ~= "", "known ruleset is present")
	local today = d.env.date("%Y-%m-%d")
	ok(type(today) == "string" and today ~= "", "fake game date() returns today")
	shownTexts(d, "Realm type: " .. rs, "Confirmed summons: 420", "Post a picture of this card in the Wuber Discord's pioneers channel.")
	ok(textRegion(d, "Anita", true) ~= nil, "character name shows on claim card")
	ok(textRegion(d, today, true) ~= nil, "date shows on claim card: " .. today)
	eq(#(w.guildPosts or {}), 0, "no guild post after clicking Show my claim")

	local d2 = w:reload(d) or d
	w:advance(5)
	ok(not textRegion(d2, "You can claim a Pioneer Driver place."), "after reload the claim card does not show again")
	T.clean(w)
end)

test("pioneer claim card: never shows below 420 confirmed summons", function()
	local w, d = driver(419)
	d.W.PIONEER_LEFT = 50
	d.W.Fire("DRIVE_RANK", 419, 6, "Master", false)
	w:advance(1)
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
	ok(not textRegion(d, "You can claim a Pioneer Driver place."), "does not show when W.PIONEER_LEFT == 0")
	eq(d.W.Char().pioneerClaimSeen, nil, "pioneerClaimSeen stays nil when no places left")
	T.clean(w)
end)

test("pioneer claim card: when W.Ruleset() is nil, Show my claim shows the not-known line", function()
	local w, d = driver(419)
	d.W.PIONEER_LEFT = 50
	d.W.Ruleset = function() return nil end
	d.W.Char().rank.n = 420
	d.W.Fire("DRIVE_RANK", 420, 6, "Master", false)
	w:advance(1)

	local btn = showClaimBtn(d)
	ok(btn and btn:IsVisible(), "Show my claim button is visible")
	d:clickOn(btn)
	w:advance(0.2)

	shownTexts(d, "Realm type: not known. Please write it in your post.")
	T.clean(w)
end)

test("pioneer claim card: DRIVE event at 420 (e.g. pretend count) shows the claim card", function()
	local w, d = driver(420)
	d.W.PIONEER_LEFT = 50
	d.W.Fire("DRIVE")
	w:advance(1)
	shownTexts(d, "420 confirmed summons.", "You can claim a Pioneer Driver place.", "Show my claim")
	T.clean(w)
end)

test("pioneer claim card: cinematic closes the card and clears pioneerClaimSeen so it can show again", function()
	local w, d = driver(419)
	d.W.PIONEER_LEFT = 50
	d.W.Char().rank.n = 420
	d.W.Fire("DRIVE_RANK", 420, 6, "Master", false)
	w:advance(1)
	ok(textRegion(d, "You can claim a Pioneer Driver place.") ~= nil, "claim card is shown")
	eq(d.W.Char().pioneerClaimSeen, true, "pioneerClaimSeen set while open")
	d.W.Fire("MAYOPEN_CLOSED", "cinematic")
	ok(not textRegion(d, "You can claim a Pioneer Driver place."), "claim card closed on cinematic")
	eq(d.W.Char().pioneerClaimSeen, nil, "pioneerClaimSeen cleared on cinematic")
	w:advance(0.5)
	shownTexts(d, "You can claim a Pioneer Driver place.")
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
	ok(not textRegion(d, "You can claim a Pioneer Driver place."), "already-listed Pioneer Driver is not prompted to claim")
	eq(d.W.Char().pioneerClaimSeen, nil, "pioneerClaimSeen stays nil for already-listed Pioneer Driver")
	d.W.PIONEERS = shipped
	T.clean(w)
end)
