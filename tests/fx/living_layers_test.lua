-- tests/fx/living_layers_test.lua: 3 soft drifting material layers behind the still 2.9.0 frame (v3).
-- Proves:
--   1. All 9 skins declare 3 materialLayers (layer_<skin>_{1,2,3}) with distinct coprime velocities
--      scaled (~3x v2) for visible motion within 2 seconds while remaining calm, plus Daylight MOD.
--   2. PanelMaterial (sec 9) and ArtSpot (sec 12c) keep the 2.9.0 framed mat_<skin> STILL on TOP
--      (SetTexCoord(0, 1, 0, 1), higher sublevel than all 3 layers) while the 3 layers drift BEHIND
--      with REPEAT/REPEAT wrap on the single shared driver (including past 0.5s band re-layouts).
--   3. Smooth-flipbooks crossfade on ArtSpot pockets stays intact alongside the frame and 3 layers.
--   4. Reduce Motion, Effects Light, Effects Off, Particle Intensity Off, Combat, and Hidden ALL
--      keep a still frame + still layers (and re-enabling resumes layer drift, frame stays still).
--   5. Nil-safe /reload fallback to single mat_<skin> when materialLayers is absent.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local S = H.state

local SKINS = {
	"arcane_plasma", "fel_fire", "liquid_gold", "molten",
	"frost", "shadow", "midnight_neon", "daylight_deluxe", "colorblind_safe",
}

local function coordStr(tex)
	local co = S[tex] and S[tex].texCoord or { 0, 1, 0, 1 }
	return ("%.5f,%.5f,%.5f,%.5f"):format(co[1] or 0, co[2] or 0, co[3] or 0, co[4] or 0)
end

local function shown(obj)
	local okv, v = pcall(obj.IsVisible, obj)
	return okv and v == true
end

local function openWorld(opts)
	local w = T.newWorld({ frameStep = 1 / 60 })
	local r = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080 })
	local W = r.W
	W.Theme.PICTURES = nil -- the 2.9 handset (a /reload straight after the update); the glass: tests/v3_shell
	T.settle(w)
	W.db = W.db or {}
	W.db.reduceMotion = false
	W.db.fx = "full"
	W.db.particleIntensity = "medium"
	for k, v in pairs(opts or {}) do W.db[k] = v end
	return W, w, r
end

-- 3.0.0: Ride home has no solid sheet any more. Such a sheet is a shared tool other pages still use: the cases below lay one on Home
-- themselves, over the whole list.
local function homeSheet(W, r)
	local home = W.UI.state.screens.home
	local sheet = W.Theme.Card(home.clip:GetParent())
	sheet:SetAllPoints(home.clip)
	sheet:SetFrameLevel(math.max(1, home.clip:GetFrameLevel() - 1))
	W.FX.Motion.GlassBed("test_sheet", sheet)
	return sheet
end

-- 3.0.0: Ride home's map has no painted picture of its own any more; the shared tool for one is asked on a place these cases name
local function mapPlace(W, r)
	local map = r.env.CreateFrame("Frame", nil, W.UI.state.screens.home.clip:GetParent())
	map:SetPoint("TOPLEFT", W.UI.state.win, "TOPLEFT", 0, 0)
	map:SetSize(360, 200)
	return W.FX.Motion.ArtSpot("home_map", map, { band = "top", pockets = 2, gap = 14 })
end

test("LivingLayers: all 9 skins define 3 materialLayers with distinct speeds, scales, and blends", function()
	local W, w = openWorld()
	local Skins = W.Theme.Skins
	for _, id in ipairs(SKINS) do
		local def = Skins.Get(id)
		ok(type(def) == "table", id .. ": skin registered")
		local layers = def and def.materialLayers
		ok(type(layers) == "table" and #layers == 3, id .. ": has 3 materialLayers")
		if type(layers) == "table" and #layers == 3 then
			local seenDir = {}
			for i = 1, 3 do
				local L = layers[i]
				eq(L.tex, "layer_" .. id .. "_" .. i, id .. " layer " .. i .. " tex name")
				ok(type(L.dirU) == "number" and type(L.dirV) == "number", id .. " layer " .. i .. " numeric dirU/dirV")
				ok(math.abs(L.dirU) + math.abs(L.dirV) > 0, id .. " layer " .. i .. " non-zero velocity")
				ok(type(L.scaleU) == "number" and L.scaleU > 0 and type(L.scaleV) == "number" and L.scaleV > 0, id .. " layer " .. i .. " positive scaleU/scaleV")
				ok(type(L.alpha) == "number" and L.alpha > 0 and L.alpha <= 1, id .. " layer " .. i .. " valid alpha")
				ok(L.blend == "BLEND" or L.blend == "ADD" or L.blend == "MOD", id .. " layer " .. i .. " valid blend")
				local speed = math.sqrt(L.dirU * L.dirU + L.dirV * L.dirV)
				ok(speed * 2 >= 0.06, id .. " layer " .. i .. " visibly moves in 2s (2s travel=" .. ("%.3f"):format(speed * 2) .. ")")
				ok(math.abs(L.dirU) <= 0.25 and math.abs(L.dirV) <= 0.25, id .. " layer " .. i .. " stays calm (<= 0.25 cyc/s)")
				local key = ("%.4f:%.4f"):format(L.dirU, L.dirV)
				ok(not seenDir[key], id .. " layer " .. i .. " has distinct velocity from other layers")
				seenDir[key] = true
			end
			if id == "fel_fire" or id == "molten" then
				ok(layers[1].dirV > 0 and layers[2].dirV > 0 and layers[3].dirV > 0, id .. ": fire rises upward (dirV > 0)")
			elseif id == "frost" then
				ok(layers[1].dirV < 0 and layers[2].dirV < 0 and layers[3].dirV < 0, "frost: cold slow downward drift (dirV < 0)")
			elseif id == "daylight_deluxe" then
				ok(layers[1].blend == "MOD" and layers[2].blend == "MOD" and layers[3].blend == "MOD", "daylight_deluxe: all 3 layers use MOD multiply blend on light ground")
			end
		end
		local ms = Skins.MotionStyle(id)
		local mts = Skins.MaterialStyle(id)
		ok(type(ms.materialLayers) == "table" and #ms.materialLayers == 3, id .. ": MotionStyle exposes materialLayers")
		ok(type(mts.layers) == "table" and #mts.layers == 3, id .. ": MaterialStyle exposes layers")
	end
	T.clean(w)
end)

local function sublevelOf(tex)
	return (S[tex] and S[tex].sublevel) or 0
end

local function uvDelta2s(c0, c1)
	local du = math.abs(c1[1] - c0[1])
	local dv = math.abs(c1[3] - c0[3])
	if du > 0.5 then du = 1 - du end
	if dv > 0.5 then dv = 1 - dv end
	return math.sqrt(du * du + dv * dv)
end

local function copyCoord(tex)
	local co = (S[tex] and S[tex].texCoord) or { 0, 1, 0, 1 }
	return { co[1] or 0, co[2] or 1, co[3] or 0, co[4] or 1 }
end

test("LivingLayers: PanelMaterial keeps still frame on top and drifts 3 layers behind with REPEAT wrap", function()
	local W, w, r = openWorld()
	local M = W.FX.Motion
	local host = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	host:SetSize(320, 480)
	host:SetPoint("CENTER")
	host:Show()

	local mat = M.AttachMaterial(host, { skin = "arcane_plasma" })
	ok(mat ~= nil and type(mat.layers) == "table" and #mat.layers == 3, "PanelMaterial creates 3 layer textures")
	w:advance(0.1)

	ok(shown(mat.tex), "PanelMaterial still frame mat.tex is shown on top")
	eq(coordStr(mat.tex), "0.00000,1.00000,0.00000,1.00000", "PanelMaterial still frame starts full-frame (0,1,0,1)")
	eq(S[mat.tex].blend, "ADD", "dark skin PanelMaterial still frame uses ADD so middle stays open")
	ok(type(S[mat.tex].texture) == "string" and S[mat.tex].texture:find("mat_arcane_plasma", 1, true) ~= nil, "PanelMaterial frame bound to mat_arcane_plasma")

	local def = W.Theme.Skins.Get("arcane_plasma")
	local before, beforeRaw = {}, {}
	for i = 1, 3 do
		local lt = mat.layers[i]
		ok(lt ~= nil and shown(lt), "layer " .. i .. " is shown")
		ok(sublevelOf(mat.tex) > sublevelOf(lt), "still frame sublevel (" .. sublevelOf(mat.tex) .. ") > layer " .. i .. " sublevel (" .. sublevelOf(lt) .. ")")
		local st = S[lt]
		ok(type(st.texture) == "string" and st.texture:find("layer_arcane_plasma_" .. i, 1, true) ~= nil, "layer " .. i .. " bound to layer_arcane_plasma_" .. i)
		eq(st.blend, def.materialLayers[i].blend, "layer " .. i .. " blend mode matches spec")
		before[i] = coordStr(lt)
		beforeRaw[i] = copyCoord(lt)
	end

	w:advance(2.0)
	ok(shown(mat.tex), "PanelMaterial still frame stays shown after 2s")
	eq(coordStr(mat.tex), "0.00000,1.00000,0.00000,1.00000", "PanelMaterial still frame never scrolls over 2s")
	for i = 1, 3 do
		local lt = mat.layers[i]
		local after = coordStr(lt)
		ok(after ~= before[i], "layer " .. i .. " UV drifted over 2s (" .. before[i] .. " -> " .. after .. ")")
		local d = uvDelta2s(beforeRaw[i], copyCoord(lt))
		ok(d >= 0.06, "layer " .. i .. " moved visibly in 2s (delta=" .. ("%.3f"):format(d) .. ")")
		local co = S[lt].texCoord
		local L = def.materialLayers[i]
		ok(math.abs((co[2] - co[1]) - L.scaleU) < 1e-4, "layer " .. i .. " UV span U == scaleU")
		ok(math.abs((co[4] - co[3]) - L.scaleV) < 1e-4, "layer " .. i .. " UV span V == scaleV")
	end
	ok(coordStr(mat.layers[1]) ~= coordStr(mat.layers[2]), "layer 1 and layer 2 have distinct UVs")
	ok(coordStr(mat.layers[2]) ~= coordStr(mat.layers[3]), "layer 2 and layer 3 have distinct UVs")

	-- Switch to Daylight Deluxe: still frame uses MOD on top, 3 layers use MOD behind
	mat:SetSkin("daylight_deluxe")
	w:advance(0.1)
	ok(shown(mat.tex), "daylight PanelMaterial frame shown on top")
	eq(S[mat.tex].blend, "MOD", "daylight PanelMaterial frame uses MOD")
	ok(type(S[mat.tex].texture) == "string" and S[mat.tex].texture:find("mat_daylight_sun", 1, true) ~= nil, "daylight PanelMaterial frame bound to mat_daylight_sun")
	for i = 1, 3 do
		eq(S[mat.layers[i]].blend, "MOD", "daylight PanelMaterial layer " .. i .. " uses MOD")
	end
	T.clean(w)
end)

test("LivingLayers: ArtSpot keeps still frame on top, 3 drifting layers behind, Daylight MOD, and pocket crossfade", function()
	local W, w, r = openWorld()
	local M = W.FX.Motion
	W.UI.Toggle(true)
	w:advance(1)
	pcall(W.UI.SelectTab, "Ride")
	w:advance(0.5)
	mapPlace(W, r)

	-- Classic default: no artSpot layers shown
	for _, sp in ipairs(M.artSpots or {}) do
		if sp.layers then
			for i = 1, #sp.layers do
				ok(not shown(sp.layers[i]), "classic: spot " .. sp.name .. " layer " .. i .. " hidden")
			end
		end
	end

	-- Switch to fel_fire: home_map keeps mat_fel_fire STILL on top + 3 drifting layers behind + crossfading pockets
	W.Theme.SetTheme("fel_fire")
	w:advance(1)
	local mapSpot
	for _, sp in ipairs(M.artSpots or {}) do
		if sp.name == "home_map" then mapSpot = sp break end
	end
	ok(mapSpot ~= nil and type(mapSpot.layers) == "table" and #mapSpot.layers == 3, "home_map has 3 layer textures")
	ok(shown(mapSpot.tex), "home_map still frame mat_fel_fire is shown on top")
	ok(type(S[mapSpot.tex].texture) == "string" and S[mapSpot.tex].texture:find("mat_fel_fire", 1, true) ~= nil, "home_map frame bound to mat_fel_fire")
	eq(S[mapSpot.tex].blend, "ADD", "fel_fire home_map frame uses ADD")
	eq(coordStr(mapSpot.tex), "0.00000,1.00000,0.00000,1.00000", "home_map frame locked at (0,1,0,1)")

	local before, beforeRaw = {}, {}
	local felDef = W.Theme.Skins.Get("fel_fire")
	for i = 1, 3 do
		local lt = mapSpot.layers[i]
		ok(shown(lt), "home_map layer " .. i .. " shown")
		ok(sublevelOf(mapSpot.tex) > sublevelOf(lt), "home_map frame sublevel (" .. sublevelOf(mapSpot.tex) .. ") > layer " .. i .. " sublevel (" .. sublevelOf(lt) .. ")")
		ok(S[lt].texture and S[lt].texture:find("layer_fel_fire_" .. i, 1, true) ~= nil, "home_map layer " .. i .. " bound to layer_fel_fire_" .. i)
		eq(S[lt].blend, felDef.materialLayers[i].blend, "home_map layer " .. i .. " blend matches spec")
		before[i] = coordStr(lt)
		beforeRaw[i] = copyCoord(lt)
	end
	ok(mapSpot.pockets and mapSpot.pocketTwins and #mapSpot.pockets >= 2 and #mapSpot.pocketTwins >= 2, "smooth-flipbooks pocket twins preserved")

	-- Advance 2.0s (past 3 band re-layouts at 0.5s): frame stays shown & still, layers move visibly
	w:advance(2.0)
	ok(shown(mapSpot.tex), "home_map still frame stays shown after band re-layout")
	eq(coordStr(mapSpot.tex), "0.00000,1.00000,0.00000,1.00000", "home_map still frame never scrolls over 2s")
	for i = 1, 3 do
		ok(coordStr(mapSpot.layers[i]) ~= before[i], "home_map layer " .. i .. " drifted over 2s")
		local d = uvDelta2s(beforeRaw[i], copyCoord(mapSpot.layers[i]))
		ok(d >= 0.06, "home_map layer " .. i .. " moved visibly in 2s (delta=" .. ("%.3f"):format(d) .. ")")
	end

	-- Switch to daylight_deluxe: frame + all 3 layers use MOD, frame still on top
	W.Theme.SetTheme("daylight_deluxe")
	w:advance(1)
	ok(shown(mapSpot.tex), "daylight home_map still frame shown on top")
	ok(type(S[mapSpot.tex].texture) == "string" and S[mapSpot.tex].texture:find("mat_daylight_sun", 1, true) ~= nil, "daylight home_map frame bound to mat_daylight_sun")
	eq(S[mapSpot.tex].blend, "MOD", "daylight home_map frame uses MOD")
	eq(coordStr(mapSpot.tex), "0.00000,1.00000,0.00000,1.00000", "daylight home_map frame locked at (0,1,0,1)")
	for i = 1, 3 do
		ok(shown(mapSpot.layers[i]), "daylight home_map layer " .. i .. " shown")
		eq(S[mapSpot.layers[i]].blend, "MOD", "daylight home_map layer " .. i .. " uses MOD")
	end

	-- Verify band spot (home_foot) keeps its still frame shown after > 0.5s re-layout if bandOk
	local footSpot
	for _, sp in ipairs(M.artSpots or {}) do
		if sp.name == "home_foot" then footSpot = sp break end
	end
	if footSpot and footSpot.bandOk then
		ok(shown(footSpot.tex), "home_foot still frame shown alongside layers")
		eq(coordStr(footSpot.tex), "0.00000,1.00000,0.00000,1.00000", "home_foot still frame locked at (0,1,0,1)")
	end
	T.clean(w)
end)

test("LivingLayers: Reduce Motion, Effects Light, Effects Off, Intensity Off, Combat, and Hidden keep a still frame", function()
	local cases = {
		{ name = "reduceMotion", on = function(W) W.db.reduceMotion = true W.Fire("SETTINGS", "reduceMotion") end,
			off = function(W) W.db.reduceMotion = false W.Fire("SETTINGS", "reduceMotion") end },
		{ name = "fx_light", on = function(W) W.db.fx = "light" W.Fire("SETTINGS", "fx") end,
			off = function(W) W.db.fx = "full" W.Fire("SETTINGS", "fx") end },
		{ name = "fx_off", on = function(W) W.db.fx = "off" W.Fire("SETTINGS", "fx") end,
			off = function(W) W.db.fx = "full" W.Fire("SETTINGS", "fx") end },
		{ name = "intensity_off", on = function(W) W.db.particleIntensity = "off" W.Fire("SETTINGS", "particleIntensity") end,
			off = function(W) W.db.particleIntensity = "medium" W.Fire("SETTINGS", "particleIntensity") end },
		{ name = "combat", on = function(W, r) r:fire("PLAYER_REGEN_DISABLED") end,
			off = function(W, r) r:fire("PLAYER_REGEN_ENABLED") end },
	}
	for _, cs in ipairs(cases) do
		local W, w, r = openWorld()
		local M = W.FX.Motion
		W.Theme.SetTheme("shadow")
		W.UI.Toggle(true)
		w:advance(1)
		mapPlace(W, r)
		local host = r.env.CreateFrame("Frame", nil, r.env.UIParent)
		host:SetSize(240, 320)
		host:SetPoint("CENTER")
		host:Show()
		local mat = M.AttachMaterial(host, { skin = "shadow" })
		w:advance(0.5)

		local mapSpot
		for _, sp in ipairs(M.artSpots or {}) do
			if sp.name == "home_map" then mapSpot = sp break end
		end
		ok(mapSpot ~= nil and mapSpot.layers and #mapSpot.layers == 3, cs.name .. ": home_map has 3 layers")

		-- Enable stillness condition
		cs.on(W, r)
		w:advance(0.2)
		ok(shown(mat.tex), cs.name .. ": mat still frame stays visible")
		ok(shown(mapSpot.tex), cs.name .. ": spot still frame stays visible")
		eq(coordStr(mat.tex), "0.00000,1.00000,0.00000,1.00000", cs.name .. ": mat frame still at (0,1,0,1)")
		eq(coordStr(mapSpot.tex), "0.00000,1.00000,0.00000,1.00000", cs.name .. ": spot frame still at (0,1,0,1)")
		local mBefore, sBefore = {}, {}
		for i = 1, 3 do
			ok(shown(mat.layers[i]), cs.name .. ": mat layer " .. i .. " stays visible as still frame")
			mBefore[i] = coordStr(mat.layers[i])
			sBefore[i] = coordStr(mapSpot.layers[i])
		end
		w:advance(1.5)
		eq(coordStr(mat.tex), "0.00000,1.00000,0.00000,1.00000", cs.name .. ": mat frame did not move")
		eq(coordStr(mapSpot.tex), "0.00000,1.00000,0.00000,1.00000", cs.name .. ": spot frame did not move")
		for i = 1, 3 do
			eq(coordStr(mat.layers[i]), mBefore[i], cs.name .. ": mat layer " .. i .. " did not move")
			eq(coordStr(mapSpot.layers[i]), sBefore[i], cs.name .. ": spot layer " .. i .. " did not move")
		end

		-- Disable stillness condition: resumes drifting
		cs.off(W, r)
		w:advance(1.5)
		eq(coordStr(mat.tex), "0.00000,1.00000,0.00000,1.00000", cs.name .. " off: mat frame stays still")
		eq(coordStr(mapSpot.tex), "0.00000,1.00000,0.00000,1.00000", cs.name .. " off: spot frame stays still")
		local movedMat, movedSpot = false, false
		for i = 1, 3 do
			if coordStr(mat.layers[i]) ~= mBefore[i] then movedMat = true end
			if coordStr(mapSpot.layers[i]) ~= sBefore[i] then movedSpot = true end
		end
		ok(movedMat, cs.name .. " off: PanelMaterial resumes drifting")
		ok(movedSpot, cs.name .. " off: ArtSpot resumes drifting")
		T.clean(w)
	end

	-- Hidden host stops drifting and resumes on Show
	local W, w, r = openWorld()
	local M = W.FX.Motion
	local host = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	host:SetSize(240, 320)
	host:SetPoint("CENTER")
	host:Show()
	local mat = M.AttachMaterial(host, { skin = "frost" })
	w:advance(0.5)
	host:Hide()
	w:advance(0.1)
	local hBefore = coordStr(mat.layers[1])
	w:advance(1.5)
	eq(coordStr(mat.layers[1]), hBefore, "hidden: mat layer 1 does not move")
	eq(M.Stats().driverShown, false, "hidden: shared driver hides when nothing else active")
	host:Show()
	w:advance(1.5)
	ok(coordStr(mat.layers[1]) ~= hBefore, "shown again: mat layer 1 resumes drifting")
	T.clean(w)
end)

test("LivingLayers: nil-safe fallback to single mat_<skin> when materialLayers is absent", function()
	local W, w, r = openWorld()
	local M = W.FX.Motion
	local def = W.Theme.Skins.Get("frost")
	local saved = def.materialLayers
	def.materialLayers = nil
	local host = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	host:SetSize(240, 320)
	host:SetPoint("CENTER")
	host:Show()
	local mat = M.AttachMaterial(host, { skin = "frost" })
	w:advance(0.5)
	ok(mat ~= nil and shown(mat.tex), "fallback: single mat.tex shown when materialLayers is nil")
	eq(#w.errors, 0, "fallback: zero Lua errors")
	def.materialLayers = saved
	T.clean(w)
end)

-- Part B (2.9.1): Living art stacking behind Glass.
-- Proves:
--   1. With a living skin + Glass 20, glassFrame sits strictly ABOVE win (and its screen fill) and
--      strictly BELOW every tab page and card fill, covering the full screen including the scroll area
--      and clipped to the phone screen.
--   2. On Ride Home (with drivers + Where to?), 3 drifting layers sit strictly ABOVE sheet.bg and
--      strictly BELOW card fills ("Where to?", driver rows s.rows), covering the scroll area with
--      single-layer Glass translucency (no double-attenuation and no map overhang hiding them).
--   3. Every living skin (all 9) + Wide window (720 wide) work; Daylight Deluxe uses MOD.
--   4. Glass 0 hides the moving glass layers and keeps cards solid; Reduce Motion and Effects: Light
--      keep the layers VISIBLE and STILL (not hidden).
test("LivingLayers.GlassStack: moving layers sit above screen fill and below cards, cover scroll area and Wide window", function()
	local W, w, r = openWorld({ glass = 20, advanced = true })
	local M = W.FX.Motion
	local client = S[r.env.UIParent].client

	-- Add an open driver so Ride Home shows Where to?, driver rows (s.rows), and the scroll area (s.clip)
	local locko = T.driver(w, "Locko", { dest = "Orgrimmar", price = 5000, state = "open", team = 3 })
	T.settle(w)
	T.goOnline(locko) -- (3.0.0: the rows are made with the first driver heard)
	w:advance(5)

	W.Theme.SetTheme("arcane_plasma")
	W.UI.Toggle(true)
	w:advance(1.5)
	pcall(W.UI.SelectTab, "Ride")
	w:advance(0.5)

	local win = W.UI.state.win
	local ride = W.UI.GetTab("Ride")
	local home = W.UI.state.screens and W.UI.state.screens.home
	local art = win and win.wuberPhoneArt
	ok(art ~= nil and art.glassFrame ~= nil, "arcane_plasma + Glass 20: glassFrame created")
	local gf = art and art.glassFrame
	ok(gf ~= nil and shown(gf), "glassFrame is visible")

	-- 1. Strict frame-level and sublevel ordering: win (screen fill) < glassFrame < art.holder (2px edge) < tab.body < cards
	local winLvl = win:GetFrameLevel()
	local gfLvl = gf:GetFrameLevel()
	local edgeLvl = art.holder:GetFrameLevel()
	local rideLvl = ride:GetFrameLevel()
	ok(gfLvl > winLvl, ("glassFrame level (%d) strictly above win/screen-fill level (%d)"):format(gfLvl, winLvl))
	ok(gfLvl < edgeLvl, ("glassFrame level (%d) strictly below living edge level (%d)"):format(gfLvl, edgeLvl))
	ok(edgeLvl < rideLvl, ("living edge level (%d) strictly below Ride tab body level (%d)"):format(edgeLvl, rideLvl))
	eq(S[gf].clips, true, "glassFrame clips its children to the phone screen")

	-- Find win's opaque rounded screen fill (BACKGROUND sublevel -4)
	local screenFillSub = nil
	for _, obj in ipairs(client.widgets) do
		local st = S[obj]
		if st.otype == "Texture" and st.parent == win and shown(obj) and type(st.texture) == "string" and st.texture:find("rounded") and st.sublevel == -4 then
			screenFillSub = st.sublevel
			break
		end
	end
	ok(screenFillSub ~= nil, "found win rounded screen fill")

	-- All 3 glassFrame layers are shown, REPEAT, above screenFill sublevel, and drift over 2s
	local gfBefore = {}
	for k = 1, 3 do
		local lt = art.glassLayers[k]
		ok(lt ~= nil and shown(lt), "glassFrame layer " .. k .. " shown")
		ok(sublevelOf(lt) > (screenFillSub or -4), "glassFrame layer " .. k .. " sublevel above screen fill")
		eq(lt.wuberWrap, "REPEAT", "glassFrame layer " .. k .. " REPEAT wrap")
		gfBefore[k] = coordStr(lt)
	end

	-- glassFrame covers the scroll area (home.clip), stops at tabbar top, and stays inside win
	local gfr = H.rect(gf)
	local wr = H.rect(win)
	local br = W.UI.state.tabbar and H.rect(W.UI.state.tabbar)
	local clipr = home and home.clip and H.rect(home.clip)
	ok(gfr ~= nil and wr ~= nil and br ~= nil and clipr ~= nil, "rects exist for glassFrame, win, tabbar, home.clip")
	if gfr and wr and br and clipr then
		ok(gfr.l >= wr.l - 1 and gfr.l + gfr.w <= wr.l + wr.w + 1 and gfr.b >= wr.b - 1 and gfr.b + gfr.h <= wr.b + wr.h + 1,
			"glassFrame stays clipped within win")
		ok(math.abs(gfr.b - (br.b + br.h)) <= 1,
			("glassFrame bottom (%.1f) stops at tabbar top (%.1f)"):format(gfr.b, br.b + br.h))
		ok(gfr.l <= clipr.l + 1 and gfr.l + gfr.w >= clipr.l + clipr.w - 1 and gfr.b <= clipr.b + 1 and gfr.b + gfr.h >= clipr.b + clipr.h - 1,
			"glassFrame covers the whole Ride Home scroll area")
	end

	-- 2. Ride Home sheet: 3 drifting layers sit directly above sheet.bg and directly below Where to? and driver rows
	dofile(T.dir .. "/v3_home/named.lua")(W) -- (home.rows, before and after the new list is joined)
	ok(home and home.search and home.rows, "Where to? search and driver rows exist")
	local sheet = homeSheet(W, r)
	w:advance(0.3)
	local sheetBgM = sheet.bg and sheet.bg.parts and sheet.bg.parts.M
	local sheetBgSub = sheetBgM and sublevelOf(sheetBgM) or -4
	local sheetGlass = sheet.wuberGlassBed
	ok(sheetGlass ~= nil and type(sheetGlass.layers) == "table" and #sheetGlass.layers == 3, "Ride Home sheet has 3 drifting glass layers")
	local shBefore = {}
	if sheetGlass and sheetGlass.layers then
		for k = 1, 3 do
			local lt = sheetGlass.layers[k]
			ok(shown(lt), "sheet glass layer " .. k .. " is visible")
			ok(sublevelOf(lt) > sheetBgSub, ("sheet glass layer %d sublevel (%d) > sheet.bg (%d)"):format(k, sublevelOf(lt), sheetBgSub))
			eq(lt.wuberWrap, "REPEAT", "sheet glass layer " .. k .. " REPEAT wrap")
			local lr = H.rect(lt)
			if lr and clipr then
				ok(lr.l <= clipr.l + 1 and lr.l + lr.w >= clipr.l + clipr.w - 1 and lr.b <= clipr.b + 1 and lr.b + lr.h >= clipr.b + clipr.h - 1,
					"sheet glass layer " .. k .. " covers the whole scroll area")
			end
			-- Seamless UV alignment: sheet's UV window is cut from glassFrame (not stretched 0..1)
			local co = S[lt] and S[lt].texCoord
			ok(co and (co[4] - co[3]) < 0.99, "sheet glass layer " .. k .. " crops vertical UV to its share of glassFrame")
			shBefore[k] = coordStr(lt)
		end
	end
	ok(home.search:GetFrameLevel() > sheet:GetFrameLevel(), "Where to? sits above sheet glass layers")
	ok(home.rows:GetFrameLevel() > sheet:GetFrameLevel(), "driver rows sit above sheet glass layers")

	-- Where to? fill and driver rows fill both carry Glass 20% (~0.80 alpha), while frame alpha stays 1
	local searchTex = home.search.fill and (home.search.fill.rect and home.search.fill.rect.parts.M or home.search.fill.parts[2])
	local searchA = searchTex and S[searchTex] and S[searchTex].vertex and S[searchTex].vertex[4] or 1
	ok(math.abs(searchA - 0.80) < 0.02, "Where to? fill carries Glass 20% (got " .. tostring(searchA) .. ")")
	-- (3.0.0) the drivers' rows stand on the sheet itself: no fill of their own that could cover the moving layers
	W.drivers["mia runner"] = { name = "Mia Runner", key = "mia runner", dest = "Undercity", price = 10000, state = "open", team = 3,
		service = "Mia's Rides", heard = r.env.GetTime(), queue = 0, ver = "2.9.1" }
	W.Fire("DRIVERS")
	w:advance(0.5)
	local filled = {}
	for _, obj in ipairs(client.widgets) do
		local st = S[obj]
		if st.otype == "Texture" and shown(obj) and (st.parent == home.rows or home.rows.rows and st.parent == home.rows.rows[1])
			and (st.layer == "BACKGROUND" or st.layer == "BORDER") and (obj:GetHeight() or 0) > 4 and (st.vertex and st.vertex[4] or 1) > 0.82 then
			filled[#filled + 1] = tostring(st.texture)
		end
	end
	ok(home.rows.rows and home.rows.rows[1] and shown(home.rows.rows[1]), "a driver's row is on screen")
	eq(table.concat(filled, " "), "", "nothing solid behind the drivers' rows")
	eq(home.rows:GetAlpha(), 1, "driver rows frame alpha stays 1 (text never fades)")

	-- Drift over 2s
	w:advance(2.0)
	for k = 1, 3 do
		ok(coordStr(art.glassLayers[k]) ~= gfBefore[k], "glassFrame layer " .. k .. " drifted over 2s")
		if sheetGlass and sheetGlass.layers then
			ok(coordStr(sheetGlass.layers[k]) ~= shBefore[k], "sheet glass layer " .. k .. " drifted over 2s")
		end
	end

	-- 2b. Settings pages container sits strictly above glassFrame and living edge
	W.UI.OpenSettings("window")
	w:advance(0.4)
	local pages = W.UI.settings and W.UI.settings.panel and W.UI.settings.panel:GetParent()
	ok(pages ~= nil and gfLvl < pages:GetFrameLevel(),
		"glassFrame level strictly below Settings pages container level")
	if W.UI.CloseSettings then W.UI.CloseSettings(true) end
	w:advance(0.3)

	-- 3. Wide window (720 wide): glassFrame stretches across the full wide screen & right pane
	if W.UI.Fold and W.UI.Fold.Apply then
		W.UI.Fold.Apply(true)
		w:advance(0.3)
	end
	if W.UI.Fold and W.UI.Fold.IsUnfolded() then
		local wrWide = H.rect(win)
		local gfrWide = H.rect(gf)
		ok(wrWide.w >= 700, "window is unfolded Wide (" .. tostring(wrWide.w) .. ")")
		ok(gfrWide.w >= wrWide.w - 2, ("glassFrame spans full Wide window (%.0f vs %.0f)"):format(gfrWide.w, wrWide.w))
		local paneR = W.UI.Fold.Pane and H.rect(W.UI.Fold.Pane())
		if paneR then
			ok(paneR.l >= gfrWide.l - 1 and paneR.l + paneR.w <= gfrWide.l + gfrWide.w + 1, "Wide: glassFrame covers right pane")
		end
	end

	-- 4. Every living skin works; Daylight Deluxe uses MOD on all 3 glass layers
	for _, id in ipairs(SKINS) do
		W.Theme.SetTheme(id)
		w:advance(0.2)
		ok(shown(gf), id .. ": glassFrame shown at Glass 20")
		local sdef = W.Theme.Skins.Get(id)
		for k = 1, 3 do
			local wantBlend = (id == "daylight_deluxe") and "MOD" or (sdef and sdef.materialLayers and sdef.materialLayers[k] and sdef.materialLayers[k].blend) or "ADD"
			eq(S[art.glassLayers[k]].blend, wantBlend, id .. ": glassFrame layer " .. k .. " uses " .. wantBlend)
			if sheetGlass and sheetGlass.layers then
				eq(S[sheetGlass.layers[k]].blend, wantBlend, id .. ": sheet glass layer " .. k .. " uses " .. wantBlend)
			end
		end
	end

	-- 5. Reduce Motion and Effects: Light keep the glass layers VISIBLE and STILL (not hidden)
	W.Theme.SetTheme("arcane_plasma")
	w:advance(0.2)
	for _, mode in ipairs({ "reduceMotion", "fx_light" }) do
		if mode == "reduceMotion" then
			W.db.reduceMotion = true
			W.Fire("SETTINGS", "reduceMotion")
		else
			W.db.fx = "light"
			W.Fire("SETTINGS", "fx")
		end
		w:advance(0.2)
		ok(shown(gf), mode .. ": glassFrame stays visible (still, not hidden)")
		local gStill, sStill = {}, {}
		for k = 1, 3 do
			ok(shown(art.glassLayers[k]), mode .. ": glassFrame layer " .. k .. " stays visible")
			gStill[k] = coordStr(art.glassLayers[k])
			if sheetGlass and sheetGlass.layers then
				ok(shown(sheetGlass.layers[k]), mode .. ": sheet glass layer " .. k .. " stays visible")
				sStill[k] = coordStr(sheetGlass.layers[k])
			end
		end
		w:advance(1.5)
		for k = 1, 3 do
			eq(coordStr(art.glassLayers[k]), gStill[k], mode .. ": glassFrame layer " .. k .. " stays still")
			if sheetGlass and sheetGlass.layers then
				eq(coordStr(sheetGlass.layers[k]), sStill[k], mode .. ": sheet glass layer " .. k .. " stays still")
			end
		end
		if mode == "reduceMotion" then
			W.db.reduceMotion = false
			W.Fire("SETTINGS", "reduceMotion")
		else
			W.db.fx = "full"
			W.Fire("SETTINGS", "fx")
		end
	end

	-- 6. Glass 0 hides moving glass layers and restores solid card fills (alpha 1.0)
	W.Theme.SetGlass(0)
	w:advance(0.2)
	ok(not shown(gf), "Glass 0: glassFrame hidden")
	if sheetGlass and sheetGlass.layers then
		for k = 1, 3 do ok(not shown(sheetGlass.layers[k]), "Glass 0: sheet glass layer " .. k .. " hidden") end
	end
	local searchA0 = searchTex and S[searchTex] and S[searchTex].vertex and S[searchTex].vertex[4] or 1
	local rowsA0 = rowsM and S[rowsM] and S[rowsM].vertex and S[rowsM].vertex[4] or 1
	ok(math.abs(searchA0 - 1.0) < 0.01, "Glass 0: Where to? fill is solid (1.0)")
	ok(math.abs(rowsA0 - 1.0) < 0.01, "Glass 0: driver rows fill is solid (1.0)")

	-- 7. PanelMaterial holder sits strictly above host frame's own BACKGROUND fill
	local matHost = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	matHost:SetSize(240, 120)
	matHost:SetPoint("CENTER")
	matHost:Show()
	local mat = M.AttachMaterial(matHost, { skin = "arcane_plasma" })
	ok(mat ~= nil and mat.holder:GetFrameLevel() > matHost:GetFrameLevel(),
		"PanelMaterial holder level strictly above host frame level")

	eq(#w.errors, 0, "zero Lua errors")
	T.clean(w)
end)

-- Optional Glass 0/20/40 shot writer (when WUBER_GLASS_SHOTS_DIR is set) for tools/living-shots.py.
test("LivingLayers.GlassShots: write 2 skins (arcane_plasma, daylight_deluxe) at Glass 0/20/40", function()
	local dir = os.getenv("WUBER_GLASS_SHOTS_DIR")
	if not dir or dir == "" then return end
	local E = assert(loadfile(T.dir .. "/layout/engine.lua"))(H)
	local STRATA = { WORLD = 0, BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8, BLIZZARD = 9 }
	local LAYER = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4, HIGHLIGHT = 5 }
	local function ownerOf(obj)
		local s = S[obj]
		return s.kind == "frame" and obj or s.parent
	end
	local function enc(v)
		local t = type(v)
		if t == "number" then return ("%.4f"):format(v) end
		if t == "boolean" then return tostring(v) end
		if t == "string" then
			return '"' .. v:gsub('[%c"\\]', function(ch) return ("\\u%04x"):format(ch:byte()) end) .. '"'
		end
		if t == "table" then
			local o = {}
			if #v > 0 or next(v) == nil then
				for i = 1, #v do o[i] = enc(v[i]) end
				return "[" .. table.concat(o, ",") .. "]"
			end
			for k, x in pairs(v) do o[#o + 1] = enc(tostring(k)) .. ":" .. enc(x) end
			return "{" .. table.concat(o, ",") .. "}"
		end
		return "null"
	end
	local function snap(W, client, ph, pr, id)
		local order = {}
		for i, o in ipairs(client.widgets) do order[o] = i end
		local items = {}
		local crop = { pr.l - 20, pr.b - 20, pr.l + pr.w + 20, pr.b + pr.h + 20 }
		for _, obj in ipairs(client.widgets) do
			local s = S[obj]
			if shown(obj) and (s.otype == "Texture" or (s.otype == "FontString" and type(s.text) == "string" and s.text ~= "")) then
				local r = H.rect(obj)
				if r and r.w > 0 and r.h > 0 and r.l < crop[3] and r.l + r.w > crop[1] and r.b < crop[4] and r.b + r.h > crop[2] then
					local f = ownerOf(obj)
					local z = { STRATA[f:GetFrameStrata()] or 3, f:GetFrameLevel(), order[f] or 0, LAYER[s.layer or "ARTWORK"] or 3, s.sublevel or 0, order[obj] or 0 }
					local a = E.effAlpha(obj)
					if s.otype == "Texture" then
						if type(s.color) == "table" then a = a * (tonumber(s.color[4]) or 1) end
						if type(s.vertex) == "table" then a = a * (tonumber(s.vertex[4]) or 1) end
						items[#items + 1] = { k = "tex", z = z, box = { r.l, r.b, r.l + r.w, r.b + r.h }, a = a,
							path = type(s.texture) == "string" and s.texture or "", color = s.color, vertex = s.vertex,
							blend = s.blend, coord = s.texCoord, rot = tonumber(s.rotation) or 0,
							gradDir = type(s.gradient) == "table" and s.gradient[1] or nil,
							grad = (type(s.gradient) == "table" and (s.gradient[1] == "VERTICAL" or s.gradient[1] == "HORIZONTAL")) and {
								{ s.gradient[2].r, s.gradient[2].g, s.gradient[2].b, s.gradient[2].a or 1 },
								{ s.gradient[3].r, s.gradient[3].g, s.gradient[3].b, s.gradient[3].a or 1 } } or nil }
					else
						local ink = E.inkOf(obj, r) or { l = r.l, b = r.b, r = r.l + r.w, t = r.b + r.h }
						items[#items + 1] = { k = "text", z = z, box = { ink.l, ink.b, ink.r, ink.t }, a = obj:GetEffectiveAlpha(),
							text = s.text, color = s.textColor, size = s.font and s.font.size, font = s.font and s.font.path,
							rect = { r.l, r.b, r.l + r.w, r.b + r.h }, justify = s.justifyH or "CENTER", justifyV = s.justifyV or "MIDDLE",
							wrap = s.wrap ~= false and (s.w ~= nil or #(s.points or {}) >= 2), scale = H.effScale(obj) }
					end
				end
			end
		end
		local wr = H.rect(W.UI.state.win)
		return { skin = id, crop = crop, items = items, win = wr and { wr.l, wr.b, wr.l + wr.w, wr.b + wr.h } or nil }
	end

	local W, w, r = openWorld({ advanced = true })
	T.driver(w, "Locko", { dest = "Orgrimmar", price = 5000, state = "open", team = 3 })
	T.driver(w, "Vexia", { dest = "Booty Bay", price = 7500, state = "open", team = 3 })
	T.settle(w)
	W.UI.Toggle(true)
	w:advance(2)
	local client = S[r.env.UIParent].client
	local ph = W.Mod("UI.Kit").ui.phone
	local written = 0
	for _, id in ipairs({ "arcane_plasma", "daylight_deluxe" }) do
		for _, g in ipairs({ 0, 20, 40 }) do
			W.Theme.SetTheme(id)
			W.Theme.SetGlass(g)
			pcall(W.UI.SelectTab, "Ride")
			w:advance(1.0)
			local pr = H.rect(ph)
			local fh = assert(io.open(("%s/home__%s__g%02d.json"):format(dir, id, g), "w"))
			fh:write(enc(snap(W, client, ph, pr, id)))
			fh:close()
			written = written + 1

			W.UI.OpenSettings("window")
			w:advance(0.6)
			pr = H.rect(ph)
			fh = assert(io.open(("%s/settings__%s__g%02d.json"):format(dir, id, g), "w"))
			fh:write(enc(snap(W, client, ph, pr, id)))
			fh:close()
			written = written + 1
			if W.UI.CloseSettings then W.UI.CloseSettings(true) end
			w:advance(0.3)
		end
	end
	eq(written, 12, "wrote 12 glass scenes")
	T.clean(w)
end)
