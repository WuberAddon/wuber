-- What the big button says anew stays on its card in every language, with the longest name and price: the friend it offers, and the count of
-- others who owe (Wuber/Drive/Plan.lua). Drawn with the letter sizes of the layout check, as tests/v3_slots/button_words_test.lua does.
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

for _, loc in ipairs({ "enUS", "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }) do
	test("queue words: the offered friend, the count of who owes and the raid start fit the button in " .. loc, function()
		drawnIn(loc, function()
			local w = T.newWorld()
			if loc ~= "enUS" then w:setLocale(loc) end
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
			local big, plan = d.env.WuberDriveButton, W.Drive.Plan
			ok(W.Drive.Button.Docked(), "control: on the Drive tab")
			for _, c in ipairs({
				{ W.L["Add rider"] .. " · Bartholomewz", W.Lf("came with %s?", "Bartholomewz") },
				{ W.Lf("Waiting for %s's %s", "Bartholomewz", W.Money(1254567)) .. " (+4)", W.L["they open a trade with any of you and type the gold"] },
				{ W.Lf("Summon %s", "Bartholomewz"), W.L["you are dead"] .. " · " .. "Bartholomewz " .. W.Lf("owes %s", W.Money(1254567)) .. " (+4)" },
				{ W.L["Raid summons stopped"], W.L["Click here to start raid summons"] },
			}) do
				W.Drive.Plan = function(...)
					local p = plan(...)
					p.title, p.sub, p.here, p.below, p.titleSize = c[1], c[2], nil, nil, nil
					return p
				end
				W.Drive.Button.Refresh()
				w:advance(0.1)
				W.Drive.Button.Refresh()
				local card, t, s = H.rect(big), big.title, big.sub
				local e = big:GetEffectiveScale() / d.env.UIParent:GetEffectiveScale()
				local tr, sr = H.rect(t), H.rect(s)
				ok(tr.b + t:GetStringHeight() * e <= card.b + card.h + 0.1, c[1] .. ": the title stands above its card")
				-- (two lines over two of Korean or Chinese fill the card to its edge, with the count or without: no room is left for the bar)
				local bar = W.Locale.font and t:GetNumLines() == 2 and s:GetNumLines() == 2 and 0 or 3
				ok(sr.b + sr.h - s:GetStringHeight() * e >= card.b + bar * e - 0.1, c[1] .. ": the words under it end too low")
				ok(tr.b >= sr.b + sr.h - 0.1, c[1] .. ": the title is above the line under it")
				eq(t:IsTruncated(), false, c[1] .. ": nothing cut")
				eq(s:IsTruncated(), false, c[2] .. ": nothing cut")
			end
			eq(#w.violations, 0, "nothing blocked")
		end)
	end)
end
