-- tests/v3_shell/glass_size_test.lua: the glass of version 3 at every window size (UI/Phone.lua, Glass). It is put together from
-- pieces for the size at hand, so no height needs a picture of its own: every layer covers the whole glass once, and where the
-- round corners meet the frame no light of the world comes through. The round edges are read from the pictures themselves.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local S = H.state
local Drawn = assert(loadfile(T.dir .. "/lib/drawn_contrast.lua"))(T)

local LOOKS = { "mix", "phone", "glass", "slab" }
local HEIGHTS = { 600, 606, 640, 677, 731, 800, 820, 1040 } -- (Normal is 600, Tall at most 820; the two the first test screen had pictures for)

local function open(tall, wide)
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { saved = { Wuber = { coach = true, reduceMotion = true } }, screenW = 1920, screenH = 1080, physW = wide or tall * 16 / 9, physH = tall })
	c.W.UI.Toggle(true)
	w:advance(4)
	return w, c, c.W.UI.state
end
local function near(a, b, tol, what) ok(math.abs(a - b) <= tol, what .. ": " .. tostring(a) .. " is " .. tostring(b)) end
local function edges(t)
	local q = H.rect(t)
	return q.l, q.b, q.l + q.w, q.b + q.h
end

-- the pieces of one layer cover the box l, b, r, t once: they reach its edges, none lies on another and none is missing
local function covers(list, l, b, r, t, what)
	local area, boxes = 0, {}
	local L, B, R, Top = 1e9, 1e9, -1e9, -1e9
	for _, p in ipairs(list) do
		if p:IsShown() then
			local x0, y0, x1, y1 = edges(p)
			area = area + (x1 - x0) * (y1 - y0)
			L, B, R, Top = math.min(L, x0), math.min(B, y0), math.max(R, x1), math.max(Top, y1)
			for _, o in ipairs(boxes) do
				local over = math.min(x1, o[3]) - math.max(x0, o[1])
				local high = math.min(y1, o[4]) - math.max(y0, o[2])
				ok(over < 0.01 or high < 0.01, what .. ": two pieces lie on each other")
			end
			boxes[#boxes + 1] = { x0, y0, x1, y1 }
		end
	end
	near(L, l, 0.01, what .. ", left") near(B, b, 0.01, what .. ", foot") near(R, r, 0.01, what .. ", right") near(Top, t, 0.01, what .. ", top")
	near(area, (r - l) * (t - b), 0.5, what .. ": no gap")
end

test("v3 glass sizes: at every height, narrow and wide, each layer covers the whole glass once, in every look", function()
	for _, tall in ipairs({ 1080, 1440 }) do
		local w, c, ui = open(tall)
		local W, g = c.W, ui.phone.glass
		W.Theme.SetTheme("arcane_plasma")
		w:advance(0.5)
		eq(W.Theme.IsLiving(), true, "control: a theme with moving colours")
		for _, look in ipairs(LOOKS) do
			W.Theme.SetLook(look)
			for i, h in ipairs(HEIGHTS) do
				ui.win:SetSize(i % 3 == 0 and 760 or 360, h)
				w:advance(0.1)
				local what = ("%s, %d high, screen %d"):format(look, h, tall)
				local l, b, r, t = edges(g.box)
				local px = g.box:GetEffectiveScale() / c.env.UIParent:GetEffectiveScale() / W.Theme.PixelScale(ui.win)
				near(t - b, (h + g.top + 15) * (r - l) / g.w, px, what .. ": the glass is as high as the window with its status line and home strip")
				local o = g.fr > 0 and px or 0
				for _, name in ipairs({ "base", "grain", "shade" }) do covers(g[name], l - o, b - o, r + o, t + o, what .. ", " .. name) end
				for k = 1, 3 do covers(g.living.pieces[k], l - o, b - o, r + o, t + o, what .. ", moving colours " .. k) end
				-- the tab strip's fill lies on the glass's foot, as wide as the glass
				local _, _, _, top = edges(g.foot.fill[6])
				covers(g.foot.fill, l - o, b - o, r + o, top, what .. ", tab strip")
				near((top - b) * g.w / (r - l), 15 + (W.UI.TABBAR_H or 56), 1, what .. ": the tab strip's height")
				-- the line of light runs from corner to corner without a break
				for side = 1, 2 do
					local from = g.light.y + g.light.R
					for n, p in ipairs(g.light.side[side]) do
						near(p.from, from, 0.01, what .. ": the line of light goes on, side " .. side .. ", piece " .. n)
						ok(p.to >= p.from, what .. ": and never back")
						from = p.to
					end
					near(from, g.light.y + g.light.h - g.light.R, 0.01, what .. ": down to the lower corner")
				end
			end
		end
		T.clean(w)
	end
end)

local SQUARE = {} -- mask file -> how many of its own pixels it is wide
local function squares(Th)
	for i = 1, #Th.ART.disc, 2 do SQUARE["disc_" .. Th.ART.disc[i]] = Th.ART.disc[i + 1] end
	for i = 1, #Th.ART.hole, 2 do SQUARE["hole_" .. math.floor(Th.ART.hole[i] * 1000 + 0.5) .. "_" .. Th.ART.hole[i + 1]] = Th.ART.hole[i + 1] end
end
-- how solid a mask is at a point of the screen, softened between its own pixels as the game does
local function mask(m, x, y)
	local l, b, r, t = edges(m)
	local u, v = (x - l) / (r - l), (t - y) / (t - b)
	local n = SQUARE[S[m].texture:match("[^\\]+$")]
	if u < 0 or u > 1 or v < 0 or v > 1 then return S[m].texture:find("disc_", 1, true) and 0 or 1 end
	local fx, fy = u * n - 0.5, v * n - 0.5
	local x0, y0 = math.floor(fx), math.floor(fy)
	local function at(i, j) return (select(4, Drawn.texel(S[m].texture, (i + 0.5) / n, (j + 0.5) / n))) end
	local kx, ky = fx - x0, fy - y0
	local up = at(x0, y0) * (1 - kx) + at(x0 + 1, y0) * kx
	local low = at(x0, y0 + 1) * (1 - kx) + at(x0 + 1, y0 + 1) * kx
	return up * (1 - ky) + low * ky
end
local function inside(t, x, y)
	local l, b, r, up = edges(t)
	return t:IsShown() and x > l and x < r and y > b and y < up
end
-- how much of the world shows through the glass's fill and through the frame (or the dark outline of a look without one) at a point
local function through(g, x, y, glassA, frameA)
	local fill, rim = 0, 0
	for i, p in ipairs(g.base) do
		if inside(p, x, y) then fill = math.max(fill, g.pane.cut[i] and mask(g.pane.cut[i], x, y) or 1) end
	end
	local ring = g.fr > 0 and g.frame or g.outline
	for _, p in ipairs(ring.all) do
		if inside(p, x, y) then
			local k = 1
			for _, bend in ipairs(ring.bend) do
				if bend.t == p then k = mask(bend.out, x, y) * mask(bend.cut, x, y) end
			end
			rim = math.max(rim, k)
		end
	end
	return (1 - glassA * fill) * (1 - frameA * rim), fill, rim
end

-- From inside the glass out to the middle of the frame, across the bend of each corner: over snow a gap of a fraction of a pixel is a pale
-- line. So nowhere on the way may more of the world show than in the glass itself.
test("v3 glass sizes: no light comes through between the glass and its frame, at every height, on every corner", function()
	local checked, worst, where = 0, 0, "nowhere"
	for _, tall in ipairs({ 768, 1080, 1440, 2160 }) do
		local w, c, ui = open(tall)
		local W, g = c.W, ui.phone.glass
		squares(W.Theme)
		for i, h in ipairs(HEIGHTS) do
			local look = LOOKS[i % 4 + 1]
			for _, id in ipairs(i % 4 == 0 and { look, "phone" } or { look, "mix" }) do
				W.Theme.SetLook(id)
				ui.win:SetHeight(h)
				w:advance(0.1)
				local l, b, r, t = edges(g.box)
				local unit = (r - l) / g.w
				local px = unit / W.Theme.PixelScale(ui.win)
				local glassA, frameA = 0.6, g.fr > 0 and 1 or 0.5 -- (the fill at its thinnest, the frame solid)
				local R = g.R * unit
				-- (without a frame: as far as the glass's own edge, and there no more than the outline's half)
				local rim, most = g.fr > 0 and g.fr * unit / 2 or 0, g.fr > 0 and 1 - glassA or 0.5
				for corner = 1, 4 do
					local cx, cy = corner % 2 == 0 and r - R or l + R, corner > 2 and b + R or t - R
					local sx, sy = corner % 2 == 0 and 1 or -1, corner > 2 and -1 or 1
					for turn = 2, 88, 4 do
						local ax, ay = math.cos(math.rad(turn)) * sx, math.sin(math.rad(turn)) * sy
						for step = -3 * px, rim, px / 4 do
							local d = R + step
							local shows = through(g, cx + ax * d, cy + ay * d, glassA, frameA) - most
							checked = checked + 1
							if shows > worst then worst, where = shows, ("%s, %d high, screen %d, corner %d, %d degrees, %.2f pixels from the edge"):format(id, h, tall, corner, turn, step / px) end
						end
					end
				end
			end
		end
		T.clean(w)
	end
	ok(checked > 50000, "control: many places (" .. checked .. ")")
	ok(worst < 0.03, ("%.3f more of the world shows: %s"):format(worst, where))
end)

test("v3 glass sizes: a window the player put between two pixels has its moving colours on the glass, not beside it", function()
	local w, c, ui = open(1440)
	local W, g = c.W, ui.phone.glass
	W.Theme.SetTheme("frost")
	W.Theme.SetLook("glass")
	w:advance(0.5)
	W.db.pos = { "CENTER", "CENTER", 0, 0 }
	ui.win:ClearAllPoints()
	ui.win:SetPoint("CENTER", c.env.UIParent, "CENTER", 100.21, 33.17)
	W.Fire("WINDOW_DRAG", false)
	w:advance(0.1)
	ok(math.abs(g.dx) + math.abs(g.dy) > 0.01, "control: the glass stands beside the window, " .. g.dx .. " " .. g.dy)
	local l, b, r, t = edges(g.box)
	for k = 1, 3 do covers(g.living.pieces[k], l, b, r, t, "layer " .. k) end
	T.clean(w)
end)

-- How dark the layer behind the words is at each height of the glass, read from its pieces and the picture that fades.
local function darkness(g)
	return function(down) -- units from the window's own top
		local l, b, r, t = edges(g.box)
		local x, all = (l + r) / 2, {}
		for _, p in ipairs(g.shade) do all[#all + 1] = p end
		for _, p in ipairs(g.clear or {}) do all[#all + 1] = p end
		local y = t - (down + g.top) * (t - b) / g.h
		local sum = 0
		for _, p in ipairs(all) do
			if inside(p, x, y) then
				local _, pb, _, pt = edges(p)
				local a = select(4, p:GetVertexColor())
				if S[p].texture:find("fade", 1, true) then
					local u0, _, v0, v1 = unpack(S[p].texCoord or { 0, 1, 0, 1 })
					a = a * select(4, Drawn.texel(S[p].texture, 0.5, v0 + (v1 - v0) * (pt - y) / (pt - pb)))
				end
				sum = sum + a
			end
		end
		return sum
	end
end
test("v3 glass: where a page says it has no words the dark layer goes and comes back; up to there and from there on it is whole", function()
	local w, c, ui = open(1440)
	local W, UI, g = c.W, c.W.UI, ui.phone.glass
	W.Theme.SetTheme("arcane_plasma")
	W.Theme.SetLook("mix")
	w:advance(0.5)
	local full = W.Theme.Look("text.shade")[4]
	ok(full > 0.05, "control: this theme needs a dark layer, " .. full)
	local at = darkness(g)
	for y = 20, 560, 7 do near(at(y), full, 0.001, "a page that says nothing: even, at " .. y) end
	eq(UI.Halo(180, 134, 1), true, "a portal, and words anywhere")
	for y = 20, 560, 7 do near(at(y), full, 0.001, "still even, at " .. y) end
	local n = #c.widgets
	UI.Halo(180, 134, 1, 44, 300)
	eq(#c.widgets - n, 4, "four pictures, once")
	n = #c.widgets
	local function band(from, to, what)
		local was, least = 1, 1
		for y = 12, 560, 2 do
			local a = at(y)
			ok(a <= full + 0.001, what .. ": nowhere darker than the look says, at " .. y)
			if y < from - 0.5 or y > to + 0.5 then near(a, full, 0.001, what .. ": whole where words stand, at " .. y) end
			if y < (from + to) / 2 then ok(a <= was + 0.001, what .. ": it only goes, at " .. y) end
			was, least = a, math.min(least, a)
		end
		near(least, 0, 0.001, what .. ": and is gone in the middle")
		near(at(from + (to - from) * 0.5), 0, 0.001, what .. ": there")
	end
	band(44, 300, "round the portal")
	for i, h in ipairs(HEIGHTS) do
		ui.win:SetHeight(h)
		W.Theme.SetLook(LOOKS[i % 4 + 1])
		w:advance(0.1)
		full = W.Theme.Look("text.shade")[4]
		if full > 0 then band(44, 300, LOOKS[i % 4 + 1] .. ", " .. h .. " high") end
	end
	W.Theme.SetLook("mix")
	W.Theme.SetTheme("frost")
	w:advance(0.1)
	full = W.Theme.Look("text.shade")[4]
	local r0, g0, b0 = W.Theme.RGB(W.Theme.Look("text.shade"))
	local r1, g1, b1 = g.clear[2]:GetVertexColor()
	near(r1, r0, 0.001, "another theme: its colour") near(g1, g0, 0.001, "its colour") near(b1, b0, 0.001, "its colour")
	n = #c.widgets
	-- the page is scrolled: the place moves, and one that is nearly out of the window or too low for it is left dark
	UI.Halo(180, 60, 1, -40, 226)
	band(5, 226, "half out at the top")
	UI.Halo(180, 20, 1, 100, 140)
	for y = 20, 560, 7 do near(at(y), full, 0.001, "a slit is none, at " .. y) end
	UI.Halo(180, 134, 1, 60, 280)
	band(60, 280, "again")
	UI.Halo()
	for y = 20, 560, 7 do near(at(y), full, 0.001, "the page is gone: even, at " .. y) end
	eq(#c.widgets, n, "and nothing more was made")
	T.clean(w)
end)

-- What the window's own parts take from the look: the island's and the lit tab's corner, and how strong the moving colours are.
test("v3 glass: the island, the lit tab and the moving colours have what the look says, and change with it", function()
	local w, c, ui = open(1440)
	local W, g = c.W, ui.phone.glass
	local Th = W.Theme
	Th.SetTheme("frost")
	w:advance(0.5)
	local tab = ui.tabs[1].button
	local corners = {}
	for _, id in ipairs({ "glass", "slab", "mix", "phone", "glass" }) do
		Th.SetLook(id)
		w:advance(0.1)
		near(tab.pick.parts.TL:GetWidth(), Th.Look("picked.radius"), 0.01, id .. ": the lit tab")
		corners[Th.Look("picked.radius")] = true
		local isl = ui.phone.island
		local want = Th.Look("pill.round") >= isl:GetHeight() and isl:GetHeight() / 2 or math.min(Th.Look("island.radius"), isl:GetHeight() / 2)
		near(isl.fill.art.parts.TL:GetWidth(), want, 0.6, id .. ": the island")
	end
	local n = 0
	for _ in pairs(corners) do n = n + 1 end
	eq(n, 4, "control: four looks, four corners")
	-- (a number of its own, as a later look may have it)
	local look = Th.LOOKS.glass
	look["island.radius"], look["pill.round"] = 5, 0
	Th.ApplyTheme("frost", true)
	w:advance(0.1)
	near(ui.phone.island.fill.art.parts.TL:GetWidth(), 5, 0.6, "the island's corner is the look's")
	local function strength(k) return g.living.pieces[k][1]:GetAlpha() / Th.Skins.Get(Th.activeTheme).materialLayers[k].alpha end
	near(strength(1), 0.85, 0.001, "the moving colours in a dark theme")
	Th.SetTheme("daylight_deluxe")
	w:advance(0.1)
	near(strength(1), Th.Look("win.living"), 0.001, "and in a light one")
	near(strength(1), 0.80, 0.001, "which has less of them")
	T.clean(w)
end)
