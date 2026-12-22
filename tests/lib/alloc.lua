-- tests/lib/alloc.lua: the KB a call allocates, the same wherever the test runs.
--   local allocKB = dofile(T.dir .. "/lib/alloc.lua")(H)
--   local kb = allocKB(function() c.W.Driver.ShowScreen("messages") end)
-- Other test files in the same process leave wrappers on H.newWidget (the layout checker's tagger, tests/layout/engine.lua
-- E.tag, walks the call stack for every widget made: about 1 MB per tagger when a screen with 350 widgets is built). How
-- many are in depends on the tests that ran before, so on the shard. While the call runs, widgets are made by the
-- harness's own maker (H.bareNewWidget); the wrappers are put back after it, also when the call fails.
-- The harness's own list of every widget (H.state) is made roomy before the call. A table grows by doubling: when the list
-- passed 8,192 widgets during a call, 640 KB that no screen had asked for were in the figure, or not, by what older tests had left in it.
-- A full collect before (nothing older is swept into the figure) and after (what the call dropped is not left to the next test).
local function roomy(list)
	local n, size, fill = 0, 4096, {}
	for _ in pairs(list) do n = n + 1 end
	while size < 2 * n + 4096 do size = size * 2 end
	for i = 1, size * 3 / 4 - n do -- (three quarters full: the table has its new size, and a quarter of it was never used)
		fill[i] = {}
		list[fill[i]] = true
	end
	for i = 1, #fill do list[fill[i]] = nil end
end

return function(H)
	return function(fn)
		local wrapped = H.newWidget
		H.newWidget = H.bareNewWidget
		roomy(H.state)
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
