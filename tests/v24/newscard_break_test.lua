-- Wuber 2.8.0 break test (the update card, UI.WhatsNew): the five findings of the outside break test of the small update
-- card. The title of a long language wraps and the card grows (never "..."), the card keeps clear of Daylight UI's party
-- frames, [Read more] that no longer fits beside Wuber's windows hides the card (not seen) instead of standing too close,
-- boarding a flight hides it (not seen), and a saved time that is not a real number reads as none.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "newscard break"
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local SRC = dofile(T.dir .. "/lib/srctext.lua")
local Daylight = dofile(T.dir .. "/lib/fakes_daylight.lua")
local VER = SRC.release()

local function saved(secs)
	return { Wuber = { coach = true, newsSeen = "2.3.4", languageTest = true,
		totals = { paidOnly = true, rides = 9, spent = 0, saved = secs, savedValue = 0, places = {}, placeCount = 3, drivers = {} } } }
end

local function login(w, secs, opts)
	opts = opts or {}
	opts.saved = saved(secs or 600)
	local c = T.rider(w, T.TESTCHAR, opts)
	return c, c.W, c.W.Mod("UI.WhatsNew")
end

local function up(Mod)
	local c = Mod.Card()
	return c and H.visible(c) and c or nil
end

local function rectOf(f)
	local l, r, t, b = f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom()
	if not (l and r and t and b) then return nil end
	return { l = l, r = r, t = t, b = b }
end

test("newscard break: the title wraps in five long languages, never cut, and the card grows to hold it", function()
	for _, loc in ipairs({ "frFR", "esES", "esMX", "ptBR", "koKR" }) do
		local w = T.newWorld()
		local c, W, Mod = login(w, 600, { locale = loc, prepare = function(env) env.GetLocale = function() return loc end end })
		w:advance(5)
		local card = up(Mod)
		ok(card, loc .. ": the card shows: " .. tostring(Mod.Why()))
		if card then
			for _, expanded in ipairs({ false, true }) do
				if expanded then Mod.Expand() w:advance(0.5) end
				local title = expanded and card.head or card.step
				ok((title:GetText() or "") ~= "", loc .. ": there is a title")
				local okT, isT = pcall(title.IsTruncated, title)
				ok(not (okT and isT), loc .. (expanded and " list" or " small") .. ": the title is not cut: " .. tostring(title:GetText()))
				local tb = title:GetBottom()
				local first = expanded and card.rows[1] or card.saved
				ok(tb and first:GetTop() and first:GetTop() <= tb + 0.01, loc .. ": the words start below the title")
			end
		end
		T.clean(w)
	end
end)

test("newscard break: with Daylight UI's party frames up the card keeps clear of them", function()
	-- the layout sweep's 1920x1080 at Wuber's window scale 2.2 (UIParent units), the phone unfolded: the card stood over them
	for _, cfg in ipairs({ { 1365, 768, 2.2 } }) do
		for _, expanded in ipairs({ false, true }) do
			local w = T.newWorld()
			local c, W, Mod = login(w, 600, { screenW = cfg[1], screenH = cfg[2] })
			Daylight.attach(H, w, c, { unitFrames = true })
			W.db.scale = cfg[3]
			W.UI.Toggle(true)
			W.UI.Show("home")
			if type(W.UI.Fold) == "table" and type(W.UI.Fold.Apply) == "function" then pcall(W.UI.Fold.Apply, true) end
			w:advance(0.5)
			local what = cfg[1] .. "@" .. cfg[3] .. (expanded and " list" or " small")
			local shown = Mod.Show(VER, expanded)
			w:advance(0.5)
			local card, ph = Mod.Card(), c.env.DaylightUIPartyHeader
			ok(ph and H.visible(ph), what .. ": the party frames show")
			ok(shown, what .. ": the card still finds a place: " .. tostring(Mod.Why()))
			if shown and ph and H.visible(card) then
				local a, b = rectOf(card), rectOf(ph)
				ok(not (a.l < b.r and b.l < a.r and a.b < b.t and b.b < a.t), what .. ": the card is not over the party frames")
			end
			T.clean(w)
		end
	end
end)

test("newscard break: Read more with no room left hides the card (not seen) rather than standing too close", function()
	local w = T.newWorld()
	local c, W, Mod = login(w, 7200, { screenW = 800, screenH = 600 })
	w:advance(5)
	local card = up(Mod)
	ok(card, "the small card shows")
	if not card then T.clean(w) return end
	local mini = c.env.CreateFrame("Frame", "WuberDriveMini", c.env.UIParent)
	mini:SetSize(400, 100)
	mini:SetPoint("TOP", c.env.UIParent, "TOP", 0, -(600 - card:GetBottom() + 40))
	mini:Show()
	local btn = c.env.CreateFrame("Frame", "WuberDriveButton", c.env.UIParent)
	btn:SetSize(170, 100) -- (3.0.0: the card is wider; this one stands beside it)
	btn:SetPoint("TOPLEFT", c.env.UIParent, "TOPLEFT", 0, -100)
	btn:Show()
	w:advance(0.5)
	ok(up(Mod), "the small card still fits 40 above the console")
	c:clickOn(card.got)
	local shown = up(Mod) ~= nil
	local gap = card:GetBottom() - mini:GetTop()
	ok(not shown or gap >= 32, ("the open list stands 32 clear of the console, or waits (gap %.1f)"):format(gap))
	eq(W.db.newsSeen, "2.3.4", "not seen")
	if not shown then eq(Mod.Pending(), VER, "still due: it comes back when there is room") end
	T.clean(w)
end)

test("newscard break: boarding a flight while the card shows hides it, not seen, and it comes back after landing", function()
	local w = T.newWorld()
	local c, W, Mod = login(w, 600)
	w:advance(5)
	ok(up(Mod), "the card shows")
	local flying = true
	c.env.UnitOnTaxi = function(u) return u == "player" and flying end
	c:fire("PLAYER_CONTROL_LOST")
	w:advance(1)
	ok(not up(Mod), "hidden on the flight")
	eq(W.db.newsSeen, "2.3.4", "not seen")
	w:advance(30)
	ok(not up(Mod), "still hidden while flying")
	flying = false
	c:fire("PLAYER_CONTROL_GAINED")
	w:advance(15)
	ok(up(Mod), "back after landing: " .. tostring(Mod.Why()))
	T.clean(w)
end)

test("newscard break: a saved time that is not a real number (inf, -inf, NaN, absurd) reads as none", function()
	local w = T.newWorld()
	local c, W, Mod = login(w, math.huge)
	eq(Mod.SavedLine(math.huge), nil, "inf")
	eq(Mod.SavedLine(-math.huge), nil, "-inf")
	eq(Mod.SavedLine(0 / 0), nil, "NaN")
	eq(Mod.SavedLine(1e300), nil, "absurd (more than a lifetime)")
	ok(Mod.SavedLine(400 * 86400) ~= nil, "400 days still reads")
	w:advance(5)
	local card = up(Mod)
	ok(card, "the card shows")
	if card then eq(card.saved:GetText(), "Your rides will count the time you save.", "the line for none, never inf") end
	T.clean(w)
end)
