-- A safety test today's addon fails, kept and watched (dofile it with the test table T).
--   local red = dofile(T.dir .. "/lib/known_red.lua")(T)
--   red(name, { fails = "<plain text of the check that fails>", turns = "<what turns it green>" }, body)
-- The body says what SHOULD happen, like any test. While the addon fails it at that very check the suite stays green and the test's name
-- starts with "KNOWN RED". Everything else fails the suite:
--   * the body passes: the fault is gone, so the mark has to go too (make it a plain test);
--   * the body fails at another check, or with a Lua error: the scene broke, and a broken scene proves nothing.
-- Nothing is skipped: the body runs every time. WUBER_KNOWN_RED=1 shows every known red as the failure it is.
return function(T)
	return function(name, mark, body)
		assert(type(mark) == "table" and type(mark.fails) == "string" and #mark.fails > 10, "known red " .. name .. ": which check fails?")
		assert(type(mark.turns) == "string" and mark.turns ~= "", "known red " .. name .. ": what turns it green?")
		T.test("KNOWN RED " .. name, function()
			local good, err = pcall(body)
			if good then
				error("this known red is green now (" .. mark.turns .. "): make it a plain test, take the mark off", 0)
			end
			if os.getenv("WUBER_KNOWN_RED") == "1" then error(err, 0) end
			if not tostring(err):find(mark.fails, 1, true) then
				error("a known red failed somewhere else than at \"" .. mark.fails .. "\": " .. tostring(err), 0)
			end
			print("      known red, " .. mark.turns .. ": " .. tostring(err):match("[^\n]*"))
		end)
	end
end
