-- Living themes stillness and hidden-state tests: Reduce motion ON and particle Intensity "Off" each mean fully
-- still (no alpha, offset, size, texcoord or rotation changes, no OnUpdate running on a living frame), and a
-- hidden window runs nothing. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local S = H.state

local function livingSource(fn)
	if type(fn) ~= "function" then return false end
	local info = debug.getinfo(fn, "S")
	local src = (info and info.source or ""):gsub("\\", "/")
	return src:find("FX/Living/", 1, true) ~= nil or src:find("Settings/ThemePicker", 1, true) ~= nil
		or src:find("UI/QuickSetup", 1, true) ~= nil
end

-- the living OnUpdate scripts that would run this frame (frame shown with a script from a living file)
local function runningUpdates(c)
	local out = {}
	for _, f in ipairs(c.updaters) do
		local fn = S[f].scripts.OnUpdate
		if fn and livingSource(fn) and f:IsVisible() then out[#out + 1] = f end
	end
	return out
end

-- living timers still waiting (W.After / C_Timer closures made by a living file)
local function livingTimers(w, c)
	local n = 0
	for _, t in ipairs(w.timers) do
		if not t.cancelled and (not t.client or t.client == c) and livingSource(t.fn) then n = n + 1 end
	end
	return n
end

local function underRoots(obj, roots)
	local o, guard = obj, 0
	while o and guard < 60 do
		if roots[o] then return true end
		o = S[o] and S[o].parent
		guard = guard + 1
	end
	return false
end

local function fmt(v) if type(v) == "number" then return ("%.5f"):format(v) end return tostring(v) end

-- every region/frame under the roots (plus any particle-sheet texture): one line of look per object
local function snapshot(c, roots)
	local snap = {}
	for i, obj in ipairs(c.widgets) do
		local s = S[obj]
		local keep = s and underRoots(obj, roots)
		if s and not keep and s.kind == "region" and type(s.texture) == "string" and s.texture:find("particles_sheet", 1, true) then keep = true end
		if keep then
			local parts = { tostring(s.shown), fmt(obj.GetAlpha and obj:GetAlpha()) }
			local np = obj.GetNumPoints and obj:GetNumPoints() or 0
			for p = 1, np do
				local a, rel, b, x, y = obj:GetPoint(p)
				parts[#parts + 1] = tostring(a) .. ">" .. tostring(rel and S[rel] and S[rel].name or (rel and "rel") or "-") .. ">" .. tostring(b) .. ">" .. fmt(x) .. ">" .. fmt(y)
			end
			if obj.GetWidth then parts[#parts + 1] = fmt(obj:GetWidth()) .. "x" .. fmt(obj:GetHeight()) end
			if obj.GetTexCoord then parts[#parts + 1] = table.concat({ fmt((select(1, obj:GetTexCoord()))), fmt((select(2, obj:GetTexCoord()))), fmt((select(3, obj:GetTexCoord()))), fmt((select(4, obj:GetTexCoord()))) }, ",") end
			if obj.GetRotation then parts[#parts + 1] = fmt(obj:GetRotation()) end
			snap[i] = table.concat(parts, "|")
		end
	end
	return snap
end

local function openWorld(opts)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	local W = r.W
	T.settle(w)
	W.db = W.db or {}
	for k, v in pairs(opts or {}) do W.db[k] = v end
	r:slash("/wuber settings")
	T.settle(w)
	if W.UI.OpenSettings then W.UI.OpenSettings("window") end
	T.settle(w)
	return w, r, W
end

local function roots(r, W)
	local rt = {}
	local win = W.UI.state and W.UI.state.win
	if win then rt[win] = true end
	for _, nm in ipairs({ "WuberThemeTestFrame", "WuberQuickSetupFrame" }) do
		if r.env[nm] then rt[r.env[nm]] = true end
	end
	return rt
end

local function diffs(a, b)
	local n, first = 0, nil
	for i, v in pairs(b) do
		if a[i] ~= v then n = n + 1 first = first or (i .. ": " .. tostring(a[i]) .. " -> " .. tostring(v)) end
	end
	return n, first
end

local function sourceOf(fn) return ((debug.getinfo(fn, "S").source or ""):gsub("\\", "/")) end

local function movingSample(label, opts)
	local w, r, W = openWorld(opts)
	local TP, QS = W.UI.ThemePicker, W.UI.QuickSetup
	TP.Sync()
	TP.RunTest()
	QS.Open()
	w:advance(0.5)
	local rt = roots(r, W)
	local first = snapshot(r, rt)
	local count, changed, why = 0, 0, nil
	for _ in pairs(first) do count = count + 1 end
	ok(count > 50, label .. ": the sampler sees the picker, showcase and quick setup (" .. count .. " objects)")
	for step = 1, 10 do
		w:advance(1.0)
		local n, f = diffs(first, snapshot(r, rt))
		if n > 0 then changed = changed + n why = why or f end
	end
	local running = runningUpdates(r)
	local names = {}
	for _, f in ipairs(running) do names[#names + 1] = sourceOf(S[f].scripts.OnUpdate):match("([^/]+)$") or "?" end
	return w, r, W, changed, why, running, names
end

local function stillCase(label, opts)
	local w, r, W, changed, why, running, names = movingSample(label, opts)
	eq(changed, 0, label .. ": nothing moved over 10 s (" .. tostring(why) .. ")")
	eq(#running, 0, label .. ": no living OnUpdate running (" .. table.concat(names, ",") .. ")")
	T.clean(w)
end

test("LivingStill: Reduce motion on = fully still", function()
	stillCase("reduce motion", { reduceMotion = true, particleIntensity = "high" })
end)

test("LivingStill: particle Intensity Off = fully still", function()
	stillCase("intensity off", { reduceMotion = false, particleIntensity = "off" })
end)

test("LivingStill: the other side, Medium moves and runs (the sampler is not blind)", function()
	local w, r, W, changed, why, running, names = movingSample("medium", { reduceMotion = false, particleIntensity = "medium" })
	ok(changed > 100, "medium: the picker and showcase move (" .. changed .. " changes)")
	local seen = {}
	for _, n in ipairs(names) do seen[n] = true end
	ok(seen["ThemePicker.lua"], "medium: the picker's own OnUpdate runs (" .. table.concat(names, ",") .. ")")
	T.clean(w)
end)

test("LivingStill: Intensity Off blocks every burst, Medium allows them", function()
	for _, level in ipairs({ "off", "medium" }) do
		local w, r, W = openWorld({ reduceMotion = false, particleIntensity = level })
		local LP, M = W.FX.Particles, W.FX.Motion
		local host = r.env.CreateFrame("Frame", nil, r.env.UIParent)
		host:SetSize(320, 420)
		host:Show()
		local h = LP.Attach(host, { skin = "liquid_gold", maxCount = 12, intensity = "off" }) -- no ambient fills the pool
		local n = LP.Burst(h, "coin", 12, 160, 200)
		local m = M.Burst(host, 100, -100, { count = 12 })
		if level == "off" then
			eq(n, 0, "off: particle burst spawns nothing")
			eq(m, nil, "off: motion burst spawns nothing")
			eq(LP.Stats().driverRunning, false, "off: particle driver stays stopped")
			eq(M.Stats().driverShown, false, "off: motion driver stays stopped")
		else
			eq(n, 12, "medium: particle burst spawns")
			ok(m ~= nil, "medium: motion burst spawns")
		end
		LP.Detach(h)
		T.clean(w)
	end
end)

---------------------------------------------------------------------------
-- hidden = nothing runs
---------------------------------------------------------------------------

local function hideEverything(w, r, W)
	local f = r.env.WuberThemeTestFrame
	if f then f:Hide() end
	W.UI.QuickSetup.Close()
	if W.UI.CloseSettings then W.UI.CloseSettings(true) end
	W.UI.Toggle(false)
	local win = W.UI.state and W.UI.state.win
	local guard = 0
	while win and win:IsShown() and guard < 40 do w:advance(0.05) guard = guard + 1 end -- the window zooms shut first
	w:advance(0.02) -- then one frame
end

test("LivingHidden: Medium runs while open, and stops within one frame once Settings and the window are hidden", function()
	local w, r, W = openWorld({ reduceMotion = false, particleIntensity = "medium" })
	local TP, QS, LP = W.UI.ThemePicker, W.UI.QuickSetup, W.FX.Particles
	local win = W.UI.state.win
	TP.Sync()
	TP.RunTest()
	QS.Open()
	local layer = LP.Attach(win, { skin = "arcane_plasma" })
	w:advance(1.0)
	local open = {}
	for _, f in ipairs(runningUpdates(r)) do open[#open + 1] = sourceOf(S[f].scripts.OnUpdate):match("([^/]+)$") end
	local seen = {}
	for _, n in ipairs(open) do seen[n] = true end
	ok(seen["ThemePicker.lua"], "open: the picker and showcase run (" .. table.concat(open, ",") .. ")")
	ok(seen["Particles.lua"], "open: the particle driver runs (" .. table.concat(open, ",") .. ")")
	ok(LP.Stats().active > 0, "open: particles are alive")
	hideEverything(w, r, W)
	local left = {}
	for _, f in ipairs(runningUpdates(r)) do left[#left + 1] = sourceOf(S[f].scripts.OnUpdate):match("([^/]+)$") end
	eq(#left, 0, "hidden: no living OnUpdate runs (" .. table.concat(left, ",") .. ")")
	eq(LP.Stats().active, 0, "hidden: no particle is alive")
	eq(LP.Stats().driverRunning, false, "hidden: the particle driver is stopped")
	eq(W.FX.Motion.Stats().driverShown, false, "hidden: the motion driver is stopped")
	-- timers: none from living code are waiting, and none fire over the next seconds
	w:advance(5.0)
	eq(livingTimers(w, r), 0, "hidden: no timer from living code is pending")
	LP.Detach(layer)
	T.clean(w)
end)

test("LivingHidden: reopening Settings starts the picker again (both sides of hidden)", function()
	local w, r, W = openWorld({ reduceMotion = false, particleIntensity = "medium" })
	W.UI.ThemePicker.Sync()
	w:advance(0.5)
	ok(#runningUpdates(r) > 0, "open: the picker runs")
	W.UI.CloseSettings(true)
	W.UI.Toggle(false)
	local win = W.UI.state.win
	local guard = 0
	while win:IsShown() and guard < 40 do w:advance(0.05) guard = guard + 1 end
	w:advance(0.02)
	eq(#runningUpdates(r), 0, "closed: nothing runs")
	W.UI.OpenSettings("window")
	W.UI.ThemePicker.Sync()
	w:advance(0.5)
	ok(#runningUpdates(r) > 0, "reopened: the picker runs again")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- bounded: High, every skin, 60 s and 50 bursts
---------------------------------------------------------------------------

local SKINS = { "arcane_plasma", "fel_fire", "liquid_gold", "molten", "frost", "shadow", "daylight_deluxe", "midnight_neon", "colorblind_safe" }

test("LivingBounded: High with every skin, 60 s and 50 bursts stay inside the pool and the documented caps", function()
	local w, r, W = openWorld({ reduceMotion = false, particleIntensity = "high" })
	local LP, M = W.FX.Particles, W.FX.Motion
	local POOL_CAP, HIGH = 64, LP.COUNTS.high
	eq(HIGH, 64, "High is documented at 64 ambient particles")
	local host = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	host:SetSize(320, 420)
	host:Show()
	local layers = {}
	for i, id in ipairs(SKINS) do layers[i] = LP.Attach(host, { skin = id }) end
	local worst, worstLayer, worstBurst, worstMotion = 0, 0, 0, 0
	local bursts = 0
	local function check()
		local st = LP.Stats()
		if st.active > worst then worst = st.active end
		ok(st.active <= st.pooled, "active (" .. st.active .. ") <= pool size (" .. st.pooled .. ")")
		for i, h in ipairs(layers) do
			local live = 0
			for k = 1, h.poolSize do if h.pool[k].active then live = live + 1 end end
			if live > worstLayer then worstLayer = live end
			if live > POOL_CAP or h.poolSize > POOL_CAP then error("layer " .. i .. " over the pool cap: " .. live) end
			if h.activeCount > HIGH then error("layer " .. i .. " ambient over the High count: " .. h.activeCount) end
			if h.activeCount + h.burstCount > h.poolSize then error("layer " .. i .. " ambient + burst over its pool") end
		end
		local ms = M.Stats()
		if ms.burstUsed > worstMotion then worstMotion = ms.burstUsed end
		if ms.burstUsed > ms.burstPool then error("motion burst over MAX_BURST: " .. ms.burstUsed) end
	end
	for sec = 1, 60 do
		for _ = 1, 20 do w:advance(0.05) end
		if sec % 1 == 0 and bursts < 50 then
			bursts = bursts + 1
			local h = layers[(bursts % #layers) + 1]
			LP.Burst(h, bursts % 2 == 0 and "spark" or "coin", 64, 160, 200)
			if bursts % 2 == 0 then M.Burst(host, 100, -100, { count = 64 }) else M.PaidBurst(host, 100, -100, { count = 64 }) end
		end
		check()
	end
	eq(bursts, 50, "50 bursts fired")
	eq(M.Stats().burstPool, 32, "Motion burst pool is MAX_BURST (32)")
	ok(worstMotion <= 32, "Motion burst use peaked at " .. worstMotion)
	ok(worst > 0, "particles did run (peak " .. worst .. ")")
	for _, h in ipairs(layers) do LP.Detach(h) end
	T.clean(w)
end)

test("LivingBounded: a burst still shows at High when ambient particles fill the pool, and the counts are not doubled", function()
	local w, r, W = openWorld({ reduceMotion = false, particleIntensity = "high" })
	local LP = W.FX.Particles
	local host = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	host:SetSize(320, 420)
	host:Show()
	local h = LP.Attach(host, { skin = "molten" })
	w:advance(3.0)
	local st = LP.Stats()
	ok(st.active <= st.pooled, "ambient alone: " .. st.active .. " alive of " .. st.pooled)
	local n = LP.Burst(h, "spark", 20, 160, 200)
	eq(n, 20, "a burst of 20 gets slots from a full pool")
	for _ = 1, 10 do w:advance(0.05) end
	st = LP.Stats()
	ok(st.active <= st.pooled, "with the burst: " .. st.active .. " alive of " .. st.pooled)
	w:advance(4.0)
	eq(LP.Stats().active <= LP.Stats().pooled, true, "after the burst: still inside the pool")
	LP.Detach(h)
	T.clean(w)
end)
