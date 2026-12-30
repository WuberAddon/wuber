-- Version 3, what hangs on what. The game goes through all that is anchored to a frame when that frame is anchored or sized again, and
-- a player's game stood still for good on a click on Trips. So: a visit to Trips in the wide window moves nothing that stands right
-- already, and going round all the pages adds no anchors. Loaded by tests/run.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local S = H.state

local function driver()
	local w = T.newWorld()
	local crew = { { name = "Bea Jones", role = "helper", app = false }, { name = "Cat Hill", role = "helper", app = false } }
	local d = w:addClient(T.ANITA, { spot = "Orgrimmar", class = "WARLOCK", shards = 20, screenW = 2209, screenH = 1182, wide = true,
		saved = { Wuber = { coach = true, chars = { [T.ANITA:lower()] = { captain = "", crew = crew } } } } })
	d.W.Char().frontDoor = true
	w:addBot("Bea Jones", { spot = "Orgrimmar", class = "MAGE" })
	w:group({ T.ANITA, "Bea Jones" })
	T.settle(w)
	local W = d.W
	W.SetAdvanced(true)
	W.db.fold = { v = 1, pages = {}, narrow = false }
	W.db.rides = {}
	for i = 1, 40 do
		W.db.rides[i] = { at = d.env.GetServerTime() - (41 - i) * 43200, dest = i % 2 == 0 and "Ratchet" or "Undercity", driver = "Mia Runner", price = 5000, saved = 600 }
	end
	W.RebuildTotals()
	W.CheckMilestones(true)
	W.UI.Toggle(true)
	w:advance(3)
	return w, d, W
end
local function go(w, W, tab, screen)
	W.UI.SelectTab(tab)
	if screen then W.Driver.ShowScreen(screen) end
	w:advance(1)
end
-- counts the calls of these methods on these frames from now on
local function count(frames, names)
	local n = {}
	for _, f in ipairs(frames) do
		for _, name in ipairs(names) do
			local real = f[name]
			f[name] = function(...) n[name] = (n[name] or 0) + 1 return real(...) end
		end
	end
	return n
end
local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end

test("v3 anchors: in the wide window a visit to Trips moves none of its parts and does not anchor its side pane again", function()
	local w, _, W = driver()
	go(w, W, "Trips") go(w, W, "Drive") go(w, W, "Trips")
	local tr = W.UI.trips
	eq(tr.wide, true, "control: the page is wide")
	local parts = { tr.wrapCard, tr.shelfBtn }
	for _, cell in ipairs(tr.cells) do parts[#parts + 1] = cell end
	local moved, placed = count(parts, { "SetParent", "ClearAllPoints" }), count({ tr.side.holder }, { "ClearAllPoints", "SetPoint" })
	for _ = 1, 3 do
		go(w, W, "Drive", "console")
		eq(W.UI.Fold.IsUnfolded(), true, "control: the console is wide")
		go(w, W, "Trips")
		go(w, W, "Drive", "messages")
		eq(W.UI.Fold.IsUnfolded(), true, "control: the messages are wide")
		go(w, W, "Trips")
	end
	eq((placed.SetPoint or 0) + (placed.ClearAllPoints or 0), 0, "the side pane's page stays anchored as it is")
	for _ = 1, 2 do -- (the crew's page is narrow: there the pane slides out and in)
		go(w, W, "Drive", "crew")
		go(w, W, "Trips")
		W.UI.OpenSettings("bell") w:advance(1)
		W.UI.CloseSettings(true)
		go(w, W, "Ride")
		go(w, W, "Trips")
	end
	eq(moved.SetParent, nil, "no part changes its parent")
	eq(moved.ClearAllPoints, nil, "nor is one taken off its place")
	ok(H.visible(tr.cells[1]) and H.visible(tr.side.card) and H.visible(tr.rows[1]), "and all of it is on screen")
	done(w)
end)

test("v3 anchors: the window got narrow on another page: Trips has its parts in its one column again, and wide in the pane", function()
	local w, _, W = driver()
	go(w, W, "Trips") go(w, W, "Drive")
	local tr = W.UI.trips
	local function inPane()
		local at = tr.cells[1]
		while at do
			if at == tr.side.card then return true end
			at = at:GetParent()
		end
		return false
	end
	W.UI.WindowWide(false) w:advance(2)
	eq(inPane(), true, "nothing moves while nobody looks")
	go(w, W, "Trips")
	eq(W.UI.Fold.IsUnfolded(), false, "control: narrow")
	eq(tr.wide, false)
	eq(inPane(), false)
	ok(H.visible(tr.cells[1]), "the milestones are in the page")
	W.UI.WindowWide(true) w:advance(2)
	eq(tr.wide, true)
	eq(inPane(), true)
	ok(H.visible(tr.cells[1]))
	go(w, W, "Drive", "crew")
	eq(W.UI.Fold.IsUnfolded(), false, "control: the crew page is narrow")
	eq(inPane(), true, "nothing moves while nobody looks")
	go(w, W, "Trips")
	eq(inPane(), true)
	done(w)
end)

-- every way down through the anchors from the window: a frame that hangs on another by two points is two ways
local function ways(client, root)
	local down, all, i = {}, { client.env.UIParent }, 1
	while all[i] do
		for _, c in ipairs(S[all[i]].children or {}) do all[#all + 1] = c end
		i = i + 1
	end
	local points = 0
	for _, f in ipairs(all) do
		for _, p in ipairs(S[f].points or {}) do
			points = points + 1
			if p.rel then
				local list = down[p.rel] or {}
				down[p.rel] = list
				list[#list + 1] = f
			end
		end
	end
	local seen = {}
	local function from(f)
		if seen[f] == 0 then error("anchors in a ring") end
		if seen[f] then return seen[f] end
		seen[f] = 0
		local n = 1
		for _, c in ipairs(down[f] or {}) do n = n + from(c) end
		seen[f] = n
		return n
	end
	return from(root), points
end

test("v3 anchors: going round all the pages adds no anchors, and the ways down from the window stay few", function()
	local w, d, W = driver()
	local was, had
	for round = 1, 4 do
		go(w, W, "Ride")
		for _, screen in ipairs({ "console", "crew", "messages", "earnings" }) do
			go(w, W, "Drive", screen)
			go(w, W, "Trips")
		end
		W.UI.OpenSettings("bell") w:advance(1)
		W.UI.CloseSettings(true)
		go(w, W, "Trips")
		local n, points = ways(d, W.UI.state.win)
		ok(n < 4000000, "ways down from the window: " .. n)
		if round > 2 then
			eq(points, had, "no more anchors after round " .. round)
			eq(n, was, "and no more ways")
		end
		was, had = n, points
	end
	done(w)
end)
