-- Driver cards (Wuber/UI/Rider/Cards.lua, fillCard): a card painted again with the same look leaves its heart, danger
-- shield and picture badge alone, with fewer game calls. What must not change: a card painted through many states looks
-- exactly like a card painted once with the last of them (shown, size, anchors, text, colours), at every width, with
-- Daylight UI loaded. What must change: the calls a steady repaint of 20 cards makes.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local CC = dofile(T.dir .. "/lib/callcount.lua")
local Daylight = dofile(T.dir .. "/lib/fakes_daylight.lua")

local function setup()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	w:advance(15)
	Daylight.attach(T.H, w, r, { unitFrames = true, flightTimer = false })
	local favs = {}
	r.W.IsFav = function(key) return favs[key] == true end
	local CM = r.W.Mod("UI.Rider.Cards")
	local parent = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	parent:SetPoint("CENTER", r.env.UIParent, "CENTER", 0, 0)
	return w, r, CM, parent, favs
end

local function driver(i, extra)
	local d = { name = "Farra" .. i, key = "farra" .. i, dest = "Ratchet", price = 5000 + i, state = "open", team = 3,
		service = "Farra's Rides " .. i, heard = 1000000 }
	for k, v in pairs(extra or {}) do d[k] = v end
	return d
end

local STEPS = {
	{ },
	{ fav = true },
	{ fav = true, badge = "bolt" },
	{ fav = true, badge = "bolt", danger = 1 },
	{ badge = "star", danger = 2, rank = 3 },
	{ badge = "star", danger = 2, rank = 3, vig = true },
	{ badge = "star", danger = 2, rank = 3, vig = true, creator = true },
	{ creator = true, state = "paused" },
	{ danger = 1 },
	{ },
}
local WIDTHS = { 340, 260 }

local function fill(r, CM, favs, c, step, i)
	favs["farra" .. i] = step.fav == true
	local d = driver(i, { badge = step.badge, danger = step.danger, rank = step.rank, vig = step.vig, creator = step.creator, state = step.state })
	c.view = d
	CM.fillCard(c, d)
end

local function card(CM, parent, wdt, y)
	local c = CM.buildCard(parent)
	c:SetSize(wdt, 60)
	c:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -y)
	return c
end

test("perf cards: a card painted through many states looks like a card painted once with the last", function()
	local w, r, CM, parent, favs = setup()
	for _, wdt in ipairs(WIDTHS) do
		parent:SetSize(wdt, 1300)
		local used = card(CM, parent, wdt, 0)
		for round = 1, 2 do
			for si, step in ipairs(STEPS) do
				fill(r, CM, favs, used, step, 1)
				fill(r, CM, favs, used, step, 1) -- and again, as a refresh does
				local twin = card(CM, parent, wdt, 80)
				fill(r, CM, favs, twin, step, 1)
				eq(CC.look(CC.collect(used)), CC.look(CC.collect(twin)), ("step %d, round %d, width %d"):format(si, round, wdt))
				twin:Hide()
			end
		end
		used:Hide()
	end
	T.clean(w)
end)

test("perf cards: a repaint of 20 cards that changes nothing makes far fewer game calls", function()
	local w, r, CM, parent, favs = setup()
	parent:SetSize(340, 1300)
	local cards = {}
	for i = 1, 20 do
		cards[i] = card(CM, parent, 340, (i - 1) * 62)
		local step = (i % 4 == 0) and STEPS[4] or (i % 4 == 1) and STEPS[3] or (i % 4 == 2) and STEPS[5] or STEPS[2]
		fill(r, CM, favs, cards[i], step, i)
	end
	local objs = {}
	for i, c in ipairs(cards) do
		for _, x in ipairs(CC.collect(c)) do objs[#objs + 1] = x end
		cards[i].looked = nil
	end
	local n = CC.count(objs)
	local before = {}
	for i, c in ipairs(cards) do before[i] = CC.look(CC.collect(c)) end
	n.on = true
	for i, c in ipairs(cards) do
		local step = (i % 4 == 0) and STEPS[4] or (i % 4 == 1) and STEPS[3] or (i % 4 == 2) and STEPS[5] or STEPS[2]
		fill(r, CM, favs, c, step, i)
	end
	n.on = false
	for i, c in ipairs(cards) do eq(CC.look(CC.collect(c)), before[i], "card " .. i .. " is as it was") end
	print(("perf cards: 20 cards, steady repaint: %d calls (Show %d, Hide %d, SetPoint %d, ClearAllPoints %d, SetVertexColor %d, SetTextColor %d)"):format(
		n.all, n.Show or 0, n.Hide or 0, n.SetPoint or 0, n.ClearAllPoints or 0, n.SetVertexColor or 0, n.SetTextColor or 0))
	-- before this change: 595 calls (Show 90, Hide 75, SetPoint 35, ClearAllPoints 45, SetVertexColor 10, SetTextColor 15); after: 440
	ok(n.all <= 460, "calls: " .. n.all)
	eq((n.SetVertexColor or 0) + (n.SetTextColor or 0), 0, "no colour is set again")
	T.clean(w)
end)
