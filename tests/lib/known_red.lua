-- A safety test today's addon fails, kept and watched (dofile it with the test table T).
--   local red = dofile(T.dir .. "/lib/known_red.lua")(T)
--   red(name, { fails = "<the start of the failing check's message>", turns = "<what turns it green>" }, body)
-- The body says what SHOULD happen, like any test. While the addon fails it at that very check the suite stays green and prints a "known red"
-- line with the failure. Everything else fails the suite:
--   * the body passes: somebody has to look why. Either the fault is mended and the mark goes, or something worse hides it now;
--   * the body fails at another check, or with a Lua error: the scene broke, and a broken scene proves nothing. `fails` is matched from the
--     first letter of the message, so a check that is asked at several steps has to name its step there;
--   * the addon is a finished version 3 or later: none is released with a known red.
-- The first failing check ends the body: what can get worse behind it (longer, further) needs a plain test beside the known red.
-- Nothing is skipped: the body runs every time, and the runner counts the known reds in its last line. WUBER_KNOWN_RED=1 shows every known red as the
-- failure it is. The summon attacks have a list of their own with the same rules (tests/attacks/known_red.lua).
return function(T)
	local toc = T.readFile(T.H.ADDONS.Wuber .. "/Wuber.toc") or ""
	local major, rest = toc:match("## Version:%s*(%d+)%.([^\r\n]*)")
	assert(major, "the version in Wuber.toc")
	local released = tonumber(major) >= 3 and not rest:find("%a")

	return function(name, mark, body)
		assert(type(mark) == "table" and type(mark.fails) == "string" and #mark.fails > 10, "known red " .. name .. ": which check fails?")
		assert(type(mark.turns) == "string" and mark.turns ~= "", "known red " .. name .. ": what turns it green?")
		T.test(name .. " (known red)", function()
			local good, err = pcall(body)
			if good then
				error("this check passes now. Look why before the mark comes off: it was to pass " .. mark.turns
					.. ". If that was done, make it a plain test. If not, something else hides the fault, and may be worse", 0)
			end
			if os.getenv("WUBER_KNOWN_RED") == "1" then error(err, 0) end
			local said = tostring(err):match("[^\n]*"):gsub("^.-%.lua:%d+: ", "")
			if said:sub(1, #mark.fails) ~= mark.fails then
				error("a known red failed somewhere else than at \"" .. mark.fails .. "\": " .. tostring(err), 0)
			end
			if released then error("version " .. major .. "." .. rest .. " still has this fault: " .. said, 0) end
			print("      known red, turns green " .. mark.turns .. ": " .. said)
		end)
	end
end
