-- tools/pr-scope.lua and the fast gate of tools/pr-checks.sh: which branches may skip the local full suite (the hosted checks run
-- the full suite on every pull request). The unit cases call the decision itself; the last two run pr-checks.sh on a throwaway git tree
-- with a fake Lua for the tests, so no real suite starts.
local T = ...
local eq, ok = T.eq, T.ok

local P = dofile("tools/pr-scope.lua")
local FOLDERS = { mutation = true, front = true, lessons = true, ui = true }
local NOT_AUTO = { ui = true, lib = true, fixtures = true }
local function decide(lines) return P.decide(lines, FOLDERS, NOT_AUTO) end

T.test("pr-scope: a new test file in an existing folder is small (fast with --mode fast), with that test as its part", function()
	local r = decide({ "A\ttests/mutation/b7_new_guards_test.lua" })
	eq(r.mode, "small")
	eq(r.fastOk, true)
	eq(#r.parts, 1)
	eq(r.parts[1], "mutation/b7_new_guards_test")
end)

T.test("pr-scope: a changed Markdown file outside Wuber/ is small (fast-able) and is listed for the tests that name it", function()
	local r = decide({ "M\tdocs/RUNNING-TESTS.md", "A\ttests/front/x_test.lua" })
	eq(r.mode, "small")
	eq(r.fastOk, true)
	eq(r.docs[1], "docs/RUNNING-TESTS.md")
	eq(r.parts[1], "front/x_test")
end)

-- lab/ is a small change since 3 Dec 2026 (never the fast gate): tests/lessons/pr_scope_small_test.lua
T.test("pr-scope: addon code, gate tools, CI, test machinery, changed, deleted or renamed tests all need the full gate", function()
	local full = {
		"M\tWuber/UI/Kit.lua", "A\tWuber/Core/New.lua", "M\tWuber/README.md", "M\ttools/check.lua",
		"M\t.github/workflows/ci.yml", "M\ttests/harness.lua", "A\ttests/lib/helper.lua", "M\ttests/run.lua",
		"M\ttests/mutation/old_test.lua", "D\ttests/mutation/old_test.lua", "R100\ttests/mutation/a_test.lua\ttests/mutation/b_test.lua",
		"A\ttests/brandnew/x_test.lua", "A\ttests/ui/x_test.lua", "A\ttests/fixtures/data.txt", "A\ttests/mutation/helper.lua",
		"D\tdocs/OLD.md",
	}
	for _, line in ipairs(full) do
		local r = decide({ "A\ttests/mutation/fine_test.lua", line })
		eq(r.mode, "full", line)
		ok(r.reason ~= "", line)
	end
end)

T.test("pr-scope: the layout check is skipped only when nothing it draws with changed", function()
	eq(decide({ "M\ttools/check.lua" }).layout, false)
	eq(decide({ "M\ttests/mutation/old_test.lua" }).layout, false)
	for _, path in ipairs({ "Wuber/UI/Kit.lua", "Wuber/Core/Base.lua", "tools/layout-check.lua", "tests/layout/allow.lua", "tests/harness_draw.lua", "tests/lib/x.lua" }) do
		eq(decide({ "M\t" .. path }).layout, true, path)
	end
end)

T.test("pr-scope: no change at all is the full gate, never a silent pass", function()
	eq(decide({}).mode, "full")
end)

-- the end-to-end cases: a git tree whose base has tests/mutation/, a fake Lua that "passes" and logs its arguments, a fake Python
local seq = 0
local function tmpbase() return (os.getenv("TEMP") or os.getenv("TMPDIR") or "/tmp"):gsub("\\", "/") end
local function sh(cmd)
	seq = seq + 1
	local path = tmpbase() .. "/wuber-prgate-cmd-" .. os.time() .. "-" .. tostring({}):gsub("%W", "") .. "-" .. seq .. ".sh"
	local f = assert(io.open(path, "wb"))
	f:write(cmd, "\n")
	f:close()
	local p = io.popen('bash "' .. path .. '" 2>&1')
	local out = p:read("*a")
	p:close()
	os.remove(path)
	return out
end
local _root
local function root()
	if not _root then _root = sh("pwd"):gsub("%s+$", "") end
	return _root
end
local REAL_LUA = (os.getenv("WUBER_LUA") ~= "" and os.getenv("WUBER_LUA")) or (arg and arg[-1]) or "lua5.1"

local function put(path, text)
	local f = assert(io.open(path, "wb"))
	f:write(text)
	f:close()
	if path:match("%.sh$") then sh('chmod +x "' .. path .. '"') end
end

local function tree()
	local d = tmpbase() .. "/wuber-prgate-" .. os.time() .. "-" .. tostring({}):gsub("%W", "") .. "-" .. seq
	sh('mkdir -p "' .. d .. '/Wuber" "' .. d .. '/tests/mutation" "' .. d .. '/tools" && cp "' .. root() .. '/tools/pr-checks.sh" "' .. root() .. '/tools/pr-scope.lua" "' .. d .. '/tools/"')
	put(d .. "/Wuber/a.lua", "return 1\n")
	put(d .. "/tests/mutation/old_test.lua", "-- old\n")
	put(d .. "/tests/run.lua", "local NOT_AUTO = { lib = true, ui = true,\n\tfixtures = true }\n")
	-- the fake Lua: pr-scope.lua runs for real, everything else "passes" and leaves its arguments in calls.txt
	put(d .. "/fakelua.sh", '#!/bin/bash\nif [ "$1" = tools/pr-scope.lua ]; then exec "' .. REAL_LUA .. '" "$@"; fi\necho "$*" >> "' .. d .. '/calls.txt"\necho "5 passed, 0 failed, 0 pending, 0 skipped"\nexit 0\n')
	put(d .. "/fakepy.sh", "#!/bin/bash\necho '0 hits'\nexit 0\n")
	put(d .. "/.gitignore", "tests/out/\ncalls.txt\nfake*.sh\n")
	sh('cd "' .. d .. '" && git init -q . && git add -A && git -c user.name=t -c user.email=t@t commit -qm base && git branch -q base')
	return d
end
local function checks(d, args)
	return sh('cd "' .. d .. '" && WUBER_LUA="' .. d .. '/fakelua.sh" PYTHON="' .. d .. '/fakepy.sh" bash tools/pr-checks.sh . --base base ' .. args .. '; echo "exit=$?"')
end

T.test("pr-checks: --mode fast on a branch that only adds a test file runs the fast gate: check.lua, that test 3 times, no suite, no layout", function()
	local d = tree()
	put(d .. "/tests/mutation/new_guards_test.lua", "-- new\n")
	sh('cd "' .. d .. '" && git add -A && git -c user.name=t -c user.email=t@t commit -qm new')
	local out = checks(d, "--mode fast")
	ok(out:find("mode=fast", 1, true), out)
	ok(out:find("suite=5/0x3", 1, true), out)
	ok(out:find("layout=-", 1, true), out)
	ok(out:find("=> PASS", 1, true), out)
	ok(out:find("exit=0", 1, true), out)
	local calls = sh('cat "' .. d .. '/calls.txt"')
	local n = 0
	for _ in calls:gmatch("tests/run%.lua %-%-files=mutation/new_guards_test") do n = n + 1 end
	eq(n, 3, calls)
	ok(not calls:find("layout-check", 1, true), calls)
	ok(not calls:find("--shard", 1, true), calls)
end)

-- the faster release workflow (the maintainer, 4 Dec 2026): changed code takes the fast gate for changed code, never a refusal
T.test("pr-checks: --mode fast on a branch that changes addon code plans the fast gate for changed code: changed-file tests, changed screens", function()
	local d = tree()
	put(d .. "/Wuber/a.lua", "return 2\n")
	local out = checks(d, "--mode fast --plan")
	ok(not out:find("REFUSED", 1, true), out)
	ok(out:find("plan mode=fast suite=changed-files layout=changed", 1, true), out)
	ok(out:find("exit=0", 1, true), out)
end)
