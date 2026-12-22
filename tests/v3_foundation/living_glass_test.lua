-- tests/v3_foundation/living_glass_test.lua: FX.Motion.LivingGlass (FX/Living/Motion.lua, version 3): a living theme's three
-- drifting pictures on a glass of any size, cut to its round corners. It moves only where and while it may, costs nothing while
-- nobody sees it, and on Full less than 2.9's living window while it is open.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local S = H.state
local C = dofile(T.dir .. "/v3_foundation/motion_cost.lua")(H)

local LIVING = { "arcane_plasma", "fel_fire", "molten", "frost", "liquid_gold", "shadow", "midnight_neon", "daylight_deluxe", "colorblind_safe" }

-- pictures: as after the restart that brings the new ones (the test names them; whether the files lie in Media is the art's test)
local function stage(pictures, fx, theme, tall)
	local w = T.newWorld({ frameStep = 1 / 60 })
	local c = T.rider(w, "Plain Rider", { screenW = 1920, screenH = 1080, physW = (tall or 1080) * 16 / 9, physH = tall or 1080 })
	T.settle(w, 5)
	local W = c.W
	W.db.fx = fx or "full"
	W.Fire("SETTINGS", "fx")
	if pictures then
		local layer = {}
		for _, id in ipairs(LIVING) do
			for k = 1, 3 do layer[id .. "_" .. k] = { "layer_" .. id .. "_" .. k, 0.2 * k, 0.5, 1, spot = { 0.2 * k, 0.5, 1, 0.6 } } end
		end
		local all = {} -- (the look table's own keeps the rest: other parts read that)
		for k, v in pairs(W.Theme.ART or {}) do all[k] = v end
		all.layer, all.disc = layer, { 512, 512, 362, 512, 256, 256, 180, 256, 128, 128, 90, 128, 64, 64, 44, 64, 32, 32, 22, 32 }
		W.Theme.ART = all
		W.Theme.HasArt = function() return true end
	end
	local function pick(id)
		W.db.theme = id
		W.Theme.ApplyTheme(id, true)
		W.Fire("SETTINGS", "theme")
	end
	pick(theme or "frost")
	local host = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	host:SetPoint("TOPLEFT", c.env.UIParent, "TOPLEFT", 100, -100) host:SetSize(360, 640)
	return w, c, W, host, pick
end
-- T.MayMove as the contract has it: Effects Light is Calm
local function mayMove(W)
	W.Theme.MayMove = function(f)
		if not f:IsVisible() or W.InCombat() or W.Theme.ReduceMotion() or W.db.fx == "off" then return "off" end
		return W.db.fx == "light" and "calm" or "full"
	end
	W.Fire("SETTINGS", "fx")
end
local function clean(w)
	for path in pairs(w.missingFiles) do
		if path:find("\\Media\\v3\\", 1, true) then w.missingFiles[path] = nil end
	end
	T.clean(w)
end
local function at(g, k) return g.u[k] .. " " .. g.v[k] end
local function file(t) return tostring(S[t].texture):match("([^\\]+)$") end
local function shown(g)
	local n = 0
	for k = 1, 3 do for i = 1, 7 do if g.pieces and g.pieces[k][i]:IsShown() then n = n + 1 end end end
	return n
end

test("v3 living glass: every living theme draws its three layers, an ordinary theme makes nothing at all", function()
	local w, c, W, host, pick = stage(true, "full", "classic")
	local n = #c.widgets
	local g = W.FX.Motion.LivingGlass(host, { corner = 33 })
	eq(W.FX.Motion.LivingGlass(host), g, "once per host")
	w:advance(0.5)
	eq(#c.widgets - n, 1, "in an ordinary theme one empty frame that says when the window is seen")
	eq(C.scripts(c, "FX/Living/Motion.lua"), 0, "and no script")
	for _, id in ipairs(LIVING) do
		pick(id)
		w:advance(0.2)
		local def = W.Theme.Skins.Get(id)
		eq(shown(g), 21, id .. ": three layers of seven pieces")
		for k = 1, 3 do
			local p, L = g.pieces[k][6], def.materialLayers[k]
			eq(file(p), "layer_" .. id .. "_" .. k, id .. ": its own picture")
			eq(p:GetBlendMode(), "BLEND", id .. ": laid over the glass, so snow behind it is not washed out")
			ok(math.abs(p:GetAlpha() - L.alpha * (def.isLight and 0.80 or 0.85)) < 0.001, id .. ": as strong as on the approved screen, " .. p:GetAlpha())
			ok(math.abs(p:GetVertexColor() - 0.2 * k) < 0.01, id .. ": in the colour of the art table")
		end
	end
	pick("classic")
	w:advance(0.2)
	eq(shown(g), 0, "an ordinary theme again: the glass is plain")
	eq(C.scripts(c, "FX/Living/Motion.lua"), 0, "and nothing runs")
	-- (once the look table works the readable words out, it counts with the same strengths)
	if type(W.Theme.GlassWindow) == "function" then
		pick("frost") eq(W.Theme.Look("win.living"), 0.85, "the sum for readable words, dark")
		pick("daylight_deluxe") eq(W.Theme.Look("win.living"), 0.80, "and light")
	end
	clean(w)
end)

test("v3 living glass: until the restart it is 2.9's own picture, as strong as 2.9 shows it, and asks for no new one", function()
	local w, _, W, host, pick = stage(false, "full", "frost")
	local g = W.FX.Motion.LivingGlass(host, { corner = 33 })
	w:advance(0.5)
	local M = W.FX.Motion
	for _, id in ipairs({ "frost", "daylight_deluxe" }) do
		pick(id)
		w:advance(0.2)
		local def = W.Theme.Skins.Get(id)
		for k = 1, 3 do
			local p, L = g.pieces[k][1], def.materialLayers[k]
			ok(tostring(S[p].texture):find("\\Media\\skins\\" .. L.tex, 1, true), id .. ": " .. tostring(S[p].texture))
			eq(p:GetBlendMode(), L.blend, id .. ": blended as in 2.9")
			ok(math.abs(p:GetAlpha() - L.alpha * (def.isLight and M.GLASS_LAYER.light or M.GLASS_LAYER.dark)) < 0.001, id .. ": as strong")
			ok(math.abs(p:GetVertexColor() - 1) < 0.001, id .. ": in its own colours")
		end
	end
	for path in pairs(w.missingFiles) do ok(false, "a picture that is not there yet was asked for: " .. path) end
	T.clean(w)
end)

-- (the fake game does not say which masks a picture has: count them here)
local function countMasks(fn)
	local cuts, class = {}, H.classes.Texture
	local add, drop = class.AddMaskTexture, class.RemoveMaskTexture
	class.AddMaskTexture = function(t, m) cuts[t] = (cuts[t] or 0) + 1 return add(t, m) end
	class.RemoveMaskTexture = function(t, m) cuts[t] = (cuts[t] or 0) - 1 return drop(t, m) end
	local good, err = pcall(fn, cuts)
	class.AddMaskTexture, class.RemoveMaskTexture = add, drop
	if not good then error(err, 0) end
end

test("v3 living glass: at any size and corner the pieces cover the glass exactly once, on whole pixels, and the picture runs through", function()
	countMasks(function(cuts)
	for _, tall in ipairs({ 1080, 1440, 2160 }) do
		local w, _, W, host = stage(true, "off", "frost", tall)
		local g = W.FX.Motion.LivingGlass(host, { corner = 33 })
		w:advance(0.1)
		local px = host:GetEffectiveScale() * tall / 768
		local function check(what, W0, H0, R, masks)
			local x0, y0 = 1e9, 1e9
			local area, x1, y1 = 0, -1e9, -1e9
			local slope
			for i = 1, 7 do
				local p = g.pieces[2][i]
				if p:IsShown() then
					local _, rel, _, x, y = p:GetPoint(1)
					eq(rel, host, what .. ": placed on the host")
					y = -y
					local pw, ph = p:GetWidth(), p:GetHeight()
					for _, e in ipairs({ x, y, x + pw, y + ph }) do
						ok(math.abs(e * px - math.floor(e * px + 0.5)) < 0.01, ("%s: piece %d has an edge between two pixels (%.3f)"):format(what, i, e * px))
					end
					area = area + pw * ph
					x0, y0, x1, y1 = math.min(x0, x), math.min(y0, y), math.max(x1, x + pw), math.max(y1, y + ph)
					-- one picture runs through all pieces: the same place in it wherever it is asked
					local u0, u1, v0, v1 = unpack(S[p].texCoord)
					local here = u0 - x * W.Theme.Skins.Get("frost").materialLayers[2].scaleU / 520
					slope = slope or here
					ok(math.abs(here - slope) < 1e-6 and u1 > u0 and v1 > v0, what .. ": the pieces show one picture")
					eq(cuts[p] or 0, i <= 4 and masks and 1 or 0, what .. ": only the corners are cut, by one mask each")
				end
			end
			ok(math.abs(area - (x1 - x0) * (y1 - y0)) < 0.01, what .. ": no hole and no overlap")
			ok(math.abs(x1 - x0 - W0) <= 1 / px and math.abs(y1 - y0 - H0) <= 1 / px, ("%s: covers %d x %d"):format(what, W0, H0))
			if masks then
				local size = g.masks[1]:GetWidth()
				ok(size >= 2 * R - 1 / px - 0.01, what .. ": the mask reaches round the corner, " .. size)
			end
			return y1
		end
		check("a window", 360, 640, 33, true)
		host:SetSize(360, 47)
		w:advance(0.1)
		check("folded, less high than two corners", 360, 47, 23, true)
		host:SetSize(511.3, 803.7)
		w:advance(0.1)
		check("dragged to an odd size", 511.3, 803.7, 33, true)
		g:Shape(-1 / px, -1 / px, 360 + 2 / px, 640 + 2 / px, 40)
		check("a pixel under its frame", 360 + 2 / px, 640 + 2 / px, 40, true)
		host:SetSize(300, 300)
		w:advance(0.1)
		check("a glass with its own shape keeps it", 360 + 2 / px, 640 + 2 / px, 40, true)
		g:Shape(0, 0, 200, 100, 0)
		eq(shown(g), 3, "square: one piece per layer")
		check("square", 200, 100, 0, false)
		g:Shape(nil, nil, nil, nil, 20)
		check("the whole host again", 300, 300, 20, true)
		clean(w)
	end
	end)
end)

test("v3 living glass: drawn at another size while it is open, its edges are on whole pixels at once, also while it stands still", function()
	for _, fx in ipairs({ "full", "off" }) do
		local w, c, W, host = stage(true, fx, "frost")
		local win = c.env.CreateFrame("Frame", nil, c.env.UIParent)
		win:SetPoint("TOPLEFT", c.env.UIParent, "TOPLEFT", 100, -100) win:SetSize(360, 640)
		host:SetParent(win) host:ClearAllPoints() host:SetAllPoints(win)
		local g = W.FX.Motion.LivingGlass(host, { corner = 33 })
		w:advance(0.1)
		local mask = file(g.masks[1])
		local function check(what)
			local px = host:GetEffectiveScale() * c.physH / 768
			ok(math.abs(g.px - px) < 0.001, ("%s, effects %s: laid for %.3f pixels a unit, it is %.3f"):format(what, fx, g.px, px))
			for i = 1, 7 do
				local _, _, _, x, y = g.pieces[1][i]:GetPoint(1)
				for _, e in ipairs({ x, -y, x + g.pieces[1][i]:GetWidth(), -y + g.pieces[1][i]:GetHeight() }) do
					ok(math.abs(e * px - math.floor(e * px + 0.5)) < 0.01, ("%s, effects %s: piece %d has an edge between two pixels (%.3f)"):format(what, fx, i, e * px))
				end
			end
		end
		c.physH, c.physW = 1080, 1920
		check("as it was made")
		win:SetScale(1.3) -- the size in Settings; an addon that scales the whole interface does it to UIParent, and nobody says so
		check("the window's size")
		ok(file(g.masks[1]) ~= mask, "its corners from a larger picture: " .. file(g.masks[1]))
		c.env.UIParent:SetScale(c.env.UIParent:GetScale() * 0.83)
		check("the interface's size, without a word from the game")
		c.physH, c.physW = 1440, 2560
		c:fire("DISPLAY_SIZE_CHANGED")
		check("another screen")
		S[c.env.UIParent].scale = (S[c.env.UIParent].scale or 1) * 1.21 -- (the game's own slider calls no Lua)
		c:fire("UI_SCALE_CHANGED")
		check("the game's own slider")
		-- hidden meanwhile: nothing is done until it is seen
		win:Hide()
		local was = g.px
		win:SetScale(0.9)
		eq(g.px, was, "hidden: left alone")
		win:Show()
		check("seen again")
		clean(w)
	end
end)

test("v3 living glass: asked for again with another corner, strength or layer, it takes them over", function()
	local w, _, W, host = stage(true, "full", "frost")
	local M = W.FX.Motion
	local g = M.LivingGlass(host, { corner = 33 })
	w:advance(0.1)
	local L = W.Theme.Skins.Get("frost").materialLayers[1]
	local px = g.px
	local function corner() return math.floor(g.pieces[1][1]:GetWidth() * px + 0.5) end
	eq(corner(), math.floor(33 * px + 0.5), "the corner it was made with")
	eq(M.LivingGlass(host, { corner = 10, strength = 0.2, layer = "ARTWORK", sub = 3 }), g, "the same handle")
	eq(corner(), math.floor(10 * px + 0.5), "the new corner, at once")
	ok(math.abs(g.pieces[1][1]:GetAlpha() - L.alpha * 0.2) < 0.001, "the new strength: " .. g.pieces[1][1]:GetAlpha())
	for k = 1, 3 do
		local layer, sub = g.pieces[k][1]:GetDrawLayer()
		eq(layer .. " " .. sub, "ARTWORK " .. (2 + k), "the new layer, in the same order")
	end
	-- what is not given stays, and a second call that says nothing changes nothing
	M.LivingGlass(host, { corner = 20 })
	ok(math.abs(g.pieces[1][1]:GetAlpha() - L.alpha * 0.2) < 0.001, "only the corner was given: the strength stays")
	M.LivingGlass(host)
	eq(corner(), math.floor(20 * px + 0.5), "nothing given: nothing changes")
	-- hidden: there when it is next seen
	host:Hide()
	M.LivingGlass(host, { corner = 14 })
	host:Show()
	eq(corner(), math.floor(14 * px + 0.5), "changed while hidden")
	-- a glass with a shape of its own keeps that shape's corner
	g:Shape(0, 0, 200, 100, 25)
	M.LivingGlass(host, { corner = 8 })
	eq(corner(), math.floor(25 * px + 0.5), "the corner of g:Shape is the one that counts")
	g:Shape()
	eq(corner(), math.floor(8 * px + 0.5), "and the whole host again has its own")
	clean(w)
end)

test("v3 living glass: hidden, in a fight, with Reduce motion or Effects off it stands where it is and no script runs", function()
	for _, pictures in ipairs({ true, false }) do
		for _, fx in ipairs({ "full", "light" }) do
			local w, c, W, host, pick = stage(pictures, fx, "molten")
			if fx == "light" then mayMove(W) end
			local g = W.FX.Motion.LivingGlass(host, { corner = 33 })
			w:advance(0.1)
			local function moves(why)
				local a, b, d = at(g, 1), at(g, 2), at(g, 3)
				w:advance(0.5)
				ok(at(g, 1) ~= a and at(g, 2) ~= b and at(g, 3) ~= d, why .. ": all three drift")
				eq(C.scripts(c, "FX/Living/Motion.lua"), 1, why .. ": through the one shared script")
			end
			local function still(why)
				local a = at(g, 1) .. at(g, 2) .. at(g, 3)
				local m = C.run(w, c, 0.5)
				eq(at(g, 1) .. at(g, 2) .. at(g, 3), a, why .. ": stands where it is")
				eq(C.scripts(c, "FX/Living/Motion.lua"), 0, why .. ": no script of the living themes runs")
				eq(m.calls, 0, why .. ": nothing is asked of the game")
				eq(m.steps, 0, why .. ": and nothing is worked out")
			end
			local function setting(key, v)
				W.db[key] = v
				W.Fire("SETTINGS", key)
			end
			moves("open")
			host:Hide()
			still("hidden")
			local was = file(g.pieces[1][1])
			pick("frost")
			eq(file(g.pieces[1][1]), was, "a theme picked while hidden is not loaded")
			still("hidden, another theme")
			host:Show()
			ok(file(g.pieces[1][1]):find("frost", 1, true), "it is there when the window is next seen")
			moves("seen again")
			w:enterCombat(c)
			still("fight")
			eq(shown(g), 21, "it is still drawn in a fight")
			pick("molten")
			ok(file(g.pieces[1][1]):find("molten", 1, true), "a theme picked in a fight shows, still")
			still("fight, another theme")
			w:leaveCombat(c)
			moves("after the fight")
			setting("reduceMotion", true)
			still("Reduce motion")
			setting("reduceMotion", false)
			moves("Reduce motion off again")
			setting("fx", "off")
			still("Effects off")
			setting("fx", fx)
			moves("Effects on again")
			local dust = W.db.particleIntensity
			setting("particleIntensity", "off")
			still("the living effects' own switch")
			setting("particleIntensity", dust)
			moves("and on again")
			clean(w)
		end
	end
end)

test("v3 living glass: T.MayMove decides when it is there; Calm drifts at a little over half of Full's speed", function()
	local w, c, W, host = stage(true, "full", "frost")
	local answer, asked = "full", nil
	W.Theme.MayMove = function(f) asked = f return answer end
	local g = W.FX.Motion.LivingGlass(host, { corner = 33 })
	w:advance(0.1)
	eq(asked, host, "asked about the window")
	local L = W.Theme.Skins.Get("frost").materialLayers[1]
	local function run()
		local v = g.v[1]
		w:advance(2)
		local by = (g.v[1] - v) % 1
		return by > 0.5 and by - 1 or by
	end
	ok(math.abs(run() - 2 * 0.6 * L.dirV) < 0.004, "full: the approved screen's speed")
	answer = "calm"
	W.Fire("SETTINGS", "fx")
	ok(math.abs(run() - 2 * 0.35 * L.dirV) < 0.004, "calm: slower")
	-- laid in steps of half a unit
	local n = { 0, 0, 0 }
	for k = 1, 3 do
		local p = g.pieces[k][6]
		local raw = p.SetTexCoord
		p.SetTexCoord = function(...) n[k] = n[k] + 1 return raw(...) end
	end
	w:advance(2)
	for k = 1, 3 do
		local D = W.Theme.Skins.Get("frost").materialLayers[k]
		local units = 2 * 0.35 * 520 * math.max(math.abs(D.dirU) / D.scaleU, math.abs(D.dirV) / D.scaleV)
		ok(n[k] <= units / 0.5 + 2, ("layer %d glides %.0f units: laid %d times, not in all 120 frames"):format(k, units, n[k]))
		ok(n[k] >= units / 1.6, "and no step is much longer than one unit: " .. n[k])
	end
	answer = "off"
	W.Fire("SETTINGS", "fx")
	eq(C.scripts(c, "FX/Living/Motion.lua"), 0, "off: asleep")
	clean(w)
end)

test("v3 living glass: it never takes the mouse, scales nothing, has no words and draws no ride number", function()
	local w, c, W, host = stage(true, "full", "shadow")
	local n = #c.widgets
	local real, dice = math.random, 0
	local good, err = pcall(function()
		W.FX.Motion.LivingGlass(host, { corner = 33 })
		math.random = function(...) dice = dice + 1 return real(...) end
		for _ = 1, 120 do w:frame(1 / 60) end
	end)
	math.random = real
	ok(good, tostring(err))
	eq(dice, 0, "calls of math.random")
	for i = n + 1, #c.widgets do
		local x = c.widgets[i]
		local kind = S[x].otype
		ok(kind == "Frame" or kind == "Texture" or kind == "MaskTexture", "only frames and pictures, not " .. tostring(kind))
		if kind == "Frame" then ok(not x:IsMouseEnabled(), "no frame of it takes the mouse") end
	end
	clean(w)
end)

-- Beside 2.9's living window alone (its glass, its edge and its painted places, on a window of this size), both under the same
-- saved setting: what a player pays today and what the new glass asks. calm: T.MayMove answers "calm" for a saved Light.
local function beside(fx, calm, judge)
	local most
	for _, id in ipairs(LIVING) do
		local w, c, W, host = stage(true, fx, id)
		W.db.glass = 40
		local M = W.FX.Motion
		local win = c.env.CreateFrame("Frame", nil, c.env.UIParent)
		win:SetPoint("CENTER") win:SetSize(360, 640)
		local old = M.AttachPhoneArt(win, win)
		w:advance(0.5)
		local was = C.run(w, c, 1)
		old:Stop()
		win:Hide()
		if calm then mayMove(W) else W.Theme.MayMove = nil end
		M.LivingGlass(host, { corner = 33 })
		w:advance(0.5)
		local is = C.run(w, c, 1)
		judge(("effects %s%s, %s"):format(fx, calm and " as Calm" or "", id), is, was)
		ok(is.kb <= 0.5, ("%s: %.1f KB left behind in a second"):format(id, is.kb))
		if not most or is.calls > most[1] then most = { is.calls, is.steps, id, was.calls, was.steps } end
		clean(w)
	end
	print(("  living glass, effects %-13s dearest theme %-15s %4.1f calls, %3d Lua steps a frame   (2.9 on the same setting: %.1f calls, %d steps)"):format(
		fx .. (calm and " as Calm" or ""), most[3], most[1], most[2], most[4], most[5]))
end

test("v3 living glass: open, on Full it costs less than 2.9's living window, on Light and Off nothing, as in 2.9; no memory left behind", function()
	beside("full", false, function(what, is, was)
		ok(is.calls <= was.calls, ("%s: %.1f calls to the game a frame, 2.9's living window %.1f"):format(what, is.calls, was.calls))
		ok(is.steps <= was.steps, ("%s: %d Lua steps a frame, 2.9's living window %d"):format(what, is.steps, was.steps))
	end)
	for _, fx in ipairs({ "light", "off" }) do -- (Light, while no T.MayMove calls it Calm: the layers stand, as in 2.9)
		beside(fx, false, function(what, is, was)
			eq(was.calls + was.steps, 0, what .. ": 2.9's stand still")
			eq(is.calls + is.steps, 0, what .. ": and these")
		end)
	end
end)

-- The one place where the new glass is DEARER than today: once T.MayMove calls a saved Light Calm, its layers drift where 2.9's
-- stand still. A budget of its own; one unit a step in place of half (CALM_STEP in FX/Living/Motion.lua) would halve it.
test("v3 living glass: a saved Light that is shown as Calm costs MORE than in 2.9, where it stood still, within its own budget", function()
	beside("light", true, function(what, is, was)
		eq(was.calls + was.steps, 0, what .. ": 2.9's stand still")
		ok(is.calls > 0 and is.calls <= 18, ("%s: %.1f calls to the game a frame, budget 18"):format(what, is.calls))
		ok(is.steps <= 500, ("%s: %d Lua steps a frame, budget 500"):format(what, is.steps))
	end)
end)
