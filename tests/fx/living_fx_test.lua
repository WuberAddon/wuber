-- Tests for Living Themes FX: FX.Living.Particles and FX.Living.Motion.
-- Covers: all 9 skin profiles, intensity levels (off/low/medium/high), colourblind remap,
-- hidden frame = idle (OnUpdate stopped), Reduce Motion = still, combat = paused + resumed,
-- pooled burst caps, zero per-frame GC allocation, nil-safety for /reload, and no Scale animation.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local ALL_SKINS = {
	{ id = "arcane_plasma",   profile = "arcane" },
	{ id = "fel_fire",        profile = "fel" },
	{ id = "liquid_gold",     profile = "gold" },
	{ id = "molten",          profile = "molten" },
	{ id = "frost",           profile = "frost" },
	{ id = "shadow",          profile = "shadow" },
	{ id = "daylight_deluxe", profile = "daylight" },
	{ id = "midnight_neon",   profile = "neon" },
	{ id = "colorblind_safe", profile = "shapes" },
}

local function loadFXWorld(opts)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	local W = r.W
	local env = r.env
	T.settle(w)
	W.db = W.db or {}
	if opts then
		for k, v in pairs(opts) do W.db[k] = v end
	end
	local LP = W.LivingParticles or (W.FX and W.FX.Particles)
	local M = W.FX and W.FX.Motion
	return W, w, env, r, LP, M
end

local function countVisibleOnUpdates(env)
	local n = 0
	for _, f in ipairs(env._frames or {}) do
		if f._scripts and f._scripts.OnUpdate and f:IsVisible() then
			n = n + 1
		end
	end
	return n
end

local function tickDrivers(w, frames, dt)
	w:advance(frames * dt)
end

test("LivingFX.Particles: exports, resolves all 9 skins, handles intensity and nil-safety", function()
	local W, w, env, _, LP = loadFXWorld()
	ok(type(LP) == "table", "W.LivingParticles loaded")
	eq(W.FX and W.FX.Particles, LP, "aliased at W.FX.Particles")

	for _, s in ipairs(ALL_SKINS) do
		eq(LP.ResolveProfile(s.id), s.profile, s.id .. " resolves to " .. s.profile)
	end
	eq(LP.ResolveProfile("arcane_plasma_cb"), "arcane", "strips _cb suffix")
	eq(LP.ResolveProfile("unknown-xyz"), "arcane", "unknown falls back to arcane")

	-- Nil-safe /reload calls
	eq(LP.Attach(nil), nil, "Attach(nil) returns nil")
	eq(LP.Detach(nil), false, "Detach(nil) returns false")
	eq(LP.Burst(nil, "coin", 8, 10, 10), 0, "Burst(nil) returns 0")

	-- Intensity stored in W.db and validated
	eq(LP.SetIntensity("off"), "off", "off accepted")
	eq(W.db.particleIntensity, "off", "saved in W.db")
	eq(LP.SetIntensity("low"), "low", "low accepted")
	eq(LP.SetIntensity("medium"), "medium", "medium accepted")
	eq(LP.SetIntensity("high"), "high", "high accepted")
	eq(LP.SetIntensity("bogus"), "medium", "invalid intensity falls back to medium")

	eq(LP.COUNTS.off, 0, "off count = 0")
	eq(LP.COUNTS.low, 14, "low count = 14")
	eq(LP.COUNTS.medium, 32, "medium count = 32")
	eq(LP.COUNTS.high, 64, "high count = 64")

	-- Colourblind toggle remaps cleanly
	local host = env.CreateFrame("Frame", nil, env.UIParent)
	host:SetSize(300, 400)
	host:Show()
	LP.SetIntensity("low")
	local h = LP.Attach(host, { skin = "fel_fire" })
	ok(h ~= nil, "layer attached")
	W.db.colorblind = true
	LP.Refresh()
	eq(h.cb, true, "layer picked up colorblind flag")
	LP.Detach(h)
	T.clean(w)
end)

test("LivingFX.Particles: hidden frame, Off, Reduce Motion, and combat all stop OnUpdate", function()
	local W, w, env, r, LP = loadFXWorld({ particleIntensity = "medium", reduceMotion = false })
	local host = env.CreateFrame("Frame", nil, env.UIParent)
	host:SetSize(320, 420)
	host:Show()

	local h = LP.Attach(host, { skin = "arcane_plasma" })
	ok(h ~= nil, "layer attached")
	local st = LP.Stats()
	eq(st.driverRunning, true, "running when visible + medium + not reduced + not combat")
	eq(st.active, 32, "medium spawns 32 particles")

	-- Off stops driver and clears active particles
	LP.SetIntensity("off")
	st = LP.Stats()
	eq(st.driverRunning, false, "off stops driver")
	eq(st.active, 0, "off clears active particles")

	-- Back to low
	LP.SetIntensity("low")
	st = LP.Stats()
	eq(st.driverRunning, true, "low restarts driver")
	eq(st.active, 14, "low spawns 14 particles")

	-- Hide parent -> idle immediately
	host:Hide()
	st = LP.Stats()
	eq(st.driverRunning, false, "hidden parent stops driver")
	eq(st.active, 0, "hidden parent clears particles")

	-- Show parent -> resumes
	host:Show()
	st = LP.Stats()
	eq(st.driverRunning, true, "showing parent resumes driver")

	-- Reduce Motion -> still immediately, Burst refused
	W.db.reduceMotion = true
	LP.Refresh()
	st = LP.Stats()
	eq(st.driverRunning, false, "Reduce Motion stops driver")
	eq(st.active, 0, "Reduce Motion clears particles")
	eq(LP.Burst(h, "coin", 8, 100, 100), 0, "Burst returns 0 under Reduce Motion")

	-- Clear Reduce Motion -> resumes
	W.db.reduceMotion = false
	LP.Refresh()
	eq(LP.Stats().driverRunning, true, "clearing Reduce Motion resumes driver")

	-- Combat via PLAYER_REGEN_DISABLED -> stops, Burst refused
	r:fire("PLAYER_REGEN_DISABLED")
	st = LP.Stats()
	eq(st.driverRunning, false, "combat stops driver")
	eq(st.active, 0, "combat clears particles")
	eq(LP.Burst(h, "coin", 8, 100, 100), 0, "Burst returns 0 in combat")

	-- Out of combat -> resumes
	r:fire("PLAYER_REGEN_ENABLED")
	eq(LP.Stats().driverRunning, true, "leaving combat resumes driver")

	-- InCombatLockdown() directly returning true also blocks
	local oldICL = env.InCombatLockdown
	env.InCombatLockdown = function() return true end
	LP.Refresh()
	eq(LP.Stats().driverRunning, false, "InCombatLockdown() stops driver")
	eq(LP.Burst(h, "spark", 6, 100, 100), 0, "Burst refused during InCombatLockdown()")
	env.InCombatLockdown = oldICL
	LP.Refresh()
	eq(LP.Stats().driverRunning, true, "resumes after InCombatLockdown clears")

	LP.Detach(h)
	eq(LP.Stats().driverRunning, false, "detach stops driver when no layers remain")
	T.clean(w)
end)

test("LivingFX.Particles: pooled Burst spawns up to pool cap and expires cleanly", function()
	local W, w, env, _, LP = loadFXWorld({ particleIntensity = "low", reduceMotion = false }) -- (a global Off is fully still: tests/fx/living_still_test.lua)
	local host = env.CreateFrame("Frame", nil, env.UIParent)
	host:SetSize(320, 420)
	host:Show()
	local h = LP.Attach(host, { skin = "liquid_gold", maxCount = 12, intensity = "off" }) -- no ambient fills the pool
	ok(h ~= nil, "attached")
	local n = LP.Burst(h, "coin", 50, 160, 200)
	eq(n, 12, "burst capped at layer poolSize (12)")
	eq(LP.Stats().driverRunning, true, "driver started for burst")
	-- Advance 2.4s (> maxLife 1.0s)
	tickDrivers(w, 120, 0.02)
	eq(LP.Stats().active, 0, "all burst particles expired")
	eq(LP.Stats().driverRunning, false, "driver stopped after burst expired")
	LP.Detach(h)
	T.clean(w)
end)

test("LivingFX.Particles: zero per-frame GC leak (600 vs 6000 frames)", function()
	local W, w, env, _, LP = loadFXWorld({ particleIntensity = "high", reduceMotion = false })
	local host = env.CreateFrame("Frame", nil, env.UIParent)
	host:SetSize(320, 420)
	host:Show()
	local h = LP.Attach(host, { skin = "molten" })
	ok(h ~= nil, "attached")
	-- Measure ONLY the addon's particle driver OnUpdate (not whole-world network timers)
	-- Find visible frames with OnUpdate scripts created after attach
	local drivers = {}
	local function findDrivers(parent)
		if not parent then return end
		if type(parent.GetChildren) == "function" then
			for _, ch in ipairs({ parent:GetChildren() }) do
				if ch._scripts and ch._scripts.OnUpdate and ch:IsVisible() then
					drivers[#drivers + 1] = ch
				end
				findDrivers(ch)
			end
		end
	end
	findDrivers(env.UIParent)
	-- Warm up
	for _ = 1, 60 do
		for _, f in ipairs(drivers) do f._scripts.OnUpdate(f, 0.016) end
	end
	collectgarbage("collect")
	local kb0 = collectgarbage("count")
	for _ = 1, 600 do
		for _, f in ipairs(drivers) do f._scripts.OnUpdate(f, 0.016) end
	end
	collectgarbage("collect")
	local kb600 = collectgarbage("count") - kb0
	for _ = 1, 5400 do
		for _, f in ipairs(drivers) do f._scripts.OnUpdate(f, 0.016) end
	end
	collectgarbage("collect")
	local kb6000 = collectgarbage("count") - kb0
	local drift = kb6000 - kb600
	ok(drift < 4.0, ("Particles 5400-frame live GC drift too high: %.2f KB (kb600=%.2f, kb6000=%.2f)"):format(drift, kb600, kb6000))
	LP.Detach(h)
	T.clean(w)
end)

test("LivingFX.Motion: all 8 effects, hidden/combat/ReduceMotion stops, burst pool cap, no Scale anim", function()
	local W, w, env, r, _, M = loadFXWorld({ reduceMotion = false, fx = "on" })
	ok(type(M) == "table", "W.FX.Motion loaded")

	-- Nil-safety
	eq(M.AttachLiquid(nil), nil, "AttachLiquid(nil)")
	eq(M.AttachCTA(nil), nil, "AttachCTA(nil)")
	eq(M.AttachPortalSwirl(nil), nil, "AttachPortalSwirl(nil)")
	eq(M.SpringIn(nil), nil, "SpringIn(nil)")
	eq(M.CountUp(nil, 0, 10), nil, "CountUp(nil)")
	local nb = M.Burst(nil, 0, 0)
	ok(nb == nil or type(nb) == "number", "Burst(nil) is safe")
	eq(M.AttachShimmer(nil), nil, "AttachShimmer(nil)")
	eq(M.Flash(nil), nil, "Flash(nil)")

	local host = env.CreateFrame("Frame", nil, env.UIParent)
	host:SetSize(320, 420)
	host:Show()
	local btn = env.CreateFrame("Button", nil, host)
	btn:SetSize(160, 44)
	btn:Show()
	local fs = host:CreateFontString(nil, "OVERLAY")
	fs:SetFont(W.Theme and W.Theme.FONT or "Fonts\\FRIZQT__.TTF", 12, "")
	fs:SetText("0")

	local liq = M.AttachLiquid(btn)
	local cta = M.AttachCTA(btn)
	local swirl = M.AttachPortalSwirl(host)
	local shimmer = M.AttachShimmer(host)
	ok(liq and cta and swirl and shimmer, "persistent effects attached")
	if liq.ShowHover then liq:ShowHover() end
	if cta.Start then cta:Start() end
	if swirl.Start then swirl:Start() end
	if shimmer.Start then shimmer:Start() end
	M.SpringIn(host, { fromY = -20 })
	M.CountUp(fs, 0, 100, { duration = 0.5 })
	M.Flash(btn, { count = 2 })
	local spawned = M.Burst(host, 160, 200, { count = 64 })
	ok(spawned <= 32, "Burst capped at 32-slot pool (got " .. tostring(spawned) .. ")")

	local st = M.Stats()
	ok(st.active > 0, "effects active")
	eq(st.driverShown, true, "shared driver shown while active")

	-- Combat stops all
	r:fire("PLAYER_REGEN_DISABLED")
	st = M.Stats()
	eq(st.active, 0, "combat stops all motion effects")
	eq(st.driverShown, false, "combat hides shared driver")
	local cb = M.Burst(host, 160, 200, { count = 8 })
	ok(cb == 0 or cb == nil, "Burst suppressed in combat")

	-- Resume out of combat
	r:fire("PLAYER_REGEN_ENABLED")
	-- Reduce Motion stops all and snaps CountUp
	W.db.reduceMotion = true
	M.Refresh()
	st = M.Stats()
	eq(st.active, 0, "Reduce Motion stops all motion effects")
	eq(st.driverShown, false, "Reduce Motion hides shared driver")
	local rb = M.Burst(host, 160, 200, { count = 8 })
	ok(rb == 0 or rb == nil, "Burst suppressed under Reduce Motion")

	-- CountUp snaps immediately under Reduce Motion
	M.CountUp(fs, 0, 250, { duration = 0.8 })
	eq(fs:GetText(), "250", "CountUp snapped to target under Reduce Motion")

	-- Source audit: no CreateAnimation("Scale") in Motion.lua or Particles.lua
	local mSrc = T.readFile(T.dir .. "/../Wuber/FX/Living/Motion.lua") or ""
	local pSrc = T.readFile(T.dir .. "/../Wuber/FX/Living/Particles.lua") or ""
	eq(mSrc:find('CreateAnimation%s*%(%s*"Scale"'), nil, "Motion.lua has zero Scale animations")
	eq(pSrc:find('CreateAnimation%s*%(%s*"Scale"'), nil, "Particles.lua has zero Scale animations")

	-- Zero per-frame GC leak under active persistent effects (driver OnUpdate only)
	W.db.reduceMotion = false
	M.Refresh()
	local mdrivers = {}
	local function findMDrivers(parent)
		if not parent then return end
		if type(parent.GetChildren) == "function" then
			for _, ch in ipairs({ parent:GetChildren() }) do
				if ch._scripts and ch._scripts.OnUpdate and ch:IsVisible() then
					mdrivers[#mdrivers + 1] = ch
				end
				findMDrivers(ch)
			end
		end
	end
	findMDrivers(env.UIParent)
	for _ = 1, 60 do
		for _, f in ipairs(mdrivers) do f._scripts.OnUpdate(f, 0.016) end
	end
	collectgarbage("collect")
	local kb0 = collectgarbage("count")
	for _ = 1, 600 do
		for _, f in ipairs(mdrivers) do f._scripts.OnUpdate(f, 0.016) end
	end
	collectgarbage("collect")
	local kb600 = collectgarbage("count") - kb0
	for _ = 1, 2400 do
		for _, f in ipairs(mdrivers) do f._scripts.OnUpdate(f, 0.016) end
	end
	collectgarbage("collect")
	local kb3000 = collectgarbage("count") - kb0
	local drift = kb3000 - kb600
	ok(drift < 4.0, ("Motion 2400-frame live GC drift too high: %.2f KB (kb600=%.2f, kb3000=%.2f)"):format(drift, kb600, kb3000))

	M.StopAll()
	eq(M.Stats().driverShown, false, "StopAll hides shared driver")
	T.clean(w)
end)

test("LivingFX.Readability: liquid strip <= 4px, Big Moments <= 1.5s, particles BACKGROUND layer", function()
	local mSrc = T.readFile(T.dir .. "/../Wuber/FX/Living/Motion.lua") or ""
	local pSrc = T.readFile(T.dir .. "/../Wuber/FX/Living/Particles.lua") or ""
	local strip = tonumber(mSrc:match("MAX_LIQUID_STRIP%s*=%s*(%d+)"))
	ok(strip ~= nil and strip <= 4, "MAX_LIQUID_STRIP <= 4 px (got " .. tostring(strip) .. ")")
	local moment = tonumber(mSrc:match("MAX_MOMENT_SEC%s*=%s*([%d%.]+)"))
	ok(moment ~= nil and moment <= 1.5, "MAX_MOMENT_SEC <= 1.5 s (got " .. tostring(moment) .. ")")
	ok(pSrc:find('drawLayer%s*=%s*"BACKGROUND"') ~= nil, "Particles locked to BACKGROUND layer")
end)

test("LivingFX.Motion: 8 materials, animated borders, tab underline, RollCounter, Big Moments", function()
	local W, w, env, r, _, M = loadFXWorld({ reduceMotion = false, fx = "on" })
	ok(type(M) == "table", "W.FX.Motion loaded")

	-- Nil-safety on new APIs
	eq(M.AttachMaterial(nil), nil, "AttachMaterial(nil)")
	eq(M.AttachBorder(nil), nil, "AttachBorder(nil)")
	eq(M.AttachTabUnderline(nil), nil, "AttachTabUnderline(nil)")
	eq(M.RollCounter(nil, 0), nil, "RollCounter(nil)")
	eq(M.ReadyFlash(nil), nil, "ReadyFlash(nil)")
	eq(M.DriverAccept(nil), nil, "DriverAccept(nil)")
	local pbNil = M.PaidBurst(nil, 0, 0)
	ok(pbNil == 0 or type(pbNil) == "number", "PaidBurst(nil) safe")

	local host = env.CreateFrame("Frame", nil, env.UIParent)
	host:SetSize(360, 460)
	host:Show()

	-- All 8 material skins attach and switch cleanly
	local mat = M.AttachMaterial(host, { skin = "arcane_plasma" })
	ok(mat ~= nil, "material attached")
	local skins8 = {
		"arcane_plasma", "fel_fire", "liquid_gold", "molten",
		"frost", "shadow", "midnight_neon", "daylight_deluxe",
	}
	for _, sid in ipairs(skins8) do
		mat:SetSkin(sid)
		mat:Start()
		ok(mat.mode ~= nil, sid .. " has material mode")
	end
	mat:SetSkin("liquid_gold")
	mat:Nudge(12, -4)
	ok(M.Stats().driverShown, "material activates shared driver")

	-- Animated borders
	local brd = M.AttachBorder(host, { mode = "running_light" })
	ok(brd ~= nil, "border attached")
	brd:Start()
	brd:SetMode("flicker")
	brd:SetMode("breathe")
	brd:SetMode("running_light")

	-- Sliding tab underline
	local tabBar = env.CreateFrame("Frame", nil, host)
	tabBar:SetSize(300, 28)
	tabBar:Show()
	local ul = M.AttachTabUnderline(tabBar, { height = 3 })
	ok(ul ~= nil, "tab underline attached")
	ul:SelectIndex(1, 3, true)
	ul:SelectIndex(2, 3, false)
	ul:SelectRect(100, 80, false)

	-- Rolling counter
	local fs = host:CreateFontString(nil, "OVERLAY")
	fs:SetFont(W.Theme and W.Theme.FONT or "Fonts\\FRIZQT__.TTF", 12, "")
	local rc = M.RollCounter(fs, 10, { fmt = "%d", duration = 0.4 })
	ok(rc ~= nil, "RollCounter created")
	eq(rc:GetValue(), 10, "initial counter value 10")
	rc:SetValue(100, 0.4)
	eq(rc:GetValue(), 100, "target counter value 100")

	-- Big moments
	local coins = M.PaidBurst(host, 180, -200, { count = 20 })
	ok(coins > 0 and coins <= 32, "PaidBurst spawns coins within pool cap")
	local rf = M.ReadyFlash(host)
	ok(rf ~= nil, "ReadyFlash started")
	local card = env.CreateFrame("Frame", nil, host)
	card:SetSize(280, 64)
	card:Show()
	local da = M.DriverAccept(card, { fromY = -20 })
	ok(da ~= nil, "DriverAccept started")

	-- Advance a few frames to confirm zero errors across all active effects
	tickDrivers(w, 30, 0.02)

	-- Reduce Motion stops all & snaps RollCounter
	W.db.reduceMotion = true
	M.Refresh()
	eq(M.Stats().driverShown, false, "Reduce Motion hides driver with new effects")
	eq(M.PaidBurst(host, 100, -100, { count = 12 }), 0, "PaidBurst blocked in Reduce Motion")
	rc:SetValue(250, 0.5)
	eq(fs:GetText(), "250", "RollCounter snaps immediately under Reduce Motion")

	-- Combat stops all & blocks protected calls / moments
	W.db.reduceMotion = false
	M.Refresh()
	r:fire("PLAYER_REGEN_DISABLED")
	eq(M.Stats().active, 0, "combat clears all new motion effects")
	eq(M.PaidBurst(host, 100, -100, { count = 12 }), 0, "PaidBurst blocked in combat")
	eq(M.ReadyFlash(host), nil, "ReadyFlash blocked in combat")
	r:fire("PLAYER_REGEN_ENABLED")

	M.StopAll()
	eq(M.Stats().driverShown, false, "StopAll hides driver")
	T.clean(w)
end)

local function collectBoundSkinTextures(frame, out)
	out = out or {}
	if not frame then return out end
	if type(frame.GetRegions) == "function" then
		for _, reg in ipairs({ frame:GetRegions() }) do
			if type(reg.GetTexture) == "function" then
				local p = reg:GetTexture()
				if type(p) == "string" and (p:find("mat_") or p:find("frame_") or p:find("fx_")) then
					out[p] = true
				end
			end
		end
	end
	if type(frame.GetChildren) == "function" then
		for _, ch in ipairs({ frame:GetChildren() }) do
			collectBoundSkinTextures(ch, out)
		end
	end
	return out
end

test("LivingFX.LazyLoad: zero skin textures bound at login; activating one skin binds only that skin", function()
	local W, w, env, _, LP, M = loadFXWorld({ reduceMotion = false, fx = "on", particleIntensity = "off" })
	local host = env.CreateFrame("Frame", nil, env.UIParent)
	host:SetSize(360, 460)
	host:Show()

	-- Default theme is active (not a living skin): attaching material, frame, flipbook binds ZERO skin TGAs
	local mat = M.AttachMaterial(host)
	local frm = M.AttachFrame(host)
	local flp = M.AttachFlipbook(host)
	ok(mat ~= nil and frm ~= nil and flp ~= nil, "material, 9-slice frame, and flipbook attached")
	eq(mat.boundTex, nil, "no material TGA bound on default theme")
	eq(frm.boundTex, nil, "no 9-slice frame TGA bound on default theme")
	eq(flp.boundTex, nil, "no flipbook TGA bound on default theme")

	local boundAtLogin = collectBoundSkinTextures(host)
	local countAtLogin = 0
	for _ in pairs(boundAtLogin) do countAtLogin = countAtLogin + 1 end
	eq(countAtLogin, 0, "zero skin textures bound when default Wuber theme is active")

	-- Particle layer with intensity off also binds zero textures until active
	local pl = LP.Attach(host, { maxCount = 8 })
	ok(pl ~= nil, "particle layer attached")
	eq(pl.pool[1].texBound, false, "particle texture lazily deferred while intensity is off")

	-- Now activate frost skin: ONLY frost textures should be bound
	W.Theme.Skins.Set("frost")
	M.Refresh()
	ok(type(mat.boundTex) == "string" and mat.boundTex:find("mat_frost_ice"), "frost bound mat_frost_ice")
	ok(type(frm.boundTex) == "string" and frm.boundTex:find("frame_frost"), "frost bound frame_frost")
	ok(type(flp.boundTex) == "string" and flp.boundTex:find("fx_frost_sheet"), "frost bound fx_frost_sheet")

	local boundAfterFrost = collectBoundSkinTextures(host)
	for path in pairs(boundAfterFrost) do
		ok(path:find("frost") ~= nil, "unexpected non-frost skin texture bound: " .. tostring(path))
	end

	LP.Detach(pl)
	M.StopAll()
	T.clean(w)
end)

test("LivingFX.Frame9Slice: 8 outer pieces only (no center over text), 64px corner UVs, live skin switch", function()
	local W, w, env, _, _, M = loadFXWorld({ reduceMotion = false, fx = "on" })
	eq(M.AttachFrame(nil), nil, "AttachFrame(nil) is nil-safe")

	local host = env.CreateFrame("Frame", nil, env.UIParent)
	host:SetSize(360, 460)
	host:Show()

	local frm = M.AttachFrame(host, { skin = "fel_fire" })
	ok(frm ~= nil, "AttachFrame returned handle")
	eq(frm.center, nil, "9-slice frame has NO center piece over text")
	local pieces = { "tl", "tr", "bl", "br", "top", "bottom", "left", "right" }
	for _, k in ipairs(pieces) do
		local p = frm.pieces and frm.pieces[k]
		ok(p ~= nil, "9-slice has piece: " .. k)
		if type(p.GetDrawLayer) == "function" then
			local layer = p:GetDrawLayer()
			ok(layer ~= "OVERLAY" and layer ~= "HIGHLIGHT", "9-slice piece " .. k .. " not in OVERLAY/HIGHLIGHT")
		end
	end
	ok(type(frm.boundTex) == "string" and frm.boundTex:find("frame_fel_fire"), "bound frame_fel_fire")

	frm:SetSkin("colorblind_safe")
	ok(type(frm.boundTex) == "string" and frm.boundTex:find("frame_colorblind_safe"), "switched to frame_colorblind_safe")

	M.StopAll()
	T.clean(w)
end)

test("LivingFX.Flipbook: 4x4 SetTexCoord stepping on shared driver, zero OnUpdate when hidden/combat/ReduceMotion/Off", function()
	local W, w, env, r, _, M = loadFXWorld({ reduceMotion = false, fx = "on", particleIntensity = "medium" })
	eq(M.AttachFlipbook(nil), nil, "AttachFlipbook(nil) is nil-safe")

	local host = env.CreateFrame("Frame", nil, env.UIParent)
	host:SetSize(360, 460)
	host:Show()

	local flp = M.AttachFlipbook(host, { skin = "arcane_plasma", fps = 12 })
	ok(flp ~= nil, "AttachFlipbook returned handle")
	ok(type(flp.boundTex) == "string" and flp.boundTex:find("fx_arcane_plasma_sheet"), "bound fx_arcane_plasma_sheet")
	eq(M.Stats().driverShown, true, "flipbook activates shared driver")

	local f0 = flp.lastFrame
	tickDrivers(w, 15, 0.02) -- 0.30s at 12fps -> ~3 frames
	ok(flp.lastFrame ~= f0 and flp.lastFrame > 0, "flipbook stepped SetTexCoord frames (from " .. tostring(f0) .. " to " .. tostring(flp.lastFrame) .. ")")

	-- Hidden stops OnUpdate completely
	host:Hide()
	eq(flp.active, false, "hiding host deactivates flipbook")
	eq(M.Stats().driverShown, false, "hiding host stops shared OnUpdate driver")

	-- Show resumes
	host:Show()
	eq(M.Stats().driverShown, true, "showing host resumes flipbook")

	-- Intensity Off stops flipbook
	W.db.particleIntensity = "off"
	M.Refresh()
	eq(flp.active, false, "particleIntensity=off stops flipbook")
	eq(M.Stats().driverShown, false, "particleIntensity=off hides shared driver")

	W.db.particleIntensity = "medium"
	M.Refresh()
	eq(M.Stats().driverShown, true, "particleIntensity=medium resumes flipbook")

	-- Reduce Motion stops flipbook
	W.db.reduceMotion = true
	M.Refresh()
	eq(M.Stats().driverShown, false, "Reduce Motion stops flipbook")

	W.db.reduceMotion = false
	M.Refresh()
	eq(M.Stats().driverShown, true, "clearing Reduce Motion resumes flipbook")

	-- Combat stops flipbook
	r:fire("PLAYER_REGEN_DISABLED")
	eq(M.Stats().driverShown, false, "combat stops flipbook")
	r:fire("PLAYER_REGEN_ENABLED")
	eq(M.Stats().driverShown, true, "leaving combat resumes flipbook")

	M.StopAll()
	eq(M.Stats().driverShown, false, "StopAll hides driver")
	T.clean(w)
end)

test("LivingFX.BigMoments: coin_burst, ready_flash, driver_accept sheets wired, duration < 1.5s, BACKGROUND only", function()
	local W, w, env, _, _, M = loadFXWorld({ reduceMotion = false, fx = "on", particleIntensity = "medium" })
	local host = env.CreateFrame("Frame", nil, env.UIParent)
	host:SetSize(360, 460)
	host:Show()

	-- PaidBurst wires coin_burst_sheet with < 1.5s duration
	local coins = M.PaidBurst(host, 0, 0, { count = 12, duration = 5.0 })
	ok(coins > 0, "PaidBurst spawned coins")
	ok(host.wuberPaidFlip ~= nil, "PaidBurst created coin_burst_sheet flipbook")
	ok(host.wuberPaidFlip.duration < 1.5, "PaidBurst flipbook duration < 1.5s (got " .. tostring(host.wuberPaidFlip.duration) .. ")")
	ok(type(host.wuberPaidFlip.boundTex) == "string" and host.wuberPaidFlip.boundTex:find("coin_burst_sheet"), "PaidBurst bound coin_burst_sheet")
	if type(host.wuberPaidFlip.tex.GetDrawLayer) == "function" then
		eq(host.wuberPaidFlip.tex:GetDrawLayer(), "BACKGROUND", "PaidBurst flipbook on BACKGROUND layer")
	end

	-- ReadyFlash wires ready_flash_sheet with < 1.5s duration
	local rf = M.ReadyFlash(host, { duration = 5.0 })
	ok(rf ~= nil, "ReadyFlash started")
	ok(rf.duration < 1.5, "ReadyFlash duration clamped < 1.5s (got " .. tostring(rf.duration) .. ")")
	ok(type(rf.boundTex) == "string" and rf.boundTex:find("ready_flash_sheet"), "ReadyFlash bound ready_flash_sheet")
	if type(rf.tex.GetDrawLayer) == "function" then
		eq(rf.tex:GetDrawLayer(), "BACKGROUND", "ReadyFlash flipbook on BACKGROUND layer")
	end

	-- DriverAccept wires driver_accept_sheet with < 1.5s duration
	local card = env.CreateFrame("Frame", nil, host)
	card:SetSize(280, 64)
	card:Show()
	local da = M.DriverAccept(card, { duration = 5.0, flipDuration = 5.0 })
	ok(da ~= nil, "DriverAccept started")
	ok(card.wuberAcceptFlip ~= nil, "DriverAccept created driver_accept_sheet flipbook")
	ok(card.wuberAcceptFlip.duration < 1.5, "DriverAccept flipbook duration < 1.5s (got " .. tostring(card.wuberAcceptFlip.duration) .. ")")
	ok(type(card.wuberAcceptFlip.boundTex) == "string" and card.wuberAcceptFlip.boundTex:find("driver_accept_sheet"), "DriverAccept bound driver_accept_sheet")
	if type(card.wuberAcceptFlip.tex.GetDrawLayer) == "function" then
		eq(card.wuberAcceptFlip.tex:GetDrawLayer(), "BACKGROUND", "DriverAccept flipbook on BACKGROUND layer")
	end

	-- Advance past 1.5s -> all one-shot Big Moments finish cleanly
	tickDrivers(w, 85, 0.02)
	eq(host.wuberPaidFlip.active, false, "PaidBurst flipbook finished < 1.5s")
	eq(rf.active, false, "ReadyFlash flipbook finished < 1.5s")
	eq(card.wuberAcceptFlip.active, false, "DriverAccept flipbook finished < 1.5s")

	M.StopAll()
	T.clean(w)
end)
