-- The words on the big button stay on its card with the longest price and the longest names, where the title then takes two lines.
-- A line of Chinese or Korean is drawn taller than its letters' size; German is the control: it fitted before and stands where it stood.
-- Drawn with the letter sizes of the layout check (tools/preview/textlayout.lua), at 1920 x 1080.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local TL = dofile(H.root .. "/tools/preview/textlayout.lua")
local FitKnown = assert(loadfile(H.root .. "/tools/layout-check.lua"))("--fit-lib")

local function drawnIn(loc, fn)
	local was = { H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH }
	H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP = TL, 1080 / 768, "round", "round"
	TL.STRETCH = 1 + (FitKnown.STRETCH[loc] or 0) / 100
	TL.LF.installCaseModel()
	local good, err = pcall(fn)
	H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH = was[1], was[2], was[3], was[4], was[5]
	TL.LF.removeCaseModel()
	if not good then error(err, 0) end
end

for _, loc in ipairs({ "zhTW", "zhCN", "koKR", "deDE" }) do
	test("button words: the longest price in " .. loc .. " stays on the card", function()
		drawnIn(loc, function()
			local w = T.newWorld()
			w:setLocale(loc)
			local d = T.driver(w, T.ANITA, { spot = "Orgrimmar", screenW = 1920 / 1080 * 768, screenH = 768, physW = 1920, physH = 1080 })
			T.settle(w)
			local W = d.W
			W.db.coach, W.db.sizeAsked = true, true
			W.Char().wizard = true
			W.Driver.SetOnline(true)
			w:advance(2)
			W.UI.Toggle(true)
			w:advance(1)
			W.UI.SelectTab("Drive")
			w:advance(1.5)
			local big, plan, lines = d.env.WuberDriveButton, W.Drive.Plan, 1
			ok(W.Drive.Button.Docked(), "control: on the Drive tab")
			local price = W.Money(1254567)
			for _, title in ipairs({ W.Lf("Waiting for %s's %s", "Bartholomewz", price), W.Lf("Accept %s from %s", price, "Bartholomewz") }) do
				W.Drive.Plan = function(...)
					local p = plan(...)
					p.title, p.sub, p.here, p.below, p.titleSize = title, "Stranglethorn Vale", nil, nil, nil
					return p
				end
				W.Drive.Button.Refresh()
				w:advance(0.1)
				W.Drive.Button.Refresh()
				local card, t, s = H.rect(big), big.title, big.sub
				local e = big:GetEffectiveScale() / d.env.UIParent:GetEffectiveScale()
				local tr, sr = H.rect(t), H.rect(s)
				local top, bottom = tr.b + t:GetStringHeight() * e, sr.b + sr.h - s:GetStringHeight() * e
				lines = math.max(lines, t:GetNumLines())
				ok(top <= card.b + card.h + 0.1, ("%s: the title stands %.1f above its card"):format(title, top - card.b - card.h))
				ok(bottom >= card.b + 3 * e - 0.1, ("%s: the line under it runs %.1f into the bar"):format(title, card.b + 3 * e - bottom))
				ok(tr.b >= sr.b + sr.h - 0.1, title .. ": the title is above the line under it")
			end
			eq(lines, 2, "control: the lines of the longer title")
			if loc == "deDE" then eq(big.wordsAt, 3, "German: where the title stood before") end
			eq(#w.violations, 0, "nothing blocked")
		end)
	end)
end
