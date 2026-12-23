-- tests/speed/script_run_test.lua: no single script run of Wuber grows past its budget.
-- The game stops a script that runs too long in one go ("script ran too long"). tests/lib/runmeter.lua counts the work
-- of each single run in the fake game (addon instructions, widget calls, widgets made; counters, no clock) and
-- tests/speed/runs.lua lists the player paths and what the costliest run of each may cost. Also here: the three places
-- that did far more in one go than they needed to, each held to what it does now:
--   * the text refresh after every animation walked all of Wuber's text and set a whole hidden window's strings again in one go
--   * the first open of the window built Settings inside the same script as Home's cards
--   * the search for a place clear of the action bars tried every edge against every edge against every bar
-- Print the table of every path: lua5.1 tools/script-runs.lua
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local M = dofile(T.dir .. "/lib/runmeter.lua")(H)
local Runs = dofile(T.dir .. "/speed/runs.lua")
local Scenes = dofile(T.dir .. "/speed/scenes.lua")

test("script runs: the meter counts one run's own work, an inner script belongs to the outer run, and close puts the fake game back", function()
	local w, c = Scenes.world(H, {})
	local env = c.env
	local protect, setPoint = H.protect, H.classes.Frame.SetPoint
	local sess = M.open(c)
	local r0 = sess:run("nothing", function() end)
	eq(r0.api, 0, "an empty run makes no widget calls")
	eq(r0.new, 0, "an empty run makes no widgets")
	local shows = 0
	local r = sess:run("three frames", function()
		for i = 1, 3 do
			local f = env.CreateFrame("Frame", nil, env.UIParent)
			f:Hide()
			f:SetScript("OnShow", function(self) shows = shows + 1 self:SetAlpha(0.5) end)
			f:SetSize(10, 10)
			f:SetPoint("CENTER")
			f:Show()
		end
	end)
	eq(r.new, 3, "three frames made")
	eq(shows, 3, "the OnShow scripts ran")
	-- Hide, SetScript, SetSize, SetPoint, Show and the OnShow's SetAlpha, three times: the inner script is part of the run
	ok(r.api >= 18 and r.api <= 30, "widget calls of the run, its OnShow scripts included: " .. r.api)
	eq(sess.n, 2, "two runs counted, the OnShow scripts are not runs of their own")
	local timer
	env.C_Timer.After(0, function() timer = true end)
	w:advance(0.2)
	ok(timer, "the timer ran")
	ok(sess.n > 2, "a timer the fake game runs is a run")
	sess:close()
	ok(H.protect == protect, "close puts H.protect back")
	ok(H.classes.Frame.SetPoint == setPoint, "close puts the widget methods back")
	ok(debug.gethook() == nil, "close takes the hook away")
	T.clean(w)
end)

test("script runs: the costliest single run of every player path is inside its budget (tests/speed/runs.lua)", function()
	local out = Runs.play(H, M)
	eq(out.errors, 0, "Lua errors while the paths played")
	ok(#out >= 45, "the paths played: " .. #out)
	for _, p in ipairs(out) do
		local b, r = Runs.BUDGET[p.id], p.r
		ok(b, "a budget for the path " .. p.id .. " (" .. p.label .. ")")
		if b then
			local where = p.id .. " (" .. p.label .. "; its costliest run: " .. tostring(r.where) .. ")"
			ok(r.ops <= b.ops, where .. " ran " .. r.ops .. " addon instructions in one go, budget " .. b.ops)
			ok(r.api <= b.api, where .. " made " .. r.api .. " widget calls in one go, budget " .. b.api)
			ok(r.new <= b.new, where .. " made " .. r.new .. " widgets in one go, budget " .. b.new)
			ok(r.cost <= Runs.CEILING, where .. " costs " .. math.floor(r.cost) .. " in one go, the ceiling for any path is " .. Runs.CEILING)
		end
	end
end)

-- every Wuber string with the frame among its first 16 parents: what the refresh set again before it walked down from the frame
local function stringsUnder(Th, frame)
	local set, n = {}, 0
	for fs in pairs(Th.allText) do
		local p, k = fs, 0
		while p and k < 16 do
			if p == frame then
				set[fs] = true
				n = n + 1
				break
			end
			local good, parent = pcall(p.GetParent, p)
			p = good and parent or nil
			k = k + 1
		end
	end
	return set, n
end
-- notes every string T.RefreshOne sets again; returns the set and a function that puts T.RefreshOne back
local function watchRefresh(Th)
	local got, one = {}, Th.RefreshOne
	Th.RefreshOne = function(fs)
		got[fs] = (got[fs] or 0) + 1
		return one(fs)
	end
	return got, function() Th.RefreshOne = one end
end

test("script runs: a hidden window's text refresh sets its strings again a few each frame, and none is skipped", function()
	local w, c = Scenes.world(H, {})
	local Th, UI = c.W.Theme, c.W.UI
	UI.Toggle(true) w:advance(3)
	UI.Toggle(false) w:advance(3)
	local win = c.env.WuberFrame
	ok(not win:IsShown(), "the window is shut")
	eq(Th.RefreshWaiting(), 0, "nothing waits before the refresh")
	local want, n = stringsUnder(Th, win)
	ok(n > 300, "the window holds hundreds of strings: " .. n)
	local got, back = watchRefresh(Th)
	local sess = M.open(c)
	local r = sess:run("RefreshTextUnder", function() Th.RefreshTextUnder(win) end)
	-- before: every one of them in this one run (about 21,800 widget calls)
	ok(r.api <= 4000, "the refresh itself, the window hidden: " .. M.line(r))
	ok(next(got) == nil, "no hidden string is set again in the call itself")
	ok(Th.RefreshWaiting() >= n, "they wait for their turn: " .. Th.RefreshWaiting() .. " of " .. n)
	sess:reset()
	w:advance(2)
	local worst = sess:worst("api")
	sess:close()
	back()
	eq(Th.RefreshWaiting(), 0, "none waits two seconds later")
	local missing = 0
	for fs in pairs(want) do if not got[fs] then missing = missing + 1 end end
	eq(missing, 0, "every string under the window was set again")
	for fs, times in pairs(got) do
		if times > 1 then error("a string was set again " .. times .. " times for one refresh: " .. tostring(fs:GetText()), 0) end
	end
	ok(worst and worst.api <= 4000, "the costliest run while they were set again: " .. M.line(worst))
	T.clean(w)
end)

test("script runs: a shown window's text refresh sets the strings on screen again at once, the hidden ones in their turn", function()
	local w, c = Scenes.world(H, {})
	local Th, UI = c.W.Theme, c.W.UI
	UI.Toggle(true) w:advance(3)
	local win = c.env.WuberFrame
	local want = stringsUnder(Th, win)
	local shown, hidden = 0, 0
	for fs in pairs(want) do if fs:IsVisible() then shown = shown + 1 else hidden = hidden + 1 end end
	ok(shown > 50 and hidden > 50, "strings on screen and hidden ones: " .. shown .. " and " .. hidden)
	local got, back = watchRefresh(Th)
	Th.RefreshTextUnder(win)
	local late = 0
	for fs in pairs(want) do
		if fs:IsVisible() and not got[fs] then late = late + 1 end
	end
	eq(late, 0, "every string on screen is set again in the call itself")
	ok(Th.RefreshWaiting() >= hidden, "the hidden ones wait: " .. Th.RefreshWaiting() .. " of " .. hidden)
	-- asked again while they wait: each still waits once
	local waiting = Th.RefreshWaiting()
	Th.RefreshTextUnder(win)
	eq(Th.RefreshWaiting(), waiting, "a second refresh adds no string twice")
	w:advance(2)
	back()
	eq(Th.RefreshWaiting(), 0, "none waits two seconds later")
	local missing = 0
	for fs in pairs(want) do if not got[fs] then missing = missing + 1 end end
	eq(missing, 0, "every string under the window was set again")
	T.clean(w)
end)

test("script runs: one small frame's text refresh does not walk all of Wuber's text", function()
	local w, c = Scenes.world(H, {})
	local Th, UI = c.W.Theme, c.W.UI
	UI.Toggle(true) w:advance(3)
	-- a string on screen that sits deepest: its parent is a small frame (a card's label holder, a chip)
	local best, depth
	for fs in pairs(Th.allText) do
		if fs:IsVisible() and fs.GetObjectType and fs:GetObjectType() == "FontString" then
			local p, k = fs:GetParent(), 0
			while p do p, k = p:GetParent(), k + 1 end
			local text = tostring(fs:GetText() or "")
			if not depth or k > depth or (k == depth and text < tostring(best:GetText() or "")) then best, depth = fs, k end
		end
	end
	ok(best, "a string on screen")
	local frame = best:GetParent()
	local got, back = watchRefresh(Th)
	local sess = M.open(c)
	local r = sess:run("RefreshTextUnder", function() Th.RefreshTextUnder(frame) end)
	sess:close()
	back()
	ok(got[best], "the frame's own string was set again")
	-- before: every Wuber string was asked for its parents, about 7,700 widget calls however small the frame
	ok(r.api <= 1500, "one small frame's refresh: " .. M.line(r))
	T.clean(w)
end)

-- the Wuber lines whose alpha change the game would not draw (tests/ui/alpha_test.lua): none may come from a late build
local function heldAlpha(w)
	local out = {}
	for line in pairs(w.alphaKept or {}) do
		if line:find("^Wuber/") and not (H.alphaKnown or {})[line] then out[#out + 1] = line end
	end
	table.sort(out)
	return table.concat(out, ", ")
end

test("script runs: the window's first open does not build Settings in the same script, it is built once the opening animation has ended, and Settings asked for at once still opens", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080 })
	T.settle(w)
	local UI, st = r.W.UI, r.W.Mod("UI.Settings.Rows").st
	ok(st.panel == nil, "no Settings panel at login")
	local sess = M.open(r)
	local run = sess:run("the first open", function() UI.Toggle(true) end)
	ok(st.panel == nil, "the first open did not build Settings in its own script")
	-- before: about 55,000 widget calls and 3,000 widgets in this one run (40 drivers on Home); a quiet Home is far less
	ok(run.new <= 1500, "widgets made by the first open itself: " .. M.line(run))
	sess:reset()
	-- while the window's opening animation plays the game drops a change of a texture's alpha: no build in there
	local anims, playing = UI.state.win.wuberAnims, false
	for _, ag in pairs(anims or {}) do if ag:IsPlaying() then playing = true end end
	ok(playing, "the opening animation is playing after the first open")
	w:advance(0.1)
	ok(st.panel == nil, "Settings is not built while the opening animation plays")
	w:advance(0.9)
	sess:close()
	ok(st.panel ~= nil, "Settings is built a moment after the first open")
	for _, ag in pairs(anims or {}) do ok(not ag:IsPlaying(), "the opening animation has ended by then") end
	eq(heldAlpha(w), "", "Wuber lines whose alpha change the game would not draw, the late build included")
	local panel = st.panel
	UI.OpenSettings()
	ok(UI.SettingsShown(), "Settings opens")
	ok(st.panel == panel, "and it is the panel built then, not a second one")
	T.clean(w)

	-- the cog pressed in the very frame the window first opens: Settings builds itself there and then
	local w2 = T.newWorld()
	local r2 = T.rider(w2, T.TESTCHAR, { screenW = 1920, screenH = 1080 })
	T.settle(w2)
	local UI2, st2 = r2.W.UI, r2.W.Mod("UI.Settings.Rows").st
	UI2.Toggle(true)
	UI2.OpenSettings()
	ok(st2.panel ~= nil and UI2.SettingsShown(), "Settings asked for in the same frame as the first open shows")
	-- that build runs under the opening animation: every texture's alpha is set once, so none is dropped
	eq(heldAlpha(w2), "", "Wuber lines whose alpha change the game would not draw, Settings built while the window opens")
	local panel2 = st2.panel
	w2:advance(1)
	ok(st2.panel == panel2, "the frame after does not build it a second time")
	ok(UI2.SettingsShown(), "Settings still shows")
	T.clean(w2)
end)

-- UI.ClearOfHud as it was before (every left/right edge x every top/bottom edge x every box), from the same boxes:
-- the chat with a gap of 14, the bars with 10, the avoid boxes with 8 (Wuber/UI/Toasts.lua: HUD.chat, HUD.gap)
local function clearOfHudBefore(UI, sw, sh, l, b, w, h, avoid)
	local list = {}
	local c = UI.ChatBox(nil)
	if c then list[1] = { c[1] - 14, c[2] + 14, c[3] - 14, c[4] + 14, 2 } end
	for _, k in ipairs(UI.HudBoxes()) do list[#list + 1] = { k[1] - 10, k[2] + 10, k[3] - 10, k[4] + 10, 1 } end
	local soft = #list
	for _, a in ipairs(avoid or {}) do list[#list + 1] = { a[1] - 8, a[2] + 8, a[3] - 8, a[4] + 8, 0 } end
	local function covered(x, y)
		local sum = 0
		for i, k in ipairs(list) do
			local cw = math.min(x + w, k[2]) - math.max(x, k[1])
			local ch = math.min(y + h, k[4]) - math.max(y, k[3])
			if cw > 0.01 and ch > 0.01 then
				if i > soft then return nil end
				sum = sum + cw * ch * k[5]
			end
		end
		return sum
	end
	local here = covered(l, b)
	if here == 0 then return l, b, false, true end
	local xs, ys = { l, 0, sw - w }, { b, 0, sh - h }
	for _, k in ipairs(list) do
		xs[#xs + 1], xs[#xs + 2] = k[2], k[1] - w
		ys[#ys + 1], ys[#ys + 2] = k[4], k[3] - h
	end
	local best, bc, bx, by
	for _, px in ipairs(xs) do
		local x = math.max(0, math.min(sw - w, px))
		for _, py in ipairs(ys) do
			local y = math.max(0, math.min(sh - h, py))
			local cc = covered(x, y)
			local d = math.abs(x - l) + math.abs(y - b)
			if cc and (not bc or cc < bc - 0.5 or (cc <= bc + 0.5 and d < best)) then best, bc, bx, by = d, cc, x, y end
		end
	end
	if not bc or (here and bc >= here - 0.5) then return l, b, false, false end
	return bx, by, true, bc == 0
end

test("script runs: the place clear of the action bars is the same place as before for 150 made-up bar layouts, found in far fewer steps", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080 })
	T.settle(w)
	local env, UI = c.env, c.W.UI
	local sw, sh = env.UIParent:GetWidth(), env.UIParent:GetHeight()
	-- its own numbers (the game's random numbers differ between machines)
	local seed = 20261212
	local function rnd(n)
		seed = (seed * 1103515245 + 12345) % 2147483648
		return math.floor(seed / 65536) % n
	end
	local bars = {}
	for i, name in ipairs(Runs.BARS) do bars[i] = rawget(env, name) or env.CreateFrame("Frame", name, env.UIParent) end
	local moved, stuck = 0, 0
	for round = 1, 150 do
		local n = 3 + rnd(#bars - 2)
		for i, fr in ipairs(bars) do
			fr:ClearAllPoints()
			if i <= n then
				local bw, bh = 60 + rnd(540), 20 + rnd(60)
				if rnd(4) == 0 then bw, bh = bh, bw end -- an upright bar
				fr:SetSize(bw, bh)
				fr:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", rnd(math.floor(sw - bw)), rnd(math.floor(sh - bh)))
				fr:Show()
			else
				fr:Hide()
			end
		end
		local bw, bh = 120 + rnd(500), 60 + rnd(700)
		local l, b = rnd(math.floor(sw - bw)), rnd(math.floor(sh - bh))
		local avoid
		if rnd(3) == 0 then
			local al, ab = rnd(1500), rnd(700)
			avoid = { { al, al + 200 + rnd(200), ab, ab + 200 + rnd(300) } }
		end
		local el, eb, em, ec = clearOfHudBefore(UI, sw, sh, l, b, bw, bh, avoid)
		local gl, gb, gm, gc = UI.ClearOfHud(l, b, bw, bh, avoid)
		local what = ("layout %d (%d bars, a %d x %d box at %d, %d%s)"):format(round, n, bw, bh, l, b, avoid and ", one box to avoid" or "")
		ok(math.abs(el - gl) < 0.001 and math.abs(eb - gb) < 0.001, what .. ": the place was " .. el .. ", " .. eb .. " and is " .. gl .. ", " .. gb)
		eq(gm, em, what .. ": moved")
		eq(gc, ec, what .. ": clear")
		if gm then moved = moved + 1 else stuck = stuck + 1 end
	end
	ok(moved >= 40 and stuck >= 5, "the layouts test both a box that moves and one that stays: " .. moved .. " and " .. stuck)
	-- the cost: 29 bars and a box that has to move (before: about 3,900,000 addon instructions in one go)
	for _, fr in ipairs(bars) do fr:Hide() end
	Runs.bars(c)
	local sess = M.open(c)
	local r = sess:run("ClearOfHud", function() UI.ClearOfHud(60, 30, 500, 700) end)
	sess:close()
	ok(r.ops <= 150000, "29 bars: " .. M.line(r))
	T.clean(w)
end)

-- (20 before, then 30: 37, the page has the new head with its way back, and its sheet is made of more pictures; version 3)
test("script runs: demand1 first open builds at most 40 widgets when empty, and lazy-creates s.empty", function()
	local w, c = Scenes.world(H, {})
	c.W.UI.Toggle(true) w:advance(1)
	c.W.UI.SelectTab("Drive") w:advance(1)
	local sess = M.open(c)
	local r = sess:run("demand1 empty", function() c.W.Driver.ShowScreen("demand") end)
	sess:close()
	ok(r.new <= 40, "empty demand1 new widgets <= 40 (got " .. r.new .. "): " .. M.line(r))
	local s = c.W.UI.drive.screens.demand
	ok(s and s.empty and s.empty:IsShown(), "s.empty created and shown when empty")
	T.clean(w)

	local w2, c2 = Scenes.world(H, {})
	c2.W.Bounty.Demand = function()
		return { { place = "Gadgetzan", riders = 3, low = 5000, high = 10000, newest = 120 } }
	end
	c2.W.UI.Toggle(true) w2:advance(1)
	c2.W.UI.SelectTab("Drive") w2:advance(1)
	local sess2 = M.open(c2)
	local r2 = sess2:run("demand1 1 row", function() c2.W.Driver.ShowScreen("demand") end)
	sess2:close()
	local s2 = c2.W.UI.drive.screens.demand
	ok(s2 and s2.empty == nil, "s.empty is not created when demand has rows")
	-- (36, then 45 with 47 allowed: 68, the place is a card of the new shape, cut in nine pictures, with a pill in it; version 3, opened by
	-- hand, once a login)
	ok(r2.new <= 72, "non-empty demand1 new widgets <= 72 (got " .. r2.new .. "): " .. M.line(r2))
	T.clean(w2)
end)

-- (189 when written: the page has room for five places, and thirty make no row more)
test("script runs: What riders want builds five rows for thirty places, and other places take the rows that are there", function()
	local w, c = Scenes.world(H, {})
	local places = {}
	local function fill(name) for i = 1, 30 do places[i] = { place = name .. i, riders = 31 - i, low = 5000, high = 10000, newest = 120 } end end
	fill("Place ")
	c.W.Bounty.Demand = function() return places end
	c.W.UI.Toggle(true) w:advance(1)
	c.W.UI.SelectTab("Drive") w:advance(1)
	local sess = M.open(c)
	local r = sess:run("demand1 30 rows", function() c.W.Driver.ShowScreen("demand") end)
	sess:close()
	ok(r.new <= 200, "thirty places: new widgets <= 200 (got " .. r.new .. "): " .. M.line(r))
	w:advance(3)
	local before = #c.widgets
	fill("Other ")
	c.W.Driver.Refresh(true)
	w:advance(2)
	eq(table.concat(c:visibleTexts(), " "):find("Other 1", 1, true) ~= nil, true, "the other places are shown")
	eq(#c.widgets - before, 0, "and nothing new was made for them")
	T.clean(w)
end)
