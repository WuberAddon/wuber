-- Mutation run guards for Wuber/Theme/Anim.lua.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setupClient()
	local w = T.newWorld()
	local c = w:addClient("Ana Smith", { spot = "Orgrimmar", class = "WARLOCK", faction = "Horde" })
	w:advance(2)
	return w, c, c.W, c.W.Theme
end

local function makeLegacyScaleFrame(env)
	local f = env.CreateFrame("Frame", nil, env.UIParent)
	f:SetSize(100, 100)
	local calls = { from = {}, to = {} }
	local origCreate = f.CreateAnimationGroup
	f.CreateAnimationGroup = function(self, ...)
		local ag = origCreate(self, ...)
		local origAnim = ag.CreateAnimation
		ag.CreateAnimation = function(g, kind, ...)
			local a = origAnim(g, kind, ...)
			if kind == "Scale" then
				a.SetScaleFrom = false
				a.SetScaleTo = false
				a.SetFromScale = function(_, x, y) calls.from[#calls.from + 1] = { x, y } end
				a.SetToScale = function(_, x, y) calls.to[#calls.to + 1] = { x, y } end
			end
			return a
		end
		return ag
	end
	return f, calls
end

-- guards Wuber/Theme/Anim.lua:114 (drop statement: SetFromScale fallback skipped in scaleAnim)
-- guards Wuber/Theme/Anim.lua:115 (drop statement: SetToScale fallback skipped in scaleAnim)
test("mutation b7 theme.anim: scaleAnim falls back to SetFromScale and SetToScale when SetScaleFrom is absent", function()
	local w, c, _, Th = setupClient()
	local f, calls = makeLegacyScaleFrame(c.env)
	Th.Animate.Pop(f, 0.3)
	ok(#calls.from >= 1, "SetFromScale called on legacy scale animation")
	ok(#calls.to >= 1, "SetToScale called on legacy scale animation")
	eq(calls.to[1][1], 0.85, "initial Pop scale target set via SetToScale")
	T.clean(w)
end)

-- guards Wuber/Theme/Anim.lua:319 (drop statement: SetFromScale fallback skipped in rescale)
-- guards Wuber/Theme/Anim.lua:320 (drop statement: SetToScale fallback skipped in rescale)
test("mutation b7 theme.anim: rescale falls back to SetFromScale and SetToScale on ZoomIn", function()
	local w, c, _, Th = setupClient()
	local f, calls = makeLegacyScaleFrame(c.env)
	Th.Animate.ZoomIn(f, 0, 0, 0.3, 0.4)
	ok(#calls.from >= 4, "SetFromScale called during rescale")
	ok(#calls.to >= 4, "SetToScale called during rescale")
	eq(calls.to[4][1], 0.4, "ZoomIn rescale sets from factor via SetToScale")
	T.clean(w)
end)

-- guards Wuber/Theme/Anim.lua:124 (swap or->and: wuberToken arithmetic fails when nil in A.Stop)
-- guards Wuber/Theme/Anim.lua:126 (cmp ~=->==: A.Stop stops excepted animation instead of others)
test("mutation b7 theme.anim: A.Stop increments nil wuberToken and skips excepted animation kind", function()
	local w, c, _, Th = setupClient()
	local f = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	local stoppedFade, stoppedPulse = 0, 0
	f.wuberAnims = {
		fadein = { Stop = function() stoppedFade = stoppedFade + 1 end },
		pulse = { Stop = function() stoppedPulse = stoppedPulse + 1 end },
	}
	f.wuberToken = nil
	Th.Animate.Stop(f, "pulse")
	eq(f.wuberToken, 1, "wuberToken initialized and incremented from nil")
	eq(stoppedFade, 1, "non-excepted animation stopped")
	eq(stoppedPulse, 0, "excepted animation left running")
	T.clean(w)
end)

-- guards Wuber/Theme/Anim.lua:145 (drop statement: W.Error not reported when guarded animation fails)
-- guards Wuber/Theme/Anim.lua:152 (drop statement: showPlain fallback skips SetAlpha(1))
-- guards Wuber/Theme/Anim.lua:153 (drop statement: showPlain fallback skips Show())
test("mutation b7 theme.anim: FadeIn failure logs error and falls back to visible full-alpha frame", function()
	local w, c, W, Th = setupClient()
	local errs = {}
	local origErr = W.Error
	W.Error = function(ctx, msg) errs[#errs + 1] = { ctx, msg } end
	local f = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	f:SetAlpha(0.2)
	f:Hide()
	f.CreateAnimationGroup = function() error("anim boom") end
	Th.Animate.FadeIn(f)
	W.Error = origErr
	eq(#errs, 1, "W.Error called once")
	eq(errs[1][1], "animate FadeIn", "error context names FadeIn")
	eq(f:GetAlpha(), 1, "fallback restores alpha to 1")
	ok(f:IsShown(), "fallback shows frame")
	T.clean(w)
end)

-- guards Wuber/Theme/Anim.lua:277 (drop statement: SlideOut fallback skips frame:Hide())
test("mutation b7 theme.anim: SlideOut failure hides frame and invokes onDone", function()
	local w, c, W, Th = setupClient()
	local origErr = W.Error
	W.Error = function() end
	local f = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	f:Show()
	f.CreateAnimationGroup = function() error("slide boom") end
	local done = 0
	Th.Animate.SlideOut(f, -40, 0.2, function() done = done + 1 end)
	W.Error = origErr
	ok(not f:IsShown(), "SlideOut fallback hides frame")
	eq(done, 1, "SlideOut fallback calls onDone")
	T.clean(w)
end)

-- guards Wuber/Theme/Anim.lua:397 (drop statement: ZoomOut fallback skips frame:Hide())
test("mutation b7 theme.anim: ZoomOut failure hides frame and invokes onDone", function()
	local w, c, W, Th = setupClient()
	local origErr = W.Error
	W.Error = function() end
	W.db.reduceMotion = false
	local f = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	f:Show()
	f.CreateAnimationGroup = function() error("zoom boom") end
	local done = 0
	Th.Animate.ZoomOut(f, 0, 0, 0.2, 0.3, function() done = done + 1 end)
	W.Error = origErr
	ok(not f:IsShown(), "ZoomOut fallback hides frame")
	eq(done, 1, "ZoomOut fallback calls onDone")
	T.clean(w)
end)

-- guards Wuber/Theme/Anim.lua:443 (drop statement: Pulse:SetColor drops alpha update on self.alpha)
test("mutation b7 theme.anim: Pulse:SetColor updates stored alpha when alpha is provided", function()
	local w, c, _, Th = setupClient()
	local host = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	local p = Th.Animate.Pulse(host, { alpha = 0.55, start = false })
	p:SetColor("green", 0.9)
	eq(p.alpha, 0.9, "Pulse.alpha updated")
	T.clean(w)
end)

-- guards Wuber/Theme/Anim.lua:538 (drop statement: Stagger drops custom function mode)
-- guards Wuber/Theme/Anim.lua:540 (drop statement: Stagger drops SlideIn mode)
-- guards Wuber/Theme/Anim.lua:542 (drop statement: Stagger drops FadeIn mode)
test("mutation b7 theme.anim: Stagger supports custom callback, SlideIn, and FadeIn", function()
	local w, c, _, Th = setupClient()
	local f1 = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	local f2 = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	local custom = {}
	Th.Animate.Stagger({ f1, f2 }, 0.05, function(f, d) custom[#custom + 1] = { f, d } end)
	eq(#custom, 2, "custom stagger called for each frame")
	eq(custom[2][2], 0.05, "second frame receives delay step")

	f1:Hide()
	Th.Animate.Stagger({ f1 }, 0.05, "SlideIn")
	ok(f1:IsShown(), "SlideIn stagger shows frame")
	ok(f1.wuberAnims and f1.wuberAnims.move ~= nil, "SlideIn stagger creates move animation")

	f2:Hide()
	Th.Animate.Stagger({ f2 }, 0.05, "FadeIn")
	ok(f2:IsShown(), "FadeIn stagger shows frame")
	ok(f2.wuberAnims and f2.wuberAnims.fadein ~= nil, "FadeIn stagger creates fadein animation")
	T.clean(w)
end)

-- guards Wuber/Theme/Anim.lua:587 (drop statement: T.Tween error handler fails to clear tweens)
-- guards Wuber/Theme/Anim.lua:589 (drop statement: T.Tween error handler fails to call W.Error)
test("mutation b7 theme.anim: T.Tween clears broken tweens and reports W.Error", function()
	local w, _, W, Th = setupClient()
	local errs = {}
	local origErr = W.Error
	W.Error = function(ctx, msg) errs[#errs + 1] = { ctx, msg } end
	local bad = {}
	Th.Tween(bad, 0, "bad", function() end)
	w:advance(0.1)
	eq(#errs, 1, "W.Error reported once on bad tween")
	eq(errs[1][1], "tween", "error context is tween")

	local good, last = {}, nil
	Th.Tween(good, 0, 1, function(_, v) last = v end)
	w:advance(1)
	W.Error = origErr
	eq(#errs, 1, "broken tween was cleared and did not error again")
	eq(last, 1, "subsequent tween completes normally")
	T.clean(w)
end)

-- guards Wuber/Theme/Anim.lua:645 (drop statement: glideStep crashes when apply throws an error)
test("mutation b7 theme.anim: T.Glide finishes cleanly when apply callback throws", function()
	local w, _, W, Th = setupClient()
	local errs = {}
	local origErr = W.Error
	W.Error = function(ctx) errs[#errs + 1] = ctx end
	local obj, done = {}, 0
	Th.Glide(obj, 0.5, function(_, k)
		if k > 0 then error("apply boom") end
	end, function() done = done + 1 end)
	w:advance(0.1)
	W.Error = origErr
	eq(done, 1, "glide finished and called onDone after apply error")
	eq(#errs, 0, "glideStep did not crash")
	T.clean(w)
end)

-- guards Wuber/Theme/Anim.lua:670 (drop statement: T.Glide error handler fails to clear glides)
-- guards Wuber/Theme/Anim.lua:672 (drop statement: T.Glide error handler fails to call W.Error)
test("mutation b7 theme.anim: T.Glide OnUpdate error clears glides and reports W.Error", function()
	local w, c, W, Th = setupClient()
	local before = { c.env.UIParent:GetChildren() }
	local seen = {}
	for _, ch in ipairs(before) do seen[ch] = true end
	local obj, calls1 = {}, 0
	Th.Glide(obj, 0.5, function() calls1 = calls1 + 1 end)
	eq(calls1, 1, "initial glide apply(0) called")
	local glider
	for _, ch in ipairs({ c.env.UIParent:GetChildren() }) do
		if not seen[ch] and ch:GetScript("OnUpdate") then glider = ch end
	end
	ok(glider ~= nil, "glider frame created")
	local errs = {}
	local origErr = W.Error
	W.Error = function(ctx) errs[#errs + 1] = ctx end
	glider:GetScript("OnUpdate")(glider, "bad")
	eq(#errs, 1, "W.Error reported once on glider error")
	eq(errs[1], "glide", "error context is glide")

	local obj2, done2 = {}, 0
	Th.Glide(obj2, 0.1, function() end, function() done2 = done2 + 1 end)
	w:advance(0.2)
	W.Error = origErr
	eq(#errs, 1, "broken glides table was cleared")
	eq(calls1, 1, "errored glide was removed and did not run again")
	eq(done2, 1, "subsequent glide completes normally")
	T.clean(w)
end)

-- guards Wuber/Theme/Anim.lua:895 (drop statement: A.Push fallback skips page:Show())
-- guards Wuber/Theme/Anim.lua:897 (cmp ==->~=: A.Push fallback skips opts.onDone)
test("mutation b7 theme.anim: A.Push failure shows page, hides old, and calls onDone", function()
	local w, c, W, Th = setupClient()
	local origErr = W.Error
	W.Error = function() end
	local page = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	local old = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	page:Hide()
	old:Show()
	local gotA, gotB
	Th.Animate.Push(page, old, {
		clip = 123,
		onDone = function(a, b) gotA, gotB = a, b end,
	})
	W.Error = origErr
	ok(page:IsShown(), "Push fallback shows new page")
	ok(not old:IsShown(), "Push fallback hides old page")
	eq(gotA, page, "Push fallback passes page to onDone")
	eq(gotB, old, "Push fallback passes old to onDone")
	T.clean(w)
end)

-- guards Wuber/Theme/Anim.lua:910 (drop statement: A.PopPage fallback skips page:Hide())
test("mutation b7 theme.anim: A.PopPage failure hides page, shows old, and calls onDone", function()
	local w, c, W, Th = setupClient()
	local origErr = W.Error
	W.Error = function() end
	local page = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	local old = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	page:Show()
	old:Hide()
	local gotA, gotB
	Th.Animate.PopPage(page, old, {
		clip = 123,
		onDone = function(a, b) gotA, gotB = a, b end,
	})
	W.Error = origErr
	ok(not page:IsShown(), "PopPage fallback hides leaving page")
	ok(old:IsShown(), "PopPage fallback shows old page")
	eq(gotA, old, "PopPage fallback passes old to onDone")
	eq(gotB, page, "PopPage fallback passes page to onDone")
	T.clean(w)
end)
