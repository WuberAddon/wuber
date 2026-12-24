-- Rings: a 2.6.4 client and a newer client still find each other with Leylines on.
-- 2.6.4 is commit eef37d4 (no tag yet): its Wuber/ folder is extracted outside the repo with git archive and half of a small
-- swarm loads from it (the swarm's o.oldDir / o.oldShare). The run must show, in both directions, a rider holding an open
-- driver of the other version, a rider whose ring home is a driver of the other version, and no Lua error.
-- Two runs: the newer clients with the lists pinned to M (the frozen 2.6.4 format, and the packed list's off switch), and the
-- newer clients as 2.6.5 ships them, with the packed list (kind Z): then no Z may ever go to a 2.6.4 client.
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

-- 2.6.4 as released, extracted to a folder of its own outside the repository: the folder, or nil (and a SKIP line) when
-- git or the commit is not there.
local function extract(who)
	local repo = (T.dir .. "/.."):gsub("\\", "/")
	local tmp = os.tmpname()
	os.remove(tmp)
	local dir = tmp .. "_wuber264"
	local _, okGit = sh("git --version")
	if not okGit then print("SKIP " .. who .. ": git is not available") return nil end
	sh('mkdir "' .. dir .. '"')
	local out, good = sh('git -C "' .. repo .. '" archive ' .. BASE .. ' Wuber | tar -x -C "' .. dir .. '"')
	if not good then
		print("SKIP " .. who .. ": cannot extract " .. BASE .. " (" .. tostring(out):sub(1, 120) .. ")")
		return nil
	end
	-- 2.6.4 as released: version 2.6.4 (the commit still says 2.6.3), the rings build switched on as shipped
	local base = dir .. "/Wuber/Core/Base.lua"
	local bf = io.open(base, "rb")
	local src = bf and bf:read("*a")
	if bf then bf:close() end
	if not src or src == "" then
		-- (io.popen's close says nothing in Lua 5.1: a clone without that commit, as a shallow CI checkout, extracts nothing)
		print("SKIP " .. who .. ": " .. BASE .. " is not in this clone (shallow checkout?)")
		return nil
	end
	local patched, n = (src or ""):gsub('W%.VERSION = "2%.6%.3"', 'W.VERSION = "2.6.4"')
	if n ~= 1 then error(who .. ": W.VERSION line not found in " .. BASE) end
	bf = io.open(base, "wb") bf:write(patched) bf:close()
	return dir
end

local function cleanup(dir)
	sh('rm -rf "' .. dir .. '" || rmdir /s /q "' .. dir:gsub("/", "\\") .. '"')
end

-- Half the players on 2.6.4 as released, half on the code under test as 2.6.5 (the version floors as built). packed: the
-- newer half runs the packed list as shipped; else its lists are pinned to M. Returns what the riders saw, by direction
-- ("new>old": a newer rider and a 2.6.4 driver), the scenario and how many clients are 2.6.4.
local function mixedRun(dir, packed, keepLog)
	local Swarm = dofile(T.dir .. "/lib/swarm.lua")(H)
	local seen = { ["new>old"] = 0, ["old>new"] = 0 }
	local home = { ["new>old"] = 0, ["old>new"] = 0, ["new>new"] = 0 }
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
				elseif not h and rk == "new" and RR and type(RR.turnStats) == "function" then
					-- (2.6.5, asking in turn: no home; a table read from a 2.6.4 driver (her M) or from a 2.6.5 driver counts as one)
					local s = RR.turnStats()
					if (s.old or 0) > 0 then home["new>old"] = home["new>old"] + 1 end
					if (s.tables or 0) > (s.old or 0) then home["new>new"] = home["new>new"] + 1 end
				end
			end
		end
	end
	local o = { players = 60, minutes = 14, warm = 10, seed = 3, driverShare = 0.15, rings = "lists", oldShare = 0.5, oldAsBuilt = true, keepVersionFloor = true,
		packed = packed, keepLog = keepLog,
		-- (2.9.15: told rows are listed unasked here, as the lists' own rules have it: a told driver is asked for her table. With
		-- NETK.REACH_GATE she gets a plain question first, and one who then says 2.6.4 is asked for none)
		setup = function(_, c)
			local B = c.W and c.W.modules and c.W.modules["Net.Base"] and c.W.Mod("Net.Base")
			if B and type(B.NETK) == "table" then B.NETK.REACH_GATE = false end
		end,
		-- the code under test is a newer version than 2.6.4 (the floor stays as built, 2.6.4)
		rewrite = function(_, file, text) return (file:find("Core/Base.lua", 1, true) and text:gsub('W%.VERSION = "[%d%.]+"', 'W.VERSION = "2.6.5"')) or text end, oldDir = dir .. "/Wuber",
		actors = { { every = 3, start = 300, fn = look } } }
	local _, scn = Swarm.simulate(o)
	Swarm.assertClean(scn.w)
	local nOld = 0
	for _, c in ipairs(scn.clients) do if c.swarmOld then nOld = nOld + 1 end end
	return seen, home, scn, nOld
end

test("rings: 2.6.4 and newer clients discover each other with Leylines on", function()
	local dir = extract("rings_c_mixed")
	if not dir then return end
	local t0 = os.clock()
	local seen, home, scn, nOld = mixedRun(dir, false, false)
	print(string.format("rings_c_mixed: %d old / %d clients, seen new>old %d old>new %d, home new>old %d old>new %d, %.1f s cpu",
		nOld, #scn.clients, seen["new>old"], seen["old>new"], home["new>old"], home["old>new"], os.clock() - t0))
	ok(nOld > 5 and nOld < #scn.clients - 5, "a real mix of old and new clients: " .. nOld)
	ok(seen["new>old"] > 0, "a new rider held an open old driver")
	ok(seen["old>new"] > 0, "an old rider held an open new driver")
	ok(home["new>old"] > 0, "a new rider got an old driver as home")
	ok(home["old>new"] > 0, "an old rider got a new driver as home")
	cleanup(dir)
end)

test("rings packed: a realm of 2.6.4 and 2.6.5 clients: both find each other, the 2.6.5 clients send each other the packed list, and no Z ever goes to a 2.6.4 client", function()
	local dir = extract("rings_c_mixed packed")
	if not dir then return end
	local t0 = os.clock()
	local seen, home, scn, nOld = mixedRun(dir, true, true)
	local old = {}
	for _, c in ipairs(scn.clients) do
		if c.swarmOld then old[c.player.name:lower()] = true end
	end
	local zNew, zOld, mOld, mNew, q7Old = 0, 0, 0, 0, 0
	for _, e in ipairs(scn.w.addonLog) do
		if e.prefix == "WUBER" and e.chatType == "WHISPER" and type(e.text) == "string" and e.target then
			local to = tostring(e.target):lower():match("^([^%-]+)")
			local kind = e.text:match("^([^~]*)")
			if kind == "Z" then
				if old[to] then zOld = zOld + 1 else zNew = zNew + 1 end
			elseif kind == "M" then
				if old[to] then mOld = mOld + 1 else mNew = mNew + 1 end
			elseif kind == "Q" and old[to] and select(2, e.text:gsub("~", "")) >= 8 then
				q7Old = q7Old + 1 -- a question with field 7 to a 2.6.4 client (one whose version the asker did not know yet): she does not read it
			end
		end
	end
	print(string.format("rings_c_mixed packed: %d old / %d clients, seen new>old %d old>new %d, home new>old %d old>new %d new>new %d, Z to new %d, Z to old %d, M to old %d, M to new %d, Q with field 7 to old %d, %.1f s cpu",
		nOld, #scn.clients, seen["new>old"], seen["old>new"], home["new>old"], home["old>new"], home["new>new"], zNew, zOld, mOld, mNew, q7Old, os.clock() - t0))
	ok(nOld > 5 and nOld < #scn.clients - 5, "a real mix of old and new clients: " .. nOld)
	ok(seen["new>old"] > 0, "a 2.6.5 rider held an open 2.6.4 driver")
	ok(seen["old>new"] > 0, "a 2.6.4 rider held an open 2.6.5 driver")
	ok(home["new>old"] > 0, "a 2.6.5 rider got a 2.6.4 driver as home (asking in turn: read her table)")
	ok(home["old>new"] > 0, "a 2.6.4 rider got a 2.6.5 driver as home")
	ok(home["new>new"] > 0, "a 2.6.5 rider got a 2.6.5 driver as home")
	eq(zOld, 0, "no Z ever went to a 2.6.4 client")
	ok(zNew > 0, "the 2.6.5 clients sent each other the packed list (" .. zNew .. " Z)")
	ok(mOld > 0, "the 2.6.4 clients still got M (" .. mOld .. ")")
	cleanup(dir)
end)
