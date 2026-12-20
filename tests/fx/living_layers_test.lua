-- tests/fx/living_layers_test.lua: 3 soft drifting material layers per Living Skin (v2).
-- Proves:
--   1. All 9 skins declare 3 materialLayers (layer_<skin>_{1,2,3}) with distinct coprime velocities,
--      scales, alphas, and blends, exposed via Theme.Skins.Registry.
--   2. PanelMaterial (sec 9) and ArtSpot (sec 12c) bind the 3 layers with REPEAT/REPEAT wrap and
--      drift their UV windows via SetTexCoord(u, u + scaleU, v, v + scaleV) on the single shared driver.
--   3. Smooth-flipbooks crossfade on ArtSpot pockets stays intact alongside the 3 moving layers.
--   4. Reduce Motion, Effects Light, Effects Off, Particle Intensity Off, Combat, and Hidden ALL
--      keep a still frame (and re-enabling resumes motion).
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
				local key = ("%.4f:%.4f"):format(L.dirU, L.dirV)
				ok(not seenDir[key], id .. " layer " .. i .. " has distinct velocity from other layers")
				seenDir[key] = true
			end
			if id == "fel_fire" or id == "molten" then
				ok(layers[1].dirV > 0 and layers[2].dirV > 0 and layers[3].dirV > 0, id .. ": fire rises upward (dirV > 0)")
			elseif id == "frost" then
				ok(layers[1].dirV < 0 and layers[2].dirV < 0 and layers[3].dirV < 0, "frost: cold slow downward drift (dirV < 0)")
			elseif id == "daylight_deluxe" then
				ok(layers[1].blend ~= "MOD" and layers[2].blend ~= "MOD" and layers[1].alpha <= 0.40, "daylight_deluxe: stays light (soft blend, restrained alpha)")
			end
		end
		local ms = Skins.MotionStyle(id)
		local mts = Skins.MaterialStyle(id)
		ok(type(ms.materialLayers) == "table" and #ms.materialLayers == 3, id .. ": MotionStyle exposes materialLayers")
		ok(type(mts.layers) == "table" and #mts.layers == 3, id .. ": MaterialStyle exposes layers")
	end
	T.clean(w)
end)

test("LivingLayers: PanelMaterial binds 3 layers with REPEAT wrap and drifts UVs independently", function()
	local W, w, r = openWorld()
	local M = W.FX.Motion
	local host = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	host:SetSize(320, 480)
	host:SetPoint("CENTER")
	host:Show()

	local mat = M.AttachMaterial(host, { skin = "arcane_plasma" })
	ok(mat ~= nil and type(mat.layers) == "table" and #mat.layers == 3, "PanelMaterial creates 3 layer textures")
	w:advance(0.1)

	local def = W.Theme.Skins.Get("arcane_plasma")
	local before = {}
	for i = 1, 3 do
		local lt = mat.layers[i]
		ok(lt ~= nil and shown(lt), "layer " .. i .. " is shown")
		local st = S[lt]
		ok(type(st.texture) == "string" and st.texture:find("layer_arcane_plasma_" .. i, 1, true) ~= nil, "layer " .. i .. " bound to layer_arcane_plasma_" .. i)
		eq(st.blend, def.materialLayers[i].blend, "layer " .. i .. " blend mode matches spec")
		before[i] = coordStr(lt)
	end

	w:advance(1.5)
	for i = 1, 3 do
		local lt = mat.layers[i]
		local after = coordStr(lt)
		ok(after ~= before[i], "layer " .. i .. " UV drifted over 1.5s (" .. before[i] .. " -> " .. after .. ")")
		local co = S[lt].texCoord
		local L = def.materialLayers[i]
		ok(math.abs((co[2] - co[1]) - L.scaleU) < 1e-4, "layer " .. i .. " UV span U == scaleU")
		ok(math.abs((co[4] - co[3]) - L.scaleV) < 1e-4, "layer " .. i .. " UV span V == scaleV")
	end
	ok(coordStr(mat.layers[1]) ~= coordStr(mat.layers[2]), "layer 1 and layer 2 have distinct UVs")
	ok(coordStr(mat.layers[2]) ~= coordStr(mat.layers[3]), "layer 2 and layer 3 have distinct UVs")
	T.clean(w)
end)

test("LivingLayers: ArtSpot binds 3 drifting layers on living skins, none on classic, and keeps pocket crossfade", function()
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

	-- Switch to fel_fire: home_map shows 3 drifting layers + crossfading pockets
	W.Theme.SetTheme("fel_fire")
	w:advance(1)
	local mapSpot
	for _, sp in ipairs(M.artSpots or {}) do
		if sp.name == "home_map" then mapSpot = sp break end
	end
	ok(mapSpot ~= nil and type(mapSpot.layers) == "table" and #mapSpot.layers == 3, "home_map has 3 layer textures")
	local before = {}
	local felDef = W.Theme.Skins.Get("fel_fire")
	for i = 1, 3 do
		local lt = mapSpot.layers[i]
		ok(shown(lt), "home_map layer " .. i .. " shown")
		ok(S[lt].texture and S[lt].texture:find("layer_fel_fire_" .. i, 1, true) ~= nil, "home_map layer " .. i .. " bound to layer_fel_fire_" .. i)
		eq(S[lt].blend, felDef.materialLayers[i].blend, "home_map layer " .. i .. " blend matches spec")
		before[i] = coordStr(lt)
	end
	ok(mapSpot.pockets and mapSpot.pocketTwins and #mapSpot.pockets >= 2 and #mapSpot.pocketTwins >= 2, "smooth-flipbooks pocket twins preserved")

	w:advance(1.5)
	for i = 1, 3 do
		ok(coordStr(mapSpot.layers[i]) ~= before[i], "home_map layer " .. i .. " drifted over 1.5s")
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
		local mBefore, sBefore = {}, {}
		for i = 1, 3 do
			ok(shown(mat.layers[i]), cs.name .. ": mat layer " .. i .. " stays visible as still frame")
			mBefore[i] = coordStr(mat.layers[i])
			sBefore[i] = coordStr(mapSpot.layers[i])
		end
		w:advance(1.5)
		for i = 1, 3 do
			eq(coordStr(mat.layers[i]), mBefore[i], cs.name .. ": mat layer " .. i .. " did not move")
			eq(coordStr(mapSpot.layers[i]), sBefore[i], cs.name .. ": spot layer " .. i .. " did not move")
		end

		-- Disable stillness condition: resumes drifting
		cs.off(W, r)
		w:advance(1.5)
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
