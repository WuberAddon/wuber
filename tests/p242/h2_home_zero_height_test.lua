-- p242 group H, follow-up G1 (an outside review of H24-14): the empty Home's room rule must never count the title or the
-- line as shorter than one line. A label whose font has not loaded yet reports a height of 0 (GetStringHeight), and
-- 0 is a number, so "or 17" never applied: the stack looked shorter than it draws, the round icon stayed and the
-- OpenMap line was let in, so the stack ran into the 12 above Ping drivers. Swept: the first refresh with both
-- heights 0 (no bounty, the OpenMap line wanting room), the same with your bounty's row up, and the refresh after the
-- font loads (the real heights again).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local parts = assert(loadfile(H.root .. "/tests/v3_home/parts.lua"))(H) -- (3.0.0: the parts by their old names)

-- (3.0.0: the page is a column. The gold button stands in its foot, where the list never reaches; the parts stand one under the other)
local STACK = { "title", "line", "more" }

local function setup(pin)
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080, saved = { Wuber = { coach = true } } })
	w:advance(15)
	local W, UI = c.W, c.W.UI
	UI.Toggle(true)
	w:advance(3)
	W.db.fold = { v = 1, pages = {}, narrow = true }
	UI.Fold.Apply()
	w:advance(2)
	UI.Show("home")
	w:advance(2)
	if pin then
		UI.SetSearch(pin)
		w:advance(1)
		ok(UI.PinBounty(pin, 5000), "the bounty for " .. pin .. " is pinned")
		UI.SetSearch("")
		w:advance(1)
	end
	return w, c, W, UI
end

local function rect(f)
	local l, b, wd, ht = f:GetRect()
	return { b = b or 0, t = (b or 0) + (ht or 0) }
end

local function stackClear(c, label)
	local s = c.W.UI.state.screens.home
	local e = parts(c.env)(s)
	ok(H.visible(e.watch), label .. ": main button shows")
	ok(H.visible(e.more), label .. ": More link shows")
	local p = rect(e.watch)
	ok(rect(s.clip).b >= p.t - 0.5, label .. ": the list ends over the main button")
	local over, name
	for _, k in ipairs(STACK) do
		local f = e[k]
		ok(f:IsVisible(), label .. ": " .. k .. " is there")
		local r = rect(f)
		if over then ok(over >= r.t - 0.5, ("%s: %s starts %.1f under %s, on its words"):format(label, k, over - r.t, name)) end
		-- a label with no height yet still draws one line
		local _, px = nil, 0
		if f.GetFont then _, px = f:GetFont() end
		over, name = math.min(r.b, r.t - (px or 0)), k
	end
end

-- the title and the line report 0 (font not loaded) on one refresh; returns a function that brings the real heights back
local function zeroHeights(e)
	local title, line = e.title, e.line
	local t0, s0 = title.GetStringHeight, line.GetStringHeight
	title.GetStringHeight = function() return 0 end
	line.GetStringHeight = function() return 0 end
	return function()
		title.GetStringHeight, line.GetStringHeight = t0, s0
	end
end

test("p242 H2: G1: a title and line reporting height 0 (font not loaded) still leave the stack above Ping drivers", function()
	local w, c, W, UI = setup(nil)
	local e = parts(c.env)(UI.state.screens.home)
	local back = zeroHeights(e)
	UI.Refresh(true)
	w:advance(0.1) -- (a refresh runs on the next frame)
	stackClear(c, "heights 0")
	eq(e.title:GetText(), "No drivers online", "the title reads the same")
	back()
	UI.Refresh(true)
	w:advance(1)
	stackClear(c, "font loaded")
	T.clean(w)
end)

-- the same with your bounty's row up (152 of the list's 238): the OpenMap line was let in on the short room too
test("p242 H2: G1: heights 0 with your bounty's row up: the stack still ends above Ping drivers", function()
	local w, c, W, UI = setup("Orgrimmar")
	local e = parts(c.env)(UI.state.screens.home)
	local back = zeroHeights(e)
	UI.Refresh(true)
	w:advance(0.1) -- (a refresh runs on the next frame)
	stackClear(c, "bounty, heights 0")
	back()
	UI.Refresh(true)
	w:advance(1)
	stackClear(c, "bounty, font loaded")
	T.clean(w)
end)
