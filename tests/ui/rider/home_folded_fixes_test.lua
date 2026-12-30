-- Ride home in the folded window: what a screen review asked for in 2.6.3 (its ranks 1 and 14), asked again on the page of 3.0.0:
--   1. the list note stands in the list's foot, not over the drivers, and not where nobody is listed;
--   2. "Your usual" is the gold "Ride again" button; when a raid card takes that button, and gives it back, the button follows;
--   3. with a usual and three "For you" suggestions at least one full driver row is in view;
--   4. the heading, the search and the drivers never touch; "Where to?" in Simple mode has its "Summon me" inside the window;
--   5. a list that grows later pushes what stands under it down; the Group Finder's row, your bounty and the empty page's words stand
--      one under the other.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local gfOn = dofile(T.dir .. "/lib/group_finder_on.lua")
local Fit = dofile(T.dir .. "/lib/fit.lua")

local function setupFoldedHome(opts)
	opts = opts or {}
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, {
		spot = "Orgrimmar",
		screenW = 1920,
		screenH = 1080,
		saved = { Wuber = { coach = true, advanced = opts.simple ~= true, suggestions = true, groupFinder = false } },
	})
	T.settle(w)
	local W, UI = r.W, r.W.UI
	if W.SetAdvanced then W.SetAdvanced(opts.simple ~= true) end
	W.drivers = {
		["bob-test"] = { name = "Bob", key = "bob-test", dest = "Orgrimmar", price = 5000, state = "open", team = 3, service = "Bob", heard = r.env.GetTime() },
		["vex-test"] = { name = "Vex", key = "vex-test", dest = "Booty Bay", price = 10000, state = "open", team = 3, service = "Vex", heard = r.env.GetTime() },
		["mia-test"] = { name = "Mia", key = "mia-test", dest = "Undercity", price = 5000, state = "open", team = 3, service = "Mia", heard = r.env.GetTime() },
	}
	if opts.usual then
		W.Usual = function() return { dest = "Undercity", driverKey = "mia-test", count = 3 } end
	else
		W.Usual = function() return nil end
	end
	if opts.forYou then
		W.ForYou = function()
			return {
				{ kind = "handin", place = "Orgrimmar", count = 2, driver = { key = "bob-test", name = "Bob", service = "Bob", price = 5000, state = "open" } },
				{ kind = "next", place = "Booty Bay", driver = { key = "vex-test", name = "Vex", service = "Vex", price = 10000, state = "open" } },
				{ kind = "quests", place = "Tanaris", count = 4, driver = nil },
			}
		end
	else
		W.ForYou = function() return {} end
	end
	UI.Toggle(true)
	w:advance(3)
	W.db.fold = { v = 1, pages = {}, narrow = true }
	UI.Fold.Apply()
	w:advance(2)
	UI.state.homeList = opts.homeList == true
	UI.Show("home")
	w:advance(2)
	UI.RefreshNow()
	w:advance(1)
	local s = dofile(T.dir .. "/v3_home/named.lua")(W) -- (what the parts of the list are called, before and after the new list is joined)
	s.W = W
	return w, r, s
end

local function firstVisibleDriverRow(s)
	for _, d in ipairs(s.data.list) do
		local row = s.W.UI.state.cards[d.key]
		if row and H.visible(row) then return row end
	end
	return nil
end

-- each part starts under the one before it
local function inOrder(parts)
	for i = 2, #parts do
		local over, under = parts[i - 1], parts[i]
		ok(H.visible(over[2]) and H.visible(under[2]), over[1] .. " and " .. under[1] .. " show")
		ok(over[2]:GetBottom() >= under[2]:GetTop() - 0.5,
			("%s ends at %.1f, over %s at %.1f"):format(over[1], over[2]:GetBottom(), under[1], under[2]:GetTop()))
	end
end

test("05c home folded: Your usual + 3 For you suggestions keeps a full driver row in view, with the note in the foot", function()
	local w, r, s = setupFoldedHome({ usual = true, forYou = true })
	ok(H.visible(s.main), "Ride again main button is shown")
	eq(s.main.mode, "usual", "main button is in usual (Ride again) mode")
	Fit.expect(T, r, s.main, { kinds = { "inside", "truncated" } })
	eq(s.listBar and s.listBar.line, nil, "no note in s.listBar")
	ok(s.listFoot and s.listFoot.line and s.listFoot.line:IsShown(), "note line shown in s.listFoot")
	ok(#r:findText("Drivers set their own price and note.", false, true) > 0, "note text visible")
	local row1 = firstVisibleDriverRow(s)
	ok(row1 ~= nil, "at least one driver row exists")
	if row1 then
		local clipTop, clipBot = s.clip:GetTop(), s.clip:GetBottom()
		local rTop, rBot = row1:GetTop(), row1:GetBottom()
		ok(rTop <= clipTop + 0.5, "driver row 1 top (" .. tostring(rTop) .. ") is inside clip top (" .. tostring(clipTop) .. ")")
		ok(rBot >= clipBot - 0.5, "driver row 1 bottom (" .. tostring(rBot) .. ") is inside clip bottom (" .. tostring(clipBot) .. ")")
	end
	ok(s.forYou and s.forYou:IsShown(), "For you suggestions still shown")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("05c home folded: Ride again button both ways (a raid card takes the main button, and gives it back)", function()
	local w, r, s = setupFoldedHome({ usual = true, forYou = false })
	local W = r.W
	eq(s.main.mode, "usual", "Ride again mode")
	W.UI.RaidHere = function() return { runner = "Raidlead", place = "Molten Core", queued = false, summoners = { "Warlocka" } } end
	W.UI.RefreshNow()
	w:advance(1)
	eq(s.main.mode, "raid", "raid mode takes main button")
	Fit.expect(T, r, s.main, { kinds = { "inside", "truncated" } })
	Fit.expect(T, r, s.parts.raid, { kinds = { "inside", "truncated" } })
	W.UI.RaidHere = function() return nil end
	W.UI.RefreshNow()
	w:advance(1)
	eq(s.main.mode, "usual", "back to Ride again mode")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("05c home folded: For you leaves the drivers in view; empty Home hides listFoot note", function()
	local w, r, s = setupFoldedHome({ usual = false, forYou = true })
	ok(s.forYou and s.forYou:IsShown(), "For you shown")
	ok(s.rows and s.rows:IsShown(), "driver rows shown")
	local row1 = firstVisibleDriverRow(s)
	ok(row1 and row1:GetBottom() >= s.clip:GetBottom() - 0.5 and row1:GetTop() <= s.clip:GetTop() + 0.5, "a full driver row in view")
	r.W.drivers = {}
	r.W.UI.RefreshNow()
	w:advance(1)
	ok(not H.visible(s.listFoot.line), "listFoot note hidden on empty Home")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("05c home folded: heading, search and place chips stand clear of each other (rank 14) and Simple Where to? fits Summon me", function()
	local w, r, s = setupFoldedHome({ usual = false, forYou = false })
	inOrder({ { "the heading", s.header }, { "the search", s.search }, { "the place chips", s.chips }, { "the drivers", s.rows } })
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)

	-- Simple mode "Where to?" with 3 For you suggestions
	local w2, r2, s2 = setupFoldedHome({ simple = true, usual = false, forYou = true })
	local wh = s2.where
	ok(wh and wh:IsShown(), "Simple Where to? view is shown")
	local whOffset = math.floor(wh:GetTop() - wh.heading:GetTop() + 0.5)
	eq(whOffset, 8, "Where to? heading sits at -8 (4 px lower than -4)")
	ok(wh.go and wh.go:IsShown(), "Summon me button is shown")
	ok(wh.go:GetBottom() >= s2.frame:GetBottom(), "Summon me sits inside the folded page")
	ok(wh.go:GetBottom() > wh.allBtn:GetTop(), "Summon me sits above See all drivers")
	eq(#w2.errors, 0, "no Lua errors: " .. table.concat(w2.errors, "; "))
	T.clean(w2)
end)

test("05c home folded: rows that wrap later push the list's foot and For you down", function()
	for _, case in ipairs({ { "alone", false, 18 }, { "with Your usual and For you", true, 22 } }) do
		local w, _, s = setupFoldedHome({ usual = case[2], forYou = case[2] })
		ok(H.visible(s.rows) and s.listFoot:IsShown(), case[1] .. ": driver rows and the foot shown")
		ok(type(s.rows.onLayout) == "function" or s.rowsFound, case[1] .. ": s.rows.onLayout is wired")
		-- a driver row grew taller: its line under the name wraps on a later layout pass
		local row1 = firstVisibleDriverRow(s)
		local note = row1.sub or row1.title
		ok(note, case[1] .. ": the row has words")
		local before = s.rows:GetHeight()
		local high = row1.GetHeight(row1) + case[3]
		row1:SetHeight(high)
		if s.rows.onLayout then
			s.rows.height = before + case[3]
			s.rows:SetHeight(before + case[3])
			s.rows:onLayout(before + case[3])
		else -- (the new list: the page's column asks its parts again when words come late, the list asks its rows)
			function row1.Fit(self) self:SetHeight(high) return high end
			s.column:Layout()
			ok(s.rows:GetHeight() >= before + case[3] - 0.5, case[1] .. ": the list grew with its row")
		end
		w:advance(0.3)
		local parts = { { "the drivers", s.rows } }
		parts[#parts + 1] = { "the list's foot", s.listFoot }
		if case[2] then parts[#parts + 1] = { "For you", s.forYou } end
		for i = 2, #parts do
			ok(parts[i - 1][2]:GetBottom() >= parts[i][2]:GetTop() - 0.5, case[1] .. ": " .. parts[i - 1][1] .. " ends over " .. parts[i][1])
		end
		ok(s.content:GetBottom() <= parts[#parts][2]:GetBottom() + 0.5, case[1] .. ": the page is long enough for them")
		eq(#w.errors, 0, case[1] .. ": no Lua errors: " .. table.concat(w.errors, "; "))
		T.clean(w)
	end
end)

test("05c home folded: Ride again keeps a long place and a high price whole, in French too", function()
	local w, r, s = setupFoldedHome({ usual = true, forYou = false })
	local W = r.W
	local d = W.drivers["mia-test"]
	d.dest, d.price = "Feathermoon Stronghold", 1255000
	r.player.money = 2000000 -- (the gold for it)
	W.Usual = function() return { dest = "Feathermoon Stronghold", driverKey = "mia-test", count = 3 } end
	W.UI.RefreshNow()
	w:advance(1)
	eq(s.main.mode, "usual", "Ride again shows")
	local words = s.main.label:GetText()
	ok(words:find("Feathermoon Stronghold", 1, true) and words:find("125g 50s", 1, true), "the place and the price: " .. words)
	eq(H.truncation(s.main.label), nil, "whole")
	Fit.expect(T, r, s.main, { kinds = { "inside", "truncated" } })
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("05c home folded: the Group Finder's row, your bounty and the empty page's words stand one under the other", function()
	for _, case in ipairs({ { "one row", false, false }, { "the tallest row", true, false }, { "the tallest row and your bounty", true, true } }) do
		local w, r, s = setupFoldedHome({ usual = true, forYou = false })
		local W, UI = r.W, r.W.UI
		W.drivers = {}
		W.db.stowOff = true
		gfOn(W)
		W.db.groupFinder = true
		if case[2] then
			W.GroupFinder.Pending = function() return true end
			W.GroupFinder.ExtraCount = function() return 999 end
		end
		if case[3] then W.Bounty.Mine = function() return { place = "Gadgetzan", copper = 5000, at = os.time() - 120, left = 1680 } end end
		UI.RefreshNow()
		w:advance(1)
		local parts = {}
		for _, id in ipairs(s.data.order) do
			local part = s.parts[id]
			if part and H.visible(part) and (id == "bounty" or id == "group" or id == "empty" or id == "more") then parts[#parts + 1] = { id, part } end
		end
		eq(#parts, case[3] and 4 or 3, case[1] .. ": all of them show")
		inOrder(parts)
		eq(s.main.mode, "tell", case[1] .. ": Tell me when a driver opens")
		ok(H.visible(s.main) and s.main:GetTop() <= s.clip:GetBottom() + 0.5, case[1] .. ": the button stands under them, where the list does not reach")
		if not case[2] then ok(s.parts.more:GetBottom() >= s.clip:GetBottom() - 0.5, case[1] .. ": More is in view") end
		eq(#w.errors, 0, case[1] .. ": no Lua errors: " .. table.concat(w.errors, "; "))
		T.clean(w)
	end
end)
