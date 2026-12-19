-- 2.9.0 GLOW UP over heads, its cost (brief section 8 "tests/speed"): with nothing lit the glow block reads no plate, makes no
-- frame and no garbage on the 2 s sweep and on a beacon (budgets unchanged); one sweep with eight glows up allocates nothing
-- (no closure, string or table per sweep: the garbage count before and after a sweep is equal).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR = T.TESTCHAR

local function light(client, name, bars)
	local W = client.W
	local key = W.Key(name)
	local d = W.drivers[key] or { name = name, short = name, key = key, state = "open", price = 5000, dest = "Undercity", service = name }
	d.at, d.seen, d.ver = W.Now(), W.Now(), W.GLOW.VER
	if not bars or bars == 0 then d.glow, d.glowTier = nil, nil
	else d.glow = bars >= 10 and "X" or tostring(bars) d.glowTier = W.GlowTier(d.glow) end
	W.drivers[key] = d
	W.Plates.GLOW.dirty = true
	return key
end

local function setup(n)
	local w = T.newWorld()
	local obs = T.rider(w, TESTCHAR)
	T.settle(w)
	local names = {}
	for i = 1, n do
		names[i] = "Costbot" .. string.char(96 + i)
		w:addBot(names[i])
		obs:showPlate(names[i], { force = true })
	end
	return w, obs, names
end

-- the garbage made by fn (KB), with the collector stopped around it. warm: fn runs once first with the collector
-- already stopped, so a string both runs make (the fake game's own unit-token parsing makes some: Client:unit) is
-- counted once and the second run shows only what is NEW each time: a table, a closure or a string made per sweep.
local function garbage(fn, warm)
	collectgarbage("collect")
	collectgarbage("stop")
	if warm then fn() end
	local before = collectgarbage("count")
	fn()
	local after = collectgarbage("count")
	collectgarbage("restart")
	return after - before
end

test("glow up speed: nothing lit: the sweep, after a beacon too, reads no plate, makes no frame and no garbage", function()
	local w, obs, names = setup(6)
	local W, P = obs.W, obs.W.Plates
	for i = 1, #names do light(obs, names[i], 0) end -- heard drivers, none lit
	local NP = obs.env.C_NamePlate
	local get, reads = NP.GetNamePlateForUnit, 0
	NP.GetNamePlateForUnit = function(...) reads = reads + 1 return get(...) end
	local exists, asked = obs.env.UnitExists, 0
	obs.env.UnitExists = function(...) asked = asked + 1 return exists(...) end
	local frames = #obs.frames
	P.GlowSweep() -- (the first one works out "nobody lit" once)
	reads, asked = 0, 0
	local kb = garbage(function()
		for _ = 1, 20 do
			W.Plates.GLOW.dirty = true -- (what a beacon does to the glow block: DRIVERS sets it, the sweep looks again)
			P.GlowSweep()
		end
	end)
	eq(reads, 0, "no plate read")
	eq(asked, 0, "no unit asked")
	-- (under WUBER_SURFACE=1 tests/surface-guard.lua wraps every API call and allocates itself, as longrun_mem_driver_test says)
	if os.getenv("WUBER_SURFACE") ~= "1" then eq(kb, 0, "no garbage over 20 sweeps") end
	eq(P.GlowCount(), 0, "no holder")
	eq(#obs.frames, frames, "no frame made")
	NP.GetNamePlateForUnit, obs.env.UnitExists = get, exists
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("glow up speed: one sweep with eight glows up allocates nothing", function()
	local w, obs, names = setup(8)
	local W, P, GL = obs.W, obs.W.Plates, obs.W.Plates.GLOW
	for i = 1, 8 do light(obs, names[i], ({ 1, 3, 6, 10, 2, 5, 9, 10 })[i]) end
	P.GlowSweep()
	eq(P.GlowCount(), 8, "eight glows up")
	P.GlowSweep() -- (warm: every part built, every holder placed)
	local kb = garbage(function() P.GlowSweep() end, true)
	if os.getenv("WUBER_SURFACE") ~= "1" then eq(kb, 0, "no garbage in one sweep with eight glows (" .. kb .. " KB)") end
	local frames = #obs.frames
	for _ = 1, 5 do P.GlowSweep() end
	eq(#obs.frames, frames, "no frame made by later sweeps")
	ok(GL.count == 8, "still eight")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("glow up speed: the shared driver's steps with three moving heads make no frame; a step with nothing active puts it to sleep", function()
	local w, obs, names = setup(8)
	local W, P, GL = obs.W, obs.W.Plates, obs.W.Plates.GLOW
	for i = 1, 8 do light(obs, names[i], ({ 1, 3, 6, 10, 2, 5, 9, 10 })[i]) end
	P.GlowSweep()
	local moving = 0
	for _, h in pairs(GL.byUnit) do if h.moving then moving = moving + 1 end end
	eq(moving, W.GLOW.MAX_MOVING, "three move")
	for _, h in pairs(GL.byUnit) do eq(#h.stars, W.GLOW.STARS, "five stars on every head") end
	local t0 = obs.env.GetTime()
	GL.step(t0) -- (warm: every sheet frame and orbit place is set once)
	local frames = #obs.frames
	for i = 1, 60 do GL.step(t0 + i * 0.07) end
	eq(#obs.frames, frames, "sixty steps make no frame")
	P.GlowReleaseAll()
	eq(GL.step(t0 + 10), false, "nothing active: the step says so")
	eq(GL.driver:GetScript("OnUpdate"), nil, "and the driver sleeps")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)
