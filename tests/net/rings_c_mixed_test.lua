-- Rings: a 2.6.4 client and a newer client still find each other with Leylines on.
-- 2.6.4 is commit eef37d4 (no tag yet): its Wuber/ folder is extracted outside the repo with git archive and half of a small
-- swarm loads from it (the swarm's o.oldDir / o.oldShare). The run must show, in both directions, a rider holding an open
-- driver of the other version, a rider whose ring home is a driver of the other version, and no Lua error.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local H = T.H

local BASE = "eef37d4"

local function sh(cmd)
	local f = io.popen(cmd .. " 2>&1")
	if not f then return nil end
	local out = f:read("*a")
	local good = f:close()
	return out, good
end

test("rings: 2.6.4 and newer clients discover each other with Leylines on", function()
	local repo = (T.dir .. "/.."):gsub("\\", "/")
	local tmp = os.tmpname()
	os.remove(tmp)
	local dir = tmp .. "_wuber264"
	local _, okGit = sh("git --version")
	if not okGit then print("SKIP rings_c_mixed: git is not available") return end
	sh('mkdir "' .. dir .. '"')
	local out, good = sh('git -C "' .. repo .. '" archive ' .. BASE .. ' Wuber | tar -x -C "' .. dir .. '"')
	if not good then
		print("SKIP rings_c_mixed: cannot extract " .. BASE .. " (" .. tostring(out):sub(1, 120) .. ")")
		return
	end
	-- 2.6.4 as released: version 2.6.4 (the commit still says 2.6.3), the rings build switched on as shipped
	local base = dir .. "/Wuber/Core/Base.lua"
	local bf = io.open(base, "rb")
	local src = bf and bf:read("*a")
	if bf then bf:close() end
	if not src or src == "" then
		-- (io.popen's close says nothing in Lua 5.1: a clone without that commit, as a shallow CI checkout, extracts nothing)
		print("SKIP rings_c_mixed: " .. BASE .. " is not in this clone (shallow checkout?)")
		return
	end
	local patched, n = (src or ""):gsub('W%.VERSION = "2%.6%.3"', 'W.VERSION = "2.6.4"')
	if n ~= 1 then error("rings_c_mixed: W.VERSION line not found in " .. BASE) end
	bf = io.open(base, "wb") bf:write(patched) bf:close()
	local Swarm = dofile(T.dir .. "/lib/swarm.lua")(H)
	local t0 = os.clock()
	local seen = { ["new>old"] = 0, ["old>new"] = 0 }
	local home = { ["new>old"] = 0, ["old>new"] = 0 }
	local function look(scn)
		local byKey = {}
		for _, d in ipairs(scn.open) do if d.alive then byKey[d.swarmKey] = d end end
		for r in pairs(scn.lookers) do
			if r.alive then
				local rk = r.swarmOld and "old" or "new"
				for key, d in pairs(byKey) do
					if d ~= r and r.W.drivers[key] then
						local k = rk .. ">" .. (d.swarmOld and "old" or "new")
						if seen[k] then seen[k] = seen[k] + 1 end
					end
				end
				local RR = r.W.Mod and r.W.Mod("Net.RingRider")
				local h = RR and type(RR.home) == "function" and RR.home()
				local d = h and byKey[h]
				if d then
					local k = rk .. ">" .. (d.swarmOld and "old" or "new")
					if home[k] then home[k] = home[k] + 1 end
				end
			end
		end
	end
	local o = { players = 60, minutes = 14, warm = 10, seed = 3, driverShare = 0.15, rings = "lists", oldShare = 0.5, oldAsBuilt = true, keepVersionFloor = true,
		-- the code under test is a newer version than 2.6.4 (the floor stays as built, 2.6.4)
		rewrite = function(_, file, text) return (file:find("Core/Base.lua", 1, true) and text:gsub('W%.VERSION = "[%d%.]+"', 'W.VERSION = "2.6.5"')) or text end, oldDir = dir .. "/Wuber",
		actors = { { every = 3, start = 300, fn = look } } }
	local M, scn = Swarm.simulate(o)
	Swarm.assertClean(scn.w)
	local nOld = 0
	for _, c in ipairs(scn.clients) do if c.swarmOld then nOld = nOld + 1 end end
	print(string.format("rings_c_mixed: %d old / %d clients, seen new>old %d old>new %d, home new>old %d old>new %d, %.1f s cpu",
		nOld, #scn.clients, seen["new>old"], seen["old>new"], home["new>old"], home["old>new"], os.clock() - t0))
	ok(nOld > 5 and nOld < #scn.clients - 5, "a real mix of old and new clients: " .. nOld)
	ok(seen["new>old"] > 0, "a new rider held an open old driver")
	ok(seen["old>new"] > 0, "an old rider held an open new driver")
	ok(home["new>old"] > 0, "a new rider got an old driver as home")
	ok(home["old>new"] > 0, "an old rider got a new driver as home")
	sh('rm -rf "' .. dir .. '" || rmdir /s /q "' .. dir:gsub("/", "\\") .. '"')
end)
