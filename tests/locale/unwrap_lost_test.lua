-- tests/locale/unwrap_lost_test.lua: tools/unwrap-check.py fails a branch that writes a text the base shows through W.L as a
-- plain string again (a merge that took an older copy of a converted file: the English stays the same, so no English test
-- sees it, and a translated client reads English there). Runs on a tiny git repository it makes in
-- tests/out/unwrap-lost-selftest (a new folder per test; nothing is deleted).
local T = ...
local test, ok = T.test, T.ok

local windows = package.config:sub(1, 1) == "\\"
local function sh(cmd)
	-- (Lua 5.1's close() does not give the exit code: the shell says it)
	local p = io.popen(cmd .. " 2>&1 && echo EXIT0 || echo EXIT1")
	local out = p:read("*a")
	p:close()
	local good = out:find("EXIT0", 1, true) ~= nil
	return (out:gsub("EXIT[01]%s*$", "")), good
end
local function native(path) return windows and path:gsub("/", "\\") or path end
local tool = T.dir .. "/../tools/unwrap-check.py"
local repoBase = T.dir .. "/out/unwrap-lost-selftest"
local repo = repoBase
local runNo = 0
local FILE = "Wuber/Drive/Ready.lua"

local python
local function py()
	if not python then
		python = os.getenv("PYTHON") or "python"
		local _, good = sh(python .. " --version")
		if not good then python = "python3" end
	end
	return python
end
local function git(args)
	return sh('git -C "' .. native(repo) .. '" -c core.hooksPath=none-here -c user.name="Anita Lift" -c user.email=anita-lift' .. string.char(64) .. 'users.noreply.github.com ' .. args)
end
local function put(name, text)
	local f = assert(io.open(repo .. "/" .. name, "wb"))
	f:write(text)
	f:close()
end
local function check(flags)
	return sh(py() .. ' "' .. native(tool) .. '" "' .. native(repo) .. '" --base origin/main ' .. (flags or "--lost-only"))
end

-- a repository whose origin/main holds FILE with the text base, on a branch "feature"
local function fresh(base)
	runNo = runNo + 1
	repo = repoBase .. "/r" .. tostring(os.time()) .. "-" .. tostring(math.floor(os.clock() * 1000000)) .. "-" .. runNo
	for _, d in ipairs({ repoBase, repo, repo .. "/Wuber", repo .. "/Wuber/Drive" }) do
		sh(windows and ('mkdir "' .. native(d) .. '" 2>nul') or ('mkdir -p "' .. d .. '"'))
	end
	git("init -q")
	git("checkout -q -B main")
	put(FILE, base)
	git("add -A")
	git("commit -q -m base")
	git("update-ref refs/remotes/origin/main HEAD")
	git("checkout -q -B feature")
end

local BASE = 'add(false, W.L["Whoever clicks first summons."], { W.L["I summon"], run })\nadd(nil, "Crew")\n'

test("unwrap-check: a branch that adds wraps and keeps the base's wraps passes; no base to compare with is skipped", function()
	fresh(BASE)
	put(FILE, 'add(false, W.L["Whoever clicks first summons."], { W.L["I summon"], run })\nadd(nil, W.L["Crew"])\n')
	git("add -A")
	git("commit -q -m wrap")
	local out, good = check()
	ok(good and out:find("unwrap-check: PASS (no W.L wrap lost in 1 files)", 1, true), "passes: " .. out)
	local none, good2 = sh(py() .. ' "' .. native(tool) .. '" "' .. native(repo) .. '" --base nosuchref --lost-only')
	ok(good2 and none:find("SKIPPED", 1, true), "no base: skipped, exit 0: " .. none)
end)

test("unwrap-check: a commit that writes a wrapped text of the base as a plain string again fails and names file and text", function()
	fresh(BASE)
	put(FILE, 'add(false, "Whoever clicks first summons.", { "I summon", run })\nadd(nil, W.L["Crew"])\n')
	git("add -A")
	git("commit -q -m merge")
	local out, good = check()
	ok(not good, "exit code is not 0: " .. out)
	ok(out:find('LOST WRAP ' .. FILE .. ': W.L["Whoever clicks first summons."]', 1, true), "names the sentence: " .. out)
	ok(out:find('LOST WRAP ' .. FILE .. ': W.L["I summon"]', 1, true), "names the label: " .. out)
	ok(out:find("unwrap-check: FAIL: 2 lost W.L wraps in 1 files", 1, true), "counts them: " .. out)
	ok(out:find("git checkout origin/main -- <file>", 1, true), "names the way back: " .. out)
	local whole, good2 = check("--quiet")
	ok(not good2 and whole:find("unwrap-check: FAIL: 2 lost W.L wraps in 1 files", 1, true), "the whole check fails too, without --strict: " .. whole)
end)

test("unwrap-check: an uncommitted lost wrap fails too", function()
	fresh(BASE)
	put(FILE, 'add(false, W.L["Whoever clicks first summons."], { "I summon", run })\nadd(nil, "Crew")\n')
	local out, good = check()
	ok(not good and out:find('W.L["I summon"]', 1, true) and out:find("FAIL: 1 lost W.L wraps", 1, true), "working-tree edit fails: " .. out)
end)

test("unwrap-check: a text that is gone, moved into W.Lf, or unwrapped with the reason on its line is not a lost wrap", function()
	fresh(BASE)
	put(FILE, 'add(false, W.Lf("%s casts.", who), { "I summon", run }) -- not through W.L: the macro reads this label\nadd(nil, "Crew")\n')
	git("add -A")
	git("commit -q -m rework")
	local out, good = check()
	ok(good and out:find("unwrap-check: PASS", 1, true), "passes: " .. out)
end)

test("unwrap-check: its own checks pass, and quick-check.sh runs the lost-wrap check", function()
	local out, good = sh(py() .. ' "' .. native(tool) .. '" --self-test')
	ok(good and out:find("unwrap-check self-test: PASS", 1, true), "self-test: " .. out)
	local f = assert(io.open(T.dir .. "/../tools/quick-check.sh", "rb"))
	local text = f:read("*a")
	f:close()
	ok(text:find("tools/unwrap-check.py . --base $guardbase --lost-only", 1, true), "tools/quick-check.sh runs tools/unwrap-check.py --lost-only")
	-- the base: origin/main, but the long branch for work that goes into one (tools/branch-base.sh, tests/affected/shard_test.lua)
	ok(text:find('guardbase=$(bash tools/branch-base.sh "$since" 2>/dev/null); guardbase="${guardbase:-origin/main}"', 1, true), "against the branch the work goes into, else origin/main")
end)
