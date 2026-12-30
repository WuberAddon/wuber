-- Module: FX.Living.Particles
-- Purpose: pooled, zero-GC ambient particle layer for living themes (embers, arcane motes, snow, coins/sparkles,
--   shadow wisps, sunbeams/dust, neon sparks) driven by one shared OnUpdate that stops completely when off,
--   under Reduce motion, while hidden, or in combat.
-- API: W.LivingParticles, FX.Particles, LP.INTENSITIES, LP.COUNTS, LP.GetIntensity, LP.SetIntensity,
--   LP.ResolveProfile, LP.Attach, LP.Detach, LP.SetSkin, LP.Burst, LP.Refresh, LP.StopAll, LP.Stats
-- Internals: (none)
-- Uses: Theme.Tokens
-- Later: Theme.Anim, FX.Effects
-- Events: listens SETTINGS, THEME, On PLAYER_REGEN_DISABLED, On PLAYER_REGEN_ENABLED; fires (none)
-- Standalone: no
-- Test: tests/fx/living_fx_test.lua
-- From: living themes (new)

local _, W = ...
local Mod = W.Module("FX.Living.Particles", { "Theme.Tokens" })

local LP = {}
W.LivingParticles = LP
if W.FX then W.FX.Particles = LP end

-- Bind hot Lua functions once so OnUpdate never performs table lookups.
local sin, cos, floor, min, max, pi = math.sin, math.cos, math.floor, math.min, math.max, math.pi
local type, pcall = type, pcall

-- Private zero-GC LCG so ambient particles never perturb math.random (ride IDs).
local rngState = 1234567
local function rand()
	rngState = (rngState * 16807) % 2147483647
	return (rngState - 1) / 2147483646
end
local function randInt(lo, hi)
	return lo + floor(rand() * (hi - lo + 1))
end

local SPRITE_SHEET = "Interface\\AddOns\\Wuber\\Media\\skins\\particles_sheet"
local SHEET_SIZE = 256
local GRID_COLS = 4
local CELL_PX = 64
local UV_PAD = 1 / SHEET_SIZE
local MAX_DT = 0.05
local POOL_CAP = 64
local TWO_PI = pi * 2

local INTENSITIES = { "off", "low", "medium", "high" }
local INTENSITY_COUNTS = { off = 0, low = 14, medium = 32, high = 64 }
local INTENSITY_VALID = { off = true, low = true, medium = true, high = true }
LP.INTENSITIES = INTENSITIES
LP.COUNTS = INTENSITY_COUNTS

-- Lazy UV coordinates for the 4x4 particles_sheet.tga (indices 0..15; built on first use).
-- r0: 0=ember, 1=mote, 2=spark_4pt, 3=spark_streak
-- r1: 4=snow, 5=snow_dot, 6=wisp, 7=dust_mote
-- r2: 8=coin, 9=coin_tilt, 10=star_5pt, 11=diamond
-- r3: 12=sunbeam, 13=bubble, 14=ring_pulse, 15=dot_soft
local CELL_UV = setmetatable({}, {
	__index = function(t, idx)
		if type(idx) ~= "number" or idx < 0 or idx > 15 then return nil end
		local col = idx % GRID_COLS
		local row = floor(idx / GRID_COLS)
		local l = (col * CELL_PX) / SHEET_SIZE + UV_PAD
		local r = ((col + 1) * CELL_PX) / SHEET_SIZE - UV_PAD
		local top = (row * CELL_PX) / SHEET_SIZE + UV_PAD
		local b = ((row + 1) * CELL_PX) / SHEET_SIZE - UV_PAD
		local uv = { l, r, top, b }
		t[idx] = uv
		return uv
	end,
})

local function rgb(h)
	return {
		tonumber(h:sub(1, 2), 16) / 255,
		tonumber(h:sub(3, 4), 16) / 255,
		tonumber(h:sub(5, 6), 16) / 255,
	}
end

-- Particle style profiles matched to the Living Themes palette contract (built lazily on first use).
-- All numbers are plain scalars so spawning never allocates tables.
local profilesBuilt = false
local PROFILES
local function buildProfiles()
	if profilesBuilt then return end
	profilesBuilt = true
	local defs = {
	arcane = {
		cellA = 1, cellB = 2, blend = "ADD",
		vxMin = -12, vxMax = 12, vyMin = 10, vyMax = 28,
		sizeMin = 12, sizeMax = 24, lifeMin = 2.6, lifeMax = 4.8,
		alphaMin = 0.42, alphaMax = 0.82, swayAmp = 16, swayFreq = 1.5,
		rotMin = -0.9, rotMax = 0.9, spawnZone = "any",
		c1 = rgb("C9A6FF"), c2 = rgb("C28CFF"), c3 = rgb("A974F5"),
		cb1 = rgb("8DD3F7"), cb2 = rgb("7CC9F2"), cb3 = rgb("56B4E9"),
	},
	fel = {
		cellA = 0, cellB = 3, blend = "ADD",
		vxMin = -14, vxMax = 14, vyMin = 26, vyMax = 56,
		sizeMin = 12, sizeMax = 24, lifeMin = 1.8, lifeMax = 3.6,
		alphaMin = 0.50, alphaMax = 0.92, swayAmp = 12, swayFreq = 2.5,
		rotMin = -0.6, rotMax = 0.6, spawnZone = "bottom",
		c1 = rgb("8BFF5E"), c2 = rgb("58F5A6"), c3 = rgb("3CE08E"),
		cb1 = rgb("7CE0C3"), cb2 = rgb("33C69E"), cb3 = rgb("009E73"),
	},
	molten = {
		cellA = 0, cellB = 3, blend = "ADD",
		vxMin = -16, vxMax = 16, vyMin = 28, vyMax = 62,
		sizeMin = 12, sizeMax = 25, lifeMin = 1.6, lifeMax = 3.2,
		alphaMin = 0.52, alphaMax = 0.94, swayAmp = 14, swayFreq = 2.8,
		rotMin = -0.5, rotMax = 0.5, spawnZone = "bottom",
		c1 = rgb("FF8438"), c2 = rgb("FF9B54"), c3 = rgb("FF7A3D"),
		cb1 = rgb("F7C866"), cb2 = rgb("F5B841"), cb3 = rgb("E69F00"),
	},
	frost = {
		cellA = 4, cellB = 5, blend = "ADD",
		vxMin = -12, vxMax = 12, vyMin = -32, vyMax = -14,
		sizeMin = 11, sizeMax = 22, lifeMin = 3.2, lifeMax = 5.8,
		alphaMin = 0.45, alphaMax = 0.85, swayAmp = 20, swayFreq = 1.2,
		rotMin = -1.0, rotMax = 1.0, spawnZone = "top",
		c1 = rgb("DFF6FF"), c2 = rgb("8EE2FF"), c3 = rgb("66D1FF"),
		cb1 = rgb("E3F4FC"), cb2 = rgb("89CCF0"), cb3 = rgb("56B4E9"),
	},
	gold = {
		cellA = 8, cellB = 10, blend = "ADD",
		vxMin = -14, vxMax = 14, vyMin = 12, vyMax = 32,
		sizeMin = 12, sizeMax = 24, lifeMin = 2.4, lifeMax = 4.4,
		alphaMin = 0.48, alphaMax = 0.88, swayAmp = 12, swayFreq = 1.7,
		rotMin = -1.8, rotMax = 1.8, spawnZone = "any",
		c1 = rgb("FFD866"), c2 = rgb("FFE17D"), c3 = rgb("F9C53E"),
		cb1 = rgb("F7DC6F"), cb2 = rgb("F2C14E"), cb3 = rgb("E69F00"),
	},
	shadow = {
		cellA = 6, cellB = 15, blend = "ADD",
		vxMin = -12, vxMax = 12, vyMin = 8, vyMax = 22,
		sizeMin = 18, sizeMax = 34, lifeMin = 3.0, lifeMax = 5.4,
		alphaMin = 0.34, alphaMax = 0.68, swayAmp = 24, swayFreq = 0.95,
		rotMin = -0.7, rotMax = 0.7, spawnZone = "any",
		c1 = rgb("C996FF"), c2 = rgb("D896FF"), c3 = rgb("C066FF"),
		cb1 = rgb("E6B5D1"), cb2 = rgb("DE9EC2"), cb3 = rgb("CC79A7"),
	},
	daylight = {
		cellA = 12, cellB = 7, blend = "ADD",
		vxMin = -8, vxMax = 10, vyMin = 6, vyMax = 18,
		sizeMin = 14, sizeMax = 30, lifeMin = 3.4, lifeMax = 6.0,
		alphaMin = 0.32, alphaMax = 0.64, swayAmp = 16, swayFreq = 0.85,
		rotMin = -0.3, rotMax = 0.3, spawnZone = "any",
		c1 = rgb("A78BFA"), c2 = rgb("8B63E8"), c3 = rgb("6D3FD6"),
		cb1 = rgb("56B4E9"), cb2 = rgb("3A97CC"), cb3 = rgb("0072B2"),
	},
	neon = {
		cellA = 2, cellB = 11, blend = "ADD",
		vxMin = -20, vxMax = 20, vyMin = 18, vyMax = 48,
		sizeMin = 10, sizeMax = 20, lifeMin = 1.4, lifeMax = 2.8,
		alphaMin = 0.48, alphaMax = 0.92, swayAmp = 10, swayFreq = 3.2,
		rotMin = -2.0, rotMax = 2.0, spawnZone = "any",
		c1 = rgb("4CF2FF"), c2 = rgb("FF4FD8"), c3 = rgb("2CE6FF"),
		cb1 = rgb("56B4E9"), cb2 = rgb("F0E442"), cb3 = rgb("E69F00"),
	},
	shapes = {
		cellA = 11, cellB = 10, blend = "ADD",
		vxMin = -12, vxMax = 12, vyMin = 10, vyMax = 24,
		sizeMin = 11, sizeMax = 22, lifeMin = 2.6, lifeMax = 4.6,
		alphaMin = 0.44, alphaMax = 0.84, swayAmp = 14, swayFreq = 1.4,
		rotMin = -1.0, rotMax = 1.0, spawnZone = "any",
		c1 = rgb("F0E442"), c2 = rgb("80C8F0"), c3 = rgb("56B4E9"),
		cb1 = rgb("F0E442"), cb2 = rgb("80C8F0"), cb3 = rgb("56B4E9"),
	},
	}
	for k, v in pairs(defs) do PROFILES[k] = v end
end
PROFILES = setmetatable({}, {
	__index = function(t, k)
		setmetatable(t, nil)
		buildProfiles()
		return t[k]
	end,
})

-- Map every known living skin ID and legacy Theme.Tokens ID to a profile key.
local SKIN_TO_PROFILE = {
	arcane = "arcane",
	arcane_plasma = "arcane",
	["arcane-plasma"] = "arcane",
	classic = "arcane",
	default = "arcane",
	violet = "arcane",
	midnight = "arcane",
	fel = "fel",
	fel_fire = "fel",
	["fel-fire"] = "fel",
	molten = "molten",
	frost = "frost",
	gold = "gold",
	liquid_gold = "gold",
	["liquid-gold"] = "gold",
	baller = "gold",
	shadow = "shadow",
	void = "shadow",
	daylight = "daylight",
	daylight_deluxe = "daylight",
	["daylight-deluxe"] = "daylight",
	dawn = "daylight",
	neon = "neon",
	midnight_neon = "neon",
	["midnight-neon"] = "neon",
	colorblind_safe = "shapes",
	["colorblind-safe"] = "shapes",
	shapes = "shapes",
}

local BURST_CELLS = {
	coin = { 8, 9, 10 },
	spark = { 2, 3, 10 },
	ember = { 0, 3 },
	snow = { 4, 5 },
	wisp = { 6, 15 },
}

-- Shared state (flat arrays for zero-GC iteration in OnUpdate).
local driver = nil
local driverShown = false
local layers = {}
local layerCount = 0
local inCombat = false

local function safeCall(obj, methodName, a, b, c, d)
	if not obj then return nil end
	local fn = obj[methodName]
	if type(fn) ~= "function" then return nil end
	local ok, r1, r2 = pcall(fn, obj, a, b, c, d)
	if ok then return r1, r2 end
	return nil
end

local function isInCombat()
	if inCombat then return true end
	local fn = _G and _G.InCombatLockdown
	if type(fn) == "function" then
		local ok, v = pcall(fn)
		if ok and v then return true end
	end
	return false
end

local function isReducedMotion()
	local db = W.db
	if type(db) == "table" and (db.reduceMotion == true or db.fx == "off") then return true end
	local T = W.Theme
	if T and type(T.ReduceMotion) == "function" then
		local ok, v = pcall(T.ReduceMotion)
		if ok and v then return true end
	end
	return false
end

-- Fully still: Reduce motion, Effects off, or particle Intensity "Off" (no ambient particles and no bursts either).
local function isStill()
	if isReducedMotion() then return true end
	local db = W.db
	return type(db) == "table" and db.particleIntensity == "off"
end

local function isColorblind()
	local db = W.db
	return type(db) == "table" and db.colorblind == true
end

local function getActiveSkinId()
	local T = W.Theme
	if T and type(T.ThemeId) == "function" then
		local ok, id = pcall(T.ThemeId)
		if ok and type(id) == "string" then return id end
	end
	local db = W.db
	if type(db) == "table" and type(db.theme) == "string" then return db.theme end
	return "arcane"
end

local function normalizeIntensity(level)
	if type(level) == "string" and INTENSITY_VALID[level] then return level end
	return "medium"
end

function LP.GetIntensity()
	local db = W.db
	if type(db) == "table" and type(db.particleIntensity) == "string" and INTENSITY_VALID[db.particleIntensity] then
		return db.particleIntensity
	end
	return "medium"
end

function LP.ResolveProfile(skinId)
	if type(skinId) == "string" then
		local key = SKIN_TO_PROFILE[skinId]
		if key then return key end
		local base = skinId:gsub("_cb$", ""):gsub("%-cb$", "")
		if SKIN_TO_PROFILE[base] then return SKIN_TO_PROFILE[base] end
		local low = base:lower()
		if SKIN_TO_PROFILE[low] then return SKIN_TO_PROFILE[low] end
		if low:find("fel") then return "fel" end
		if low:find("molten") or low:find("fire") then return "molten" end
		if low:find("frost") or low:find("ice") or low:find("snow") then return "frost" end
		if low:find("gold") or low:find("baller") then return "gold" end
		if low:find("shadow") or low:find("void") then return "shadow" end
		if low:find("day") or low:find("light") or low:find("sun") then return "daylight" end
		if low:find("neon") then return "neon" end
	end
	return "arcane"
end

local function randRange(lo, hi)
	return lo + rand() * (hi - lo)
end

local function pickColor(profile, slot, cb)
	if cb then
		if slot == 1 then return profile.cb1[1], profile.cb1[2], profile.cb1[3] end
		if slot == 2 then return profile.cb2[1], profile.cb2[2], profile.cb2[3] end
		return profile.cb3[1], profile.cb3[2], profile.cb3[3]
	end
	if slot == 1 then return profile.c1[1], profile.c1[2], profile.c1[3] end
	if slot == 2 then return profile.c2[1], profile.c2[2], profile.c2[3] end
	return profile.c3[1], profile.c3[2], profile.c3[3]
end

local function applyCell(tex, cellIdx)
	local uv = CELL_UV[cellIdx] or CELL_UV[1]
	tex:SetTexCoord(uv[1], uv[2], uv[3], uv[4])
end

local function hideParticle(p)
	p.active = false
	p.life = 0
	p.burst = false
	if p.tex then p.tex:Hide() end
end

local function spawnAmbient(layer, p, prewarm)
	local prof = layer.profile
	local w = layer.w > 0 and layer.w or 320
	local h = layer.h > 0 and layer.h or 420
	local zone = prof.spawnZone
	if zone == "bottom" then
		p.baseX = rand() * w
		p.y = prewarm and (rand() * h) or (-10 - rand() * 24)
	elseif zone == "top" then
		p.baseX = rand() * w
		p.y = prewarm and (rand() * h) or (h + 10 + rand() * 24)
	else
		p.baseX = rand() * w
		p.y = rand() * h
	end
	p.x = p.baseX
	p.vx = randRange(prof.vxMin, prof.vxMax)
	p.vy = randRange(prof.vyMin, prof.vyMax)
	p.maxLife = randRange(prof.lifeMin, prof.lifeMax)
	p.life = prewarm and (rand() * p.maxLife) or 0
	p.size = randRange(prof.sizeMin, prof.sizeMax)
	p.maxAlpha = randRange(prof.alphaMin, prof.alphaMax)
	p.phase = rand() * TWO_PI
	p.swayAmp = prof.swayAmp * (0.6 + rand() * 0.8)
	p.swayFreq = prof.swayFreq * (0.75 + rand() * 0.5)
	p.rot = rand() * TWO_PI
	p.vrot = randRange(prof.rotMin, prof.rotMax)
	p.cell = rand() < 0.65 and prof.cellA or prof.cellB
	p.burst = false
	local r, g, b = pickColor(prof, randInt(1, 3), layer.cb)
	p.r, p.g, p.b = r, g, b
	p.active = true
	local tex = p.tex
	if tex then
		if not p.texBound then
			safeCall(tex, "SetTexture", SPRITE_SHEET)
			safeCall(tex, "SetBlendMode", "ADD")
			p.texBound = true
		end
		applyCell(tex, p.cell)
		tex:SetSize(p.size, p.size)
		if p.hasRot then tex:SetRotation(p.rot) end
		tex:SetVertexColor(r, g, b, 0)
		tex:ClearAllPoints()
		tex:SetPoint("CENTER", layer.frame, "BOTTOMLEFT", p.x, p.y)
		tex:Show()
	end
end

local function layerTargetCount(layer)
	if isStill() or isInCombat() then return 0 end
	local level = layer.intensityOverride or LP.GetIntensity()
	local n = INTENSITY_COUNTS[level] or 0
	if layer.maxCount and n > layer.maxCount then n = layer.maxCount end
	if n > layer.poolSize then n = layer.poolSize end
	return n
end

local function hideLayerParticles(layer)
	local pool = layer.pool
	for i = 1, layer.poolSize do
		local p = pool[i]
		if p.active then hideParticle(p) end
	end
	layer.activeCount = 0
end

local function updateDriverState()
	if not driver then return end
	local want = false
	if not isInCombat() and not isStill() then
		for i = 1, layerCount do
			local layer = layers[i]
			if layer.visible and (layerTargetCount(layer) > 0 or layer.burstCount > 0) then
				want = true
				break
			end
		end
	end
	if want == driverShown then return end
	driverShown = want
	if want then driver:Show() else driver:Hide() end
end

local function stepLayer(layer, dt)
	local f = layer.frame
	local w = safeCall(f, "GetWidth")
	local h = safeCall(f, "GetHeight")
	if type(w) == "number" and w > 0 then layer.w = w end
	if type(h) == "number" and h > 0 then layer.h = h end
	local lw = layer.w > 0 and layer.w or 320
	local lh = layer.h > 0 and layer.h or 420

	local target = layerTargetCount(layer)
	local pool = layer.pool
	local poolSize = layer.poolSize
	local activeCount = 0
	local burstCount = 0

	for i = 1, poolSize do
		local p = pool[i]
		if p.active then
			p.life = p.life + dt
			if p.life >= p.maxLife then
				if p.burst or activeCount >= target then
					hideParticle(p)
				else
					spawnAmbient(layer, p, false)
					activeCount = activeCount + 1
				end
			else
				local t = p.life / p.maxLife
				local a = p.maxAlpha
				if p.burst then
					-- Bursts flare bright immediately and ease out with gravity.
					p.vy = p.vy - 180 * dt
					p.x = p.x + p.vx * dt
					p.y = p.y + p.vy * dt
					a = a * (1 - t) * (1 - t)
					burstCount = burstCount + 1
				else
					p.baseX = p.baseX + p.vx * dt
					p.y = p.y + p.vy * dt
					if p.baseX < -20 then p.baseX = lw + 18 elseif p.baseX > lw + 20 then p.baseX = -18 end
					p.x = p.baseX + sin(p.phase + p.life * p.swayFreq) * p.swayAmp
					if t < 0.16 then
						a = a * (t / 0.16)
					elseif t > 0.78 then
						a = a * ((1 - t) / 0.22)
					end
					a = a * (0.84 + 0.16 * sin(p.phase + p.life * 4.2))
					if p.y < -36 or p.y > lh + 36 then
						if activeCount >= target then
							hideParticle(p)
						else
							spawnAmbient(layer, p, false) -- counted once, below
							a = 0 -- (a new one: it comes up from nothing, not with the strength of the one that left)
						end
					end
				end
				if p.active then
					p.rot = p.rot + p.vrot * dt
					local tex = p.tex
					if tex then
						tex:SetPoint("CENTER", f, "BOTTOMLEFT", p.x, p.y)
						tex:SetVertexColor(p.r, p.g, p.b, a)
						if p.hasRot then tex:SetRotation(p.rot) end
					end
					if not p.burst then activeCount = activeCount + 1 end
				end
			end
		end
	end

	-- Fill up to target ambient count from inactive pool slots.
	if activeCount < target then
		for i = 1, poolSize do
			if activeCount >= target then break end
			local p = pool[i]
			if not p.active then
				spawnAmbient(layer, p, true)
				activeCount = activeCount + 1
			end
		end
	end

	layer.activeCount = activeCount
	layer.burstCount = burstCount
end

local function onUpdate(_, elapsed)
	if isInCombat() or isStill() then
		for i = 1, layerCount do
			hideLayerParticles(layers[i])
			layers[i].burstCount = 0
		end
		driverShown = false
		if driver then driver:Hide() end
		return
	end
	local dt = type(elapsed) == "number" and elapsed or 0.016
	if dt < 0 then dt = 0 elseif dt > MAX_DT then dt = MAX_DT end
	for i = 1, layerCount do
		local layer = layers[i]
		if layer.visible and (layerTargetCount(layer) > 0 or layer.burstCount > 0) then
			stepLayer(layer, dt)
		elseif layer.activeCount > 0 or layer.burstCount > 0 then
			hideLayerParticles(layer)
			layer.burstCount = 0
		end
	end
	updateDriverState()
end

local function ensureDriver()
	if driver then return driver end
	local ok, f = pcall(CreateFrame, "Frame", nil, UIParent)
	if not ok or not f then return nil end
	driver = f
	driver:Hide()
	driverShown = false
	driver:SetScript("OnUpdate", onUpdate)
	return driver
end

local function refreshLayer(layer)
	if not layer then return end
	local vis = safeCall(layer.parent, "IsVisible")
	layer.visible = (vis == true)
	local target = layerTargetCount(layer)
	layer.cb = isColorblind()
	if not layer.visible or isStill() or (target == 0 and layer.burstCount == 0) then -- (still: a burst on its way goes as well)
		hideLayerParticles(layer)
		layer.burstCount = 0
	else
		local count = 0
		for i = 1, layer.poolSize do
			local p = layer.pool[i]
			if p.active and not p.burst then
				if count < target then
					count = count + 1
				else
					hideParticle(p)
				end
			end
		end
		for i = 1, layer.poolSize do
			if count >= target then break end
			local p = layer.pool[i]
			if not p.active then
				spawnAmbient(layer, p, true)
				count = count + 1
			end
		end
		layer.activeCount = count
	end
	ensureDriver()
	updateDriverState()
end

function LP.SetIntensity(level)
	level = normalizeIntensity(level)
	local db = W.db
	if type(db) == "table" then db.particleIntensity = level end
	LP.Refresh()
	if W.Fire then W.Fire("SETTINGS", "particleIntensity") end
	return level
end

function LP.SetSkin(handle, skinId)
	if handle then
		local key = LP.ResolveProfile(skinId or getActiveSkinId())
		handle.profileLocked = (skinId ~= nil)
		handle.profileKey = key
		handle.profile = PROFILES[key] or PROFILES.arcane
		handle.cb = isColorblind()
		hideLayerParticles(handle)
		handle.burstCount = 0
		refreshLayer(handle)
		return key
	end
	local key = LP.ResolveProfile(skinId or getActiveSkinId())
	if layerCount == 0 then return key end
	local prof = PROFILES[key] or PROFILES.arcane
	local cb = isColorblind()
	for i = 1, layerCount do
		local layer = layers[i]
		if not layer.profileLocked then
			layer.profileKey = key
			layer.profile = prof
			layer.cb = cb
			hideLayerParticles(layer)
			layer.burstCount = 0
		end
		refreshLayer(layer)
	end
	return key
end

function LP.Burst(handle, kind, count, x, y)
	if not handle or isStill() or isInCombat() then return 0 end
	local vis = safeCall(handle.parent, "IsVisible")
	if vis ~= true then return 0 end
	local cells = BURST_CELLS[kind] or BURST_CELLS.spark
	local n = floor(tonumber(count) or 8)
	if n < 1 then return 0 end
	if n > handle.poolSize then n = handle.poolSize end
	local cx = tonumber(x) or ((handle.w > 0 and handle.w or 320) * 0.5)
	local cy = tonumber(y) or ((handle.h > 0 and handle.h or 420) * 0.5)
	local prof = handle.profile or PROFILES.arcane
	local cb = isColorblind()
	local spawned = 0
	local cellN = #cells
	-- Free slots first; a full pool of ambient particles (High fills it) gives up some for the burst.
	for pass = 1, 2 do
	for i = 1, handle.poolSize do
		if spawned >= n then break end
		local p = handle.pool[i]
		if (pass == 1 and not p.active) or (pass == 2 and p.active and not p.burst) then
			if p.active and handle.activeCount > 0 then handle.activeCount = handle.activeCount - 1 end -- an ambient one gave its slot up
			local ang = rand() * TWO_PI
			local spd = 48 + rand() * 96
			p.x, p.y = cx, cy
			p.baseX = cx
			p.vx = cos(ang) * spd
			p.vy = sin(ang) * spd + 55
			p.life = 0
			p.maxLife = min(1.5, 0.55 + rand() * 0.45)
			p.size = 10 + rand() * 10
			p.maxAlpha = 0.9
			p.rot = rand() * TWO_PI
			p.vrot = randRange(-4.5, 4.5)
			p.cell = cells[(spawned % cellN) + 1]
			p.burst = true
			p.active = true
			local r, g, b = pickColor(prof, (spawned % 3) + 1, cb)
			p.r, p.g, p.b = r, g, b
			local tex = p.tex
			if tex then
				if not p.texBound then
					safeCall(tex, "SetTexture", SPRITE_SHEET)
					safeCall(tex, "SetBlendMode", "ADD")
					p.texBound = true
				end
				applyCell(tex, p.cell)
				tex:SetSize(p.size, p.size)
				if p.hasRot then tex:SetRotation(p.rot) end
				tex:SetVertexColor(r, g, b, p.maxAlpha)
				tex:ClearAllPoints()
				tex:SetPoint("CENTER", handle.frame, "BOTTOMLEFT", p.x, p.y)
				tex:Show()
			end
			spawned = spawned + 1
		end
	end
	end
	if spawned > 0 then
		handle.burstCount = handle.burstCount + spawned
		handle.visible = true
		ensureDriver()
		updateDriverState()
	end
	return spawned
end

function LP.Attach(parent, opts)
	if not parent then return nil end
	opts = type(opts) == "table" and opts or {}
	local ok, f = pcall(CreateFrame, "Frame", nil, parent)
	if not ok or not f then return nil end
	f:SetAllPoints(parent)
	safeCall(f, "EnableMouse", false)
	if opts.clip ~= false then safeCall(f, "SetClipsChildren", true) end

	local poolSize = floor(tonumber(opts.maxCount) or POOL_CAP)
	if poolSize < 1 then poolSize = 1 elseif poolSize > POOL_CAP then poolSize = POOL_CAP end

	-- Readability Hard Rule: particles live in BACKGROUND behind solid opaque cards/text. The layer sits one
	-- frame level BELOW its host, so the host's own panel and every text on it are drawn over the particles
	-- (a sibling at the host's level would be drawn after it, over its texts).
	local bg = type(parent) == "table" and parent.bg
	if type(bg) == "table" and bg.glass then
		bg.glass = nil
		if bg.colour ~= nil and type(bg.SetColor) == "function" then bg:SetColor(bg.colour, bg.alpha) end
	end
	local drawLayer = "BACKGROUND"
	local sub = opts.sublevel or 1
	if type(parent.GetFrameLevel) == "function" then
		safeCall(f, "SetFrameLevel", max(0, (parent:GetFrameLevel() or 1) - 1))
	end
	local pool = {}
	for i = 1, poolSize do
		local tex = safeCall(f, "CreateTexture", nil, drawLayer, nil, sub)
		if tex then
			tex:Hide()
		end
		pool[i] = {
			tex = tex,
			texBound = false,
			hasRot = tex ~= nil and type(tex.SetRotation) == "function",
			active = false,
			burst = false,
			x = 0, y = 0, baseX = 0, vx = 0, vy = 0,
			life = 0, maxLife = 1,
			size = 12, maxAlpha = 0.5,
			phase = 0, swayAmp = 0, swayFreq = 1,
			rot = 0, vrot = 0, cell = 1,
			r = 1, g = 1, b = 1,
		}
	end

	local key = LP.ResolveProfile(opts.skin or getActiveSkinId())
	local handle = {
		parent = parent,
		frame = f,
		pool = pool,
		poolSize = poolSize,
		activeCount = 0,
		burstCount = 0,
		visible = safeCall(parent, "IsVisible") == true,
		profileKey = key,
		profile = PROFILES[key] or PROFILES.arcane,
		profileLocked = (opts.skin ~= nil),
		cb = isColorblind(),
		intensityOverride = opts.intensity and normalizeIntensity(opts.intensity) or nil,
		maxCount = opts.maxCount and poolSize or nil,
		w = tonumber(safeCall(parent, "GetWidth")) or 320,
		h = tonumber(safeCall(parent, "GetHeight")) or 420,
	}

	layerCount = layerCount + 1
	layers[layerCount] = handle

	local function onParentShow()
		if handle.detached then return end
		handle.visible = true
		refreshLayer(handle)
	end
	local function onParentHide()
		if handle.detached then return end
		handle.visible = false
		hideLayerParticles(handle)
		handle.burstCount = 0
		updateDriverState()
	end
	if type(parent.HookScript) == "function" then
		pcall(parent.HookScript, parent, "OnShow", onParentShow)
		pcall(parent.HookScript, parent, "OnHide", onParentHide)
	end

	refreshLayer(handle)
	return handle
end

function LP.Detach(handle)
	if not handle then return false end
	local idx = nil
	for i = 1, layerCount do
		if layers[i] == handle then idx = i; break end
	end
	if not idx then return false end
	handle.detached = true
	hideLayerParticles(handle)
	handle.burstCount = 0
	handle.visible = false
	if handle.frame then safeCall(handle.frame, "Hide") end
	layers[idx] = layers[layerCount]
	layers[layerCount] = nil
	layerCount = layerCount - 1
	updateDriverState()
	return true
end

function LP.Refresh()
	if layerCount == 0 then return end
	local key = LP.ResolveProfile(getActiveSkinId())
	local prof = PROFILES[key] or PROFILES.arcane
	local cb = isColorblind()
	for i = 1, layerCount do
		local layer = layers[i]
		if not layer.profileLocked then
			if layer.profileKey ~= key or layer.cb ~= cb then
				layer.profileKey = key
				layer.profile = prof
				layer.cb = cb
				hideLayerParticles(layer)
				layer.burstCount = 0
			end
		end
		refreshLayer(layer)
	end
	updateDriverState()
end

function LP.StopAll()
	if layerCount == 0 and not driverShown then return end
	for i = 1, layerCount do
		hideLayerParticles(layers[i])
		layers[i].burstCount = 0
	end
	driverShown = false
	if driver then driver:Hide() end
end

function LP.Stats()
	local active, pooled = 0, 0
	for i = 1, layerCount do
		active = active + layers[i].activeCount + layers[i].burstCount
		pooled = pooled + layers[i].poolSize
	end
	return {
		layers = layerCount,
		active = active,
		pooled = pooled,
		driverRunning = driverShown == true,
		intensity = LP.GetIntensity(),
		combat = isInCombat(),
		reduceMotion = isReducedMotion(),
	}
end

if type(W.Listen) == "function" then
	W.Listen("SETTINGS", function(key)
		if key == "reduceMotion" or key == "fx" or key == "particleIntensity" or key == "colorblind" or key == "theme" or key == nil then
			LP.Refresh()
		end
	end)
	W.Listen("THEME", function(skinId)
		LP.SetSkin(nil, skinId)
	end)
end

if type(W.On) == "function" then
	W.On("PLAYER_REGEN_DISABLED", function()
		inCombat = true
		LP.StopAll()
	end)
	W.On("PLAYER_REGEN_ENABLED", function()
		inCombat = false
		LP.Refresh()
	end)
end

Mod.PROFILES = PROFILES
Mod.CELL_UV = CELL_UV
