-- The Daylight sweep's overlap rule (tests/layout/daylight.lua D.overlapTop) and the fake pack's text banners
-- (tests/lib/fakes_daylight.lua M.banners) on a made-up screen: a Wuber card drawn over a shown Daylight banner is
-- reported ("daylight" kind); the same card elsewhere, or over a banner that is hidden, is not.
-- Run by the suite (lua tests/run.lua "daylight sweep"). The sweep itself: WUBER_LAYOUT_DAYLIGHT=1 (or =banners) lua tools/layout-check.lua ...
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local S = H.state
local root = T.root or (H.root)
local E = assert(loadfile(root .. "/tests/layout/engine.lua"))(H)
local D = assert(loadfile(root .. "/tests/layout/daylight.lua"))(H, E, root)
local Daylight = dofile(root .. "/tests/lib/fakes_daylight.lua")

local function screen()
	local w = T.newWorld()
	local c = w:addClient("Lay Out", { spot = "Orgrimmar", class = "MAGE", addons = {}, allowMissing = true, screenW = 1000, screenH = 800 })
	return w, c
end

-- a card the engine counts as Wuber's, hung from UIParent like a toast or a moment card
local function card(c, point, x, y)
	local f = H.createFrame(c, "Frame", "WuberTestCard", c.env.UIParent)
	f:SetSize(300, 100)
	f:SetPoint(point, c.env.UIParent, point, x, y)
	S[f].lcTag = "Wuber"
	return f
end

test("daylight sweep: a Wuber card over a shown Daylight banner is reported, elsewhere or over a hidden one it is not", function()
	local w, c = screen()
	Daylight.banners(H, c, true)
	local f = card(c, "TOP", 0, -140) -- the spot of the game's error line (-122, 512 wide) and of the zone title
	local hits = D.overlapTop(c)
	ok(#hits > 0, "a card at the top centre sits over a Daylight banner")
	local names = {}
	for _, h in ipairs(hits) do
		eq(h.kind, "daylight", "the kind")
		eq(h.what, "WuberTestCard", "the Wuber frame")
		names[h.detail:match("over (%S+)$")] = true
	end
	ok(names.DaylightUIErrorText, "it names the error line")
	f:ClearAllPoints()
	f:SetPoint("BOTTOM", c.env.UIParent, "BOTTOM", 0, 20)
	eq(#D.overlapTop(c), 0, "the same card at the bottom is clear of the banners")
	f:ClearAllPoints()
	f:SetPoint("TOP", c.env.UIParent, "TOP", 0, -140)
	Daylight.banners(H, c, false)
	eq(#D.overlapTop(c), 0, "banners that are not shown take no room")
end)

test("daylight sweep: the banners are the sizes and spots of DaylightUI_QoL (error line 512x66 at -122, level-up 520x104)", function()
	local w, c = screen()
	local fs = Daylight.banners(H, c, true)
	local byName = {}
	for _, f in ipairs(fs) do byName[S[f].name] = f end
	eq(byName.DaylightUIErrorText:GetWidth(), 512, "error line width")
	eq(byName.DaylightUIErrorText:GetHeight(), 66, "error line height")
	eq(byName.DaylightUILevelUp:GetWidth(), 520, "level-up width")
	eq(byName.DaylightUILevelUp:GetHeight(), 104, "level-up height")
	eq(byName.DaylightUIErrorText:GetTop(), c.env.UIParent:GetTop() - 122, "error line sits 122 under the top")
end)
