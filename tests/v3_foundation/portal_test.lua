-- tests/v3_foundation/portal_test.lua: FX.Portal (FX/Effects.lua, version 3): the rune ring, the swirl and the clicker dots.
-- It shows in the theme's colour, moves only where and while it may, costs nothing while nobody sees it, and never touches the
-- numbers a ride is drawn from.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local S = H.state
local C = dofile(T.dir .. "/v3_foundation/motion_cost.lua")(H)

local STEPS = { 512, 512, 362, 512, 256, 256, 180, 256, 128, 128, 90, 128, 64, 64, 44, 64, 32, 32 }

-- pictures: as after the restart that brings the new ones. (The test names them; whether the files lie in Media is the art's test.)
local function stage(pictures, fx, tall)
	local w = T.newWorld({ frameStep = 1 / 60 })
	local c = T.rider(w, "Plain Rider", { screenW = 1920, screenH = 1080, physW = (tall or 1080) * 16 / 9, physH = tall or 1080 })
	T.settle(w, 5)
	local W = c.W
	W.db.fx = fx or "light"
	W.Fire("SETTINGS", "fx")
	if pictures then
		W.Theme.ART = { swirl = STEPS, streak = STEPS, disc = STEPS, runes = { 1024, 1024, 512, 512, 256, 256, 128, 128 } }
		W.Theme.HasArt = function() return true end
	end
	local box = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	box:SetPoint("CENTER") box:SetSize(360, 640)
	local function portal(size, opts)
		local p = W.FX.Portal(box, size, opts)
		p:SetPoint("CENTER", box, "CENTER", 0, 0)
		return p
	end
	return w, c, W, box, portal
end
local function clean(w)
	for path in pairs(w.missingFiles) do
		if path:find("\\Media\\v3\\", 1, true) then w.missingFiles[path] = nil end
	end
	T.clean(w)
end
local function file(t) return tostring(S[t].texture):match("([^\\]+)$") end
local function rgb(t)
	local r, g, b = t:GetVertexColor()
	return ("%.2f %.2f %.2f"):format(r, g, b)
end
local function near(a, b, by) return math.abs(a - b) <= (by or 0.01) end

test("v3 portal: until the restart it is the old violet picture in its own colours, and asks for no new picture", function()
	local w, _, W, _, portal = stage(false)
	W.Theme.ART = { swirl = STEPS } -- (the table is there after a /reload: that says nothing about the pictures)
	local p = portal(220, { ring = true, dots = 2 })
	w:advance(1)
	eq(file(p.swirl), "portal_still", "the picture of 2.9")
	eq(rgb(p.swirl), "1.00 1.00 1.00", "untinted")
	ok(not p.streak and not p.far, "and nothing that belongs to the new one")
	eq(file(p.runes), "runes", "the ring of 2.9")
	ok(p.swirl:GetRotation() ~= 0, "it turns")
	W.Theme.ApplyTheme("frost", true)
	eq(rgb(p.swirl), "1.00 1.00 1.00", "still untinted in another theme")
	p:Set({ colour = "founder" })
	ok(p.swirl:IsDesaturated(), "a founder's summon is gold, as before 3.0")
	p:Set({ colour = false })
	ok(not p.swirl:IsDesaturated(), "and violet again")
	for path in pairs(w.missingFiles) do ok(false, "a picture that is not there yet was asked for: " .. path) end
	T.clean(w)
end)

test("v3 portal: the grey pictures take the theme's colour, at the size the screen shows", function()
	local w, _, W, box, portal = stage(true)
	local p = portal(220, { ring = true })
	w:advance(1)
	local violet = rgb(p.swirl)
	eq(file(p.swirl), "swirl_256", "169 units, 238 pixels on this screen: the step above it")
	eq(file(p.streak), "streak_256", "the streaks beside it, the same step")
	local small = portal(24)
	w:advance(1)
	eq(file(small.swirl), "swirl_32", "a small one takes a small picture")
	ok(not small.runes and not small.dark, "without a ring there is only the swirl")
	W.Theme.ApplyTheme("frost", true)
	w:advance(0.1)
	local blue = rgb(p.swirl)
	ok(blue ~= violet, "another theme, another colour: " .. violet .. " -> " .. blue)
	eq(rgb(small.swirl), blue, "the same for every portal")
	local r, _, b = p.swirl:GetVertexColor()
	ok(b > r, "and it is the theme's own: blue in Frost")
	eq(rgb(p.dust), "0.98 0.77 0.24", "the specks are gold in every theme")
	p:Set({ colour = "founder" })
	local fr, fg, fb = p.swirl:GetVertexColor()
	ok(fr > fg and fg > fb, "a founder's is gold")
	eq(rgb(small.swirl), blue, "the others keep the theme's")
	-- twice as large on screen: a larger picture, without anybody asking
	box:SetScale(2)
	w:advance(1)
	eq(file(p.swirl), "swirl_512", "the window grew: a sharper picture")
	clean(w)
end)

test("v3 portal: it never takes the mouse, scales nothing and has no words in it", function()
	local w, c, _, _, portal = stage(true, "full")
	local n = #c.widgets
	local p = portal(220, { ring = true, dots = 2 })
	p:Set({ open = 1, hot = 1, dots = 2 })
	w:advance(2)
	for i = n + 1, #c.widgets do
		local x = c.widgets[i]
		local kind = S[x].otype
		ok(kind ~= "Scale" and kind ~= "FontString", "no words and nothing that scales, not " .. tostring(kind))
		if kind == "Frame" then ok(not x:IsMouseEnabled(), "no frame of it takes the mouse") end
	end
	clean(w)
end)

test("v3 portal: hidden, in a fight, with Reduce motion, Effects off or stopped it stands still and no script runs", function()
	for _, pictures in ipairs({ true, false }) do
		for _, fx in ipairs({ "full", "light" }) do
			local w, c, W, box, portal = stage(pictures, fx)
			local p = portal(220, { ring = true, dots = 2 })
			p:Set({ open = 0.5, sweep = true, dots = 1 })
			local function moves(why)
				local a = p.swirl:GetRotation()
				w:advance(0.5)
				ok(p.swirl:GetRotation() ~= a, why .. ": it turns")
				eq(C.scripts(c, "FX/Effects.lua"), 1, why .. ": through the one shared script")
				eq(W.FX.Stats().portals, 1, why .. ": counted")
				eq(p.sparks ~= nil, pictures and fx == "full", why .. ": sparks only on Full, with the new pictures")
				for _, x in ipairs(p.sparks or {}) do ok(x.fly:IsPlaying(), why .. ": every spark flies") end
			end
			local function still(why)
				local m = C.run(w, c, 0.5)
				eq(C.scripts(c, "FX/Effects.lua"), 0, why .. ": no script of the effects runs")
				eq(m.calls, 0, why .. ": nothing is asked of the game")
				eq(m.steps, 0, why .. ": and nothing is worked out")
				eq(W.FX.Stats().portals, 0, why .. ": none moves")
				for _, x in ipairs(p.sparks or {}) do ok(not x.fly:IsPlaying(), why .. ": no spark is under way") end
			end
			local function upright(why)
				eq(p.swirl:GetRotation(), 0, why .. ": upright")
				eq(p.runes:GetRotation(), 0, why .. ": its ring too")
				if p.comet then ok(not p.comet:IsShown(), why .. ": no light stands on the ring") end
				if p.sparks then ok(not p.sparks[1]:IsShown(), why .. ": no spark hangs in the air") end
			end
			moves("open")
			box:Hide()
			still("hidden")
			-- what changed meanwhile is simply there when it is seen again
			p:Set({ open = 1, dots = 2 })
			box:Show()
			ok(near(p.swirl:GetWidth(), (pictures and 146 * 1.16 or 146) * 1.0175, 0.3), "seen again: open at once, " .. p.swirl:GetWidth())
			eq(p.dotRow[2].on:GetAlpha(), 1, "and both dots are lit")
			moves("seen again")
			w:enterCombat(c)
			still("fight")
			upright("fight")
			w:leaveCombat(c)
			moves("after the fight")
			W.db.reduceMotion = true
			W.Fire("SETTINGS", "reduceMotion")
			still("Reduce motion")
			upright("Reduce motion")
			W.db.reduceMotion = false
			W.Fire("SETTINGS", "reduceMotion")
			moves("Reduce motion off again")
			W.db.fx = "off"
			W.Fire("SETTINGS", "fx")
			still("Effects off")
			upright("Effects off")
			p:Set({ open = 0, dots = 0 })
			ok(near(p.swirl:GetWidth(), (pictures and 146 * 1.16 or 146) * 0.62, 0.3), "a change is still shown, at once")
			eq(p.dotRow[1].on:GetAlpha(), 0, "the dots too")
			W.db.fx = fx
			W.Fire("SETTINGS", "fx")
			moves("Effects on again")
			p:Stop()
			still("stopped")
			upright("stopped")
			p:Play()
			moves("started again")
			clean(w)
		end
	end
end)

test("v3 portal: it opens softly, lights a dot per clicker and flares once when the summon is ready", function()
	local w, c, _, _, portal = stage(true, "full")
	local p = portal(220, { ring = true, dots = 2 })
	p:Set({ open = 0, dots = 0, of = 2 })
	w:advance(4)
	local shut = p.swirl:GetWidth()
	eq(p.dotRow[1].on:GetAlpha(), 0, "no clicker yet")
	p:Set({ open = 1, dots = 1 })
	w:advance(0.1)
	local on = p.swirl:GetWidth()
	ok(on > shut and on < shut / 0.62, "on its way open")
	ok(p.dotRow[1].glow:IsShown() and not p.dotRow[2].glow:IsShown(), "the first dot flares")
	w:advance(4)
	ok(near(p.swirl:GetWidth(), shut / 0.62, 0.5), "open")
	eq(p.dotRow[1].on:GetAlpha(), 1, "the first dot is lit")
	eq(p.dotRow[2].on:GetAlpha(), 0, "the second is not")
	ok(not p.dotRow[1].glow:IsShown(), "its flare is over")
	-- both have tapped, the summon can be accepted
	p:Set({ dots = 2 })
	p:Set({ hot = 1 })
	w:advance(0.2)
	ok(p.wave:IsShown() and p.flash:IsShown(), "the burst")
	w:advance(3)
	ok(not p.wave:IsShown() and not p.flash:IsShown(), "is over")
	p:Set({ hot = 1 })
	w:advance(0.2)
	ok(not p.wave:IsShown(), "and does not come twice")
	-- more or fewer clickers
	p:Set({ of = 3, dots = 3 })
	w:advance(1)
	ok(p.dotRow[3].on:IsShown() and p.dotRow[3].on:GetAlpha() > 0.9, "a third dot")
	p:Set({ of = 1 })
	ok(not p.dotRow[2].off:IsShown() and p.dotRow[1].off:IsShown(), "one again")
	-- nonsense from a caller
	p:Set({ open = "wide", dots = -3, of = 0 / 0, power = "x", spin = false })
	p:Set("open")
	p:Set()
	w:advance(0.5)
	eq(#w.errors, 0, "no error")
	clean(w)
end)

test("v3 portal: T.MayMove decides when it is there, and may be asked about the portal itself", function()
	local w, c, W, _, portal = stage(true, "full")
	local answer, asked = "calm", nil
	W.Theme.MayMove = function(f) asked = f return answer end
	local p = portal(220, { ring = true })
	w:advance(1)
	eq(asked, p, "asked about this frame")
	ok(not p.sparks, "calm: no sparks were even made")
	answer = "full"
	w:advance(1)
	ok(p.sparks and p.sparks[1]:IsShown() and p.far:IsShown(), "full: sparks and the deeper swirl, within a second")
	answer = "off"
	w:advance(1)
	eq(C.scripts(c, "FX/Effects.lua"), 0, "off: asleep within a second")
	W.Theme.MayMove = nil
	clean(w)
end)

test("v3 portal: no ride number is drawn from the game's dice", function()
	local w, _, _, _, portal = stage(true, "full")
	local real, n = math.random, 0
	math.random = function(...) n = n + 1 return real(...) end
	local good, err = pcall(function()
		local p = portal(220, { ring = true, dots = 2 })
		for _ = 1, 120 do w:frame(1 / 60) end
		p:Set({ hot = 1 })
		for _ = 1, 120 do w:frame(1 / 60) end
	end)
	math.random = real
	ok(good, tostring(err))
	eq(n, 0, "calls of math.random")
	clean(w)
end)

-- today's portal, as UI/Rider/Ride.lua draws it in 2.9: one picture turned by A.Spin, a script that watches the settings, and
-- with Effects on Full the summoning circle and the portal key beside it
local function today(c, box, fx, waiting)
	local W, env = c.W, c.env
	local Th = W.Theme
	local hero = env.CreateFrame("Frame", nil, box)
	if waiting then -- the small spinner beside the words on the button, until the summon is there
		local dot = hero:CreateTexture(nil, "OVERLAY")
		dot:SetPoint("TOP") dot:SetSize(22, 22)
		Th.Animate.Spin(dot, 1.2, true)
	end
	hero:SetPoint("CENTER") hero:SetSize(220, 146)
	hero.art = hero:CreateTexture(nil, "ARTWORK")
	hero.art:SetAllPoints(hero)
	hero.art:SetTexture(Th.MEDIA .. "portal_still")
	hero.spin = Th.Animate.Spin(hero.art, 8, false)
	hero:SetScript("OnUpdate", assert(loadstring([[local hero, T = ...
		return function()
			local still = (T.ReduceMotion and T.ReduceMotion()) or (T.FxLevel and T.FxLevel() == "off")
			if still then
				if hero.spin.driver and hero.spin.driver:IsShown() then hero.spin:Stop() end
				T.Try(hero.art, "SetRotation", 0)
			elseif hero.spin.driver and not hero.spin.driver:IsShown() then
				hero.spin:Start()
			end
		end]], "=Wuber/UI/Rider/Ride.lua"))(hero, Th))
	if fx == "full" then
		for _, kind in ipairs({ "summon_loop", "portal_key" }) do W.FX.Flipbook(hero, kind, 100):SetPoint("CENTER") end
	end
	return hero
end

test("v3 portal: open, it takes no more of Wuber's own work than today's portal, and leaves no memory behind", function()
	-- on a large screen (4K), where every frame shows a turn: waiting for a driver, waiting for clickers, and the fastest moment
	local MOMENTS = { { "looking", { open = 0, sweep = true, of = 2 } }, { "waiting", { open = 0.35, of = 2 } }, { "opening", { open = 1, dots = 2, of = 2 } } }
	for _, x in ipairs({ { "light", 6 }, { "full", 20 }, { "off", 0 } }) do
		local fx, calls = x[1], x[2]
		for _, m in ipairs(MOMENTS) do
			local w, c, _, box, portal = stage(true, fx, 2160)
			local hero = today(c, box, fx, m[1] ~= "opening")
			w:advance(1)
			local was = C.run(w, c, 4)
			hero:Hide()
			local p = portal(220, { ring = true, dots = 2 })
			p:Set(m[2])
			w:advance(6)
			local is = C.run(w, c, 4)
			local what = "effects " .. fx .. ", " .. m[1]
			print(("  portal, %-22s 2.9: %.1f calls, %d Lua steps a frame, %.0f KB in 4 s   3.0: %.1f calls, %d steps, %.1f KB"):format(
				what, was.calls, was.steps, was.kb, is.calls, is.steps, is.kb))
			ok(is.steps <= was.steps, ("%s: %d Lua steps a frame, today's portal takes %d"):format(what, is.steps, was.steps))
			ok(is.calls <= calls, ("%s: %.1f calls to the game a frame, budget %d"):format(what, is.calls, calls))
			ok(is.kb <= 1, ("%s: %.1f KB left behind in 4 s, today %.1f"):format(what, is.kb, was.kb))
			clean(w)
		end
	end
end)

test("v3 portal: one that fails says so once and stands still, the others go on", function()
	local w, c, W, _, portal = stage(true)
	local bad, good = portal(64), portal(64)
	w:advance(1)
	bad.swirlSpeed = "fast"
	w:advance(2)
	eq(#w.errors, 0, "the game never hears of it")
	ok(tostring(W.lastError):find("fx portal", 1, true) or tostring(W.lastError):find("fx driver", 1, true), "Wuber notes it: " .. tostring(W.lastError))
	eq(W.FX.Stats().portals, 1, "one goes on")
	local a = good.swirl:GetRotation()
	w:advance(0.5)
	ok(good.swirl:GetRotation() ~= a, "and turns")
	W.lastError = nil
	w:advance(2)
	eq(W.lastError, nil, "not said again")
	W.Fire("SETTINGS", "fx")
	eq(W.FX.Stats().portals, 1, "nor tried again by itself")
	eq(C.scripts(c, "FX/Effects.lua"), 1, "one script")
	clean(w)
end)

test("v3 portal: thirty on a map share the one script, and stop with the map", function()
	local w, c, W, box, portal = stage(true)
	for _ = 1, 30 do portal(24, { turn = 4, disc = true }) end
	w:advance(1)
	eq(W.FX.Stats().portals, 30, "all turn")
	eq(C.scripts(c, "FX/Effects.lua"), 1, "one script")
	box:Hide()
	eq(W.FX.Stats().portals, 0, "the map is shut: none")
	eq(C.scripts(c, "FX/Effects.lua"), 0, "and no script")
	box:Show()
	w:advance(0.1)
	eq(W.FX.Stats().portals, 30, "open again")
	clean(w)
end)
