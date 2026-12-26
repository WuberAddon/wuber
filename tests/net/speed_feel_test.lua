-- How fast a rider sees the drivers when nobody has the channel: a short form of tools/speed-feel.lua (which plays the whole
-- speed bar; tests/lib/real_load.lua has the scene and the figures). A busy evening of 130 players, paid rides, one more
-- driver opening at minute 6, 11 minutes played of which 7 counted, two seeds pooled.
--   R: the release evening, only our characters updated (needs the release tags: a shallow checkout prints SKIP)
--   F: everyone updated
-- Two modes. Guard (always): no figure gets worse than what 2.6.5 did when this file was written, beyond what the seeds
-- themselves differ by. Bar (SPEED_BAR_ON, or WUBER_SPEED_BAR=1): the figures 2.6.5 has to meet; off until the code does.
-- WUBER_LIST_SEED=n plays seeds n and n+1 (a sweep before a push: the hosted runners draw other numbers).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local H = T.H
local SPEED_BAR_ON = false
local barOn = SPEED_BAR_ON or os.getenv("WUBER_SPEED_BAR") == "1"
local SEED = tonumber(os.getenv("WUBER_LIST_SEED")) or 1

-- the guard: the worst a figure may be (r.higher rows: the least). { row of RL.SPEED_ROWS, limit }
-- Each is the worst of seeds 1 to 12, with the random numbers of Windows and of the hosted Linux runners, and a margin for
-- what one more seed could do. Figures that swing from nothing to "never" between seeds (R: a new driver, all drivers) have
-- no guard; the bar has them. Tighten a limit when the code gets faster.
-- Reset 13 Dec, when a driver's row stopped being pushed on every change ("nothing unasked"), measured on the odd seeds 1 to
-- 11 (each with the next), both kinds of random numbers, against the code just before it:
--   worse, the known price of no push until a rider asks drivers in turn: F S5 (about 82% -> 66%, worst 61%) and R S2f
--   (about 58% -> 52%, worst 39%);  better, and tightened: R S4l (25% -> 20%, worst 23%) and R S4u (67 -> 46, worst 62).
-- 13 Dec, one answer per table question: F S5 and R S2f back to their limits from before 2.6.5 (0.76, 0.42), T2 to 30 s.
-- 25 Dec (2.9.20): F S6m 2.8 -> 3.2. Seeds 1, 3, 5, 7: 2.9.19 asks 2.7 2.9 2.7 2.7 a minute, 2.9.20 asks 2.8 3.0 3.0 2.8: the one short
-- visit to WuberNet and the channel question that goes before the waiting whispers. What a driver sends (S6d) stayed the same.
local GUARD = {
	R = { { "S1m", 3 }, { "S1p", 25 }, { "S2m", 75 }, { "S2f", 0.42 }, { "S4p", 30 }, { "S4l", 0.28 }, { "S4u", 100 },
		{ "S5", 0.62 }, { "S6d", 62 }, { "S6x", 14 }, { "S6q", 13 }, { "S6m", 6.2 }, { "O1f 2.6.3", 15 }, { "O1f 2.5.3", 15 } },
	F = { { "S1m", 6 }, { "S1p", 14 }, { "S2m", 24 }, { "S2p", 105 }, { "S2f", 0.73 }, { "S3o", 180 }, { "S4p", 8 },
		{ "S4l", 0.07 }, { "S4u", 4 }, { "S5", 0.76 }, { "S6d", 47 }, { "S6x", 2 }, { "S6q", 14 }, { "S6m", 3.2 } },
}
local PRINT = { "S1m", "S1p", "S2m", "S2p", "S2f", "S3o", "S4p", "S4l", "S4u", "S5", "S6d", "S6x", "S6q", "S6m", "O1f 2.6.3", "O1a 2.6.3", "O1f 2.5.3" }

local function play(realm)
	local Swarm = dofile(T.dir .. "/lib/swarm.lua")(H)
	local RL = dofile(T.dir .. "/lib/real_load.lua")(H, Swarm)
	local repo = T.dir .. "/.."
	local dirs = {}
	if realm == "R" then
		for _, ver in ipairs(RL.SPEED_VERSIONS) do
			local dir, why = RL.release(repo, "v" .. ver)
			if not dir then
				print("SKIP speed feel " .. realm .. ": " .. tostring(why))
				return nil
			end
			dirs[ver] = dir
		end
	end
	local pool = {}
	local t0 = os.clock()
	for seed = SEED, SEED + 1 do
		local o = RL.speedRealm(realm, false)
		o.seed, o.minutes, o.warm = seed, 11, 4
		o.clients, o.gonePool, o.openAt, o.closeAt, o.burst = 130, 90, 6 * 60, nil, 0
		o.testDir, o.oldDirs = H.ADDONS.Wuber, dirs
		local M = RL.run(o)
		eq(M.errors, 0, "no Lua error (" .. tostring(M.firstErrors[1]) .. ")")
		eq(M.violations, 0, "no rule of the fake game broken")
		RL.speedMerge(pool, M.speed)
		H.release()
		collectgarbage("collect")
	end
	pool.burst = { secs = {}, unanswered = 0, never = 0 }
	pool.answer.secs = pool.answer.secs or {}
	local by, seen = {}, {}
	for _, r in ipairs(RL.SPEED_ROWS) do by[r.id] = r end
	for _, id in ipairs(PRINT) do
		local v = by[id].get(pool)
		if v then seen[#seen + 1] = id .. "=" .. RL.speedText(by[id], v):gsub(" s$", "s") end
	end
	print(string.format("speed feel %s (seeds %d,%d, %.0f s cpu): %s", realm, SEED, SEED + 1, os.clock() - t0, table.concat(seen, "  ")))
	return RL, pool, by
end

-- The in-game check of 12 December (RL.stepsScene): right after a ride the driver answered that rider nothing for 10
-- minutes and the rider's list ran empty. Without the release tags the older clients play with this code (the rider and the
-- driver are the same either way). The guard holds what 2.6.5 did when this was written; the bar is 10 s and 30 s.
local GUARD_T = { T1 = 10, T2 = 30 }
test("speed feel T: just after a ride with her and with no channel, no worse than the guard" .. (barOn and ", and the bar is met" or ""), function()
	local Swarm = dofile(T.dir .. "/lib/swarm.lua")(H)
	local RL = dofile(T.dir .. "/lib/real_load.lua")(H, Swarm)
	local dirs = {}
	for _, ver in ipairs({ "2.6.3", "2.6.1", "2.5.3" }) do dirs[ver] = RL.release(T.dir .. "/..", "v" .. ver) end
	local pool = {}
	for seed = SEED, SEED + 1 do
		local M = RL.stepsScene({ seed = seed, testDir = H.ADDONS.Wuber, oldDirs = dirs })
		eq(M.errors, 0, "no Lua error (" .. tostring(M.firstErrors[1]) .. ")")
		eq(M.violations, 0, "no rule of the fake game broken")
		RL.speedMerge(pool, M.speed)
		H.release()
		collectgarbage("collect")
	end
	eq(pool.steps.booked, 2, "both rides were booked the real way")
	local seen, short = {}, {}
	for _, r in ipairs(RL.STEPS_ROWS) do
		local v = r.get(pool)
		if GUARD_T[r.id] then ok(v <= GUARD_T[r.id], r.what .. ": " .. RL.speedText(r, v) .. ", guard " .. RL.speedText(r, GUARD_T[r.id])) end
		seen[#seen + 1] = r.id .. "=" .. RL.speedText(r, v)
		if RL.speedMeets(r, v) == false then short[#short + 1] = r.id .. " " .. RL.speedText(r, v) end
	end
	print(string.format("speed feel T (seeds %d,%d): %s", SEED, SEED + 1, table.concat(seen, "  ")))
	if barOn then ok(#short == 0, "the speed bar: " .. table.concat(short, ", ")) end
end)

for _, realm in ipairs({ "R", "F" }) do
	test("speed feel " .. realm .. ": with no channel for anybody, no figure is worse than the guard" .. (barOn and ", and the bar is met" or ""), function()
		local RL, pool, by = play(realm)
		if not RL then return end
		local bad = {}
		for _, g in ipairs(GUARD[realm]) do
			local r, limit = by[g[1]], g[2]
			local v = r.get(pool)
			local fine = v ~= nil and (r.higher and v >= limit or (not r.higher and v <= limit))
			if not fine then bad[#bad + 1] = r.what .. ": " .. RL.speedText(r, v) .. ", guard " .. RL.speedText(r, limit) end
		end
		eq(table.concat(bad, "; "), "", "no figure worse than the guard")
		if barOn then
			local short = {}
			for _, r in ipairs(RL.SPEED_ROWS) do
				local v = r.get(pool)
				-- (the burst of 20 riders is not in this short scene)
				if not r.id:find("^S4b") and RL.speedMeets(r, v) == false then short[#short + 1] = r.id .. " " .. RL.speedText(r, v) end
			end
			ok(#short == 0, "the speed bar: " .. table.concat(short, ", "))
		end
	end)
end
