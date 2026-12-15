-- (2.7.1) "Streaming: hide names": no drawer takes a player's name apart by itself. Every place that shows another player's
-- name calls W.ShowName (or W.ShowService, DR.WhoShown, DR.ShortShown), so a new screen cannot forget the setting. This
-- reads every addon file and fails on a W.Short( W.Full( DR.ShortOf( DR.WhoIs( that is not in tests/hidenames/allowlist.lua
-- (each entry says why: sent, saved, my own name, the function itself). Run: lua5.1 tests/run.lua --files=hidenames/bypass_test
local T = ...
local H, test, ok = T.H, T.test, T.ok

local ROOT = T.dir .. "/.."
local function slurp(p) local f = io.open(p, "rb") if not f then return nil end local s = f:read("*a") f:close() return s end
local ALLOW = dofile(T.dir .. "/hidenames/allowlist.lua")

local function walk(dir, rel, out)
	for _, path in ipairs(H.listFiles(dir)) do
		local name = path:match("([^/\\]+)$")
		if name:match("%.lua$") then out[#out + 1] = rel .. name
		elseif not name:find("%.") and name ~= "Locales" then walk(dir .. "/" .. name, rel .. name .. "/", out) end
	end
	return out
end

local PATTERNS = { "W%.Short%(", "W%.Full%(", "ShortOf%(", "WhoIs%(" }

test("hide names: no drawer takes a name apart outside W.ShowName (tests/hidenames/allowlist.lua says why for each exception)", function()
	local files = walk(ROOT .. "/Wuber", "", {})
	ok(#files > 100, "the addon files were found: " .. #files)
	local used, bad = {}, {}
	for _, rel in ipairs(files) do
		local text = slurp(ROOT .. "/Wuber/" .. rel) or ""
		local n = 0
		for line in (text .. "\n"):gmatch("(.-)\n") do
			n = n + 1
			local hit = false
			for _, p in ipairs(PATTERNS) do if line:find(p) then hit = true end end
			if hit then
				local allowed
				for i, a in ipairs(ALLOW) do
					if a.file == rel and line:find(a.has, 1, true) then allowed = i used[i] = true break end
				end
				if not allowed then bad[#bad + 1] = rel .. ":" .. n .. ": " .. line:gsub("^%s+", ""):sub(1, 120) end
			end
		end
	end
	ok(#bad == 0, "a name is taken apart without W.ShowName (use it, or add the line to tests/hidenames/allowlist.lua with its reason):\n" .. table.concat(bad, "\n"))
	local stale = {}
	for i, a in ipairs(ALLOW) do
		ok(type(a.why) == "string" and #a.why > 8, "entry " .. i .. " says why")
		if not used[i] then stale[#stale + 1] = a.file .. ": " .. a.has end
	end
	ok(#stale == 0, "allowlist entries that no line matches any more (remove them):\n" .. table.concat(stale, "\n"))
end)
