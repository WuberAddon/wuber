-- What a word stands on, as the game draws it: every texture below the text in draw order that covers the sample point, back to front - colour
-- fills, the real art (Wuber/Media TGA files, sampled at that point with the texture's own window, tint, gradient, alpha and blend).
-- Each text is sampled at five points of its ink; the worst one counts. A text's own alpha mixes it into what is under it.
--   local Drawn = assert(loadfile(T.dir .. "/lib/drawn_contrast.lua"))(T)
--   Drawn.behind(1)                          what lies behind a see-through window from now on: 0 night (at first), 1 snow
--   Drawn.measure(client, win, label, bad, counted)   every text in the window; those under Drawn.MIN go into bad as a line each
--   Drawn.wordsOn(c, frame) -> { { text, ratio, words, ground }, ... }   the texts on one button or card of a player's client
--   Drawn.everywhere(c, frame, what, bad) -> how many were measured: those texts in every look and theme, over night and over snow
local T = ...
local H = T.H
local S = H.state
local E = assert(loadfile(T.dir .. "/layout/engine.lua"))(H)
local MIN = 4.5
local STRATA = { WORLD = 0, BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8, BLIZZARD = 9 }
local LAYER = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4, HIGHLIGHT = 5 }
local ROOT = T.dir .. "/.."

---------------------------------------------------------------------------
-- TGA files (Wuber's media: 32-bit, raw or run-length), read once into a plain RGBA byte string, top row first
---------------------------------------------------------------------------
local tga = {}
local function readTga(rel)
	if tga[rel] ~= nil then return tga[rel] end
	local fh = io.open(ROOT .. "/" .. rel, "rb")
	if not fh then tga[rel] = false return false end
	local data = fh:read("*a")
	fh:close()
	local idLen, kind = data:byte(1), data:byte(3)
	local w = data:byte(13) + data:byte(14) * 256
	local h = data:byte(15) + data:byte(16) * 256
	local bpp, desc = data:byte(17), data:byte(18)
	local bytes = bpp / 8
	local pos = 19 + idLen
	local px
	if kind == 2 then
		px = data:sub(pos, pos + w * h * bytes - 1)
	elseif kind == 10 then
		local out, n, total = {}, 0, w * h
		while n < total do
			local hdr = data:byte(pos)
			pos = pos + 1
			local count = (hdr % 128) + 1
			if hdr >= 128 then
				out[#out + 1] = data:sub(pos, pos + bytes - 1):rep(count)
				pos = pos + bytes
			else
				out[#out + 1] = data:sub(pos, pos + count * bytes - 1)
				pos = pos + count * bytes
			end
			n = n + count
		end
		px = table.concat(out)
	else
		tga[rel] = false
		return false
	end
	local img = { w = w, h = h, bytes = bytes, px = px, top = (desc % 64) >= 32 }
	tga[rel] = img
	return img
end

-- r, g, b, a (0..1) of a texture file at u, v (0..1, v down); nil for a file that is not Wuber's own media.
-- wrap: the texture repeats (a "REPEAT" layer whose window runs past 1 or below 0 wraps round, as the game draws it);
-- else a point outside 0..1 takes the edge texel (clamped)
local function texel(path, u, v, wrapH, wrapV)
	local p = path:gsub("\\", "/")
	local i = p:lower():find("addons/wuber/", 1, true)
	if not i then return nil end
	local rel = "Wuber/" .. p:sub(i + 13)
	local img = readTga(rel) or readTga(rel .. ".tga")
	if not img then return nil end
	if wrapH == true or wrapH == "REPEAT" then u = u % 1 end
	if wrapV == true or wrapV == "REPEAT" then v = v % 1 end
	local x = math.max(0, math.min(img.w - 1, math.floor(u * img.w)))
	local y = math.max(0, math.min(img.h - 1, math.floor(v * img.h)))
	if not img.top then y = img.h - 1 - y end
	local o = (y * img.w + x) * img.bytes + 1
	local b, g, r, a = img.px:byte(o, o + 3)
	if img.bytes == 3 then a = 255 end
	return r / 255, g / 255, b / 255, (a or 255) / 255
end

-- (2.9.1) a drifting Glass layer (FX.Living.Motion 12d, tex.wuberGlass) moves under the words all the time, so its
-- worst moment counts, not the one the test happens to see: the brightest texel of the file for a layer that adds
-- or lays light over the screen (ADD, BLEND), the darkest for one that darkens it (MOD). Every third texel each way.
local worstCache = {}
local function worstTexel(path, blend)
	local key = path .. "|" .. tostring(blend)
	if worstCache[key] ~= nil then return unpack(worstCache[key]) end
	local p = path:gsub("\\", "/")
	local i = p:lower():find("addons/wuber/", 1, true)
	local img = i and (readTga("Wuber/" .. p:sub(i + 13)) or readTga("Wuber/" .. p:sub(i + 13) .. ".tga"))
	if not img then worstCache[key] = { nil } return nil end
	local dark = blend == "MOD"
	local best, br, bg, bb, ba
	for y = 0, img.h - 1, 3 do
		for x = 0, img.w - 1, 3 do
			local o = (y * img.w + x) * img.bytes + 1
			local b, g, r, a = img.px:byte(o, o + 3)
			if img.bytes == 3 then a = 255 end
			local lc, af = (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255, (a or 255) / 255
			local k = dark and af * (1 - lc) or af * lc
			if not best or k > best then best, br, bg, bb, ba = k, r, g, b, a or 255 end
		end
	end
	worstCache[key] = { br / 255, bg / 255, bb / 255, ba / 255 }
	return br / 255, bg / 255, bb / 255, ba / 255
end

---------------------------------------------------------------------------
-- what is drawn, and the colour at a point
---------------------------------------------------------------------------
local function shown(obj)
	local okv, v = pcall(obj.IsVisible, obj)
	return okv and v == true
end
local function ownerOf(obj)
	local s = S[obj]
	if s.kind == "frame" then return obj end
	return s.parent
end
local function zOf(obj, order)
	local s = S[obj]
	local f = ownerOf(obj)
	return { STRATA[f:GetFrameStrata()] or 3, f:GetFrameLevel(), order[f] or 0, LAYER[s.layer or "ARTWORK"] or 3, s.sublevel or 0, order[obj] or 0 }
end
local function clipBox(obj, b)
	local p = S[obj].parent
	while p do
		local ps = S[p]
		if ps.clips or ps.otype == "ScrollFrame" then
			local r = H.rect(p)
			if r then b = { l = math.max(b.l, r.l), b = math.max(b.b, r.b), r = math.min(b.r, r.l + r.w), t = math.min(b.t, r.b + r.h) } end
		end
		p = ps.parent
	end
	return b
end

local function scan(client, within)
	local order = {}
	for i, o in ipairs(client.widgets) do order[o] = i end
	local texts, texs = {}, {}
	for _, obj in ipairs(client.widgets) do
		local s = S[obj]
		if s.otype == "FontString" then
			if type(s.text) == "string" and s.text:find("%S") and shown(obj) and obj:GetEffectiveAlpha() > 0.05 then
				local r = H.rect(obj)
				local ink = r and E.inkOf(obj, r)
				if ink then
					ink = clipBox(obj, ink)
					ink = { l = math.max(ink.l, within.l), b = math.max(ink.b, within.b), r = math.min(ink.r, within.r), t = math.min(ink.t, within.t) }
					if ink.r - ink.l > 1 and ink.t - ink.b > 1 then
						texts[#texts + 1] = { obj = obj, text = s.text, ink = ink, z = zOf(obj, order), a = obj:GetEffectiveAlpha(), color = s.textColor or { 1, 1, 1, 1 } }
					end
				end
			end
		elseif s.otype == "Texture" and shown(obj) and (s.texture == "color" or type(s.texture) == "string" and s.texture ~= "") then
			local a = E.effAlpha(obj)
			if type(s.color) == "table" then a = a * (tonumber(s.color[4]) or 1) end
			if type(s.vertex) == "table" then a = a * (tonumber(s.vertex[4]) or 1) end
			local r = H.rect(obj)
			if a > 0.005 and r and r.w > 0 and r.h > 0 and math.abs(tonumber(s.rotation) or 0) < 1e-3 then
				local b = clipBox(obj, E.box(r))
				if b.r > b.l and b.t > b.b then
					texs[#texs + 1] = { obj = obj, s = s, rect = r, box = b, a = a, z = zOf(obj, order) }
				end
			end
		end
	end
	table.sort(texs, function(x, y) return E.above(y.z, x.z) end)
	return texts, texs
end

-- the texture's colour and alpha at screen point x, y; nil where it draws nothing knowable
local function sample(tx, x, y)
	local s, r = tx.s, tx.rect
	local fu, fv = (x - r.l) / r.w, 1 - (y - r.b) / r.h
	local cr, cg, cb, ca = 1, 1, 1, 1
	if s.texture == "color" then
		local c = s.color or { 1, 1, 1, 1 }
		cr, cg, cb = c[1], c[2], c[3]
	else
		local co = s.texCoord or { 0, 1, 0, 1 }
		local u, v
		if #co == 8 then -- corners UL, LL, UR, LR
			local top = { co[1] + (co[5] - co[1]) * fu, co[2] + (co[6] - co[2]) * fu }
			local bot = { co[3] + (co[7] - co[3]) * fu, co[4] + (co[8] - co[4]) * fu }
			u, v = top[1] + (bot[1] - top[1]) * fv, top[2] + (bot[2] - top[2]) * fv
		else
			u, v = co[1] + (co[2] - co[1]) * fu, co[3] + (co[4] - co[3]) * fv
		end
		local tr, tg, tb, ta
		if tx.obj.wuberGlass then
			tr, tg, tb, ta = worstTexel(s.texture, s.blend)
		else
			tr, tg, tb, ta = texel(s.texture, u, v, s.wrapH or tx.obj.wuberWrap, s.wrapV or tx.obj.wuberWrap)
		end
		if not tr then return nil end
		cr, cg, cb, ca = tr, tg, tb, ta
	end
	local vx = s.vertex
	if type(vx) == "table" then cr, cg, cb = cr * vx[1], cg * vx[2], cb * vx[3] end
	local gr = s.gradient
	if type(gr) == "table" then
		local k = gr[1] == "VERTICAL" and (y - r.b) / r.h or (x - r.l) / r.w
		local c0, c1 = gr[2], gr[3]
		cr = cr * (c0.r + (c1.r - c0.r) * k)
		cg = cg * (c0.g + (c1.g - c0.g) * k)
		cb = cb * (c0.b + (c1.b - c0.b) * k)
		ca = ca * ((c0.a or 1) + ((c1.a or 1) - (c0.a or 1)) * k)
	end
	return cr, cg, cb, ca * tx.a
end

local world = 0 -- (3.0.0) what lies behind a see-through window: 0 night, 1 snow
local function colourAt(texs, z, x, y)
	local r, g, b = world, world, world
	local top
	for _, tx in ipairs(texs) do
		if not E.above(tx.z, z) and x >= tx.box.l and x <= tx.box.r and y >= tx.box.b and y <= tx.box.t then
			local cr, cg, cb, a = sample(tx, x, y)
			if cr and a > 0.003 then
				if a > 0.5 then top = tx end
				if tx.s.blend == "ADD" then
					r, g, b = math.min(1, r + cr * a), math.min(1, g + cg * a), math.min(1, b + cb * a)
				elseif tx.s.blend == "MOD" then
					r, g, b = r * (1 - a + cr * a), g * (1 - a + cg * a), b * (1 - a + cb * a)
				else
					r, g, b = r * (1 - a) + cr * a, g * (1 - a) + cg * a, b * (1 - a) + cb * a
				end
			end
		end
	end
	return { r, g, b }, top
end

local function lum(c)
	local function ch(v) return v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4 end
	return 0.2126 * ch(c[1]) + 0.7152 * ch(c[2]) + 0.0722 * ch(c[3])
end
local function ratio(a, b)
	local x, y = lum(a), lum(b)
	if x < y then x, y = y, x end
	return (x + 0.05) / (y + 0.05)
end

-- the worst contrast of one text over five points of its ink; returns ratio, text colour, panel colour
local function judgeText(ft, texs)
	local i = ft.ink
	local pts = {
		{ (i.l + i.r) / 2, (i.b + i.t) / 2 }, { i.l + (i.r - i.l) * 0.15, (i.b + i.t) / 2 }, { i.l + (i.r - i.l) * 0.85, (i.b + i.t) / 2 },
		{ (i.l + i.r) / 2, i.b + (i.t - i.b) * 0.25 }, { (i.l + i.r) / 2, i.b + (i.t - i.b) * 0.75 },
	}
	local worst, wt, wb, wtop = math.huge, nil, nil, nil
	for _, p in ipairs(pts) do
		local bg, top = colourAt(texs, ft.z, p[1], p[2])
		local c = ft.color
		local a = (c[4] or 1) * ft.a
		local shown_ = { bg[1] * (1 - a) + c[1] * a, bg[2] * (1 - a) + c[2] * a, bg[3] * (1 - a) + c[3] * a }
		local cr = ratio(shown_, bg)
		if cr < worst then worst, wt, wb, wtop = cr, shown_, bg, top end
	end
	return worst, wt, wb, wtop
end

local function measure(client, win, label, bad, counted)
	local wr = H.rect(win)
	local within = { l = wr.l, b = wr.b, r = wr.l + wr.w, t = wr.b + wr.h }
	local texts, texs = scan(client, within)
	for _, ft in ipairs(texts) do
		counted.n = counted.n + 1
		local cr, tc, bg, top = judgeText(ft, texs)
		counted.seen[label] = (counted.seen[label] or 0) + 1
		if cr < MIN then
			local under = top and (tostring(top.s.texture):gsub("^.*[/\\]", "") .. "/" .. tostring(top.obj.wuberColor or "fixed")) or "nothing"
			bad[#bad + 1] = ("%s: '%s' %.2f:1 (text %.2f %.2f %.2f [%s] on %.2f %.2f %.2f, %s)"):format(label, ft.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):sub(1, 28), cr, tc[1], tc[2], tc[3], tostring(ft.obj.wuberColor or "fixed"), bg[1], bg[2], bg[3], under)
		end
	end
end

local Drawn = { MIN = MIN, measure = measure, shown = shown, clipBox = clipBox, zOf = zOf, lum = lum, texel = texel }
function Drawn.behind(v) world = v end

local function under(obj, frame)
	while obj do
		if obj == frame then return true end
		obj = S[obj] and S[obj].parent
	end
	return false
end
function Drawn.wordsOn(c, frame)
	local up = H.rect(c.env.UIParent)
	local texts, texs = scan(S[c.env.UIParent].client, { l = up.l, b = up.b, r = up.l + up.w, t = up.b + up.h })
	local out = {}
	for _, ft in ipairs(texts) do
		if under(ft.obj, frame) then
			local cr, words, ground = judgeText(ft, texs)
			out[#out + 1] = { ft.text, cr, words, ground }
		end
	end
	return out
end
function Drawn.everywhere(c, frame, what, bad)
	local W, w, n = c.W, c.world, 0
	local Wear = dofile(T.dir .. "/gallery/wear.lua")
	local look0, theme0 = W.Theme.LookId(), W.Theme.activeTheme
	for _, look in ipairs(Wear.looks(W)) do
		for _, theme in ipairs(Wear.themes(W)) do
			Wear.put(W, { look = look, theme = theme })
			w:advance(0.2)
			for behind = 0, 1 do
				world = behind
				for _, t in ipairs(Drawn.wordsOn(c, frame)) do
					n = n + 1
					if t[2] < MIN then
						bad[#bad + 1] = ("%s, %s, %s, over %s: '%s' %.2f:1 (%.2f %.2f %.2f on %.2f %.2f %.2f)"):format(what, look, theme, behind == 1 and "snow" or "night", t[1], t[2],
							t[3][1], t[3][2], t[3][3], t[4][1], t[4][2], t[4][3])
					end
				end
				world = 0
			end
		end
	end
	Wear.put(W, { look = look0, theme = theme0 })
	w:advance(0.2)
	return n
end
return Drawn
