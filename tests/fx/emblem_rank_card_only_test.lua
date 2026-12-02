-- The driver title emblem (FX.TitleForRung's book in title_emblems, the constellation ring behind it) shows on the
-- Driver side panel's rank card ("Your title") and on no other screen: not by the Earnings page title, not on Trips,
-- not on the Azeroth Wrapped card (the maintainer: at the top right of the window it got in the way).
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

test("fx.emblem rank card only: the title emblem is on the rank card and on no other screen", function()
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
	local all = emblemsUnder(a.env.UIParent)
	local titles = 0
	for _, f in ipairs(all) do
		if tostring(f.name):find("^title_") then titles = titles + 1 end
		ok(rankCardOf(f), "a title emblem or ring outside the rank card (" .. tostring(f.name) .. ")")
	end
	-- a drawn rank card keeps its emblem (the fake game draws it only when the side pane lays out the card)
	local cards = 0
	for _, f in ipairs(all) do if rankCardOf(f) then cards = cards + 1 end end
	eq(cards, #all, "every title emblem and ring found is on a rank card (" .. titles .. " title emblems)")
	T.clean(w)
end)
