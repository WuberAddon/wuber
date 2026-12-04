-- Runs the shared sweep, tools/hunt/sweep.lua, with this folder's promises loaded too (tests/hunt-w4/init.lua adds
-- them to Hunt.loadAll). Every option is sweep.lua's own. From the repo root, Lua 5.1:
--   lua5.1 tests/hunt-w4/run_sweep.lua --mode pairs --seed 1 --promise w4 --no-cache --total-seconds 300
--       --out tests/out/hunt-w4/s1 --repro-dir tests/out/hunt-w4/s1/repro
-- Not named *_test.lua so tests/run.lua never runs it.
local SRC = (debug.getinfo(1, "S").source or ""):gsub("^@", ""):gsub("\\", "/")
local HERE = SRC:match("^(.*)/[^/]*$") or "tests/hunt-w4"
local Hunt = dofile(HERE .. "/init.lua")
local realDofile = dofile
-- sweep.lua loads tests/hunt/lib.lua with dofile: it gets this Hunt, promises and all
dofile = function(p)
	if tostring(p):gsub("\\", "/"):match("tests/hunt/lib%.lua$") then return Hunt end
	return realDofile(p)
end
arg[0] = Hunt.ROOT .. "/tools/hunt/sweep.lua"
realDofile(arg[0])
