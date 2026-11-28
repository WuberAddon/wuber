-- Tests of tools/known-bugs-check.lua --issues: every bug issue closed as fixed is named by a test or a ledger line,
-- or listed with a reason in tests/fixtures/closed-issue-gaps.txt. Offline: the issues come in as gh's JSON text.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- (on an older tool, which has no such mode, it would run as a program and exit: that must be a failing test, not a dead run)
local check
do
	local realExit = os.exit
	os.exit = function() error("tools/known-bugs-check.lua has no --lib-issues mode") end
	local chunk = loadfile(T.dir .. "/../tools/known-bugs-check.lua")
	local okLoad, lib = pcall(chunk or function() error("tools/known-bugs-check.lua is missing") end, "--lib-issues")
	os.exit = realExit
	check = okLoad and type(lib) == "function" and lib or function() error("tools/known-bugs-check.lua has no --lib-issues mode") end
end

local function issue(n, reason, labels)
	local l = {}
	for _, name in ipairs(labels or { "bug" }) do l[#l + 1] = '{"name":"' .. name .. '"}' end
	return ('{"number":%d,"stateReason":"%s","labels":[%s],"title":"x"}'):format(n, reason or "COMPLETED", table.concat(l, ","))
end
local function run(issues, o)
	o = o or {}
	return check({ issuesText = "[" .. table.concat(issues, ",") .. "]", ledgerText = o.ledger or "", testTexts = o.tests or {},
		gapsText = o.gaps or "", tocVersion = o.toc or "2.4.4-dev" })
end

-- guard: infra (a tool test; the mode is new)
test("closed issues: a bug closed as fixed that no test or ledger line names fails, and says its number", function()
	local p, n = run({ issue(7) })
	eq(n, 1)
	eq(#p, 1)
	ok(p[1]:find("#7 ", 1, true), p[1])
end)

-- guard: infra
test("closed issues: a ledger line or a test that names #N covers it, and #7 does not cover #70", function()
	eq(#run({ issue(7) }, { ledger = "KB-001 | #7 | a thing | r1 | test not in this repo" }), 0)
	eq(#run({ issue(7) }, { tests = { "te" .. 'st("KB-001 #7 a thing", function() end)' } }), 0)
	eq(#run({ issue(7) }, { ledger = "KB-001 | #70 | a thing | r1 | test not in this repo" }), 1)
end)

-- guard: infra
test("closed issues: not completed, duplicate, invalid, wontfix, resolution: labels and non-bug issues are left out", function()
	local p, n = run({ issue(1, "NOT_PLANNED"), issue(2, nil, { "bug", "duplicate" }), issue(3, nil, { "bug", "invalid" }),
		issue(4, nil, { "bug", "wontfix" }), issue(5, nil, { "bug", "resolution:by-design" }), issue(6, nil, { "documentation" }) })
	eq(#p, 0, table.concat(p, "; "))
	eq(n, 0)
end)

-- guard: infra
test("closed issues: a released:<version> label exempts the issue only for a release that is already out", function()
	local out = { issue(1, nil, { "bug", "released:v2.4.3" }), issue(2, nil, { "bug", "released:2.4.1" }) }
	eq(#run(out, { toc = "2.4.4-dev" }), 0)
	eq(#run({ issue(3, nil, { "bug", "released:v2.4.4" }) }, { toc = "2.4.4-dev" }), 1, "2.4.4 is not out while the TOC says 2.4.4-dev")
	eq(#run({ issue(3, nil, { "bug", "released:v2.4.4" }) }, { toc = "2.4.4" }), 0, "2.4.4 is out once the TOC says 2.4.4")
	eq(#run({ issue(3, nil, { "bug", "released:v2.5.0" }) }, { toc = "2.4.4" }), 1, "a later release is not out")
end)

-- guard: infra
test("closed issues: a gap with a reason covers the issue; a gap with no reason, or a bad line, fails", function()
	eq(#run({ issue(7) }, { gaps = "7\tfixed before the check existed" }), 0)
	local p = run({ issue(7) }, { gaps = "7\t" })
	ok(#p >= 1 and p[1]:find("needs a reason", 1, true), table.concat(p, "; "))
	local q = run({}, { gaps = "seven because" })
	eq(#q, 1)
	eq(#run({ issue(7) }, { gaps = "# comment\n\n7\tfine" }), 0)
end)

-- guard: infra
test("closed issues: a gap whose issue now has a test is reported as stale", function()
	local p = run({ issue(7) }, { gaps = "7\tfixed before the check existed", tests = { "-- #7" } })
	eq(#p, 1)
	ok(p[1]:find("delete the gap", 1, true), p[1])
end)

-- guard: infra
test("closed issues: text that is not gh's JSON fails with one problem", function()
	local p = check({ issuesText = "not json", tocVersion = "2.4.4" })
	eq(#p, 1)
	ok(p[1]:find("not the JSON", 1, true), p[1])
end)

-- guard: infra
test("closed issues: the JSON reader takes gh's real shape (escapes, nested labels, null, numbers)", function()
	local text = '[{"number":12,"title":"a \\"quoted\\" \\u00e9 line\\n","stateReason":"COMPLETED","labels":[{"id":"x","name":"bug","color":"fff"}],"x":null,"y":-1.5e2,"z":[true,false]}]'
	local p, n = check({ issuesText = text, tocVersion = "2.4.4" })
	eq(n, 1)
	eq(#p, 1)
end)

-- guard: infra
test("closed issues: the shipped gaps file is well formed (every line has a number and a reason)", function()
	local fh = assert(io.open(T.dir .. "/fixtures/closed-issue-gaps.txt", "rb"))
	local text = fh:read("*a")
	fh:close()
	local p = check({ issuesText = "[]", gapsText = text, tocVersion = "2.4.4" })
	eq(#p, 0, table.concat(p, "; "))
end)
