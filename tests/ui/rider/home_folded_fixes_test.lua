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
		W.Usual = function() return { dest = "Undercity", driverKey = "mia-test" } end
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
	return w, r, UI.state.screens.home
end

local function firstVisibleDriverRow(s)
	if not (s and s.rows and s.rows.rows) then return nil end
	for _, row in ipairs(s.rows.rows) do
		if row ~= s.mapHint and not row.off and row:IsShown() then return row end
	end
	return nil
end

-- (2.8.1) Ride home has more room: the empty stack and the two-row Group Finder card now fit side by side at 1080. These cases
-- are about a page too short for both, so the sheet is held lower (as on a smaller window): the handle's snap flag keeps
-- Home's refresh from placing it back.
local function lowerSheet(s, top)
	if s.grab then s.grab.snapping = true end
	s.sheet:ClearAllPoints()
	s.sheet:SetPoint("TOPLEFT", s.frame, "TOPLEFT", 0, -top)
	s.sheet:SetPoint("BOTTOMRIGHT", s.frame, "BOTTOMRIGHT", 0, 0)
end

test("05c home folded: Your usual + 3 For you suggestions keeps a full driver row in view and moves note to foot", function()
	local w, r, s = setupFoldedHome({ usual = true, forYou = true })
	ok(H.visible(s.usual), "Your usual card is shown")
	ok(H.visible(s.main), "Ride again main button is shown")
	eq(s.main.mode, "usual", "main button is in usual (Ride again) mode")
	Fit.expect(T, r, s.usual, { kinds = { "inside", "truncated" } })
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
	local compactH = s.usual:GetHeight()
	Fit.expect(T, r, s.usual, { kinds = { "inside", "truncated" } })
	ok(not s.usual.sub:IsShown(), "sub hidden when Ride again shows")

	-- Case 2: raid card takes the main button ("Request a summon") -> full Your usual card
	W.UI.RaidHere = function() return { runner = "Raidlead", place = "Molten Core", queued = false, summoners = { "Warlocka" } } end
	W.UI.RefreshNow()
	w:advance(1)
	eq(s.main.mode, "raid", "raid mode takes main button")
	ok(s.usual:GetHeight() > compactH, "full height grows above compact when raid takes main button: " .. tostring(s.usual:GetHeight()) .. " vs " .. tostring(compactH))
	Fit.expect(T, r, s.usual, { kinds = { "inside", "truncated" } })
	ok(s.usual.sub:IsShown(), "sub shown when raid takes main button")

	-- Case 3: raid clears -> back to compact one-line Your usual
	W.UI.RaidHere = function() return nil end
	W.UI.RefreshNow()
	w:advance(1)
	eq(s.main.mode, "usual", "back to Ride again mode")
	eq(s.usual:GetHeight(), compactH, "back to compact height")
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
	local w, r, s = setupFoldedHome({ usual = false, forYou = false })
	local sheetTop = s.sheet:GetTop()
	local headOffset = math.floor(sheetTop - s.header:GetTop() + 0.5)
	eq(headOffset, r.W.Mod("UI.Kit").LIST_TOP - 14, "full list heading sits at LIST_TOP - 14 (-114 until 2.8.1, -100 with the slimmer search and chips)")
	-- (2.8.1) a chip is drawn CHIP_H high, centred in its taller clickable row: the drawn chip is what the gap is about
	local Kit = r.W.Mod("UI.Kit")
	local gap = s.chips:GetBottom() + (Kit.CHIP_ROW_H - Kit.CHIP_H) / 2 - s.header:GetTop()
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

test("05c home folded: s.rows.onLayout repositions deferred For you, listFoot, and content height when rows wrap", function()
	-- Case A: without Your usual (listFoot directly under s.rows)
	local w1, _, s1 = setupFoldedHome({ usual = false, forYou = false })
	ok(s1.rows and s1.rows:IsShown(), "Case A: driver rows shown")
	ok(s1.listFoot and s1.listFoot:IsShown(), "Case A: listFoot shown")
	ok(type(s1.rows.onLayout) == "function", "Case A: s.rows.onLayout is wired")
	local row1 = firstVisibleDriverRow(s1)
	ok(row1 ~= nil, "Case A: first driver row exists")
	local beforeH = s1.rows:GetHeight()
	-- Simulate a driver row growing 18 px taller when its sub-line wraps on a later layout pass
	row1:SetHeight((row1:GetHeight() or 56) + 18)
	local newRowsH = beforeH + 18
	s1.rows:SetHeight(newRowsH)
	s1.rows.height = newRowsH
	if type(s1.rows.onLayout) == "function" then s1.rows:onLayout(newRowsH) end
	ok(s1.rows:GetBottom() >= s1.listFoot:GetTop() - 0.5,
		("Case A: s.rows bottom (%.1f) stays at or above s.listFoot top (%.1f) after row wrap"):format(
			s1.rows:GetBottom() or 0, s1.listFoot:GetTop() or 0))
	ok(s1.content:GetBottom() <= s1.listFoot:GetBottom() + 0.5,
		("Case A: s.content bottom (%.1f) contains s.listFoot bottom (%.1f)"):format(
			s1.content:GetBottom() or 0, s1.listFoot:GetBottom() or 0))
	eq(#w1.errors, 0, "Case A: no Lua errors: " .. table.concat(w1.errors, "; "))
	T.clean(w1)

	-- Case B: with Your usual + 3 For you suggestions (deferForYou: For you then listFoot under s.rows)
	local w2, _, s2 = setupFoldedHome({ usual = true, forYou = true })
	ok(s2.rows and s2.rows:IsShown(), "Case B: driver rows shown")
	ok(s2.forYou and s2.forYou:IsShown(), "Case B: deferred For you shown")
	ok(s2.listFoot and s2.listFoot:IsShown(), "Case B: listFoot shown")
	ok(type(s2.rows.onLayout) == "function", "Case B: s.rows.onLayout is wired")
	local beforeH2 = s2.rows:GetHeight()
	local newRowsH2 = beforeH2 + 22
	s2.rows:SetHeight(newRowsH2)
	s2.rows.height = newRowsH2
	if type(s2.rows.onLayout) == "function" then s2.rows:onLayout(newRowsH2) end
	ok(s2.rows:GetBottom() >= s2.forYou:GetTop() - 0.5,
		("Case B: s.rows bottom (%.1f) stays above deferred s.forYou top (%.1f)"):format(
			s2.rows:GetBottom() or 0, s2.forYou:GetTop() or 0))
	ok(s2.forYou:GetBottom() >= s2.listFoot:GetTop() - 0.5,
		("Case B: deferred s.forYou bottom (%.1f) stays above s.listFoot top (%.1f)"):format(
			s2.forYou:GetBottom() or 0, s2.listFoot:GetTop() or 0))
	ok(s2.content:GetBottom() <= s2.listFoot:GetBottom() + 0.5,
		("Case B: s.content bottom (%.1f) contains s.listFoot bottom (%.1f)"):format(
			s2.content:GetBottom() or 0, s2.listFoot:GetBottom() or 0))
	eq(#w2.errors, 0, "Case B: no Lua errors: " .. table.concat(w2.errors, "; "))
	T.clean(w2)
end)

test("05c home folded: compact Your usual keeps long place and wide localized caption on one line clear of price", function()
	local w, r, s = setupFoldedHome({ usual = true, forYou = false })
	local u = s.usual
	ok(u and u:IsShown() and u.compact, "compact Your usual is shown")
	ok(not u.kicker:IsTruncated(), "compact Your usual English kicker is not truncated")
	u.kicker:SetText("Votre trajet habituel")
	u.title:SetText("Feathermoon Stronghold")
	u.price:SetText("125g 50s")
	u:SetCompact(true)
	ok(not u.kicker:IsTruncated(), "compact Your usual wide localized kicker is not truncated")
	local Hstate = H.state
	eq(Hstate[u.title].wrap, false, "compact u.title disables word wrap")
	eq(Hstate[u.kicker].wrap, false, "compact u.kicker disables word wrap")
	local uTop, uBot = u:GetTop(), u:GetBottom()
	local tTop, tBot = u.title:GetTop(), u.title:GetBottom()
	ok(tTop <= uTop + 0.5 and tBot >= uBot - 0.5,
		("compact u.title (%.1f..%.1f) stays inside 34 px card (%.1f..%.1f)"):format(tBot or 0, tTop or 0, uBot or 0, uTop or 0))
	local tRight = (u.title:GetLeft() or 0) + (u.title:GetWidth() or 0)
	local pLeft = u.price:GetLeft() or 0
	ok(tRight <= pLeft - 2, ("compact u.title right (%.1f) stays clear of u.price left (%.1f)"):format(tRight, pLeft))
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("05c home folded: belowGF + plain re-anchors e.title to -19 when preGfUnder is nil, keeps -15 when preGfUnder exists", function()
	-- Case 1: belowGF + plain with s.preGfUnder == nil -> plainTop changes 15 -> 19, e.title must re-anchor to -19
	-- (10c's one-button empty stack fits under a 1-row Group Finder card; the tall 2-row card triggers belowGF)
	local w, r, s = setupFoldedHome({ usual = true, forYou = false })
	local W, UI = r.W, r.W.UI
	W.drivers = {}
	W.db.stowOff = true -- nothing above the empty state in this case (with Stowaways on the Explore row stands there)
	gfOn(W)
	W.db.groupFinder = true
	W.GroupFinder.Pending = function() return true end
	W.GroupFinder.ExtraCount = function() return 999 end
	lowerSheet(s, 220)
	UI.RefreshNow()
	w:advance(1)

	local e = s.empty
	ok(e and e:IsShown(), "Case 1: empty state shown")
	ok(not e.disc:IsShown(), "Case 1: plain empty state hides disc")
	eq(s.preGfUnder, nil, "Case 1: preGfUnder is nil")
	eq(s.gfPushed, false, "Case 1: Group Finder card moved below empty stack (belowGF)")
	ok(s.gfFirst and s.gfFirst:IsShown(), "Case 1: Group Finder card is shown")
	ok(s.gfFirst:GetTop() < e:GetTop(), "Case 1: Group Finder card sits below empty stack")
	local titleOff1 = math.floor(e:GetTop() - e.title:GetTop() + 0.5)
	eq(titleOff1, 19, "Case 1: e.title re-anchored to -19 under e when plainTop changes 15 -> 19")
	local gapWithGF = s.header:GetBottom() - e.title:GetTop()

	-- Compare against no-Group-Finder plain empty state: gap under s.header must match
	W.db.groupFinder = false
	UI.RefreshNow()
	w:advance(1)
	local titleOffNoGF = math.floor(e:GetTop() - e.title:GetTop() + 0.5)
	eq(titleOffNoGF, 19, "Case 1 baseline: no-GF plain e.title anchored at -19")
	local gapNoGF = s.header:GetBottom() - e.title:GetTop()
	ok(math.abs(gapWithGF - gapNoGF) < 0.5,
		("Case 1: header-to-title gap with belowGF (%.1f) matches no-GF plain (%.1f)"):format(gapWithGF, gapNoGF))
	eq(#w.errors, 0, "Case 1: no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)

	-- Case 2: belowGF + plain with s.preGfUnder ~= nil (your bounty chip above) -> plainTop stays 15, e.title stays -15
	local w2, r2, s2 = setupFoldedHome({ usual = true, forYou = false })
	local W2, UI2 = r2.W, r2.W.UI
	W2.drivers = {}
	W2.db.stowOff = true
	gfOn(W2)
	W2.db.groupFinder = true
	W2.Bounty.Mine = function() return { place = "Gadgetzan", copper = 5000, at = os.time() - 120, left = 1680 } end
	lowerSheet(s2, 220)
	UI2.RefreshNow()
	w2:advance(1)

	local e2 = s2.empty
	ok(e2 and e2:IsShown(), "Case 2: empty state shown")
	ok(not e2.disc:IsShown(), "Case 2: plain empty state hides disc")
	ok(s2.preGfUnder ~= nil, "Case 2: preGfUnder is set (bounty chip above)")
	eq(s2.gfPushed, false, "Case 2: Group Finder card moved below empty stack (belowGF)")
	local titleOff2 = math.floor(e2:GetTop() - e2.title:GetTop() + 0.5)
	eq(titleOff2, 15, "Case 2: e.title stays at -15 when preGfUnder exists")
	eq(#w2.errors, 0, "Case 2: no Lua errors: " .. table.concat(w2.errors, "; "))
	T.clean(w2)
end)

test("05c home folded: 1-row Group Finder card stays above one-button empty stack without overlap or clipping", function()
	local w, r, s = setupFoldedHome({ usual = true, forYou = false })
	local W, UI = r.W, r.W.UI
	W.drivers = {}
	gfOn(W)
	W.db.groupFinder = true
	UI.RefreshNow()
	w:advance(1)

	local e = s.empty
	ok(e and e:IsShown(), "empty state shown")
	eq(s.gfPushed, true, "1-row Group Finder card stays above empty stack (no belowGF)")
	ok(s.gfFirst and s.gfFirst:IsShown(), "Group Finder card is shown")
	ok(s.gfFirst:GetBottom() >= e.title:GetTop() - 0.5,
		("Group Finder bottom (%.1f) sits at or above e.title top (%.1f)"):format(
			s.gfFirst:GetBottom() or 0, e.title:GetTop() or 0))
	ok(e.watch and e.watch:IsShown(), "Tell me when a driver opens is shown")
	ok(e.watch:GetBottom() >= s.clip:GetBottom() - 0.5,
		("e.watch bottom (%.1f) stays inside s.clip bottom (%.1f)"):format(
			e.watch:GetBottom() or 0, s.clip:GetBottom() or 0))
	ok(e.more and e.more:IsShown(), "More link is shown")
	ok(e.more:GetBottom() >= s.clip:GetBottom() - 0.5,
		("e.more bottom (%.1f) stays inside s.clip bottom (%.1f)"):format(
			e.more:GetBottom() or 0, s.clip:GetBottom() or 0))
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)
