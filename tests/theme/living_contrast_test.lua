-- Every text on the phone is readable in every look (2.9.0; the maintainer always plays with Daylight UI): each text
-- against what is really drawn under it, at least 4.5:1, for the default look and the nine living skins, on Ride (with
-- the tip card and the zone pill), Drive and Settings.
-- What is under a text is worked out like the game draws it: every texture below the text in draw order that covers
-- the sample point, back to front - colour fills, the real art (Wuber/Media TGA files, sampled at that point with the
-- texture's own window, tint, gradient, alpha and blend), so painted skin art under a text counts as it looks.
-- Each text is sampled at five points of its ink; the worst one counts. A text's own alpha mixes it into what is under it.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local S = H.state
local E = assert(loadfile(T.dir .. "/layout/engine.lua"))(H)

local LOOKS = {
	"classic", "arcane_plasma", "fel_fire", "liquid_gold", "molten", "frost", "shadow", "daylight_deluxe", "midnight_neon", "colorblind_safe",
}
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

local function colourAt(texs, z, x, y)
	local r, g, b = 0, 0, 0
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

local function open()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080 })
	T.settle(w)
	local W = c.W
	W.db.reduceMotion = false
	W.db.particleIntensity = "medium"
	W.UI.Toggle(true)
	w:advance(2)
	return W, w, c
end

-- the screens of the shots: Ride (with the first tip card and the zone pill), Drive, and Settings
local SCREENS = {
	{ "Ride", function(W) W.UI.SelectTab("Ride") end },
	{ "Drive", function(W) W.UI.SelectTab("Drive") end },
	{ "Settings", function(W) W.UI.SelectTab("Ride") W.UI.OpenSettings() end, function(W) if W.UI.CloseSettings then W.UI.CloseSettings() end end },
}

-- the look chosen before the window is first built (a player who logs in with it, as the maintainer does with Daylight)
test("living contrast: with the look picked before the window first opens, Ride and Drive keep 4.5:1, every look", function()
	local bad, counted = {}, { n = 0, seen = {} }
	for _, id in ipairs(LOOKS) do
		local w = T.newWorld()
		local c = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080 })
		T.settle(w)
		local W = c.W
		W.db.reduceMotion = false
		W.db.particleIntensity = "medium"
		W.Theme.SetTheme(id)
		W.UI.Toggle(true)
		w:advance(2)
		local client = S[c.env.UIParent].client
		for _, sc in ipairs({ SCREENS[1], SCREENS[2] }) do
			pcall(sc[2], W)
			w:advance(1)
			measure(client, W.UI.state.win, id .. " first/" .. sc[1], bad, counted)
		end
		eq(#w.errors, 0, id .. ": Lua errors (" .. table.concat(w.errors, "; ") .. ")")
		T.clean(w)
	end
	ok(counted.n > #LOOKS * 20, "texts measured (" .. counted.n .. ")")
	eq(#bad, 0, #bad .. " texts under " .. MIN .. ":1 -- " .. table.concat(bad, "; ", 1, math.min(#bad, 40)))
end)

test("living contrast: every text on Ride (tip card, zone pill), Drive and Settings has 4.5:1 against what is drawn under it, every look", function()
	local W, w, c = open()
	local client = S[c.env.UIParent].client
	local win = W.UI.state.win
	local bad, counted = {}, { n = 0, seen = {} }
	local tipSeen, pillSeen = 0, 0
	for _, id in ipairs(LOOKS) do
		W.Theme.SetTheme(id)
		w:advance(0.5)
		eq(W.Theme.activeTheme, id, id .. " applied")
		for _, sc in ipairs(SCREENS) do
			pcall(sc[2], W)
			w:advance(1)
			measure(client, win, id .. "/" .. sc[1], bad, counted)
			if sc[1] == "Ride" then
				for _, obj in ipairs(client.widgets) do
					local s = S[obj]
					if s.otype == "FontString" and shown(obj) and type(s.text) == "string" then
						if s.text:find("^Tip %d+ of %d+") then tipSeen = tipSeen + 1 end
						if s.text == "Orgrimmar" then pillSeen = pillSeen + 1 end
					end
				end
			end
			if sc[3] then pcall(sc[3], W) w:advance(0.5) end
		end
	end
	eq(tipSeen, #LOOKS, "the tip card was on Ride in every look")
	eq(pillSeen, #LOOKS, "the zone pill was on Ride in every look")
	for _, id in ipairs(LOOKS) do
		for _, sc in ipairs(SCREENS) do
			ok((counted.seen[id .. "/" .. sc[1]] or 0) >= 5, id .. "/" .. sc[1] .. ": texts measured (" .. tostring(counted.seen[id .. "/" .. sc[1]]) .. ")")
		end
	end
	eq(#bad, 0, #bad .. " texts under " .. MIN .. ":1 -- " .. table.concat(bad, "; ", 1, math.min(#bad, 40)))
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

-- (2.9.1) Glass: at 0 and at 40 percent (the slider's two ends) every text on Ride, Drive and Settings keeps 4.5:1 in
-- every living skin, its card's fill now see-through over the skin's drifting backdrop (composited above: each
-- texture's colour alpha mixes it into what is under it, a REPEAT layer's window wrapping round). The default look
-- keeps its cards solid whatever the setting.
local LIVING = {}
for _, id in ipairs(LOOKS) do if id ~= "classic" then LIVING[#LIVING + 1] = id end end

-- the vertex alpha of a glass card fill now shown in the window (the first one found), or nil
local function glassAlpha(client, W)
	for _, obj in ipairs(client.widgets) do
		local s = S[obj]
		if s.otype == "Texture" and shown(obj) and type(s.vertex) == "table" and type(s.texture) == "string" and s.texture:find("rounded$") then
			local owner = s.parent
			if owner and owner.bg and owner.bg.glass and owner.bg.parts and owner.bg.parts.M == obj then return tonumber(s.vertex[4]) or 1, owner, owner.bg end
			if owner and owner.fill and owner.fill.glass and owner.fill.rect and owner.fill.rect.parts and owner.fill.rect.parts.M == obj then return tonumber(s.vertex[4]) or 1, owner, owner.fill end
		end
	end
	return nil
end

test("living contrast: Glass 0 and 40 percent keep every text on Ride, Drive and Settings at 4.5:1, every living skin", function()
	local W, w, c = open()
	local client = S[c.env.UIParent].client
	local win = W.UI.state.win
	local bad, counted = {}, { n = 0, seen = {} }
	eq(#LIVING, 9, "nine living skins")
	for _, glass in ipairs({ 0, 40 }) do
		W.db.glass = glass
		for _, id in ipairs(LIVING) do
			W.Theme.SetTheme(id)
			w:advance(0.5)
			eq(W.Theme.GlassPercent(), glass, id .. ": Glass " .. glass)
			local art = win.wuberPhoneArt
			ok(art ~= nil, id .. ": the phone art is made")
			local gf = art and art.glassFrame
			if glass > 0 then
				ok(gf ~= nil and gf:IsShown(), id .. ": the drifting backdrop is painted behind the pages at Glass " .. glass)
				if gf then
					local rideBody = W.UI.GetTab("Ride")
					ok(gf:GetFrameLevel() > W.UI.state.win:GetFrameLevel(), id .. ": the backdrop is above the screen fill")
					ok(rideBody and gf:GetFrameLevel() < rideBody:GetFrameLevel(), id .. ": the backdrop is under every page")
					local layers = 0
					for _, lt in ipairs(art.glassLayers) do if lt:IsShown() and lt.wuberWrap == "REPEAT" then layers = layers + 1 end end
					eq(layers, 3, id .. ": the skin's three repeating material layers drift on the backdrop")
				end
			else
				ok(not (gf and gf:IsShown()), id .. ": no backdrop at Glass 0")
			end
			for _, sc in ipairs(SCREENS) do
				pcall(sc[2], W)
				w:advance(1)
				measure(client, win, id .. "@" .. glass .. "/" .. sc[1], bad, counted)
				if sc[1] == "Ride" then
					local a, owner, slice = glassAlpha(client, W)
					ok(a ~= nil, id .. "@" .. glass .. ": a glass card on Ride")
					if a then
						local _, _, _, base = W.Theme.RGB(slice.colour, slice.alpha)
						local want = (tonumber(base) or 1) * (1 - glass / 100)
						ok(math.abs(a - want) < 0.01, id .. "@" .. glass .. ": the card's fill alpha carries the Glass (" .. a .. ", want " .. want .. ")")
						eq(owner:GetAlpha(), 1, id .. "@" .. glass .. ": the card itself is never faded (its words stay whole)")
					end
				end
				if sc[3] then pcall(sc[3], W) w:advance(0.5) end
			end
		end
	end
	for _, glass in ipairs({ 0, 40 }) do
		for _, id in ipairs(LIVING) do
			for _, sc in ipairs(SCREENS) do
				local key = id .. "@" .. glass .. "/" .. sc[1]
				ok((counted.seen[key] or 0) >= 5, key .. ": texts measured (" .. tostring(counted.seen[key]) .. ")")
			end
		end
	end
	eq(#bad, 0, #bad .. " texts under " .. MIN .. ":1 -- " .. table.concat(bad, "; ", 1, math.min(#bad, 40)))
	-- the default look: the setting is kept, but nothing is see-through and no backdrop is drawn
	W.db.glass = 40
	W.Theme.SetTheme("classic")
	w:advance(0.5)
	eq(W.Theme.GlassPercent(), 0, "classic: Glass has no effect")
	eq(W.Theme.glassK, 1, "classic: card fills stay solid")
	local art = win.wuberPhoneArt
	ok(not (art and art.glassFrame and art.glassFrame:IsShown()), "classic: no drifting backdrop")
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

test("living glass: slider rules (named Glass, 0-40%, default 20, no tooltip/sub, living-only), slice-only alpha, light/dark backdrop, and live Settings reveal", function()
	local W, w, c = open()
	local TH = W.Theme
	eq(W.db.glass, 20, "default glass is 20%")
	eq(TH.GlassPercent(), 0, "classic theme: 0% glass effect")
	eq(TH.glassK, 1, "classic theme: glassK is 1")

	-- Open Settings > This window on classic: Glass row hidden
	W.UI.OpenSettings("window")
	w:advance(0.3)
	local st = W.UI.settings
	local gs = st and st.controls and st.controls.glass
	ok(gs ~= nil, "Glass slider control exists")
	local gr = W.UI.ThemePicker.GlassRow()
	ok(gr ~= nil, "Glass slider row exists")
	eq(gr.titleText, "Glass", "slider row named exactly 'Glass'")
	eq(gr.subText, "", "no explaining text on Glass row")
	ok(gr.wuberTip == nil, "no tooltip on Glass row")
	ok(gs.wuberTip == nil, "no tooltip on Glass slider")
	eq(gr:IsShown(), false, "Glass row hidden on classic")

	-- Static theme (daylight): still 0% effect and hidden
	TH.SetTheme("daylight")
	w:advance(0.2)
	eq(TH.GlassPercent(), 0, "static theme daylight: 0% glass effect")
	eq(gr:IsShown(), false, "Glass row hidden on static theme daylight")

	-- Card / RowGroup / FlatCard slice-only alpha vs opts.solid
	local host = c.env.UIParent
	local glassCard = TH.Card(host, 100, 40, { colour = "card" })
	local solidCard = TH.Card(host, 100, 40, { colour = "card", solid = true })
	local group = TH.RowGroup(host, 100)
	local flat = TH.FlatCard(TH.Card(host, 100, 40, { colour = "panel" }), nil, { surface = "panel" })
	local flatSolid = TH.FlatCard(TH.Card(host, 100, 40, { colour = "panel" }), nil, { surface = "panel", solid = true })
	local txt = TH.Text(glassCard, "body", "white")
	txt:SetText("Hi")

	local function midAlpha(slice)
		local m = slice and slice.parts and slice.parts.M
		local v = m and S[m] and S[m].vertex
		return v and v[4] or 1
	end

	-- On living skin daylight_deluxe (light base)
	TH.SetGlass(20)
	TH.SetTheme("daylight_deluxe")
	w:advance(0.3)
	eq(TH.GlassPercent(), 20, "living skin: GlassPercent is 20")
	eq(gr:IsShown(), true, "Glass row shown on living skin")
	ok(math.abs(midAlpha(glassCard.bg) - 0.8) < 0.01, "T.Card bg alpha multiplied to 0.80")
	ok(math.abs(midAlpha(group.bg) - 0.8) < 0.01, "T.RowGroup bg alpha multiplied to 0.80")
	ok(math.abs(midAlpha(flat.bg) - 0.8) < 0.01, "T.FlatCard fill alpha multiplied to 0.80")
	ok(math.abs(midAlpha(solidCard.bg) - 1.0) < 0.01, "opts.solid T.Card stays opaque")
	ok(math.abs(midAlpha(flatSolid.bg) - 1.0) < 0.01, "opts.solid T.FlatCard stays opaque")
	eq(glassCard:GetAlpha(), 1, "card frame alpha is never lowered")
	eq(txt:GetEffectiveAlpha(), 1, "child text alpha stays 1.0")
	local art = W.UI.state.win.wuberPhoneArt
	local dlGrad = art and art.glassBase and S[art.glassBase] and S[art.glassBase].gradient
	ok(dlGrad ~= nil, "daylight_deluxe glassBase has gradient")
	if dlGrad then
		local lBot = lum({ dlGrad[2].r, dlGrad[2].g, dlGrad[2].b })
		ok(lBot > 0.7, "daylight_deluxe backdrop uses light base (lum=" .. ("%.2f"):format(lBot) .. ")")
	end

	-- Dark living skin arcane_plasma (dark base) and Glass = 40%
	TH.SetGlass(40)
	TH.SetTheme("arcane_plasma")
	w:advance(0.3)
	eq(TH.GlassPercent(), 40, "GlassPercent is 40")
	ok(math.abs(midAlpha(glassCard.bg) - 0.6) < 0.01, "T.Card bg alpha multiplied to 0.60 at 40%")
	local apGrad = art and art.glassBase and S[art.glassBase] and S[art.glassBase].gradient
	ok(apGrad ~= nil, "arcane_plasma glassBase has gradient")
	if apGrad then
		local lBot = lum({ apGrad[2].r, apGrad[2].g, apGrad[2].b })
		ok(lBot < 0.2, "arcane_plasma backdrop uses dark base (lum=" .. ("%.2f"):format(lBot) .. ")")
	end

	-- Clamping via T.SetGlass
	TH.SetGlass(99)
	eq(W.db.glass, 40, "T.SetGlass clamps above 40")
	TH.SetGlass(-5)
	eq(W.db.glass, 0, "T.SetGlass clamps below 0")
	TH.SetGlass(20)

	-- Back to classic: Glass returns to 0% effect and row hides
	TH.SetTheme("classic")
	w:advance(0.2)
	eq(TH.GlassPercent(), 0, "back to classic: 0% glass effect")
	ok(math.abs(midAlpha(glassCard.bg) - 1.0) < 0.01, "back to classic: card bg restored to 1.0")
	eq(gr:IsShown(), false, "back to classic: Glass row hidden")
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)
