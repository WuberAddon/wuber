-- Tests for 2.6.3 step 05c: folded Ride home fixes (screen-review ranks 1 and 14):
--   1. ListBar note moves from s.listBar to s.listFoot (shown with drivers/hidden, hidden on empty Home).
--   2. While the yellow "Ride again" button shows, "Your usual" draws as one compact line; when a raid card takes
--      the main button ("Request a summon"), "Your usual" draws as the full card (both ways).
--   3. Folded Home with "Your usual" and 3 "For you" suggestions keeps at least one full driver row inside s.clip.
--   4. Heading sits 4 px lower (-114 under chips on full list, -8 on Simple "Where to?"), chips still end above it,
--      and Simple "Where to?" with For you fits "Summon me" inside the folded window.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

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
		W.Usual = function() return { dest = "Undercity", driverKey = "mia-test" } end
	else
		W.Usual = function() return nil end
	end
	if opts.forYou then
		W.ForYou = function()
			return {
				{ kind = "handin", place = "Orgrimmar", count = 2, driver = { key = "bob-test", name = "Bob", service = "Bob", price = 5000 } },
				{ kind = "next", place = "Booty Bay", driver = { key = "vex-test", name = "Vex", service = "Vex", price = 10000 } },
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
	return w, r, UI.state.screens.home
end

local function firstVisibleDriverRow(s)
	if not (s and s.rows and s.rows.rows) then return nil end
	for _, row in ipairs(s.rows.rows) do
		if row ~= s.mapHint and not row.off and row:IsShown() then return row end
	end
	return nil
end

test("05c home folded: Your usual + 3 For you suggestions keeps a full driver row in view and moves note to foot", function()
	local w, r, s = setupFoldedHome({ usual = true, forYou = true })
	ok(H.visible(s.usual), "Your usual card is shown")
	ok(H.visible(s.main), "Ride again main button is shown")
	eq(s.main.mode, "usual", "main button is in usual (Ride again) mode")
	ok(s.usual:GetHeight() <= 40, "Your usual is compact one-line (h=" .. tostring(s.usual:GetHeight()) .. ")")
	ok(not s.usual.sub:IsShown(), "Your usual sub line is hidden in compact mode")
	ok(H.visible(s.usual.pin) and H.visible(s.usual.kicker) and H.visible(s.usual.title) and H.visible(s.usual.price),
		"compact Your usual keeps pin, caption, place and price visible")

	-- List note moved from s.listBar to s.listFoot
	eq(s.listBar.line, nil, "note line removed from s.listBar")
	ok(s.listFoot and s.listFoot.line and s.listFoot.line:IsShown(), "note line shown in s.listFoot")
	ok(#r:findText("Drivers set their own price and note. Wuber can't check them.", false, true) > 0, "note text visible")

	-- At least one full driver row stays inside s.clip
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

test("05c home folded: Ride again button both ways (compact when Ride again shows, full card when raid takes main)", function()
	local w, r, s = setupFoldedHome({ usual = true, forYou = false })
	local W = r.W
	-- Case 1: yellow Ride again button shows -> compact one-line Your usual
	eq(s.main.mode, "usual", "Ride again mode")
	ok(s.usual:GetHeight() <= 40, "compact height when Ride again shows: " .. tostring(s.usual:GetHeight()))
	ok(not s.usual.sub:IsShown(), "sub hidden when Ride again shows")

	-- Case 2: raid card takes the main button ("Request a summon") -> full Your usual card
	W.UI.RaidHere = function() return { runner = "Raidlead", place = "Molten Core", queued = false, summoners = { "Warlocka" } } end
	W.UI.RefreshNow()
	w:advance(1)
	eq(s.main.mode, "raid", "raid mode takes main button")
	ok(s.usual:GetHeight() >= 76, "full height when raid takes main button: " .. tostring(s.usual:GetHeight()))
	ok(s.usual.sub:IsShown(), "sub shown when raid takes main button")

	-- Case 3: raid clears -> back to compact one-line Your usual
	W.UI.RaidHere = function() return nil end
	W.UI.RefreshNow()
	w:advance(1)
	eq(s.main.mode, "usual", "back to Ride again mode")
	ok(s.usual:GetHeight() <= 40, "back to compact height: " .. tostring(s.usual:GetHeight()))
	ok(not s.usual.sub:IsShown(), "sub hidden again")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("05c home folded: without Your usual, For you stays above driver rows; empty Home hides listFoot note", function()
	local w, r, s = setupFoldedHome({ usual = false, forYou = true })
	ok(s.forYou and s.forYou:IsShown(), "For you shown")
	ok(s.rows and s.rows:IsShown(), "driver rows shown")
	ok(s.forYou:GetTop() > s.rows:GetTop(), "For you sits above driver rows when Your usual is not up")

	-- Empty Home hides the list note
	r.W.drivers = {}
	r.W.UI.RefreshNow()
	w:advance(1)
	ok(not (s.listFoot and s.listFoot.line and s.listFoot.line:IsShown()), "listFoot note hidden on empty Home")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("05c home folded: heading sits 4 px lower under place chips (rank 14) and Simple Where to? fits Summon me", function()
	-- Full list (Advanced)
	local w, _, s = setupFoldedHome({ usual = false, forYou = false })
	local sheetTop = s.sheet:GetTop()
	local headOffset = math.floor(sheetTop - s.header:GetTop() + 0.5)
	eq(headOffset, 114, "full list heading sits at -114 (4 px lower than -110)")
	local gap = s.chips:GetBottom() - s.header:GetTop()
	ok(gap >= 9.5, "place chips end at least 10 px above heading (gap=" .. tostring(gap) .. ")")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)

	-- Simple mode "Where to?" with 3 For you suggestions
	local w2, _, s2 = setupFoldedHome({ simple = true, usual = false, forYou = true })
	local wh = s2.where
	ok(wh and wh:IsShown(), "Simple Where to? view is shown")
	local whOffset = math.floor(wh:GetTop() - wh.heading:GetTop() + 0.5)
	eq(whOffset, 8, "Where to? heading sits at -8 (4 px lower than -4)")
	ok(wh.go and wh.go:IsShown(), "Summon me button is shown")
	ok(wh.go:GetBottom() >= s2.sheet:GetBottom(), "Summon me sits inside folded sheet")
	ok(wh.go:GetBottom() > wh.allBtn:GetTop(), "Summon me sits above See all drivers")
	eq(#w2.errors, 0, "no Lua errors: " .. table.concat(w2.errors, "; "))
	T.clean(w2)
end)
