-- UI/Window.lua's header (from the garage's search): the same room for the header buttons and the same drag strip, with
-- fewer game calls: no table per look at the buttons, the window's width read only where the answer depends on it, and
-- a pushed page that is not visible is not walked for its back arrow.
local T = ...
local test, ok, eq, H = T.test, T.ok, T.eq, T.H
local Fit = dofile(T.dir .. "/lib/fit.lua")

local function openWindow()
	local w = Fit.freshWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080 })
	r.wide = true
	T.settle(w)
	r.W.db.coach = true
	r.W.UI.Toggle(true)
	w:advance(3)
	return w, r, r.W.UI, r.W.UI.state
end

-- the room as the rules say it (the top of UI/Window.lua): 16 at the edge, the buttons that count, 8 between
local function roomByRule(UI, ui, where)
	local wide = UI.Fold.IsUnfolded()
	if where == "side" and not wide then return 0 end
	if (where == nil) and wide then return 0 end
	local list = { ui.close, ui.gear, ui.phone and ui.phone.fold }
	local w, n = 16, 0
	for i = 1, (where == "x" and 1 or where == "plain" and 2 or 3) do
		local b = list[i]
		if b and (where == "most" or where == "plain" or i == 1 or b:IsShown()) then
			local bw = b:GetWidth()
			if where == "most" and i == 3 then bw = math.max(bw, 48) end
			w = w + bw + (n > 0 and 8 or 0)
			n = n + 1
		end
	end
	return w
end

local WHERE = { false, "side", "most", "plain", "x" }

local function sameRoom(UI, ui, what)
	for _, v in ipairs(WHERE) do
		local where = v or nil
		eq(UI.HeadRoom(where), roomByRule(UI, ui, where), what .. ": HeadRoom " .. tostring(where))
	end
end

test("perf header: the buttons' room follows the window's width and which buttons show", function()
	local w, r, UI, ui = openWindow()
	sameRoom(UI, ui, "open")
	ui.phone.fold:Click() w:advance(1) -- direct-click: flips the fold state; the room, not the click, is under test
	sameRoom(UI, ui, "the other width")
	ui.gear:Hide()
	sameRoom(UI, ui, "no cog")
	ui.close:Hide()
	sameRoom(UI, ui, "no x shown (it keeps its place)")
	T.clean(w)
end)

test("perf header: the window's width is read only where the answer depends on it, and no table is made", function()
	local w, r, UI, ui = openWindow()
	local reads, get = 0, ui.win.GetWidth
	ui.win.GetWidth = function(...) reads = reads + 1 return get(...) end
	UI.HeadRoom("most") UI.HeadRoom("plain") UI.HeadRoom("x")
	eq(reads, 0, "most, plain, x")
	UI.HeadRoom() UI.HeadRoom("side")
	eq(reads, 2, "the two that depend on it")
	ui.win.GetWidth = get
	collectgarbage("collect") collectgarbage("stop")
	local before = collectgarbage("count")
	for _ = 1, 200 do UI.HeadRoom("x") end
	local made = (collectgarbage("count") - before) * 1024 / 200
	collectgarbage("restart")
	ok(made < 16, "bytes made per look: " .. made)
	T.clean(w)
end)

test("perf header: the drag strip is cut for a visible back arrow as before, and a hidden page is not walked", function()
	local w, r, UI, ui = openWindow()
	local env = r.env
	local page = env.CreateFrame("Frame", nil, ui.win)
	page:SetAllPoints(ui.win)
	local back = env.CreateFrame("Button", nil, page)
	back:SetSize(32, 32)
	back:SetPoint("TOPLEFT", page, "TOPLEFT", 12, -12)
	back.wuberBackArrow = true
	local walks, children = 0, page.GetChildren
	page.GetChildren = function(...) walks = walks + 1 return children(...) end
	local plain = UI.HeadHit()
	UI.HeadPush(page)
	local cut = back:GetRight() - ui.win:GetLeft() + 8
	eq(UI.HeadHit(), cut, "the strip starts past the arrow")
	eq(ui.top.wuberHitLeft, cut, "and the strip's hit rect says so")
	ok(walks > 0, "a visible page is walked")
	page:Hide()
	walks = 0
	eq(UI.HeadPush(), false, "no page up")
	eq(UI.HeadHit(), plain, "as without the page")
	eq(walks, 0, "a hidden page is not walked")
	-- the lift over a sheet still finds a hidden page's arrow (it must be put back later)
	UI.HeadAbove(true)
	eq(back:GetFrameStrata(), "FULLSCREEN_DIALOG", "lifted")
	UI.HeadAbove(false)
	ok(walks > 0, "the lift walks every page")
	page:Show()
	eq(UI.HeadHit(), cut, "shown again: cut again")
	T.clean(w)
end)
