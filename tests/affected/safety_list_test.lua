-- tests/affected/safety_list_test.lua: tests/safety-tests.txt is true. Every safety test is there, loads, has at least the tests the list
-- says, and none of them is "pending": a skipped safety test counts as a failure.
local T = ...
local test, ok, eq, H = T.test, T.ok, T.eq, T.H
local ROOT = T.dir .. "/.."
local Sel = dofile(ROOT .. "/tools/affected/select.lua")
local LUA = os.getenv("WUBER_LUA") or "lua5.1"
local WINDOWS = package.config:sub(1, 1) == "\\"

-- the listing of some test files: { part = tests }, { names of pending tests }
local function listing(parts, root)
	local cmd = ('"%s" "%s/tests/run.lua" --files=%s'):format(LUA, root or ROOT, table.concat(parts, ","))
	cmd = WINDOWS and ('"set WUBER_LIST_PARTS=1&&' .. cmd .. ' 2>&1"') or ("WUBER_LIST_PARTS=1 " .. cmd .. " 2>&1")
	local p = assert(io.popen(cmd, "r"))
	local text = p:read("*a")
	p:close()
	local n, pend = {}, {}
	for line in text:gmatch("[^\r\n]+") do
		local part = line:match("^PART\t([^\t]*)\t")
		if part then n[part] = (n[part] or 0) + 1 end
		pend[#pend + 1] = line:match("^PEND  (.*)$")
	end
	return n, pend, text
end

test("safety list: every safety test is there, none is skipped, and none has fewer tests than the list says", function()
	local lines, bad = Sel.safetyLines(ROOT)
	ok(lines, "tests/safety-tests.txt is missing")
	eq(table.concat(bad, "; "), "", "lines that name nothing")
	ok(#lines > 100, "only " .. #lines .. " lines")
	local all = {}
	for _, l in ipairs(lines) do for _, p in ipairs(l.parts) do all[#all + 1] = p end end
	local n, pend, text = {}, {}, ""
	for i = 1, #all, 200 do -- (a Windows command line holds about 8,000 characters here)
		for j = i, math.min(i + 199, #all), 50 do
			local some = {}
			for k = j, math.min(j + 49, i + 199, #all) do some[#some + 1] = all[k] end
			local a, b, t = listing(some)
			for part, c in pairs(a) do n[part] = c end
			for _, name in ipairs(b) do pend[#pend + 1] = name end
			text = t
		end
	end
	eq(table.concat(pend, "; "), "", "skipped (pending) safety tests")
	for _, l in ipairs(lines) do
		local sum = 0
		for _, p in ipairs(l.parts) do
			ok((n[p] or 0) > 0, p .. " has no test, or tests/run.lua does not load it:\n" .. text:sub(1, 400))
			sum = sum + n[p]
		end
		ok(sum >= l.least, ("%s: %d tests, the list says at least %d"):format(l.pattern, sum, l.least))
	end
end)
