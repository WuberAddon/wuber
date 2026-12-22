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
