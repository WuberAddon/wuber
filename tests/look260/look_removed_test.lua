-- (2.6.0, N1) The three busy decorations are gone: the world map background (mapbg), the arcane tether on the ride
-- screen and the constellation ring on the rank card. Proves: no Lua file the addon loads names any of the three
-- files and the files are absent; on Full effects the ride screen at every stage draws no tether texture and makes no
-- tether; on Full the rank card draws its title emblem and no constellation frame; the world map box's backdrop is a
-- plain colour texture in the theme's panel colour that follows a theme change.
-- Loaded by tests/run.lua with its helper table T (tests/look260/ is found by the folder sweep: fx/ and ui/ load by name).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, ANA, BEA, TESTCHAR = T.ANITA, T.ANA, T.BEA, T.TESTCHAR

local ROOT = T.dir .. "/.."
local GONE = { "mapbg", "arcane_tether", "constellation" }
local FILES = { "Wuber/Media/mapbg.tga", "Wuber/Media/fx/arcane_tether.tga", "Wuber/Media/fx/constellation.tga" }

local function readAll(path)
	local f = io.open(path, "rb")
	if not f then return nil end
	local s = f:read("*a")
	f:close()
	return s
end

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- every texture path drawn by a shown region under root
local function texturesUnder(root)
	local out, seen = {}, {}
	local function walk(f)
		if type(f) ~= "table" or seen[f] then return end
		seen[f] = true
		if type(f.GetRegions) == "function" then
			for _, rg in ipairs({ f:GetRegions() }) do
				local s = type(rg) == "table" and T.S[rg] -- the path set (GetTexture answers a file id, as the game does)
				local p = s and s.texture
				if type(p) == "string" then out[#out + 1] = p end
			end
		end
		if type(f.GetChildren) == "function" then
			for _, ch in ipairs({ f:GetChildren() }) do walk(ch) end
		end
	end
	walk(root)
	return out
end

test("fx.look removed: no Lua file the addon loads names mapbg, arcane_tether or constellation, and the files are gone", function()
	local toc = readAll(ROOT .. "/Wuber/Wuber.toc")
	ok(toc, "Wuber.toc reads")
	local n = 0
	for l in (toc or ""):gmatch("[^\r\n]+") do
		l = l:gsub("^%s+", ""):gsub("%s+$", "")
		if l ~= "" and l:sub(1, 1) ~= "#" and l:lower():find("%.lua$") then
			local rel = "Wuber/" .. l:gsub("\\", "/")
			local src = readAll(ROOT .. "/" .. rel)
			ok(src, rel .. " reads")
			n = n + 1
			for _, name in ipairs(GONE) do
				ok(not (src or ""):find(name, 1, true), rel .. " does not name " .. name)
			end
		end
	end
	ok(n > 50, "the toc lists the addon's Lua files (" .. n .. ")")
	for _, rel in ipairs(FILES) do
		eq(readAll(ROOT .. "/" .. rel), nil, rel .. " is not in the addon")
	end
end)

test("fx.look removed: on Full the ride screen draws no tether at any stage, with no Lua error", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Undercity" })
	local c = T.rider(w, TESTCHAR, { spot = "Orgrimmar", screenW = 1920, screenH = 1080 })
	T.settle(w)
	T.goOnline(d)
	w:advance(3)
	c.W.db.fx, c.W.db.reduceMotion = "full", false
	c.W.FX.Refresh()
	eq(c.W.FX.Mode(), "full", "setup: Full effects")
	T.openConfirm(c, key(ANITA))
	w:advance(1)
	eq(c.W.FX.Tether, nil, "FX.Tether is gone")
	for _, st in ipairs({ "accepted", "invited", "ingroup", "summoning", "portal", "done" }) do
		c.W.ride = { id = "r1", driver = BEA, driverKey = key(BEA), dest = "Undercity", price = 5000, state = st, at = c.env.GetTime(), service = "Rides" }
		c.W.Fire("RIDE")
		c.W.UI.RefreshNow()
		w:advance(0.5)
		local found = c.W.UI.state.screens.found
		ok(found, st .. ": the ride screen is built")
		eq(found and found.tether, nil, st .. ": no tether made")
		for _, p in ipairs(texturesUnder(c.env.UIParent)) do
			ok(not p:find("arcane_tether", 1, true), st .. ": no tether texture drawn (" .. p .. ")")
		end
	end
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end)

test("fx.look removed: on Full the rank card draws its title emblem and no constellation ring", function()
	local w = T.newWorld()
	local a = T.driver(w, ANA, { spot = "Undercity" })
	w:advance(10)
	local W = a.W
	W.db.fx, W.db.reduceMotion = "full", false
	W.FX.Refresh()
	W.Drive.RankInfo = function() return { rung = 2, n = 30, title = "Cabbie", nextAt = 50, toNext = 20 } end
	W.db.coach = true
	a.wide = true
	W.UI.WindowWide(true)
	T.openDrive(a)
	W.UI.ShowDrive("console")
	W.Driver.RefreshNow()
	w:advance(1)
	local titles, rings, card = 0, 0, nil
	local seen = {}
	local function walk(f)
		if type(f) ~= "table" or seen[f] then return end
		seen[f] = true
		local name = rawget(f, "name")
		if type(name) == "string" then
			if name:find("^title_") and f:IsVisible() then titles = titles + 1 end
			if name == "constellation" then rings = rings + 1 end
		end
		if rawget(f, "emblemId") ~= nil then card = f end
		if type(f.GetChildren) == "function" then
			for _, ch in ipairs({ f:GetChildren() }) do walk(ch) end
		end
	end
	walk(a.env.UIParent)
	ok(card, "setup: the rank card is drawn")
	eq(titles, 1, "the rank card draws its title emblem")
	eq(rings, 0, "no constellation frame anywhere")
	eq(card and rawget(card, "ring"), nil, "the rank card keeps no ring")
	for _, p in ipairs(texturesUnder(a.env.UIParent)) do
		ok(not p:find("constellation", 1, true), "no constellation texture drawn (" .. p .. ")")
	end
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end)

test("fx.look removed: the world map box's backdrop is a plain fill in the theme's panel colour, following the theme", function()
	local w = T.newWorld()
	local r = T.rider(w, nil, { spot = "Orgrimmar" })
	T.settle(w)
	local W = r.W
	local TH = W.Theme
	local Mod = W.Mod("UI.Rider.WorldMap")
	Mod.Reset()
	for k in pairs(Mod.cache.maps) do Mod.cache.maps[k] = nil end
	Mod.cache.last = nil
	W.UI.Fold.IsUnfolded = function() return true end
	local holder = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	holder:SetSize(360, 544)
	holder:SetPoint("TOPLEFT", r.env.UIParent, "TOPLEFT", 400, -100)
	Mod.Build(holder)
	Mod.Show("world")
	local wm = Mod.cache.maps[holder]
	ok(wm and wm.boxes and wm.boxes[1], "setup: the world map boxes are built")
	local function same(bg, how)
		local s = T.S[bg]
		local col = s and s.color
		ok(col, how .. ": the backdrop is a colour texture")
		ok(not tostring(s and s.texture or ""):find("Media", 1, true), how .. ": no picture file behind it (" .. tostring(s and s.texture) .. ")")
		local pr, pg, pb = TH.RGB("panel")
		if col then
			ok(math.abs(col[1] - pr) < 0.002 and math.abs(col[2] - pg) < 0.002 and math.abs(col[3] - pb) < 0.002,
				string.format("%s: the colour is the panel's (%.3f %.3f %.3f vs %.3f %.3f %.3f)", how, col[1], col[2], col[3], pr, pg, pb))
		end
		local vr, vg, vb = bg:GetVertexColor()
		ok(vr == 1 and vg == 1 and vb == 1, how .. ": no tint over it")
	end
	for cont, box in pairs(wm.boxes) do same(box.bg, "classic, box " .. tostring(cont)) end
	TH.SetTheme("daylight")
	Mod.Refresh()
	w:advance(0.2)
	for cont, box in pairs(wm.boxes) do same(box.bg, "daylight, box " .. tostring(cont)) end
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end)
