-- tests/v3_foundation/portal_test.lua: FX.Portal (FX/Effects.lua, version 3): the rune ring, the swirl and the clicker dots.
-- It shows in the theme's colour, moves only where and while it may, costs nothing while nobody sees it, and never touches the
-- numbers a ride is drawn from.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local S = H.state
local C = dofile(T.dir .. "/v3_foundation/motion_cost.lua")(H)

local STEPS = { 512, 512, 362, 512, 256, 256, 180, 256, 128, 128, 90, 128, 64, 64, 44, 64, 32, 32 }

-- the art table with these entries in it (the look table's own keeps the rest: other parts read that)
local function putArt(W, mine)
	local all = {}
	for k, v in pairs(W.Theme.ART or {}) do all[k] = v end
	for k, v in pairs(mine) do all[k] = v end
	W.Theme.ART = all
end
-- pictures: as after the restart that brings the new ones; else as after a /reload, when the mark of Theme/Pictures.lua is missing
local function stage(pictures, fx, tall)
	local w = T.newWorld({ frameStep = 1 / 60 })
	local c = T.rider(w, "Plain Rider", { screenW = 1920, screenH = 1080, physW = (tall or 1080) * 16 / 9, physH = tall or 1080 })
	T.settle(w, 5)
	local W = c.W
	W.db.fx = fx or "light"
	W.Fire("SETTINGS", "fx")
	W.Theme.PICTURES = pictures and 3 or nil
	if pictures then putArt(W, { swirl = STEPS, streak = STEPS, disc = STEPS, runes = { 1024, 1024, 512, 512, 256, 256, 128, 128 } }) end
	local box = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	box:SetPoint("CENTER") box:SetSize(360, 640)
	local function portal(size, opts)
		local p = W.FX.Portal(box, size, opts)
		p:SetPoint("CENTER", box, "CENTER", 0, 0)
		return p
	end
	return w, c, W, box, portal
end
local clean = T.clean
local function file(t) return tostring(S[t].texture):match("([^\\]+)$") end
local function rgb(t)
	local r, g, b = t:GetVertexColor()
	return ("%.2f %.2f %.2f"):format(r, g, b)
end
local function near(a, b, by) return math.abs(a - b) <= (by or 0.01) end

test("v3 portal: until the restart it is the old violet picture in its own colours, and asks for no new picture", function()
	local w, _, W, _, portal = stage(false)
	putArt(W, { swirl = STEPS }) -- (the table is there after a /reload: that says nothing about the pictures)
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

-- which way round the colour wheel a colour lies (0 to 1) and how rich it is
local function hue(r, g, b)
	local hi, lo = math.max(r, g, b), math.min(r, g, b)
	local d = hi - lo
	if d < 0.001 then return 0, 0 end
	local h = hi == r and ((g - b) / d) % 6 or hi == g and (b - r) / d + 2 or (r - g) / d + 4
	return h / 6, d / hi
end
test("v3 portal: in all eighteen themes the grey swirl has the theme's own colour, clear of the dark disc behind it, and the old picture its own violet", function()
	for _, pictures in ipairs({ true, false }) do
		local w, _, W, _, portal = stage(pictures)
		local Th, list = W.Theme, {}
		for _, id in ipairs(Th.THEME_ORDER) do list[#list + 1] = id end
		for _, id in ipairs(Th.Skins.Order()) do list[#list + 1] = id end
		eq(#list, 18, "eighteen themes")
		local p = portal(220, { ring = true })
		p:Set({ open = 1 })
		w:advance(1)
		local seen, n = {}, 0
		for _, id in ipairs(list) do
			Th.ApplyTheme(id, true)
			local r, g, b = p.swirl:GetVertexColor()
			if pictures then
				local h, rich = hue(r, g, b)
				local want, full = hue(Th.RGB("accent"))
				local off = math.abs(h - want)
				off = math.min(off, 1 - off)
				ok(off < 0.03 or full < 0.05, ("%s: the swirl's colour is the theme's (%.2f, the accent's %.2f)"):format(id, h, want))
				ok(rich > 0.2 or full < 0.35, id .. ": and not washed out, " .. rich)
				local d = { p.dark:GetVertexColor() }
				local c = Th.Contrast({ r, g, b }, d)
				ok(c >= 3, ("%s: it stands out from the disc, %.1f to 1"):format(id, c))
				local key = ("%.2f %.2f %.2f"):format(r, g, b)
				if not seen[key] then seen[key], n = true, n + 1 end
			else
				eq(file(p.swirl), "portal_still", id .. ": the picture of 2.9")
				eq(rgb(p.swirl), "1.00 1.00 1.00", id .. ": untinted")
				ok(not p.swirl:IsDesaturated(), id .. ": in its own violet")
			end
		end
		ok(not pictures or n >= 12, "control: the themes differ (" .. n .. " colours)")
		T.clean(w)
	end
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

test("v3 portal: the light that runs round the ring moves in every frame, the rest keeps its half pixel, and what cannot be seen is not turned", function()
	local w, _, _, _, portal = stage(true, "full")
	local p = portal(220, { ring = true, dots = 2 })
	p:Set({ open = 0, sweep = true, of = 2 })
	w:advance(6)
	local n = {}
	for _, name in ipairs({ "comet", "swirl", "streak", "dust", "far", "runes" }) do
		local t = p[name]
		local raw = t.SetRotation
		n[name] = 0
		t.SetRotation = function(...) n[name] = n[name] + 1 return raw(...) end
	end
	local a, s0 = p.comet:GetRotation(), p.swirl:GetRotation()
	for _ = 1, 120 do w:frame(1 / 60) end
	eq(n.comet, 120, "looking: the light, 5 pixels a frame, in every one")
	ok(math.abs((a - p.comet:GetRotation()) % (2 * math.pi) - (2 * 2 * math.pi / 3.2) % (2 * math.pi)) < 0.01, "once round in 3.2 seconds")
	ok(n.swirl <= 62 and n.swirl >= 58, "the swirl, under half a pixel a frame, in every other one: " .. n.swirl)
	eq(n.streak, n.swirl, "its streaks with it")
	ok(math.abs((p.swirl:GetRotation() - s0) % (2 * math.pi) - 2 * 2 * math.pi / 26) < 0.02, "and no slower for it: once round in 26 seconds")
	eq(n.dust + n.far, 0, "the specks and the deeper swirl of a shut portal are not turned")
	ok(not p.dust:IsShown() and not p.far:IsShown(), "nor drawn")
	-- it opens: they are there, in step with the swirl
	p:Set({ open = 1, sweep = false })
	w:advance(4)
	ok(p.dust:IsShown() and p.far:IsShown() and n.dust > 0 and n.far > 0, "open: both are there and turn")
	eq(p.dust:GetRotation(), p.swirl:GetRotation(), "the specks lie in the swirl's arms")
	ok(not p.comet:IsShown(), "no light runs any more")
	n.comet, n.far, n.swirl = 0, 0, 0
	for _ = 1, 120 do w:frame(1 / 60) end
	eq(n.comet, 0, "and nothing is told about it")
	ok(n.far > 0 and n.far < n.swirl, "the deeper swirl turns slower, so it is turned less often: " .. n.far .. ", " .. n.swirl)
	clean(w)
end)

test("v3 portal: one portal for one ride after another: false puts back what it is by itself", function()
	local w, _, _, _, portal = stage(true, "full")
	local p, fresh = portal(220, { ring = true, dots = 2 }), portal(220, { ring = true, dots = 2 })
	local KEYS = { "open", "power", "rune", "sweep", "spin", "hot", "dim" }
	local function same(what)
		w:advance(8)
		for _, k in ipairs(KEYS) do ok(near(p.v[k], fresh.v[k]), ("%s: %s is %.3f, on a new portal %.3f"):format(what, k, p.v[k], fresh.v[k])) end
		eq(rgb(p.swirl), rgb(fresh.swirl), what .. ": the colour")
	end
	-- a founder's summon, up to the moment it can be accepted
	p:Set({ colour = "founder", open = 1, dots = 2, of = 2, hot = 1, power = 1.5, rune = 0.4, spin = 2.2 })
	w:advance(4)
	ok(near(p.v.hot, 1) and rgb(p.swirl) ~= rgb(fresh.swirl), "gold, and as hot as can be")
	-- the next ride is anybody's, and both clickers have tapped
	p:Set({ colour = false, hot = false, power = false, rune = false, spin = false })
	fresh:Set({ open = 1, dots = 2, of = 2 })
	same("both dots lit")
	ok(near(p.v.hot, 0.35), "a little hot by itself")
	-- a number is a number, 0 too, and what is not said stays
	p:Set({ hot = 0 })
	p:Set({ colour = "founder" })
	p:Set({ open = 1, colour = nil })
	w:advance(8)
	eq(p.v.hot, 0, "hot = 0 is cold, also with both dots lit")
	ok(rgb(p.swirl) ~= rgb(fresh.swirl), "a colour that is not given stays")
	p:Set({ colour = false, hot = false })
	same("and back")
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

-- What 2.9 draws at each of the three moments, taken from its own pages:
--   looking   the page that looks for a driver (UI/Rider/Confirm.lua, buildFinding) has no portal at all: one light that runs
--             round a radar, rings the game itself plays, and on Full the wisps
--   waiting   the ride page (UI/Rider/Ride.lua) while the summon is on its way: one picture turned by A.Spin, a script that
--             watches the settings, the small spinner beside the words on the button, and on Full the summoning circle
--   opening   the same page when the portal can be taken: no spinner any more, and on Full the portal key beside the circle
local function today(c, box, fx, moment)
	local W, env = c.W, c.env
	local Th = W.Theme
	local hero = env.CreateFrame("Frame", nil, box)
	hero:SetPoint("CENTER") hero:SetSize(290, 290)
	if moment == "looking" then
		local sweep = hero:CreateTexture(nil, "ARTWORK")
		sweep:SetPoint("CENTER") sweep:SetSize(280, 280)
		Th.Animate.Pulse(hero, { size = 290, colour = "magenta", alpha = 0.45, period = 2.4, rings = 3, from = 0.22 })
		Th.Animate.Spin(sweep, 2.4, true)
		W.FX.Flipbook(hero, "wisp_swarm", 112):SetPoint("CENTER")
		return hero
	end
	if moment == "waiting" then
		local dot = hero:CreateTexture(nil, "OVERLAY")
		dot:SetPoint("TOP") dot:SetSize(22, 22)
		if fx ~= "off" then Th.Animate.Spin(dot, 1.2, true) end
	end
	hero.art = hero:CreateTexture(nil, "ARTWORK")
	hero.art:SetPoint("CENTER") hero.art:SetSize(146, 146)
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
	W.FX.Flipbook(hero, "summon_loop", 182):SetPoint("CENTER")
	if moment == "opening" then W.FX.Flipbook(hero, "portal_key", 38):SetPoint("RIGHT") end
	return hero
end

-- On a large screen (4K), where every frame shows a turn. TODAY: never more than 2.9 takes at that moment. A number: this moment
-- is DEARER than in 2.9 (the approved screen shows a turning portal, a ring and dots where 2.9 has a radar or one picture), and
-- the number is its own budget. Whoever makes it cheaper lowers the number or writes TODAY.
local TODAY = "today"
local COST = {
	light = { looking = { 3.1, 100 }, waiting = { TODAY, TODAY }, opening = { 3.2, TODAY } },
	full = { looking = { 3.6, TODAY }, waiting = { TODAY, TODAY }, opening = { 4.5, TODAY } },
	off = { looking = { 0, 0 }, waiting = { 0, 0 }, opening = { 0, 0 } },
}
local MOMENTS = { { "looking", { open = 0, sweep = true, of = 2 } }, { "waiting", { open = 0.35, of = 2 } }, { "opening", { open = 1, dots = 2, of = 2 } } }

test("v3 portal: what each moment costs beside the 2.9 page it takes the place of (dearer ones have a budget of their own), and no memory left behind", function()
	for _, fx in ipairs({ "light", "full", "off" }) do
		for _, m in ipairs(MOMENTS) do
			local w, c, _, box, portal = stage(true, fx, 2160)
			local old = today(c, box, fx, m[1])
			w:advance(3)
			local was = C.run(w, c, 4)
			old:Hide()
			local p = portal(220, { ring = true, dots = 2 })
			p:Set(m[2])
			w:advance(6)
			local is = C.run(w, c, 4)
			local what = "effects " .. fx .. ", " .. m[1]
			print(("  portal, %-22s 2.9: %.1f calls, %d Lua steps a frame, %.0f KB in 4 s   3.0: %.1f calls, %d steps, %.1f KB"):format(
				what, was.calls, was.steps, was.kb, is.calls, is.steps, is.kb))
			local most = COST[fx][m[1]]
			for i, x in ipairs({ { "calls to the game", is.calls, was.calls }, { "Lua steps", is.steps, was.steps } }) do
				if most[i] == TODAY then
					ok(x[2] <= x[3], ("%s: %.1f %s a frame, 2.9 takes %.1f"):format(what, x[2], x[1], x[3]))
				else
					ok(x[2] <= most[i], ("%s: %.1f %s a frame, budget %.1f (2.9 takes %.1f)"):format(what, x[2], x[1], most[i], x[3]))
					ok(most[i] == 0 or x[2] > x[3], ("%s: %.1f %s a frame, 2.9 takes %.1f: no longer dearer, write TODAY"):format(what, x[2], x[1], x[3]))
				end
			end
			ok(is.kb <= 1, ("%s: %.1f KB left behind in 4 s, 2.9 %.1f"):format(what, is.kb, was.kb))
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

-- the strengths the game would not have drawn, by the line that asked for them
local function lost(w)
	local out = {}
	for line in pairs(w.alphaKept or {}) do if line:find("FX/Effects.lua", 1, true) then out[#out + 1] = line end end
	table.sort(out)
	return table.concat(out, ", ")
end

test("v3 portal: it begins to turn in the moment its page is shown, just before the page fades in: every strength is kept until that is over", function()
	for _, how in ipairs({ "FadeIn", "SlideIn" }) do
		local w, _, W, box, portal = stage(true, "full")
		box:Hide()
		w:advance(0.5)
		portal(220, { ring = true, disc = true, open = 1 })
		if how == "FadeIn" then W.Theme.Animate.FadeIn(box, 0.9) else W.Theme.Animate.SlideIn(box, 40, 0.9) end
		eq(W.FX.Stats().portals, 1, "control: it turns")
		w:advance(0.5)
		ok(H.underAlphaAnim(box), "control: the page still fades")
		w:advance(1.5)
		eq(lost(w), "", how)
		clean(w)
	end
end)

test("v3 portal: two pages fade at once, the first one longer: the portal on it waits for its own", function()
	local w, c, W, box, portal = stage(true, "full")
	portal(220, { ring = true, disc = true, open = 1 })
	local other = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	other:SetPoint("LEFT") other:SetSize(300, 300)
	W.FX.Portal(other, 120, { ring = true, disc = true, open = 1 }):SetPoint("CENTER", other, "CENTER")
	w:advance(1)
	eq(W.FX.Stats().portals, 2, "control: both turn")
	W.Theme.Animate.FadeIn(box, 1.2)
	w:advance(0.1)
	W.Theme.Animate.FadeIn(other, 0.2)
	w:advance(0.8)
	ok(H.underAlphaAnim(box) and not H.underAlphaAnim(other), "control: only the first still fades")
	w:advance(1.5)
	eq(lost(w), "", "nothing was told to a page that fades")
	clean(w)
end)

test("v3 portal: its sparks come one by one, not all in the moment its page opens, and stop coming while it is hidden", function()
	local w, c, W, box, portal = stage(true, "full")
	local made = #c.widgets
	local p = portal(220, { ring = true })
	ok(#c.widgets - made < 40, "made with " .. #c.widgets - made .. " parts") -- (the sparks and what moves them are ninety more)
	eq(#p.sparks, 0, "no spark yet")
	local had = 0
	for i = 1, 16 do
		w:advance(1 / 60)
		ok(#p.sparks - had <= 1, "at most one a frame")
		had = #p.sparks
	end
	ok(had >= 4, "and they do come: " .. had .. " after sixteen frames")
	box:Hide()
	w:advance(1)
	eq(#p.sparks, had, "none is made for a page nobody sees")
	box:Show()
	w:advance(1)
	eq(#p.sparks, 18, "all of them, a second after it shows again")
	for i, s in ipairs(p.sparks) do ok(s:IsShown() and s.fly:IsPlaying(), "spark " .. i .. " flies") end
	clean(w)
end)
