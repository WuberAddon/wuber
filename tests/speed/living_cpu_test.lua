-- tests/speed/living_cpu_test.lua: what the Living skins cost a player's computer with Settings open on the skin picker.
-- Same scene as the measurement in the pull request: skin arcane_plasma at High particles, the window open on the picker,
-- 60 seconds of 60 fps frames. The cost is counted in Lua VM instructions (the same on any PC, so the budget does not
-- depend on its speed), taken over the frame scripts only. Before the picker moved 20 times a second and stopped
-- re-anchoring single-anchor textures it took 241.7 M for the 60 s.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local S = H.state

local FPS, SECONDS = 60, 60
-- Measured when the budget was set: see the pull request. The budget holds a margin for honest growth, none for the old cost.
local BUDGET_INSTR = 110e6 -- instructions over the 60 s (80.7 M measured: a third more room)
local BUDGET_STILL_INSTR = 12e6 -- Off and Reduce motion: the window with nothing living moving (5.5 M on the untouched main branch)
local BUDGET_LIVING_ONUPDATE = 1 -- living OnUpdate scripts running at once (the picker's driver)

local function livingSource(fn)
	if type(fn) ~= "function" then return false end
	local src = ((debug.getinfo(fn, "S").source or ""):gsub("\\", "/"))
	return src:find("FX/Living/", 1, true) ~= nil or src:find("Settings/ThemePicker", 1, true) ~= nil
		or src:find("UI/QuickSetup", 1, true) ~= nil
end

local function scene(skin)
	local w = T.newWorld({ frameStep = 1 / FPS })
	local r = T.rider(w, T.TESTCHAR)
	local W = r.W
	T.settle(w)
	W.db = W.db or {}
	if skin ~= "classic" then
		W.db.particleIntensity = "high"
		W.db.reduceMotion = false
		W.Theme.Skins.Apply(skin, true)
	end
	r:slash("/wuber settings")
	w:advance(1)
	if W.UI.OpenSettings then W.UI.OpenSettings("window") end
	w:advance(5)
	return w, r, W
end

-- VM instructions the frame scripts take over SECONDS seconds, and how many OnUpdate scripts run per frame
local function measure(w, r)
	local living, total = 0, 0
	for _, f in ipairs(r.updaters) do
		local fn = S[f] and S[f].scripts.OnUpdate
		if fn and f:IsVisible() then
			total = total + 1
			if livingSource(fn) then living = living + 1 end
		end
	end
	collectgarbage()
	local instr, dt = 0, 1 / FPS
	debug.sethook(function() instr = instr + 1000 end, "", 1000)
	for _ = 1, FPS * SECONDS do
		w.time = w.time + dt
		w.lastFrame = w.time
		w:frame(dt)
	end
	debug.sethook()
	return instr, total, living
end

test("LivingCPU: arcane_plasma at High with the picker open stays inside the instruction budget", function()
	local w, r = scene("arcane_plasma")
	local instr, scripts, living = measure(w, r)
	print(("  living cpu: %.1f M instructions in %d s; OnUpdate scripts per frame %d, living %d"):format(instr / 1e6, SECONDS, scripts, living))
	ok(instr <= BUDGET_INSTR, ("60 s of frames took %.1f M instructions, over the %.0f M budget"):format(instr / 1e6, BUDGET_INSTR / 1e6))
	ok(living <= BUDGET_LIVING_ONUPDATE, living .. " living OnUpdate scripts run per frame, budget " .. BUDGET_LIVING_ONUPDATE)
	T.clean(w)
end)

test("LivingCPU: Intensity Off and Reduce motion cost no more than a window with nothing living in it", function()
	local base = BUDGET_STILL_INSTR
	for _, mode in ipairs({ "off", "reduce" }) do
		local w, r, W = scene("arcane_plasma")
		if mode == "off" then W.db.particleIntensity = "off" else W.db.reduceMotion = true end
		W.Fire("SETTINGS", mode == "off" and "particleIntensity" or "reduceMotion")
		W.UI.ThemePicker.Sync()
		w:advance(0.5)
		local instr, _, living = measure(w, r)
		eq(living, 0, mode .. ": no living OnUpdate runs")
		ok(instr <= base, ("%s: %.2f M instructions, budget %.0f M"):format(mode, instr / 1e6, base / 1e6))
		T.clean(w)
	end
end)
