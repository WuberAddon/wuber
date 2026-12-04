-- tests/lessons/coverage_map_harness_load_test.lua: regression test for #455. tools/coverage-map.lua requires the
-- harness with arg[0] = tools/coverage-map.lua, so a file the harness loads from the running script's folder is looked
-- for under tools/ (tools/lib/srctext.lua) and every coverage-map shard stopped at load. The harness must find its own
-- lib/ files next to itself, whatever script loaded it.
local T = ...
local test, ok = T.test, T.ok
local root = T.dir .. "/.."

local function lua() return ((arg and arg[-1]) or "lua5.1"):gsub("\\", "/") end

test("#455 the harness loads when tools/coverage-map.lua requires it (lib/srctext.lua found next to the harness)", function()
	-- the same start as tools/coverage-map.lua: arg[0] in tools/, tests/ on package.path, then require("harness")
	local code = "arg={[0]=[[tools/coverage-map.lua]]} package.path=[[tests/?.lua;]]..package.path "
		.. "local H=require([[harness]]) io.write(type(H)=='table' and [[HARNESS-LOADED]] or [[NO-TABLE]])"
	local p = io.popen(('cd %s && "%s" -e "%s" 2>&1'):format(root, lua(), code))
	local out = p and p:read("*a") or ""
	if p then p:close() end
	ok(out:find("HARNESS-LOADED", 1, true), "the harness loaded from tools/: " .. out)
	ok(not out:find("srctext", 1, true), "no srctext load error: " .. out)
end)
