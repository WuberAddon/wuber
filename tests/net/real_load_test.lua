-- Keeps the real-load scene (tests/lib/real_load.lua; tools/real-load.lua is its command line) calibrated.
-- The scene puts one founder's driver among about 300 clients of older releases, as a real evening did (11 December 2026),
-- and gives the same figures a recording of that evening gave. What these pin:
--   1. the scene itself is whole: every real figure has its simulated one, the version mix adds up, a small scene on this
--      checkout's code alone runs clean and the driver answers her askers;
--   2. with the driver on 2.6.4, the release the recording was made with, and the others on the releases seen that evening,
--      the figures a busy driver's outbox turns on (whispers heard a minute and their kinds, who sent them and how often,
--      what left, what was dropped) and what her two closed characters heard and sent come out within a fifth of the real
--      ones. A change to the fake game, the swarm library or the scene that moves them fails here, before anybody reads a
--      prediction off a scene that no longer matches real life. Every client in it runs released code, so the figures move
--      only when the scene or the fake game does: an addon change cannot shift them.
--      Not pinned: the "No player named" figures (the scene gives the driver and the closed characters fewer than real life
--      did, and the looking character's depend on how long the scene runs) and the figures the recording does not hold.
-- Test 2 needs the release tags (v2.6.4, v2.6.3, v2.6.1, v2.5.3) in the clone: a shallow checkout without them prints SKIP.
-- WUBER_LIST_SEED=n runs the file with another seed (a sweep before a push: the hosted runners draw other numbers).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local H = T.H
local SEED = tonumber(os.getenv("WUBER_LIST_SEED")) or 1

local function libs()
	local Swarm = dofile(T.dir .. "/lib/swarm.lua")(H)
	return dofile(T.dir .. "/lib/real_load.lua")(H, Swarm), Swarm
end

test("real load: every real figure has a simulated one, and a small scene on this code alone runs clean", function()
	local RL = libs()
	local share = 0
	for _, e in ipairs(RL.KNOBS.mix) do share = share + e[2] end
	ok(math.abs(share - 1) < 1e-9, "the version mix adds up to 1 (" .. share .. ")")
	-- everybody on this checkout's code (no release folder needed), a tenth of the realm, 5 minutes
	local here = H.ADDONS.Wuber
	local M = RL.run({ seed = SEED, minutes = 5, warm = 2, clients = 30, gonePool = 30, churnEvery = 60,
		oldDirs = { ["2.6.3"] = here, ["2.6.1"] = here, ["2.5.3"] = here } })
	eq(M.errors, 0, "no Lua error (" .. tostring(M.firstErrors[1]) .. ")")
	eq(M.violations, 0, "no rule of the fake game broken")
	local rows = RL.compare(M)
	eq(#rows, #RL.REAL, "one row a real figure")
	local missing = {}
	for _, r in ipairs(rows) do
		if r.sim == nil and r.id ~= "senders" then missing[#missing + 1] = r.id end -- (senders: a 12.4-minute count, not in a short scene)
	end
	eq(table.concat(missing, " "), "", "every figure is measured")
	ok(M.driver.inQ.mean > 0, "the driver hears questions (" .. M.driver.inQ.mean .. " a minute)")
	ok(M.answer.n > 0, "and answers them (" .. M.answer.n .. " answers)")
	eq(M.openDrivers, 1 + #RL.KNOBS.drivers, "the open drivers")
	local text = RL.markdown(rows)
	ok(text:find("| Figure | Real |", 1, true) and select(2, text:gsub("\n", "\n")) == #rows + 1, "the table has a line a figure")
end)

-- These must match the recording. 23 minutes, 13 of them counted: the shortest scene that holds the recorded 12.4-minute
-- count of different senders and two rounds of the 5-minute askers. Seeds 1 to 6 all pass, with the random numbers of
-- Windows and of the hosted Linux runners alike.
local PINNED = { "in", "inQ", "inK", "inF", "senders", "qGap", "kNames", "kAged", "chanYes", "sentOpen", "dropOpen", "sentLogin", "dropLogin",
	"cIn", "cInQ", "cInK", "cSent", "drivers" }

test("real load: the driver on 2.6.4 among that evening's clients gives the recorded figures within a fifth (seed " .. SEED .. ")", function()
	local RL = libs()
	local repo = T.dir .. "/.."
	local dirs = {}
	for _, ver in ipairs({ "2.6.4", "2.6.3", "2.6.1", "2.5.3" }) do
		local dir, why = RL.release(repo, "v" .. ver)
		if not dir then
			print("SKIP real load calibration: " .. tostring(why))
			return
		end
		dirs[ver] = dir
	end
	local t0 = os.clock()
	local M = RL.run({ seed = SEED, minutes = 23, warm = 10, testDir = dirs["2.6.4"],
		oldDirs = { ["2.6.3"] = dirs["2.6.3"], ["2.6.1"] = dirs["2.6.1"], ["2.5.3"] = dirs["2.5.3"] } })
	eq(M.errors, 0, "no Lua error (" .. tostring(M.firstErrors[1]) .. ")")
	eq(next(M.folded), nil, "every version of the mix ran its own release")
	local rows, by = RL.compare(M), {}
	for _, r in ipairs(rows) do by[r.id] = r end
	local d = M.driver
	print(string.format("real load 2.6.4: heard %.0f a minute (Q %.0f K %.0f F %.0f) from %s players, left %.1f, dropped %.1f (login %.1f / %.1f), %.0f names a K (%.0f%% aged), Q gap %.0f s, %.1f s cpu",
		d.inAll.median, d.inQ.median, d.inK.median, d.inF.median, tostring(d.senders12), d.sent, d.dropped, M.sentLogin, M.dropLogin, d.kNames, d.kAged * 100, d.qGap, os.clock() - t0))
	for _, id in ipairs(PINNED) do
		local r = by[id]
		ok(r ~= nil and r.ok == true, r and (r.what .. ": simulated " .. RL.num(r.sim, r.share) .. ", real " .. RL.num(r.lo, r.share) .. (r.hi ~= r.lo and (" to " .. RL.num(r.hi, r.share)) or "")) or ("no figure " .. id))
	end
	-- the versions that ran are the mix asked for (the releases really loaded)
	local n = 0
	for _, c in pairs(M.versions) do n = n + c end
	for _, e in ipairs(RL.KNOBS.mix) do
		local got = (M.versions[e[1]] or 0) / n
		ok(math.abs(got - e[2]) < 0.08, "about " .. e[2] * 100 .. " in 100 clients run " .. e[1] .. " (" .. string.format("%.0f", got * 100) .. ")")
	end
end)
