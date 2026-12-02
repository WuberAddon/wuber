-- Red-team e: at a 1024x768 game window the Settings lines that tell a driver what other players can see are cut
-- short. In-process version: first what Wuber itself picks at that window (the size and the fold) in a real world,
-- then the layout checker's measure (tests/layout/probe.lua, measured text widths) at that size.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function pick(sw, sh)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", screenW = sw, screenH = sh })
	T.settle(w)
	w:advance(5)
	local UI = r.W.UI
	UI.Toggle(true)
	w:advance(3)
	UI.OpenSettings()
	w:advance(2)
	local s = r.env.WuberFrame:GetScale()
	local width = r.env.WuberFrame:GetWidth()
	T.clean(w)
	return s, width
end

-- guard: the control that shows the situation is reachable (it passes before and after the fix)
test("rt e: Wuber itself picks size 1.15 at 1024x768 and the folded page, where the driver lines are judged", function()
	local s, width = pick(1024, 768)
	ok(math.abs(s - 1.15) < 0.011, "the size Wuber picks at 1024x768 is the usual 1.15, got " .. s)
	ok(width < 700, "the window is one pane wide (folded) at 1024x768: " .. width)
end)

local function notCut(cfg)
	local probe = assert(loadfile(H.root .. "/tests/layout/probe.lua"))(H)
	local hits = probe(cfg, { "settings_invite" }, "^Rows%.lua:%d+", "cut")
	local said = {}
	for _, h in ipairs(hits) do said[#said + 1] = h.shot .. " " .. tostring(h.what) end
	eq(table.concat(said, "; "), "", "no line is cut short")
end

test("rt e: the driver-visibility lines on Settings are not cut short at 1024x768", function() notCut("1024x768@1.15,ui1") end)
test("rt e: the driver-visibility lines on Settings are not cut short at 1366x768", function() notCut("1366x768@1.15,ui1") end)
