-- Small looks: the stars over a driver's head move again after a fight, a new theme reaches every part of a page, and nothing stands still in the air.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function lit(w, obs, name, bars)
	local W = obs.W
	local key = W.Key(name)
	local d = W.drivers[key] or { name = name, short = name, key = key, state = "open", price = 5000, dest = "Undercity", service = name }
	d.at, d.seen, d.ver = W.Now(), W.Now(), W.GLOW.VER
	d.glow = bars >= 10 and "X" or tostring(bars)
	d.glowTier = W.GlowTier(d.glow)
	W.drivers[key] = d
	W.Plates.GLOW.dirty = true
end
local function moves(w, GL, h)
	local function where()
		local out = { tostring(h.megaPx) }
		for _, s in ipairs(h.stars) do local _, _, _, x, y = s:GetPoint(1) out[#out + 1] = ("%.2f %.2f %s"):format(x or 0, y or 0, tostring(s.px)) end
		return table.concat(out, " ")
	end
	local a = where()
	w:advance(0.4)
	return GL.active[h] == true and where() ~= a
end

for _, bars in ipairs({ 6, 10 }) do
	test("v300 g2 glow: the stars over a driver move again after a fight (" .. bars .. ")", function()
		local w = T.newWorld()
		local obs = T.rider(w, T.TESTCHAR)
		T.settle(w)
		local P, GL = obs.W.Plates, obs.W.Plates.GLOW
		w:addBot("Glowbota")
		obs:showPlate("Glowbota", { force = true })
		lit(w, obs, "Glowbota", bars)
		P.GlowSweep()
		local h = GL.byUnit["nameplate" .. obs:plateIndexOf("Glowbota")]
		w:advance(3)
		lit(w, obs, "Glowbota", bars)
		ok(h and h:IsShown() and moves(w, GL, h), "control: they move")
		w:enterCombat(obs)
		w:advance(1)
		ok(not h:IsShown() and not GL.active[h], "nothing in the fight")
		w:leaveCombat(obs)
		w:advance(0.1)
		lit(w, obs, "Glowbota", bars)
		ok(h:IsShown() and moves(w, GL, h), "they move again")
		eq(#w.errors, 0, table.concat(w.errors, "; "))
		T.clean(w)
	end)
end

test("v300 g2 glow: a rise that a fight cut off is finished after it", function()
	local w = T.newWorld()
	local obs = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local P, GL = obs.W.Plates, obs.W.Plates.GLOW
	w:addBot("Glowbota")
	obs:showPlate("Glowbota", { force = true })
	lit(w, obs, "Glowbota", 6)
	P.GlowSweep()
	local h = GL.byUnit["nameplate" .. obs:plateIndexOf("Glowbota")]
	w:advance(0.5)
	lit(w, obs, "Glowbota", 10)
	P.GlowSweep()
	w:advance(0.1)
	ok(h.collapse, "control: on its way")
	w:enterCombat(obs)
	w:advance(1)
	w:leaveCombat(obs)
	w:advance(3)
	ok(not h.collapse and #h.shot == 0, "done")
	ok(h.mega and h.mega:IsShown(), "one big star stands there")
	T.clean(w)
end)

test("v300 g2 stowaways: another theme paints the signal bars on the open page again", function()
	local L = dofile(T.dir .. "/ui/stow/lib.lua")(T)
	local w, c, S = L.load()
	L.spots(S, { { id = "c1", place = "Orgrimmar", kind = "town" }, { id = "c2", creature = "s2", place = "Crossroads", kind = "town" } })
	local Th = c.W.Theme
	Th.SetTheme("night")
	S.OpenShelf()
	w:advance(1.5)
	local seg
	for _, f in ipairs(c.widgets) do if f.signal and f.signal.seg and f.signal:IsVisible() then seg = f.signal.seg[1] end end
	ok(seg, "control: a signal on the page")
	local function colour(what)
		local q = T.H.state[seg].color
		for i, v in ipairs({ Th.RGB("accent") }) do if i <= 3 then ok(math.abs(q[i] - v) < 0.01, what .. ": part " .. i .. " is " .. q[i] .. ", not " .. v) end end
	end
	colour("control")
	Th.SetTheme("daylight")
	colour("daylight")
	-- a bar that is not lit is as faint as those at the top of the phone, and the lines between the rows are whole pixels
	local faint, lines = 0, 0
	for _, f in ipairs(c.widgets) do
		if f.signal and f.signal.seg and f.signal:IsVisible() then
			for i, t in ipairs(f.signal.seg) do
				if i > (f.lit or 0) then
					faint = faint + 1
					ok((T.H.state[t].color[4] or 1) <= 0.3, "bar " .. i .. " is not lit, and faint")
				end
			end
			if f.line:IsVisible() then
				lines = lines + 1
				local tall = f.line:GetHeight() * Th.PixelScale(f)
				ok(math.abs(tall - math.floor(tall + 0.5)) < 0.01, "a line of " .. tall .. " pixels")
			end
		end
	end
	ok(faint > 0 and lines > 0, "control: bars that are not lit, and a line")
	T.clean(w)
end)

test("v300 g2 helper sign: its green can be seen on paper as well as at night", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local Th = c.W.Theme
	local function lum(name)
		local out = 0
		for i, v in ipairs({ Th.RGB(name) }) do if i <= 3 then out = out + ({ 0.2126, 0.7152, 0.0722 })[i] * (v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4) end end
		return out
	end
	for _, id in ipairs({ "daylight", "parchment", "rose", "daylight_deluxe", "night", "classic", "daylight" }) do
		Th.SetTheme(id)
		local a, b = lum("helperGreen"), lum("black")
		if a < b then a, b = b, a end
		local k = (a + 0.05) / (b + 0.05)
		ok(k >= 3, id .. ": " .. k .. " to 1")
	end
	T.clean(w)
end)

test("v300 g2 coins: a burst on its way goes when the player asks for no movement", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local W = c.W
	for key, value in pairs({ reduceMotion = true, fx = "off", particleIntensity = "off" }) do
		local was = W.db[key]
		W.db.reduceMotion, W.db.fx, W.db.particleIntensity = false, nil, "low"
		local host = c.env.CreateFrame("Frame", nil, c.env.UIParent)
		host:SetSize(320, 420)
		host:SetPoint("CENTER")
		host:Show()
		local LP = W.LivingParticles
		local before = LP.Stats().active
		local h = LP.Attach(host, { skin = "liquid_gold", maxCount = 12, intensity = "off" })
		ok(LP.Burst(h, "coin", 8, 160, 200) > 0, "control: " .. key)
		w:advance(0.1)
		W.db[key] = value
		W.Fire("SETTINGS", key)
		w:advance(0.1)
		eq(LP.Stats().active, 0, key .. ": none stands in the air (" .. before .. " before)")
		LP.Detach(h)
		W.db[key] = was
	end
	T.clean(w)
end)
