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
	ok(n.all <= 300, "calls: " .. n.all) -- 2.8.1: 440; 2.8.2: 275
	eq((n.SetVertexColor or 0) + (n.SetTextColor or 0), 0, "no colour is set again")
	T.clean(w)
end)

-- (2.8.2) twenty cards the way a busy list has them: ranks with their medals, founders, VIGs, badges, hot summon spots,
-- long names that put the marks under the words. A steady refresh, and a tick where only a timer text changes.
local MIXED = { STEPS[5], STEPS[6], STEPS[7], STEPS[4], STEPS[3], STEPS[2], STEPS[8], STEPS[1] }
local function mixedDriver(i, heard)
	local step = MIXED[(i - 1) % #MIXED + 1]
	local d = driver(i, { badge = step.badge, danger = step.danger, rank = step.rank, vig = step.vig, creator = step.creator, state = step.state, heard = heard })
	if i % 5 == 0 then d.service = "A Very Long Service Name For Drivers " .. i end
	return d, step
end

test("perf cards: a steady refresh of 20 busy cards (ranks, medals, founders, hot spots), and a tick that only moves a timer", function()
	local w, r, CM, parent, favs = setup()
	local allocKB = dofile(T.dir .. "/lib/alloc.lua")(T.H)
	parent:SetSize(340, 1300)
	local cards, ds, ds2 = {}, {}, {}
	for i = 1, 20 do
		cards[i] = card(CM, parent, 340, (i - 1) * 62)
		local d, step = mixedDriver(i, 1000000)
		favs[d.key] = step.fav == true
		ds[i] = d
		ds2[i] = mixedDriver(i, 1000001) -- one second later: only the age words differ
		ds2[i].heard = 1000001
		cards[i].view = d
		CM.fillCard(cards[i], d)
		CM.fillCard(cards[i], d)
	end
	local objs = {}
	for _, c in ipairs(cards) do for _, x in ipairs(CC.collect(c)) do objs[#objs + 1] = x end end
	local n = CC.count(objs)
	local before = {}
	for i, c in ipairs(cards) do before[i] = CC.look(CC.collect(c)) end
	n.on = true
	for i, c in ipairs(cards) do CM.fillCard(c, ds[i]) end
	n.on = false
	local steady = n.all
	local parts = ("Show %d, Hide %d, SetPoint %d, ClearAllPoints %d, SetAlpha %d, SetWidth %d, IsShown %d, GetWidth %d"):format(n.Show or 0, n.Hide or 0,
		n.SetPoint or 0, n.ClearAllPoints or 0, n.SetAlpha or 0, n.SetWidth or 0, n.IsShown or 0, n.GetWidth or 0)
	for i, c in ipairs(cards) do eq(CC.look(CC.collect(c)), before[i], "card " .. i .. " is as it was") end
	local kb = allocKB(function() for i, c in ipairs(cards) do CM.fillCard(c, ds[i]) end end)
	n.all = 0
	for k in pairs(n) do if k ~= "on" and k ~= "all" then n[k] = nil end end
	n.on = true
	for i, c in ipairs(cards) do CM.fillCard(c, ds2[i]) end
	n.on = false
	local tick = n.all
	for i, c in ipairs(cards) do eq(CC.look(CC.collect(c)), before[i], "card " .. i .. " after the tick") end
	print(("perf cards: 20 busy cards, steady refresh: %d calls (%s), %.1f KB garbage; a timer-only tick: %d calls"):format(steady, parts, kb, tick))
	-- 2.8.1: 582 calls, 43.1 KB; 2.8.2: 309 (40 of them the card group's own divider Show and Hide, which Theme owns), 20.3 KB
	ok(steady <= 330, "calls: " .. steady)
	ok(tick <= 330, "tick calls: " .. tick)
	ok(kb < 26, ("garbage per refresh: %.1f KB"):format(kb))
	eq(n.SetAlpha or 0, 0, "no alpha is written again")
	T.clean(w)
end)

-- (2.8.2) the marks that move: names long enough to put the medal, the badges and the price under the words, and short ones that
-- leave them on the line, one card fed through all of them (and twice each) is the card a fresh one makes of the last.
local NAMES = { "Ann", "Farra's Rides", "A Very Long Service Name For Drivers", "A Very Long Service Name For Drivers That Wraps Twice Over On A Narrow Card" }
test("perf cards: marks that move between the line and the box under the words land as on a fresh card, at every width", function()
	local w, r, CM, parent, favs = setup()
	for _, wdt in ipairs({ 340, 260, 200 }) do
		parent:SetSize(wdt, 1300)
		for ni, name in ipairs(NAMES) do
			-- (a card whose name goes from many lines to one keeps its old below-the-words offset in Theme/Forms rowLayout's
			-- cached layout, with or without this change: each name gets its own card here)
			local used = card(CM, parent, wdt, 0)
			for round = 1, 2 do
				for si, step in ipairs(MIXED) do
					favs["farra1"] = step.fav == true
					local d = driver(1, { badge = step.badge, danger = step.danger, rank = step.rank, vig = step.vig, creator = step.creator, state = step.state, service = name })
					used.view = d
					CM.fillCard(used, d)
					CM.fillCard(used, d)
					local twin = card(CM, parent, wdt, 80)
					twin.view = d
					CM.fillCard(twin, d)
					local a, b = CC.look(CC.collect(used)), CC.look(CC.collect(twin))
					if a ~= b then
						local la, lb, shown = {}, {}, 0
						for l in a:gmatch("[^\n]+") do la[#la + 1] = l end
						for l in b:gmatch("[^\n]+") do lb[#lb + 1] = l end
						for i = 1, math.max(#la, #lb) do
							if la[i] ~= lb[i] and shown < 4 then shown = shown + 1 print("DIFF used: " .. tostring(la[i]) .. "\nDIFF twin: " .. tostring(lb[i])) end
						end
					end
					ok(a == b, ("name %d, step %d, round %d, width %d"):format(ni, si, round, wdt))
					twin:Hide()
				end
			end
			used:Hide()
		end
	end
	T.clean(w)
end)
