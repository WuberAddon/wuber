-- The flat "phone" emblems (2.6.0, the maintainer's approved mock-up; tools/make_media.py draws them all).
-- Every emblem and medal file the code names is on disk with exactly that name, an uncompressed 32-bit TGA of
-- the expected size and not truncated: the driver badges and their sheet, the title medals' sheet, the
-- over-head emblem atlases, the three rider level medals, every milestone's tile (earned and not) and glyph.
-- The Trips milestone grid draws a family tile (grey until earned) under one white glyph, the level card and
-- the level-up card show the level's own medal.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local MEDIA = T.dir .. "/../Wuber/Media"

local function tgaPixels(t, idLen, kind, w, h)
	local off, want = 18 + idLen, w * h * 4
	if kind == 2 then return t:sub(off + 1, off + want) end
	if kind ~= 10 then return nil end
	local out, len, pos, n = {}, 0, off + 1, #t
	while len < want and pos <= n do
		local b = t:byte(pos)
		pos = pos + 1
		local run = b >= 128
		local cnt = (run and (b - 128) or b) + 1
		if run then
			local p = t:sub(pos, pos + 3)
			if #p < 4 then return nil end
			pos = pos + 4
			for _ = 1, cnt do out[#out + 1] = p end
		else
			local bytes = cnt * 4
			local chunk = t:sub(pos, pos + bytes - 1)
			if #chunk < bytes then return nil end
			pos = pos + bytes
			out[#out + 1] = chunk
		end
		len = len + cnt * 4
	end
	if len ~= want then return nil end
	return table.concat(out)
end

local function tga(path)
	local t = T.readFile(path)
	if not t or #t < 18 then return nil end
	local w, h = t:byte(13) + t:byte(14) * 256, t:byte(15) + t:byte(16) * 256
	local kind, idLen = t:byte(3), t:byte(1)
	local px = tgaPixels(t, idLen, kind, w, h)
	return { t = t, px = px, w = w, h = h, bpp = t:byte(17),
		kind = kind, idLen = idLen, alphaBits = t:byte(18) % 16 }
end

local function onDisk(dir)
	local on = {}
	for _, f in ipairs(T.H.listFiles(dir, "tga")) do on[f:match("([^/\\]+)$")] = true end
	return on
end

-- "Interface\\AddOns\\Wuber\\Media\\fx\\emblem" -> "fx/emblem"
local function rel(path)
	path = tostring(path):gsub("\\", "/")
	return path:match("[Ww]uber/Media/(.+)$") or path
end

local seen = {}
local function file(name, w, h, why)
	local sub, base = name:match("^(.-)/?([^/]+)$")
	local dir = MEDIA .. (sub ~= "" and ("/" .. sub) or "")
	seen[dir] = seen[dir] or onDisk(dir)
	ok(seen[dir][base .. ".tga"], why .. ": Media/" .. name .. ".tga is on disk with exactly this name")
	local g = tga(dir .. "/" .. base .. ".tga")
	ok(g, why .. ": " .. name .. " reads")
	if not g then return nil end
	eq(g.w, w, why .. ": " .. name .. " width")
	eq(g.h, h, why .. ": " .. name .. " height")
	eq(g.bpp, 32, name .. " 32-bit")
	ok(g.kind == 2 or g.kind == 10, name .. " true colour (uncompressed or RLE)")
	eq(g.alphaBits, 8, name .. " 8 alpha bits")
	eq(g.px and #g.px or 0, w * h * 4, name .. " not truncated")
	return g
end

local function atlasIcon(atlas, name, why)
	local c = atlas and atlas[name]
	ok(c, why .. ": " .. name .. " is in T.ATLAS")
	if not c then return nil end
	local g = tga(MEDIA .. "/icons.tga")
	ok(g, why .. ": Media/icons.tga reads")
	if not g then return nil end
	local x0, x1 = math.floor(c[1] * g.w + 0.5), math.floor(c[2] * g.w + 0.5)
	local y0, y1 = math.floor(c[3] * g.h + 0.5), math.floor(c[4] * g.h + 0.5)
	local iw, ih = x1 - x0, y1 - y0
	eq(iw, 64, why .. ": " .. name .. " width")
	eq(ih, 64, why .. ": " .. name .. " height")
	local out = {}
	for row = y0, y1 - 1 do
		local py = g.h - 1 - row
		local start = (py * g.w + x0) * 4 + 1
		out[#out + 1] = g.px:sub(start, start + iw * 4 - 1)
	end
	return { w = iw, h = ih, px = table.concat(out) }
end

-- opaque pixels, and how many of them are not pure white
local function look(g)
	local opaque, coloured = 0, 0
	for i = 0, g.w * g.h - 1 do
		local b, gr, r, a = g.px:byte(i * 4 + 1, i * 4 + 4)
		if a > 0 then
			opaque = opaque + 1
			if r < 250 or gr < 250 or b < 250 then coloured = coloured + 1 end
		end
	end
	return opaque, coloured
end

test("phone emblems: every emblem and medal file the code names exists, 32-bit, the expected size", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	local UI, FX, Th = W.UI, W.FX, W.Theme
	-- driver badges: the still icons and the sheet
	ok(#W.BADGES >= 6, "six badges")
	for _, b in ipairs(W.BADGES) do file(rel(Th.BadgeTexture(b.id)), 64, 64, "badge " .. b.id) end
	for _, sheet in ipairs({ "badges", "title_emblems" }) do
		local s = FX.SheetInfo(sheet)
		ok(s, sheet .. " sheet")
		file("fx/" .. s.file, s.w, s.h, sheet .. " sheet")
	end
	-- the over-head emblem: one atlas per colour
	local A = W.Emblem.ATLAS
	file(rel(A.rider), A.w, A.h, "riders' emblem")
	file(rel(A.driver), A.w, A.h, "Pioneer Drivers' emblem")
	eq(A.frames, (A.w / A.cell) * (A.h / A.cell), "the atlas holds exactly its frames")
	-- rider levels: three medals, one per level
	local medals = {}
	for n = 1, 3 do
		local m = Th.TIER[n] and Th.TIER[n].medal
		ok(m, "T.TIER[" .. n .. "].medal")
		ok(not medals[m], m .. " is its own file")
		medals[m] = true
		local g = file(m, 128, 128, "level " .. n)
		if g then
			local opaque, coloured = look(g)
			ok(coloured > opaque * 0.5, m .. " is a coloured medal")
		end
		eq(UI.MilestoneIcon("tier" .. n), m, "the level-up card draws level " .. n .. "'s medal")
		eq(UI.MilestoneTile("tier" .. n, true), nil, "a level's medal is the whole picture: no tile")
		eq(W.MilestoneInfo("tier" .. n).icon, m, "W.MilestoneInfo names level " .. n .. "'s medal")
	end
	-- milestones: a tile per family (and the grey one) under one white glyph
	ok(#W.MILESTONES >= 14, "the milestones")
	for _, m in ipairs(W.MILESTONES) do
		local glyph = UI.MilestoneIcon(m.id, m)
		eq(glyph, m.icon, m.id .. ": the glyph W.MILESTONES names")
		local g = Th.ATLAS[glyph] and atlasIcon(Th.ATLAS, glyph, m.id .. " glyph") or file(glyph, 64, 64, m.id .. " glyph")
		if g then
			local opaque, coloured = look(g)
			ok(opaque > 100, glyph .. " has a shape")
			eq(coloured, 0, glyph .. " is white (the tile carries the colour)")
		end
		for _, earned in ipairs({ true, false }) do
			local tile = UI.MilestoneTile(m.id, earned)
			ok(tile, m.id .. " has a tile")
			local t = tile and atlasIcon(Th.ATLAS, tile, m.id .. (earned and " earned" or " not earned") .. " tile")
			if t then
				local opaque, coloured = look(t)
				ok(coloured > opaque * 0.8, tile .. " is a coloured tile")
			end
		end
		ok(UI.MilestoneTile(m.id, false) == "ms_tile_lock", m.id .. ": grey until earned")
	end
	eq(UI.MilestoneTile("rides5", true), "ms_tile_ride", "rides: violet")
	eq(UI.MilestoneTile("explorer", true), "ms_tile_place", "places: teal")
	eq(UI.MilestoneTile("hoursaver", true), "ms_tile_time", "time saved: orange")
	eq(UI.MilestoneTile("loyal", true), "ms_tile_extra", "extras: pink")
	eq(UI.MilestoneTile("nightowl", true), "ms_tile_night", "Night Owl: indigo")
	T.clean(w)
end)

local function mediaName(tex, atlas)
	local s = T.S[tex]
	local p = s and s.texture
	if type(p) ~= "string" then return nil end
	local name = p:match("[Ww]uber[\\/]Media[\\/]([%w_]+)$")
	if name == "icons" and atlas and tex.GetTexCoord then
		local l, r, top, bot = tex:GetTexCoord()
		for k, c in pairs(atlas) do
			if math.abs(l - c[1]) < 1e-4 and math.abs(r - c[2]) < 1e-4 and math.abs(top - c[3]) < 1e-4 and math.abs(bot - c[4]) < 1e-4 then
				return k
			end
		end
	end
	return name
end

local function trips(rides)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	w:advance(15)
	local W = r.W
	local oct = os.time({ year = 2026, month = 10, day = 10, hour = 12, min = 0, sec = 0 })
	W.db.rides = {}
	for i = 1, rides do
		W.db.rides[i] = { at = oct + i * 3600, dest = "Ratchet", driver = "Mia Runner", driverKey = "mia runner", price = 5000, saved = 600 }
	end
	W.RebuildTotals()
	W.UI.Toggle(true) w:advance(1)
	W.UI.SelectTab("Trips") w:advance(1)
	return w, W, W.Mod("UI.Rider.Trips").view()
end

test("phone emblems: the Trips grid draws a family tile (grey until earned) under one white glyph", function()
	local w, W, tr = trips(6)
	local byId = {}
	for _, c in ipairs(tr.cells) do if c.m then byId[c.m.id] = c end end
	local first, five, ten = byId.first, byId.rides5, byId.rides10
	ok(first and five and ten, "the cells")
	eq(mediaName(first.medal.tile, W.Theme.ATLAS), "ms_tile_ride", "First Ride, earned: the violet tile")
	eq(mediaName(first.medal.glyph, W.Theme.ATLAS), "ms_car", "its car")
	eq(mediaName(five.medal.glyph, W.Theme.ATLAS), "ms_5", "5 Rides: the number")
	eq(mediaName(ten.medal.tile, W.Theme.ATLAS), "ms_tile_lock", "10 Rides, not earned: the grey tile")
	eq(mediaName(ten.medal.glyph, W.Theme.ATLAS), "ms_10", "the same glyph")
	eq(mediaName(byId.explorer.medal.tile, W.Theme.ATLAS), "ms_tile_lock", "Explorer, not earned: grey")
	ok(first.medal.glyph:IsShown() and first.medal.tile:IsShown(), "tile and glyph show")
	-- the level: 6 rides is Bronze, its own medal in the portal, with no glyph over it
	local lv = tr.level
	ok(lv.medal:IsShown(), "the level medal shows")
	eq(mediaName(lv.medal.tile, W.Theme.ATLAS), "tier_bronze", "Bronze's medal")
	ok(not lv.medal.glyph:IsShown(), "nothing over it")
	T.clean(w)
end)

test("phone emblems: a new rider has no level medal, only the portal", function()
	local w, W, tr = trips(0)
	ok(not tr.level.medal:IsShown(), "no medal before the first level")
	ok(tr.hero.portal:IsShown(), "the portal stands alone")
	T.clean(w)
end)

test("phone emblems: the line of a new level shows the level's medal, a milestone's line its tile and glyph", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	w:advance(15)
	local W = r.W
	local ui = W.Mod("UI.Kit").ui
	W.UI.Toggle(true) -- (3.0.0: said in the open window)
	w:advance(3)
	W.UI.Celebrate("tier2", { "tier2" })
	w:advance(1)
	ok(ui.pop and ui.pop:IsShown(), "the line shows")
	local f = ui.pop.pic
	eq(mediaName(f.tile, W.Theme.ATLAS), "tier_silver", "Silver's medal")
	ok(not f.glyph:IsShown(), "no glyph over the medal")
	r:clickOn(ui.pop.x)
	W.UI.Celebrate("explorer", { "explorer" })
	w:advance(1)
	ok(ui.pop:IsShown(), "the next line shows")
	eq(mediaName(f.tile, W.Theme.ATLAS), "ms_tile_place", "Explorer: the teal tile")
	eq(mediaName(f.glyph, W.Theme.ATLAS), "ms_pin", "the pin")
	ok(f.glyph:IsShown(), "the glyph shows")
	T.clean(w)
end)
