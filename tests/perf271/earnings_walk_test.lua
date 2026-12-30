-- Wuber 2.7.1: the 168 squares of the Earnings map hold no word and no frame (3.0.0: the walks over the page's words that passed them by are
-- gone with the old page; the shared column lays the new one out).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function earn(scope, wide, size, simple)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Orgrimmar", screenW = size and size[1] or 1365, screenH = size and size[2] or 768 })
	T.settle(w)
	local W = a.W
	W.db.coach = true
	W.db.fold = { v = 1, pages = {}, narrow = false }
	W.SetAdvanced(simple ~= true)
	if not wide then W.UI.WindowWide(false) end
	T.openDrive(a)
	W.UI.ShowDrive("console") w:advance(1)
	for i = 1, 3 do
		W.Drive.LogRide(123456 * i, "Newcomer" .. i, "t", 100000)
		w:advance(1)
	end
	W.Driver.ShowScreen("earnings") w:advance(2)
	local s = W.UI.drive.screens.earnings
	s.scope = scope s.update() w:advance(1)
	s.scroll:ScrollTo(0, true) w:advance(0.6)
	return w, W, s
end

test("perf271 earnings: the heatmap's squares hold no word and no frame (what the lift's walk passes by)", function()
	for _, wide in ipairs({ false, true }) do
		local w, W, s = earn("me", wide)
		local heat = s.heat
		ok(heat and #heat.cells == 168, "the " .. (wide and "unfolded" or "folded") .. " heatmap has 168 squares")
		heat.cells[30]:GetScript("OnClick")(heat.cells[30]) w:advance(1) -- direct-click: the square's own script; this test looks at what the squares hold, not at the hit test
		s.update() w:advance(1)
		for _, b in ipairs(heat.cells) do
			eq(#({ b:GetChildren() }), 0, "a square has no child frame")
			for _, r in ipairs({ b:GetRegions() }) do
				ok(r:GetObjectType() ~= "FontString", "a square has no text")
			end
		end
		T.clean(w)
	end
end)
