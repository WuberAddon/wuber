-- tools/pr-scope.lua "small" class and the small gate of tools/pr-checks.sh (the maintainer, 3 Dec 2026: small pull requests run only
-- the scrub check). The unit cases call the decision; the last ones run pr-checks.sh on a throwaway git tree with a fake Lua and Python.
local T = ...
local eq, ok = T.eq, T.ok

local P = dofile("tools/pr-scope.lua")
local FOLDERS = { mutation = true, lessons = true, ui = true }
local NOT_AUTO = { ui = true, lib = true, fixtures = true }
local function decide(lines) return P.decide(lines, FOLDERS, NOT_AUTO) end

T.test("pr-scope small: docs, release text, lab, a new test and a plain tools script are each small", function()
	for _, line in ipairs({
		"M\tdocs/RUNNING-TESTS.md", "A\tdocs/img/shot.png", "M\tREADME.md", "M\tlab/README.md", "M\tlab/WuberLab/Lab.lua",
		"M\trelease/CHANGELOG-2.5.0.md", "A\trelease/changes/new-thing.md", "M\trelease/curseforge-page.html",
		"A\ttests/mutation/b7_new_test.lua", "M\ttools/make_release_zip.py", "A\ttools/test_new_helper.py",
	}) do
		local r = decide({ line })
		eq(r.mode, "small", line)
	end
end)

T.test("pr-scope small: one file that is not small makes the whole branch not small", function()
	for _, line in ipairs({
		"M\tWuber/Core/Base.lua", "M\tWuber/README.md", "M\t.github/workflows/ci.yml", "M\tAGENTS.md", "M\tCONTRIBUTING.md",
		"M\tCLAUDE.md", "M\tscrub-patterns.public.txt", "M\ttools/pr-checks.sh", "M\ttools/quick-check.sh", "M\ttools/ci-shard.sh",
		"M\ttools/suite-par.sh", "M\ttools/check.lua", "M\ttools/pr-scope.lua", "M\ttools/pr-gate-check.py", "M\ttools/arch-guard.lua",
		"M\ttools/unwrap-check.py", "M\ttools/click-ratchet.lua", "M\ttools/globals-baseline.txt", "M\ttools/i18n/i18n.lua",
		"M\ttests/harness.lua", "A\ttests/lib/helper.lua", "M\ttests/run.lua", "A\ttests/fixtures/data.txt", "M\ttests/README.md",
		"M\ttests/mutation/old_test.lua", "A\ttests/brandnew/x_test.lua", "A\ttests/ui/x_test.lua", "D\tdocs/OLD.md",
		"R100\tdocs/a.md\tdocs/b.md", "M\trelease/build.py", "M\tdocs/tool.lua", "M\t.gitignore",
	}) do
		local r = decide({ "M\tdocs/fine.md", line })
		ok(r.mode ~= "small", line)
		ok(r.notSmall and r.notSmall ~= "", line)
	end
end)

T.test("pr-scope small: no change at all is never small", function()
	eq(decide({}).mode, "full")
end)

T.test("pr-scope small: new tests and Markdown may still take the fast gate, lab and tools may not", function()
	eq(decide({ "A\ttests/mutation/n_test.lua", "M\tdocs/a.md" }).fastOk, true)
	eq(decide({ "M\tlab/WuberLab/Lab.lua" }).fastOk, false)
	eq(decide({ "M\ttools/make_release_zip.py" }).fastOk, false)
end)

-- end to end: pr-checks.sh on a throwaway tree
local seq = 0
local function tmpbase() return (os.getenv("TEMP") or os.getenv("TMPDIR") or "/tmp"):gsub("\\", "/") end
local function sh(cmd)
	seq = seq + 1
	local path = tmpbase() .. "/wuber-prsmall-cmd-" .. os.time() .. "-" .. tostring({}):gsub("%W", "") .. "-" .. seq .. ".sh"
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
	local d = tmpbase() .. "/wuber-prsmall-" .. os.time() .. "-" .. tostring({}):gsub("%W", "") .. "-" .. seq
	sh('mkdir -p "' .. d .. '/Wuber" "' .. d .. '/tests/mutation" "' .. d .. '/tools" "' .. d .. '/docs" && cp "' .. root() .. '/tools/pr-checks.sh" "' .. root() .. '/tools/pr-scope.lua" "' .. d .. '/tools/"')
	put(d .. "/Wuber/a.lua", "return 1\n")
	put(d .. "/docs/a.md", "a\n")
	put(d .. "/tests/mutation/old_test.lua", "-- old\n")
	put(d .. "/tests/run.lua", "local NOT_AUTO = { lib = true, ui = true }\n")
	put(d .. "/fakelua.sh", '#!/bin/bash\nif [ "$1" = tools/pr-scope.lua ]; then exec "' .. REAL_LUA .. '" "$@"; fi\necho "$*" >> "' .. d .. '/calls.txt"\necho "5 passed, 0 failed, 0 pending, 0 skipped"\nexit 0\n')
	put(d .. "/fakepy.sh", "#!/bin/bash\necho \"$*\" >> \"" .. d .. "/pycalls.txt\"\necho '0 hits'\nexit 0\n")
	put(d .. "/.gitignore", "tests/out/\ncalls.txt\npycalls.txt\nfake*.sh\n")
	sh('cd "' .. d .. '" && git init -q . && git add -A && git -c user.name=t -c user.email=t@t commit -qm base && git branch -q base')
	return d
end
local function checks(d, args)
	return sh('cd "' .. d .. '" && WUBER_LUA="' .. d .. '/fakelua.sh" PYTHON="' .. d .. '/fakepy.sh" bash tools/pr-checks.sh . --base base ' .. args .. '; echo "exit=$?"')
end

T.test("pr-checks small: a docs-only branch runs only the scrub check and prints the small gate line", function()
	local d = tree()
	put(d .. "/docs/a.md", "changed\n")
	sh('cd "' .. d .. '" && git add -A && git -c user.name=t -c user.email=t@t commit -qm doc')
	local out = checks(d, "")
	ok(out:find("pr-checks: PASS (small change: scrub only)", 1, true), out)
	ok(out:find("mode=small check=- suite=- transcript=- layout=- languages=- scrub=0/- => PASS", 1, true), out)
	ok(out:find("exit=0", 1, true), out)
	eq(sh('cat "' .. d .. '/calls.txt" 2>/dev/null'), "")
	ok(sh('cat "' .. d .. '/pycalls.txt"'):find("scrub%-check%.py"), "the scrub check ran")
end)

T.test("pr-checks small: --mode small on an addon change is refused, --plan says small", function()
	local d = tree()
	put(d .. "/Wuber/a.lua", "return 2\n")
	local out = checks(d, "--mode small")
	ok(out:find("REFUSED --mode small", 1, true), out)
	ok(out:find("exit=2", 1, true), out)
	local d2 = tree()
	put(d2 .. "/docs/a.md", "changed\n")
	ok(checks(d2, "--plan"):find("plan mode=small suite=none layout=none", 1, true))
end)
