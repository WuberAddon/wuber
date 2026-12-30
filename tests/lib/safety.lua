-- tests/lib/safety.lua: a safety test (tests/safety-tests.txt) has to prove something. tests/run.lua asks it about every test.
--
--   local Safe = dofile(dir .. "/lib/safety.lua")(dir)
--   Safe.is(part)            is this test file on the list?
--   Safe.start(part)         a test of that file starts
--   Safe.checks              ok() and eq() count here
--   Safe.judge(good, err)    the test ended: good and err as they were, or false and why
--
-- A test on the list that passed fails all the same when
--   * it made no check at all: an empty body, or one that gives up before it has looked at anything ("no such version in this
--     clone", "the addon folder was not found") proves nothing, whatever it is called;
--   * it printed a line that begins with SKIP: it says itself that it left something out.
-- A test off the list is not judged. A check that is no ok() or eq() of the runner says so with T.checked().
return function(dir)
	local Safe = { checks = 0 }
	local parts, folders = {}, {}
	local f = io.open(dir .. "/safety-tests.txt", "rb")
	for line in ((f and f:read("*a") or "") .. "\n"):gmatch("([^\r\n]*)\r?\n") do
		local name = line:gsub("#.*$", ""):match("^%s*(%S+)")
		local folder = name and name:match("^(.*)/%*$")
		if folder then folders[folder] = true elseif name then parts[name] = true end
	end
	if f then f:close() end

	function Safe.is(part)
		return parts[part] or folders[(part:match("^(.*)/[^/]*$"))] and part:find("_test$") ~= nil or false
	end

	local cur, said, realPrint
	function Safe.start(part)
		Safe.checks, said = 0, nil
		cur = Safe.is(part) and part or nil
		if not cur then return end
		realPrint = print
		local mine
		mine = function(...)
			local line = tostring((...))
			if line:find("^%s*SKIP") then said = said or line end
			return realPrint(...)
		end
		print = mine
		Safe.mine = mine
	end
	function Safe.judge(good, err)
		if not cur then return good, err end
		if print == Safe.mine then print = realPrint end
		cur = nil
		if not good then return good, err end
		if said then return false, "a skipped safety test is a failure (tests/safety-tests.txt). It said: " .. said end
		if Safe.checks == 0 then
			return false, "a safety test that checks nothing is a failure (tests/safety-tests.txt): it called neither ok() nor eq()"
		end
		return true
	end
	return Safe
end
