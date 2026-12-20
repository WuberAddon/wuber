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
	T.settle(w)
	W.db = W.db or {}
	W.db.reduceMotion = false
	W.db.fx = "full"
	W.db.particleIntensity = "medium"
	for k, v in pairs(opts or {}) do W.db[k] = v end
	return W, w, r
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
	local W, w = openWorld()
	local M = W.FX.Motion
	W.UI.Toggle(true)
	w:advance(1)
	pcall(W.UI.SelectTab, "Ride")
	w:advance(0.5)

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
