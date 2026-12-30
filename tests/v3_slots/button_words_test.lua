-- The words on the big button stay on its card: with the longest price and the longest names, where the title takes two lines, and with a big
-- title over two and three lines.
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
	test("button words: the longest price and the biggest title in " .. loc .. " stay on the card", function()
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
			local two = "Stranglethorn Vale, Stranglethorn Vale, Orgrimmar"
			local three = two .. ", Stranglethorn Vale, Stranglethorn Vale"
			for _, c in ipairs({ { W.Lf("Waiting for %s's %s", "Bartholomewz", price), "Stranglethorn Vale" }, { W.Lf("Accept %s from %s", price, "Bartholomewz"), "Stranglethorn Vale" },
				{ W.Lf("Summon %s", "Dan"), two }, { W.L["CLICK THE PORTAL"], two }, { W.L["CLICK THE PORTAL"], three } }) do
				local title = c[1]
				W.Drive.Plan = function(...)
					local p = plan(...)
					p.title, p.sub, p.here, p.below, p.titleSize = title, c[2], nil, nil, nil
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
				if c[2] ~= "Stranglethorn Vale" then eq(s:GetNumLines(), c[2] == two and 2 or 3, "control: the lines under " .. title) end
				if loc == "deDE" and t:GetNumLines() == 2 then eq(big.wordsAt, 3, "German: where the title stood before") end
				ok(top <= card.b + card.h + 0.1, ("%s: the title stands %.1f above its card"):format(title, top - card.b - card.h))
				-- (three lines of Chinese under a title fill the card to its edge: no room is left for the bar)
				local bar = c[2] == three and loc ~= "deDE" and 0 or 3
				ok(bottom >= card.b + bar * e - 0.1, ("%s: the words under it end %.1f too low"):format(title, card.b + bar * e - bottom))
				ok(tr.b >= sr.b + sr.h - 0.1, title .. ": the title is above the line under it")
			end
			eq(lines, 2, "control: the lines of the longer title")
			eq(#w.violations, 0, "nothing blocked")
		end)
	end)
end

-- (the review of the Drive page) a title over two lines touched the card's edge, and in Russian the line along the bottom ran through the words
for _, loc in ipairs({ "enUS", "deDE", "ruRU", "zhTW" }) do
	test("button words: a title over two lines has air above it and below in " .. loc, function()
		drawnIn(loc, function()
			local w = T.newWorld()
			if loc ~= "enUS" then w:setLocale(loc) end
			local d = T.driver(w, T.ANITA, { spot = "Orgrimmar", screenW = 1920 / 1080 * 768, screenH = 768, physW = 1920, physH = 1080 })
			T.settle(w)
			local W = d.W
			W.db.coach, W.db.sizeAsked = true, true
			W.Char().wizard = true
			w:advance(2)
			W.UI.Toggle(true)
			w:advance(1)
			W.UI.SelectTab("Drive")
			w:advance(1.5)
			local big, plan, two = d.env.WuberDriveButton, W.Drive.Plan, 0
			local function air(what, least)
				w:advance(0.1)
				W.Drive.Button.Refresh()
				local card, t, s = H.rect(big), big.title, big.sub
				local e = big:GetEffectiveScale() / d.env.UIParent:GetEffectiveScale()
				local tr, sr = H.rect(t), H.rect(s)
				local above = (card.b + card.h - tr.b) / e - t:GetStringHeight()
				local below = (sr.b + sr.h - card.b) / e - s:GetStringHeight()
				if s:GetNumLines() == 2 then two = two + 1 end
				ok(above >= 2.9, ("%s: %.1f above the title"):format(what, above))
				ok(below >= (least or 5.9), ("%s: %.1f from the words to the card's edge, the line there takes 3"):format(what, below))
				ok(t.wuberPx >= 14, what .. ": the title is no smaller than the words under it")
			end
			air("closed")
			W.Driver.SetOnline(true)
			w:advance(2)
			air("open")
			W.Drive.Plan = function(...)
				local p = plan(...)
				p.title, p.sub = W.Lf("Waiting for %s's %s", "Eve", W.Money(20000)), W.L["they open a trade with any of you and type the gold"]
				p.here, p.below, p.titleSize, p.color = nil, nil, nil, "alert"
				return p
			end
			air("waiting for the gold")
			ok(big.bar:IsShown(), "control: the line along the bottom shows")
			W.UI.Toggle(false)
			w:advance(1)
			ok(not W.Drive.Button.Docked(), "control: it floats")
			air("floating, waiting for the gold", 10)
			local words = "Stranglethorn Vale, Stranglethorn Vale, Orgrimmar, Stranglethorn Vale, Stranglethorn Vale"
			W.Drive.Plan = function(...)
				local p = plan(...)
				p.title, p.sub, p.here, p.below, p.titleSize, p.color = W.Lf("Summon %s", "Dan"), words, nil, nil, nil, "alert"
				return p
			end
			w:advance(0.1)
			W.Drive.Button.Refresh()
			local card, t, s, e = H.rect(big), big.title, big.sub, big:GetEffectiveScale() / d.env.UIParent:GetEffectiveScale()
			eq(s:GetNumLines(), 3, "control: three lines, floating")
			local above = (card.b + card.h - H.rect(t).b) / e - t:GetStringHeight()
			local below = (H.rect(s).b + H.rect(s).h - card.b) / e - s:GetStringHeight()
			ok(above >= 0, ("floating, three lines: %.1f above the title"):format(above))
			ok(below >= 5, ("floating, three lines: %.1f from the words to the card's edge"):format(below))
			ok(two >= 1, "control: two lines under a title")
			W.Drive.Plan = plan
		end)
	end)
end

test("button words: dark words of a light theme have no shadow, light words keep theirs", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	local W = d.W
	local b = d.env.WuberDriveButton
	local function shadow(theme, want)
		W.Theme.SetTheme(theme)
		w:advance(1.5)
		for _, name in ipairs({ "title", "sub" }) do
			W.Theme.SetFont(b[name], "body") -- (a refit sets the font again: the shadow must not come back with it)
			local _, _, _, a = b[name]:GetShadowColor()
			eq(a, want, ("%s: the shadow of the %s"):format(theme, name))
		end
	end
	shadow("classic", 0.45)
	shadow("daylight", 0)
	shadow("classic", 0.45)
	eq(#w.violations, 0, "nothing blocked")
end)
