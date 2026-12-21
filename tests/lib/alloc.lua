-- tests/lib/alloc.lua: the KB a call allocates, the same wherever the test runs.
--   local allocKB = dofile(T.dir .. "/lib/alloc.lua")(H)
--   local kb = allocKB(function() c.W.Driver.ShowScreen("messages") end)
-- Other test files in the same process leave wrappers on H.newWidget (the layout checker's tagger, tests/layout/engine.lua
-- E.tag, walks the call stack for every widget made: about 1 MB per tagger when a screen with 350 widgets is built). How
-- many are in depends on the tests that ran before, so on the shard. While the call runs, widgets are made by the
-- harness's own maker (H.bareNewWidget); the wrappers are put back after it, also when the call fails.
-- A full collect before (nothing older is swept into the figure) and after (what the call dropped is not left to the next test).
-- In Lua 5.1, collectgarbage("collect") clears dead weak keys in H.state / H.fonts without shrinking their hash arrays.
-- If an earlier test in the shard left H.state at 16,384+ slots with lastfree near 0, a new widget inside fn() can trigger
-- a rehash-shrink (-320 KB or more) mid-measurement while GC is stopped. Probing with set-then-nil forces any pending
-- rehash before the measurement without altering live keys or table identity.
local function compactWeak(t)
	if type(t) ~= "table" then return end
	local n = 0
	for _ in pairs(t) do n = n + 1 end
	local lim = math.min(32768, math.max(1024, n * 4))
	for _ = 1, lim do
		local k = {}
		t[k] = true
		t[k] = nil
	end
end

return function(H)
	return function(fn)
		local wrapped = H.newWidget
		H.newWidget = H.bareNewWidget
		collectgarbage("collect") collectgarbage("collect")
		compactWeak(H.state)
		compactWeak(H.fonts)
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
