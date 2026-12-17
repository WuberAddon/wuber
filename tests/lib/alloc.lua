-- tests/lib/alloc.lua: the KB a call allocates, the same wherever the test runs.
--   local allocKB = dofile(T.dir .. "/lib/alloc.lua")(H)
--   local kb = allocKB(function() c.W.Driver.ShowScreen("messages") end)
-- Other test files in the same process leave wrappers on H.newWidget (the layout checker's tagger, tests/layout/engine.lua
-- E.tag, walks the call stack for every widget made: about 1 MB per tagger when a screen with 350 widgets is built). How
-- many are in depends on the tests that ran before, so on the shard. While the call runs, widgets are made by the
-- harness's own maker (H.bareNewWidget); the wrappers are put back after it, also when the call fails.
-- A full collect before (nothing older is swept into the figure) and after (what the call dropped is not left to the next test).
return function(H)
	return function(fn)
		local wrapped = H.newWidget
		H.newWidget = H.bareNewWidget
		collectgarbage("collect") collectgarbage("collect")
		collectgarbage("stop")
		local before = collectgarbage("count")
		local ok, err = pcall(fn)
		local kb = collectgarbage("count") - before
		collectgarbage("restart")
		H.newWidget = wrapped
		collectgarbage("collect")
		if not ok then error(err, 0) end
		return kb
	end
end
