-- The driver title emblem (FX.TitleForRung's book in title_emblems, alone since 2.6.0: no ring behind it) shows on the
-- Driver side panel's rank card ("Your title") and, since the 2.6.0 look, as the small medal after a ranked driver's name
-- on the Ride tab's driver cards (the maintainer's newer decision); on no other screen: not by the Earnings page title,
-- not on Trips, not on the Azeroth Wrapped card (the maintainer: at the top right of the window it got in the way).
-- The fake game draws the card only on the unfolded console (the side pane), so the test unfolds it (client.wide).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- every shown frame under root drawing a title_* book or the constellation ring, each with its path of keys
local function emblemsUnder(root)
	local found, seen = {}, {}
	local function walk(f)
		if type(f) ~= "table" or seen[f] then return end
		seen[f] = true
		local name = rawget(f, "name")
		if type(name) == "string" and (name:find("^title_") or name == "constellation") then found[#found + 1] = f end
		if type(f.GetChildren) == "function" then
			for _, ch in ipairs({ f:GetChildren() }) do walk(ch) end
		end
	end
	walk(root)
	return found
end

test("fx.emblem rank card only: the title emblem is on the rank card (and Ride driver cards) and on no other screen", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W = a.W
	local D = W.Driver
	-- no screen keeps an emblem host of its own
	if type(D.ShowScreen) == "function" then D.ShowScreen("earnings") end
	w:advance(1)
	local e = W.UI.drive and W.UI.drive.screens and W.UI.drive.screens.earnings
	ok(e, "the Earnings page is built")
	eq(e and e.emblem, nil, "no emblem by the Earnings title")
	eq(e and e.emblemBox, nil, "no emblem clip box on Earnings")
	local tr = W.UI.trips
	eq(tr and tr.emblem, nil, "no emblem on the Trips page")
	local card = tr and tr.wrapCard
	eq(card and card.emblem, nil, "no emblem on the Azeroth Wrapped card")
	-- the rank card keeps it (the side panel shows on the unfolded window)
	local DR = W.Drive
	DR.Shards = function() return 12 end
	DR.Sorted = function() return {} end
	DR.customers = {}
	DR.IsOpen = function() return true end
	W.db.coach = true
	-- the harness keeps a window folded unless the test opts in (client.wide): W.UI.WindowWide(true) alone saves
	-- nothing the room check reads, so the side pane, and its rank card, were never drawn here
	a.wide = true
	W.UI.WindowWide(true)
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(1)
	-- the rank card is the card holding the rank line, its bar and its emblem (Console's rankEmblem)
	local function rankCardOf(f)
		local p = f
		while p do
			if rawget(p, "emblemId") ~= nil and rawget(p, "bar") and rawget(p, "text") then return p end
			p = type(p.GetParent) == "function" and p:GetParent() or nil
		end
		return nil
	end
	-- (2.6.0 look) a Ride driver card's title medal (a row of W.UI.state.cards) is allowed and not counted
	local rideCards = W.UI.state and W.UI.state.cards or {}
	local function rideCardOf(f)
		local p = f
		while p do
			for _, row in pairs(rideCards) do if row == p then return p end end
			p = type(p.GetParent) == "function" and p:GetParent() or nil
		end
		return nil
	end
	local all = {}
	for _, f in ipairs(emblemsUnder(a.env.UIParent)) do
		if not (tostring(f.name):find("^title_") and rideCardOf(f)) then all[#all + 1] = f end
	end
	local titles = 0
	for _, f in ipairs(all) do
		if tostring(f.name):find("^title_") then titles = titles + 1 end
		ok(rankCardOf(f), "a title emblem or ring outside the rank card and the Ride driver cards (" .. tostring(f.name) .. ")")
	end
	ok(W.Driver.Wide("console"), "setup: the console is unfolded, so the side pane draws the rank card")
	-- a drawn rank card shows its emblem, and no ring behind it (2.6.0)
	local rings = 0
	for _, f in ipairs(all) do if f.name == "constellation" then rings = rings + 1 end end
	eq(titles, 1, "the rank card draws one title emblem")
	eq(rings, 0, "and no constellation ring (removed in 2.6.0)")
	local cards = 0
	for _, f in ipairs(all) do if rankCardOf(f) then cards = cards + 1 end end
	eq(cards, #all, "every title emblem and ring found is on a rank card (" .. titles .. " title emblems)")
	T.clean(w)
end)

test("fx.emblem rank card only: a driver's own title emblem is drawn on the rank card and follows the title", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANA, { spot = "Undercity" })
	w:advance(15)
	local W = a.W
	local DR, D = W.Drive, W.Driver
	ok(not W.IsCreator(W.Me()), "setup: not a founder (no founder's crest)")
	local n = 0
	DR.RankCount = function() return n end
	DR.Shards = function() return 12 end
	DR.Sorted = function() return {} end
	DR.customers = {}
	DR.IsOpen = function() return true end
	W.db.coach = true
	a.wide = true
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(1)
	D.RefreshNow()
	w:advance(1)
	ok(D.Wide("console"), "setup: the console is unfolded")
	local function cardEmblem()
		for _, f in ipairs(emblemsUnder(a.env.UIParent)) do
			if tostring(f.name):find("^title_") then return f.name, f:IsVisible() end
		end
	end
	local first = W.FX.TitleForRung(select(1, W.RankOf(0)), false)
	local name, vis = cardEmblem()
	eq(name, "title_" .. first, "a new driver's card shows the first title's emblem")
	ok(vis, "and it is visible")
	-- a higher title: the same emblem frame shows the new title's book
	local top = W.RANKS[#W.RANKS]
	n = top.at
	D.RefreshNow()
	w:advance(1)
	name = cardEmblem()
	eq(name, "title_" .. W.FX.TitleForRung(#W.RANKS, false), "the card follows the title (" .. tostring(top.title) .. ")")
	eq(#w.errors, 0, "no Lua error")
	T.clean(w)
end)
