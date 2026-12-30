-- tests/fx/living_crossfade_test.lua: the living skins' 4x4 flipbooks flow instead of stepping (2.9.1; the maintainer,
-- testing 2.9.0: "the animated bits at top seem low fps"). The painted pockets over the phone's header and every
-- FX.Living.Motion flipbook draw frame f and, on a twin texture over it, frame f + 1, crossfaded by the time between
-- the two: the picture changes at every game frame, the motion keeps the flipbook's speed, and what shows through
-- stays the skin's alpha. Still (Reduce motion): one frame, the twin unseen.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local S = H.state

local function near(a, b, eps) return math.abs(a - b) <= (eps or 1e-6) end

local function open(intensity)
	local w = T.newWorld({ frameStep = 1 / 60 })
	local c = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080 })
	c.W.Theme.PICTURES = nil -- the 2.9 handset (a /reload straight after the update); the glass: tests/v3_shell
	T.settle(w)
	local W = c.W
	W.db.reduceMotion = false
	W.db.particleIntensity = intensity or "medium"
	W.UI.Toggle(true)
	w:advance(2)
	-- (3.0.0) Ride home has a light in its corner instead of a painted head, and the Drive tab's welcome keeps no room for one: the pockets
	-- are looked at on a place of the test's own, as high as the head of Home was, asked for as Home did
	local head = c.env.CreateFrame("Frame", nil, W.UI.state.win)
	head:SetPoint("TOPLEFT", W.UI.state.win, "TOPLEFT", 0, 0)
	head:SetSize(300, 200)
	W.FX.Motion.ArtSpot("test_head", head, { height = 190, pockets = 2, pocketY = 26 })
	return W, w, c
end

local function alpha(tex) return S[tex].alpha or 1 end
local function coord(tex)
	local co = S[tex].texCoord or { 0, 1, 0, 1 }
	return ("%.4f,%.4f,%.4f,%.4f"):format(co[1] or 0, co[2] or 0, co[3] or 0, co[4] or 0)
end
local function shown(tex)
	local okv, v = pcall(tex.IsVisible, tex)
	return okv and v == true
end

-- the shown pockets and their twins
local function pockets(M)
	local list = {}
	for _, sp in ipairs(M.artSpots) do
		for i, p in ipairs(sp.pockets or {}) do
			if shown(p) then list[#list + 1] = { p = p, q = sp.pocketTwins and sp.pocketTwins[i], sp = sp } end
		end
	end
	return list
end

test("living crossfade: the two alphas keep what shows through (ADD sums, BLEND keeps the coverage)", function()
	local W, w = open()
	local M = W.FX.Motion
	for _, base in ipairs({ 0.55, 0.8, 0.92, 1 }) do
		for k = 0, 10 do
			local x = k / 10
			local a1, a2 = M.CrossfadeAlphas(base, x, true)
			ok(near(a1 + a2, base), ("ADD base %.2f x %.1f: %.3f + %.3f"):format(base, x, a1, a2))
			ok(near(a2, base * x), "ADD: the next frame comes in with x")
			local b1, b2 = M.CrossfadeAlphas(base, x, false)
			ok(b1 >= 0 and b1 <= 1 and b2 >= 0 and b2 <= 1, "BLEND alphas inside 0..1")
			ok(near(1 - (1 - b1) * (1 - b2), base, 1e-6), ("BLEND base %.2f x %.1f: coverage %.4f"):format(base, x, 1 - (1 - b1) * (1 - b2)))
			ok(near(b1 * (1 - b2), base * (1 - x), 1e-6), "BLEND (twin on top): the frame under it weighs base * (1 - x)")
		end
		local a1, a2 = M.CrossfadeAlphas(base, 0, false)
		ok(near(a1, base) and a2 == 0, "x = 0: only frame f")
	end
	T.clean(w)
end)

test("living crossfade: the phone's painted pockets change picture at every game frame, at the same speed", function()
	local W, w = open("medium")
	local M = W.FX.Motion
	W.Theme.SetTheme("fel_fire")
	w:advance(2)
	pcall(W.UI.SelectTab, "Ride")
	w:advance(1)
	local list = pockets(M)
	ok(#list >= 2, "the head shows its pockets (" .. #list .. ")")
	for _, e in ipairs(list) do
		ok(e.q ~= nil and shown(e.q), "each shown pocket has its twin shown")
	end
	local e = list[1]
	if not (e and e.q) then T.clean(w) return end
	local changed, swaps, frames = 0, 0, 120
	local lastA, lastC = alpha(e.q), coord(e.p)
	for _ = 1, frames do
		w:advance(1 / 60)
		local a1, a2 = alpha(e.p), alpha(e.q)
		ok(near(a1 + a2, 0.80, 1e-6), ("dark skin: the two frames add up to the pocket's alpha (%.3f + %.3f)"):format(a1, a2))
		if not near(a2, lastA, 1e-9) then changed = changed + 1 end
		local c = coord(e.p)
		if c ~= lastC then swaps = swaps + 1 end
		lastA, lastC = a2, c
	end
	-- 10 frames a second at medium: about 20 swaps in 2 s, as before; the crossfade moves at (almost) every game frame
	ok(swaps >= 18 and swaps <= 22, "the flipbook keeps its speed (" .. swaps .. " frame swaps in 2 s at 10 a second)")
	ok(changed >= frames * 0.9, "the picture changes at every game frame (" .. changed .. " of " .. frames .. ")")
	T.clean(w)
end)

test("living crossfade: Reduce motion shows one still frame per pocket, the twin unseen", function()
	local W, w = open("medium")
	local M = W.FX.Motion
	W.Theme.SetTheme("arcane_plasma")
	w:advance(2)
	pcall(W.UI.SelectTab, "Ride")
	w:advance(1)
	W.db.reduceMotion = true
	W.Fire("SETTINGS", "reduceMotion")
	w:advance(0.5)
	local list = pockets(M)
	ok(#list >= 1, "pockets still drawn under Reduce motion")
	local before = {}
	for i, e in ipairs(list) do
		eq(e.q and alpha(e.q) or 0, 0, "the twin is unseen when still")
		ok(near(alpha(e.p), 0.80), "the pocket shows its whole alpha when still")
		before[i] = coord(e.p)
	end
	w:advance(1)
	for i, e in ipairs(list) do eq(coord(e.p), before[i], "the still pocket does not move") end
	T.clean(w)
end)

test("living crossfade: an attached flipbook and a moment flipbook crossfade on a twin and hide with it", function()
	local W, w, c = open("medium")
	local M = W.FX.Motion
	W.Theme.SetTheme("frost")
	w:advance(1)
	local host = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	host:SetSize(120, 120)
	host:SetPoint("CENTER")
	host:Show()
	local flp = M.AttachFlipbook(host, { skin = "frost", fps = 12 })
	ok(flp and flp.tex2 ~= nil, "the flipbook has its twin")
	w:advance(0.3)
	local saw = false
	for _ = 1, 30 do
		w:advance(1 / 60)
		local a1, a2 = alpha(flp.tex), alpha(flp.tex2)
		ok(near(a1 + a2, flp.alpha, 1e-6), ("ADD: %.3f + %.3f = %.2f"):format(a1, a2, flp.alpha))
		if a2 > 0.05 and a1 > 0.05 then saw = true end
	end
	ok(saw, "both frames show part way between two frames")
	host:Hide()
	w:advance(0.1)
	ok(not shown(flp.tex) and not shown(flp.tex2), "hidden with its host")
	local card = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	card:SetSize(200, 80)
	card:SetPoint("CENTER")
	card:Show()
	M.ReadyFlash(card)
	local rf = card.wuberReadyFlip
	ok(rf and rf.tex2 ~= nil, "the Ready flash flipbook has its twin")
	w:advance(2)
	ok(rf and not shown(rf.tex) and not shown(rf.tex2), "the moment ends with both hidden")
	T.clean(w)
end)
