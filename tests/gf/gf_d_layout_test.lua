-- Group Finder (group D): folded Home, nobody online, the setting on: the search row at the top must not push the empty
-- state's "Ask for a summon" (the usual place's bounty) past the bottom of the page. The layout checker's engine reads the rects.
-- Setting off: no Group Finder element on Home and no C_LFGList call.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local parts = assert(loadfile(H.root .. "/tests/v3_home/parts.lua"))(H) -- (3.0.0: the parts by their old names)
local gfOn = dofile(T.dir .. "/lib/group_finder_on.lua")
local E = assert(loadfile(H.root .. "/tests/layout/engine.lua"))(H)

local function setup(on, tall)
	local untag = E.tag({ Wuber = H.ADDONS.Wuber })
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080, saved = { Wuber = { coach = true, tipsOn = false, newsSeen = "9.9.9" } } })
	gfOn(c.W)
	w:advance(15)
	local W, UI = c.W, c.W.UI
	W.Usual = function() return { dest = "Ironforge" } end
	if on then W.db.groupFinder = true end
	if tall then -- the tallest the card gets: the search row with its reason line, and the count line
		W.GroupFinder.Pending = function() return true end
		W.GroupFinder.ExtraCount = function() return 999 end
	end
	if W.Char then W.Char().frontDoor = true end
	UI.Toggle(true)
	w:advance(3)
	if UI.EndCoach then UI.EndCoach(); w:advance(0.5) end
	W.db.fold = { v = 1, pages = {}, narrow = true }
	UI.Fold.Apply()
	w:advance(2)
	UI.Show("home")
	w:advance(2)
	UI.Refresh(true)
	w:advance(1)
	untag()
	return w, c, W, UI
end

local function rect(f)
	local l, b, wd, ht = f:GetRect()
	return { l = l or 0, b = b or 0, w = wd or 0, h = ht or 0, t = (b or 0) + (ht or 0) }
end

test("gf d-1: folded Home, nobody online, setting on, the tallest card: Tell me when a driver opens lies fully inside the visible page", function()
	local w, c, W, UI = setup(true, true)
	local s = UI.state.screens.home
	ok(H.visible(s.parts.group), "the search row shows")
	local e = parts(c.env)(s)
	ok(H.visible(e.watch), "Tell me when a driver opens shows")
	local b, clip, page = rect(e.watch), rect(s.clip), rect(s.main:GetParent())
	ok(b.b >= page.b - 0.5, ("Tell me when a driver opens ends %.1f below the page's bottom"):format(page.b - b.b))
	ok(b.t <= clip.b + 0.5, "it stands under the list, which never covers it (3.0.0)")
	local g = rect(s.parts.group)
	ok(g.b >= clip.b - (tonumber(UI.state.scrollMax) or 0) - 0.5, "the Group Finder card is reachable by scrolling")
	local bad = {}
	for _, p in ipairs(E.check(c) or {}) do
		local key = tostring(p.key or "") .. " " .. tostring(p.what or "") .. " " .. tostring(p.detail or "")
		-- (the light in the page's corner lies behind everything: tests/layout/allow.lua says the same)
		if key:find("Home.lua", 1, true) and not key:find("HomeMap.lua:%d+ canvas") and not key:find("(Effects.lua) light", 1, true) then bad[#bad + 1] = tostring(p.kind) .. ": " .. key end
	end
	eq(#bad, 0, "layout problems in Home: " .. table.concat(bad, " | "))
	T.clean(w)
end)

test("gf d-2: setting off: no Group Finder element on Home, no C_LFGList call, Ask for a summon under More", function()
	local w, c, W, UI = setup(false)
	local s = UI.state.screens.home
	eq(s.parts.group, nil, "no Group Finder frames built")
	local e = parts(c.env)(s)
	c:scrollIntoView(e.more)
	w:advance(0.5)
	c:clickOn(e.more)
	w:advance(0.5)
	ok(H.visible(e.bountyGo), "Ask for a summon shows under More")
	eq(#(w.lfg and w.lfg.calls or {}), 0, "C_LFGList calls")
	T.clean(w)
end)
