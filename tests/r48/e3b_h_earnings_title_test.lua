-- Event 3b, group H (E3b-05): the Earnings page's title is the big one (display, 28) drawn on the page under the
-- header bar's back chevron, and the page's scroll area starts below it. Other Screens users keep the heading title
-- beside the chevron. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function world()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	return a, a.W.Driver, a.W.Theme
end

test("e3b-h: the Earnings title is a page's heading beside the back button, and the scroll area starts under it", function()
	local a, D, Th = world()
	local s = D.screens.earnings(a.env.UIParent)
	eq(s.title.wuberPx, Th.SIZE.heading, "the title is a heading, as on every page (3.0.0)")
	eq(s.title:GetText(), "Earnings", "the same word")
	s.frame:SetAllPoints(a.env.UIParent)
	s.update()
	ok(s.title:GetLeft() >= s.back:GetRight(), "beside the back button")
	ok(s.scroll:GetTop() <= math.min(s.title:GetBottom(), s.back:GetBottom()) + 0.5, "the scroll area starts under both")
end)

-- guard: the earnings page already kept its scroll top on the base; this is the neighbouring path of the title fix
test("e3b-h: guard: the Earnings page keeps its scroll top under the title when it sets the scroll area again", function()
	local a, D = world()
	local s = D.screens.earnings(a.env.UIParent)
	s.frame:SetAllPoints(a.env.UIParent)
	local before = s.scroll:GetTop()
	s.frame:Show()
	s.update()
	local after = s.scroll:GetTop()
	eq(after, before, "the scroll top did not move back up under the title")
end)

-- guard: the other driver screens already kept the small header title on the base; this is the neighbouring path
test("e3b-h: guard: the other driver screens keep the small title in the header bar", function()
	local a, D, Th = world()
	local s = D.screens.crew(a.env.UIParent)
	eq(s.title.wuberPx, Th.SIZE.heading, "Your crew keeps the heading size")
	ok(s.scroll:GetTop() <= s.title:GetBottom() and s.scroll:GetTop() <= s.back:GetBottom(), "and its scroll area starts under it")
end)
