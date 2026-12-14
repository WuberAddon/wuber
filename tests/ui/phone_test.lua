-- Tests of UI.Phone (round 13, A). Loaded by tests/run.lua with its helper table T.
--   I19: the Dynamic Island sits in the middle of the status bar, folded (360) and unfolded (720);
--   the clock stays in the left ear and signal and battery in the right.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function fold(c, W, wide)
	c.wide = wide and true or false
	W.db.fold = (not wide) and { v = 1, pages = {}, narrow = true } or nil
	W.UI.Fold.Apply()
end

test("ui.phone r13 I19: the island is in the middle of the status bar, folded and unfolded", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080 })
	w:advance(15)
	local W = c.W
	local UI = W.UI
	W.db.coach = true
	UI.Toggle(true)
	w:advance(3)
	UI.OpenSettings() -- a page that unfolds
	w:advance(1)
	local ph = UI.state.phone
	local win = UI.state.win
	ok(ph and ph.island and ph.status, "the handset, its island and status bar")
	for _, wide in ipairs({ false, true, false }) do
		fold(c, W, wide)
		w:advance(1)
		local what = wide and "unfolded" or "folded"
		eq(win:GetWidth(), wide and 720 or 360, what .. ": the window's width")
		local bar, isl, clock = H.rect(ph.status), H.rect(ph.island), H.rect(ph.clock)
		local mid = bar.l + bar.w / 2
		ok(math.abs((isl.l + isl.w / 2) - mid) < 0.5, what .. ": the island is centred (" .. (isl.l + isl.w / 2) .. " vs " .. mid .. ")")
		local wr = H.rect(win)
		ok(math.abs((isl.l + isl.w / 2) - (wr.l + wr.w / 2)) < 0.5, what .. ": in the middle of the window too")
		ok(clock.l + clock.w <= isl.l, what .. ": the clock left of the island")
		local sig = H.rect(ph.signal)
		ok(sig.l >= isl.l + isl.w, what .. ": signal right of the island")
	end
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

test("ui.window 2.3.2 C1: the first-show text refresh survives (OnShow is not replaced)", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR)
	w:advance(5)
	local W = c.W
	local n = 0
	-- (script time) the first shows refresh the text with T.RefreshTextSoon: the strings on screen at once, the hidden
	-- ones a few each frame (before: T.RefreshText, all of them in the one script). Either one is the refresh.
	local real, soon = W.Theme.RefreshText, W.Theme.RefreshTextSoon
	W.Theme.RefreshText = function(...) n = n + 1 return real(...) end
	W.Theme.RefreshTextSoon = function(...) n = n + 1 return soon(...) end
	local win = W.UI.state.win
	win:Hide()
	win:Show()
	w:advance(1)
	W.Theme.RefreshText, W.Theme.RefreshTextSoon = real, soon
	ok(n >= 1, "the text refresh ran on show (" .. n .. ")")
	eq(W.Theme.RefreshWaiting(), 0, "and no string still waits for its refresh a second later")
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

-- (2.6.0, N3, D7) The splash's glow and shimmer: alpha and movement only, never Scale on a frame that holds text; the
-- glow's peak alpha is 0.35 and both end inside the 1.2 s splash; Reduce motion and effects Off make neither (the
-- plain fade only); a click (UI.EndSplash) mid-splash stops and hides both at once.
local function splashOpen(opts)
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080 })
	w:advance(15)
	local W = c.W
	if opts and opts.reduce then W.db.reduceMotion = true end
	if opts and opts.fx then W.db.fx = opts.fx end
	if W.FX and W.FX.Refresh then W.FX.Refresh() end
	W.UI.Toggle(true)
	w:advance(0.05)
	local ui = W.Mod("UI.Kit").ui
	return w, c, W, ui
end

-- every animation group on the splash and the frames and texts under it
local function splashGroups(sp)
	local out, seen = {}, {}
	local function add(owner, g)
		if g and not seen[g] then
			seen[g] = true
			out[#out + 1] = { owner = owner, group = g }
		end
	end
	local function walk(f)
		if type(f) ~= "table" or seen[f] then return end
		seen[f] = true
		if type(f.GetAnimationGroups) == "function" then
			for _, g in ipairs({ f:GetAnimationGroups() }) do add(f, g) end
		end
		for _, g in pairs(rawget(f, "wuberAnims") or {}) do add(f, g) end
		if type(f.GetRegions) == "function" then
			for _, rg in ipairs({ f:GetRegions() }) do walk(rg) end
		end
		if type(f.GetChildren) == "function" then
			for _, ch in ipairs({ f:GetChildren() }) do walk(ch) end
		end
	end
	walk(sp)
	return out
end

local function holdsText(T_, f)
	return f and T_.HasText and T_.HasText(f) or (type(f.GetObjectType) == "function" and f:GetObjectType() == "FontString")
end

test("ui.phone splash look: the glow and the shimmer play on Full, alpha and movement only, never Scale on text", function()
	local w, c, W, ui = splashOpen()
	local sp = ui.splash
	ok(ui.splashing and sp and sp:IsShown(), "setup: the splash is up")
	ok(sp.glow and sp.glow:IsShown() and sp.glow.ag:IsPlaying(), "the glow copy of the logo plays")
	ok(sp.shine and sp.shine:IsShown() and sp.shine.ag:IsPlaying(), "the shimmer plays")
	eq(sp.glow.tex:GetBlendMode(), "ADD", "the glow is drawn on ADD blend")
	ok(sp.art:DoesClipChildren(), "the logo's box clips the shimmer")
	local scales, texted = 0, 0
	for _, it in ipairs(splashGroups(sp)) do
		for _, a in ipairs({ it.group:GetAnimations() }) do
			if a:GetObjectType() == "Scale" then
				scales = scales + 1
				if holdsText(W.Theme, it.owner) then
					local fx, fy = a:GetScaleFrom()
					local to = T.S[a] and T.S[a].scaleTo or { 1, 1 }
					local tx, ty = to[1], to[2]
					ok(fx == 1 and fy == 1 and tx == 1 and ty == 1, "a Scale step on a frame holding text stays 1:1")
					texted = texted + 1
				end
			end
		end
	end
	for _, f in ipairs({ sp.glow, sp.shine }) do
		for _, a in ipairs({ f.ag:GetAnimations() }) do
			ok(a:GetObjectType() ~= "Scale", "the glow and the shimmer have no Scale step")
		end
	end
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end)

test("ui.phone splash look: the glow peaks at 0.35 alpha and both end by 1.2 s, the caption rises 6 px", function()
	local w, c, W, ui = splashOpen()
	local sp = ui.splash
	local peak = 0
	for _, a in ipairs({ sp.glow.ag:GetAnimations() }) do
		if a:GetObjectType() == "Alpha" then peak = math.max(peak, a:GetFromAlpha(), a:GetToAlpha()) end
	end
	ok(math.abs(peak - 0.35) < 1e-9, "the glow's peak alpha is 0.35 (" .. peak .. ")")
	ok(sp.glow.ag:GetDuration() <= 1.2, "the glow ends by 1.2 s (" .. sp.glow.ag:GetDuration() .. ")")
	ok(sp.shine.ag:GetDuration() <= 1.2, "the shimmer ends by 1.2 s (" .. sp.shine.ag:GetDuration() .. ")")
	local dx, dy = sp.shine.move:GetOffset()
	ok(dx > sp.art:GetWidth() and dy == 0, "the shimmer slides left to right across the whole logo (" .. dx .. ")")
	local move = rawget(sp.caption, "wuberAnims") and sp.caption.wuberAnims.move
	ok(move, "the caption glides in (A.Move)")
	if move then
		local _, oy = move.t0:GetOffset()
		eq(oy, -6, "from 6 px lower")
	end
	w:advance(1.12)
	ok(not sp.glow:IsShown() and not sp.shine:IsShown(), "both are done and hidden before the splash ends")
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end)

test("ui.phone splash look: Reduce motion and effects Off make no glow and no shimmer (the plain fade only)", function()
	for _, how in ipairs({ "reduce", "off" }) do
		local w, c, W, ui = splashOpen(how == "reduce" and { reduce = true } or { fx = "off" })
		local sp = ui.splash
		ok(ui.splashing and sp:IsShown(), how .. ": setup: the splash is up")
		eq(sp.glow, nil, how .. ": no glow copy is made")
		eq(sp.shine, nil, how .. ": no shimmer is made")
		ok(not (rawget(sp.caption, "wuberAnims") and sp.caption.wuberAnims.move and sp.caption.wuberAnims.move:IsPlaying()),
			how .. ": the caption does not glide")
		eq(#w.errors, 0, table.concat(w.errors, "\n"))
		T.clean(w)
	end
end)

test("ui.phone splash look: a click mid-splash (EndSplash at 0.3 s) stops and hides the glow and the shimmer", function()
	local w, c, W, ui = splashOpen()
	local sp = ui.splash
	w:advance(0.25)
	ok(sp.glow:IsShown() and sp.shine:IsShown(), "setup: both are playing at 0.3 s")
	W.UI.EndSplash()
	ok(not sp.glow:IsShown() and not sp.glow.ag:IsPlaying(), "the glow is stopped and hidden at once")
	ok(not sp.shine:IsShown() and not sp.shine.ag:IsPlaying(), "the shimmer is stopped and hidden at once")
	w:advance(2)
	ok(not sp.glow:IsShown() and not sp.shine:IsShown(), "and nothing comes back")
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end)

test("ui.phone B6: pillWords counts clickers as complete in summon sent phase", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local Ph = r.W.Mod("UI.Phone")
	local st1, step1 = Ph.pillWords({ id = "p1", state = "summoning", portalUp = true, raw = { ritual = { phase = "s", tapped = 0, need = 2 } } })
	eq(st1, "Portal open", "portalUp + phase s says Portal open, not Portal opening")
	eq(step1, "2 of 2", "phase s counts clickers as complete")
	local st2, step2 = Ph.pillWords({ id = "p1", state = "summoning", raw = { ritual = { phase = "s", tapped = 0, need = 2 } } })
	eq(st2, "Summoning", "summoning + phase s without portalUp says Summoning, not Portal opening")
	eq(step2, nil, "no clicker step when not Portal open")
	T.clean(w)
end)
