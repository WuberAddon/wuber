-- Demand (Wuber/UI/Driver/Demand.lua): the "Wanted nearby" card and the "What riders want" sheet. A refresh that changes
-- nothing leaves the rows alone, and a tick where only the "newest 2 min ago" text moved writes that text alone. What must
-- not change: after a change of data and back, the card and the sheet look like ones painted fresh. What must change:
-- the calls (and the Lua garbage) a steady refresh of five rows makes.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local CC = dofile(T.dir .. "/lib/callcount.lua")

local DATA = {}
local function setData(...)
	DATA = { ... }
end
local function p(place, riders, low, high, newest) return { place = place, riders = riders, low = low, high = high, newest = newest } end
local FULL = { p("Orgrimmar", 5, 5000, 20000, 60), p("Undercity", 4, 1000, 1000, 120), p("Ratchet", 3, nil, nil, 30),
	p("Booty Bay", 2, 10000, 15000, 3600), p("Thunder Bluff", 1, 500, 900, 90) }

local function setup()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W = d.W
	W.Bounty = W.Bounty or {}
	W.Bounty.Demand = function() return DATA end -- stub: the real list comes from pinned bounties heard over the network; the test sets it
	local parent = d.env.CreateFrame("Frame", nil, d.env.UIParent)
	parent:SetSize(400, 600)
	parent:SetPoint("CENTER")
	parent:Show()
	return w, d, W.Driver, parent
end

local function measure(objs, what, fn)
	local n = CC.count(objs)
	n.on = true
	fn()
	n.on = false
	print(("perf demand: %s: %d calls (SetText %d, SetPoint %d, ClearAllPoints %d, Show %d, Hide %d, SetHeight %d, SetStyle/Active via pills)"):format(what, n.all,
		n.SetText or 0, n.SetPoint or 0, n.ClearAllPoints or 0, n.Show or 0, n.Hide or 0, n.SetHeight or 0))
	return n.all
end

local function partsOf(card, rows)
	local all = CC.collect(card)
	local seen = {}
	for _, x in ipairs(all) do seen[x] = true end
	for i, r in ipairs(rows) do
		local part = CC.collect(r, seen)
		for _, x in ipairs(part) do
			all[#all + 1] = x
			seen[x] = true
			all.path[x] = "row" .. i .. part.path[x]:gsub("^root", "")
		end
	end
	return all
end

-- everything is written and placed anew at the next update
local function forget(theme, card, rows)
	theme.Forget(card)
	for _, r in ipairs(rows) do
		theme.Forget(r)
		r.natural = nil
	end
end

local function snap(card, rows)
	local out = { CC.look(partsOf(card, rows)) }
	for i, r in ipairs(rows) do out[#out + 1] = ("row%d %s"):format(i, tostring(r:IsShown())) end
	out[#out + 1] = "card " .. tostring(card:IsShown()) .. " h " .. tostring(card:GetHeight())
	return table.concat(out, "\n")
end

test("perf demand: a refresh that changes nothing makes almost no game calls, a moved age only its text", function()
	local w, d, D, parent = setup()
	local alloc = dofile(T.dir .. "/lib/alloc.lua")(T.H)
	setData(unpack(FULL))
	local card = D.DemandCard(parent, 340)
	card:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
	card:Update() card:Update()
	eq(#card.rows, 2, "two compact side-pane rows")
	local objs = partsOf(card, card.rows)
	-- before this change: 42 calls for a steady update of five rows, 46 when only the age moved, 6.9 KB per update
	local steady = measure(objs, "steady card update", function() card:Update() end)
	ok(steady <= 4, "calls in a steady update of five rows: " .. steady)
	local kb = alloc(function() for _ = 1, 10 do card:Update() end end) / 10
	print(("perf demand: KB per update %.1f"):format(kb))
	ok(kb < 5, "KB per update: " .. kb)
	for _, row in ipairs(FULL) do row.newest = row.newest + 60 end
	local aged = measure(objs, "card update, only the age moved", function() card:Update() end)
	ok(aged <= 14, "calls when only the age moved: " .. aged)
	T.clean(w)
end)

test("perf demand: the card and the sheet after a change of data and back look like ones painted fresh", function()
	local w, d, D, parent = setup()
	local W = d.W
	local standing = "Undercity"
	W.DestHere = function() return standing end -- stub: the real answer reads the player's zone; the fake game has no moving player
	local card = D.DemandCard(parent, 340)
	card:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
	local sheet = D.screens.demand(parent)
	local function both(what)
		card:Update()
		sheet.update()
		local usedCard, usedSheet = snap(card, card.rows), snap(sheet.frame, sheet.rows)
		forget(W.Theme, card, card.rows)
		forget(W.Theme, sheet.frame, sheet.rows)
		card:Update()
		sheet.update()
		eq(usedCard, snap(card, card.rows), "card: " .. what)
		eq(usedSheet, snap(sheet.frame, sheet.rows), "sheet: " .. what)
	end
	setData(unpack(FULL))
	both("five places")
	both("the same again")
	FULL[2].riders = 6 FULL[1].riders = 2
	both("the counts changed (the order with them)")
	FULL[3].low, FULL[3].high = 100, 40000
	both("a range")
	FULL[4].newest = 7200
	both("an age")
	setData(FULL[1], FULL[2])
	both("two places (three rows hidden)")
	setData()
	both("nobody asks")
	setData(unpack(FULL))
	both("five again (the hidden rows shown again)")
	standing = "Orgrimmar"
	both("standing at the first place")
	standing = "Ratchet"
	both("standing at another")
	standing = nil
	both("standing nowhere known")
	standing = "Undercity"
	-- the theme, and the client's own font
	local was = W.db.theme
	W.Theme.SetTheme("fel")
	both("another theme")
	W.Theme.SetTheme(was)
	both("the theme back")
	local poppins = W.Theme.poppins
	W.Theme.poppins = false
	W.Fire("FONT_READY") -- (as when a font comes late: every part is measured again)
	both("the client's own font")
	W.Theme.poppins = poppins
	W.Fire("FONT_READY")
	both("Inter again")
	-- words and a colour written from outside are right again after a theme change, which repaints everything
	card.rows[1].word:SetTextColor(1, 0, 0)
	card.rows[2].rest:SetText("somebody else wrote this")
	W.Theme.SetTheme("rose")
	both("after a theme that repaints the rows")
	T.clean(w)
end)
