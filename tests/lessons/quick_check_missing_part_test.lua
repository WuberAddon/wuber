-- tests/lessons/quick_check_missing_part_test.lua: regression test for quick-check.sh (PR #230).
-- When --since points to a ref that added a tests/<folder>/*_test.lua absent from the working tree
-- (e.g. origin/main moved ahead) or a tests/<folder>/*_test.lua was deleted on the branch,
-- quick-check.sh must not pass that non-existent test part to tests/run.lua --files=.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local WIN = package.config:sub(1, 1) == "\\"
local function exists(p)
	local h = p and io.open(p, "rb")
	if h then h:close() return true end
	return false
end
local function findBash()
	for _, name in ipairs({ "WUBER_BASH", "BASH" }) do
		local v = os.getenv(name)
		if v and v ~= "" then return v end
	end
	if WIN then
		for _, pf in ipairs({ os.getenv("ProgramFiles"), os.getenv("ProgramW6432"), os.getenv("ProgramFiles(x86)") }) do
			for _, rel in ipairs({ "\\Git\\bin\\bash.exe", "\\Git\\usr\\bin\\bash.exe" }) do
				if pf and exists(pf .. rel) then return pf .. rel end
			end
		end
	end
	return "bash"
end
local BASH = findBash()

local seq = 0
local function sh(cmd)
	seq = seq + 1
	local base = (os.getenv("TEMP") or os.getenv("TMPDIR") or "/tmp"):gsub("\\", "/")
	local path = base .. "/wuber-qc-missing-" .. os.time() .. "-" .. math.floor(os.clock() * 1000000) .. "-" .. tostring({}):gsub("%W", "") .. "-" .. seq .. ".sh"
	local f = assert(io.open(path, "wb"))
	f:write(cmd, "\n")
	f:close()
	local run = '"' .. BASH .. '" "' .. path .. '" 2>&1'
	if WIN then run = '"' .. run .. '"' end
	local p = io.popen(run)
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

local function put(path, text)
	local f = assert(io.open(path, "wb"))
	f:write(text)
	f:close()
end

local function makeRepo(tag)
	local d = (os.getenv("TEMP") or os.getenv("TMPDIR") or "/tmp"):gsub("\\", "/") .. "/wuber-qc-repo-" .. tag .. "-" .. os.time()
	sh('rm -rf "' .. d .. '" && mkdir -p "' .. d .. '/tools" "' .. d .. '/tests/r56"')
	sh('cp "' .. root() .. '/tools/quick-check.sh" "' .. d .. '/tools/quick-check.sh"')
	put(d .. "/tests/run.lua", "local NOT_AUTO = { tools = true }\n")
	put(d .. "/tests/r56/present_test.lua", "-- existing test\n")
	put(d .. "/tests/r56/deleted_test.lua", "-- will be deleted\n")
	put(d .. "/tools/tests-for.lua", 'print("tests: none")\n')
	put(d .. "/tools/check.lua", "")
	put(d .. "/tools/arch-guard.lua", "")
	put(d .. "/fakelua.sh", [[#!/bin/bash
args="$*"
case "$args" in
  *"tests/run.lua --files="*)
    files="${args#*--files=}"
    files="${files%% *}"
    IFS=',' read -ra arr <<< "$files"
    for p in "${arr[@]}"; do
      if [ ! -f "tests/${p}.lua" ]; then
        echo "0 passed, 0 failed, 0 pending, 0 skipped"
        exit 0
      fi
    done
    echo "1 passed, 0 failed, 0 pending, 0 skipped"
    exit 0
    ;;
  *"tests/run.lua"*)
    echo "1 passed, 0 failed, 0 pending, 0 skipped"
    exit 0
    ;;
  *"tools/tests-for.lua"*)
    echo "tests: none"
    exit 0
    ;;
  *)
    exit 0
    ;;
esac
]])
	sh('chmod +x "' .. d .. '/fakelua.sh" "' .. d .. '/tools/quick-check.sh"')
	sh('cd "' .. d .. '" && git init -q && git config user.name "Test" && git config user.email "test@example.com" && git add -A && git commit -q -m "base"')
	return d
end

test("quick-check.sh: skips tests/<folder>/*_test.lua absent from working tree (--since diverged ref and deleted test)", function()
	local d = makeRepo("missing")
	-- 1. Diverged ref (simulating origin/main moving ahead with a new test file absent from our branch)
	sh('cd "' .. d .. '" && git checkout -q -b main_ahead && printf -- "-- on main\n" > tests/r56/added_on_main_test.lua && git add tests/r56/added_on_main_test.lua && git commit -q -m "main ahead"')
	-- 2. Feature branch from base: modifies an existing test and deletes another
	sh('cd "' .. d .. '" && git checkout -q -b feat master && git rm -q tests/r56/deleted_test.lua && printf -- "-- edited\n" >> tests/r56/present_test.lua && git add tests/r56/present_test.lua && git commit -q -m "feat"')

	local listOut = sh('cd "' .. d .. '" && WUBER_LUA="' .. d .. '/fakelua.sh" bash tools/quick-check.sh . --since main_ahead --list --no-ratchet')
	ok(not listOut:find("added_on_main_test", 1, true), "must not select test added only on diverged --since ref: " .. listOut)
	ok(not listOut:find("deleted_test", 1, true), "must not select deleted test: " .. listOut)
	ok(listOut:find("r56/present_test", 1, true), "must still select changed existing test: " .. listOut)

	local runOut = sh('cd "' .. d .. '" && WUBER_LUA="' .. d .. '/fakelua.sh" bash tools/quick-check.sh . --since main_ahead --no-ratchet; echo "exit=$?"')
	ok(runOut:find("quick-check: PASS", 1, true), "quick-check must PASS when --since has missing test file: " .. runOut)
	ok(runOut:find("exit=0", 1, true), "exit code must be 0: " .. runOut)

	-- Also check --since HEAD~1 when only a test file was deleted (no other test parts)
	sh('cd "' .. d .. '" && git checkout -q -b del_only master && git rm -q tests/r56/deleted_test.lua && git commit -q -m "delete only"')
	local delOut = sh('cd "' .. d .. '" && WUBER_LUA="' .. d .. '/fakelua.sh" bash tools/quick-check.sh . --since HEAD~1 --no-ratchet; echo "exit=$?"')
	ok(delOut:find("quick-check: PASS", 1, true), "quick-check must PASS when a folder test was deleted: " .. delOut)
	ok(delOut:find("exit=0", 1, true), "exit code must be 0 on deleted test: " .. delOut)

	sh('rm -rf "' .. d .. '"')
end)
