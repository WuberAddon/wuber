-- Cases taken out of tests/r56/bounty_centre_test.lua when version 3 was split up: they look at the screens of the part "home" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local parts = assert(loadfile(H.root .. "/tests/v3_home/parts.lua"))(H)
local TL = dofile(H.root .. "/tools/preview/textlayout.lua")

local function check(loc, scale)
	local was = { H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP }
	H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP = TL, 1080 / 768, "round", "round"
	if loc ~= "enUS" then TL.LF.installCaseModel() end
	local good, err = pcall(function()
		local w = T.newWorld({ seed = tonumber(os.getenv("WUBER_LIST_SEED") or "") })
		local opts = { screenW = 1920 / 1080 * 768, screenH = 768, physW = 1920, physH = 1080,
			saved = { Wuber = { coach = false, advanced = true, scale = scale, scaleV = 2 } } }
		if loc ~= "enUS" then
			opts.locale = loc
			opts.saved.Wuber.languageTest = true
			opts.prepare = function(env) env.GetLocale = function() return loc end end
		end
		local r = T.rider(w, T.TESTCHAR, opts)
		w:advance(15)
		r.W.Usual = function() return { dest = "Ratchet" } end
		r.W.AlreadyAt = function() return nil end
		r.W.UI.Toggle(true); w:advance(3)
		r.W.UI.EndCoach(); w:advance(1)
		r.W.UI.Show("home"); w:advance(3)
		r.W.UI.Refresh(true); w:advance(2)
		local e = parts(r.env)(r.W.UI.state.screens.home)
		r:clickOn(e.more); w:advance(1)
		local b = e.bountyGo
		local at = loc .. " x" .. scale .. ": "
		ok(H.visible(b), at .. "Ask for a summon shows under More")
		if loc ~= "enUS" then ok(b.title:GetText() ~= "Ask for a summon", at .. "the label is translated") end
		local br, ir, lr = H.rect(b), H.rect(b.lead), H.rect(b.title)
		local u = br.w / b:GetWidth() -- screen units in one of the button's
		local words = b.title:GetStringWidth() * u
		ok(words > 0 and words <= lr.w + u, at .. "the words fit their box")
		eq(H.truncation(b.title), nil, at .. "the words are not cut")
		-- (3.0.0) it is a row like the others: the coin at the left, the words after it
		ok(ir.l + ir.w <= lr.l - 4 * u, at .. "the coin is left of the words, not on them")
		ok(lr.l - (ir.l + ir.w) <= 16 * u, at .. "the coin stands next to the words")
		ok(ir.l >= br.l + 8 * u and lr.l + words <= br.l + br.w - 8 * u, at .. "both are inside the row")
		T.clean(w)
	end)
	H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP = was[1], was[2], was[3], was[4]
	TL.LF.removeCaseModel()
	if not good then error(err, 0) end
end

for _, loc in ipairs({ "enUS", "deDE", "frFR", "ruRU" }) do
	test("bounty button: coin and words: " .. loc .. " at Wuber sizes 1, 1.5 and 2.2", function()
		for _, scale in ipairs({ 1, 1.5, 2.2 }) do check(loc, scale) end
	end)
end
