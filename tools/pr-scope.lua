-- tools/pr-scope.lua: which gate a branch needs, read from what it changed (Lua 5.1). Used by tools/pr-checks.sh.
--
--   git diff --name-status -M <base>...HEAD | lua5.1 tools/pr-scope.lua --folders=<a,b,...> [--not-auto=<a,b,...>]
--
-- Input lines: "<status><TAB><path>" (A added, M changed, D deleted, R100<TAB>old<TAB>new renamed ...); untracked files come in as "A".
-- --folders: the folders of tests/ on the base (git ls-tree -d --name-only <base>:tests); --not-auto: run.lua's NOT_AUTO folders
-- (the ones run.lua does not load file by file).
-- The FAST gate (check.lua, the new tests 3 times, the click ratchet, scrub) is enough when the branch can change no other test's result
-- except through shared state, which the hosted full suite on the pull request catches. That holds when every changed path is
--   * a NEW test file tests/<folder>/<name>_test.lua in a folder that already exists on the base and that run.lua loads by itself, or
--   * a Markdown file outside Wuber/ and lab/ (the tests that name it are run too: see "doc=" below).
-- Anything else (a file under Wuber/ or lab/, tools/, .github/, a changed, renamed or deleted test, test machinery, a new tests folder)
-- needs the FULL gate.
-- SMALL (the maintainer, 3 Dec 2026: "skip for small things"): no local gate beyond the scrub check, the hosted checks and main's
-- own hosted full suite are the safety net. Every changed path is added or modified (no delete or rename) and is one of
--   * Markdown or other docs outside Wuber/, tests/ and .github/ (not the rule files AGENTS.md, CLAUDE.md, GEMINI.md, CONTRIBUTING.md),
--   * a release/ text file (.md, .txt, .html; release/changes/*.md included),
--   * anything under lab/ (the developer-only Lab),
--   * a NEW test file in an existing tests/ folder that run.lua loads by itself (the same rule as the fast gate),
--   * a tools/ script that is NOT gate or CI machinery (GATE below).
-- Doubt = not small. tools/pr-gate-check.py has the same rule in Python (its tests compare the two).
-- Output, one per line:
--   mode=small | mode=fast | mode=full
--   reason=<why full, or what fast covers>
--   part=<folder>/<name>_test     (fast and small: each new test, for run.lua --files=)
--   doc=<path>                    (fast and small: each changed Markdown file; the caller runs the test files that name it)
--   layout=run | layout=skip      (full: skip when nothing the layout check draws or runs on changed)
local args = { ... }
local folders, notAuto = {}, {}
local function list(s, into) for w in s:gmatch("[^,%s]+") do into[w] = true end end
for _, a in ipairs(args) do
	if a == "--help" or a == "-h" then
		io.write("pr-scope: git diff --name-status -M <base>...HEAD | lua5.1 tools/pr-scope.lua --folders=a,b [--not-auto=a,b]\n")
		os.exit(0)
	end
	local v = a:match("^%-%-folders=(.*)$")
	if v then list(v, folders) end
	v = a:match("^%-%-not%-auto=(.*)$")
	if v then list(v, notAuto) end
end

local P = {}
-- paths whose change can move what the layout check sees (the addon, the check itself, the fake game it draws with)
local LAYOUT = { "^Wuber/", "^tools/layout%-check%.lua$", "^tools/preview/", "^tests/layout/", "^tests/preview/", "^tests/harness", "^tests/lib/", "^tests/fixtures/" }
function P.layoutTouched(path)
	for _, pat in ipairs(LAYOUT) do if path:find(pat) then return true end end
	return false
end

-- gate and CI machinery under tools/: a change here is never small
local GATE = {
	"^tools/pr%-checks%.sh$", "^tools/quick%-check%.", "^tools/ci%-shard%.sh$", "^tools/ci%-scope%.py$", "^tools/test_ci_", "^tools/ci%-overflow/", "^tools/suite[%w%-]*%.sh$", "^tools/fresh%-suite%.sh$",
	"^tools/cpu%-friendly%.sh$", "^tools/check%.lua$", "^tools/forbidden%.lua$", "^tools/taint%.lua$", "^tools/pr%-scope%.lua$",
	"^tools/pr%-gate%-check%.py$", "^tools/arch%-guard%.lua$", "^tools/unwrap%-check%.py$", "^tools/click%-ratchet%.lua$",
	"^tools/quick%-select%.lua$", "^tools/tests%-for%.lua$", "^tools/coverage%-map%.lua$", "^tools/map%.lua$", "^tools/layout%-check%.lua$",
	"^tools/contract%-check%.py$", "^tools/release%-text%-check%.py$", "^tools/[^/]*%.txt$", "^tools/i18n/", "^tools/preview/",
	"^tools/hooks/", "^tools/test_pr_", "^tools/scrub", "^tools/make%-baseline%.sh$", "^tools/gates%.lua$", "^tools/update%-gates%.",
	"^tools/text%-scope%.sh$", "^tools/release%.sh$", "^tools/release%.ps1$", "^tools/branch%-base%.sh$", "^tools/affected/",
	"^tools/safety%-list%-check%.py$", "^tools/test_safety_list_check%.py$",
}
local RULES = { ["AGENTS.md"] = true, ["CLAUDE.md"] = true, ["GEMINI.md"] = true, ["CONTRIBUTING.md"] = true }
local CODE = { lua = true, py = true, sh = true, js = true, ps1 = true, cmd = true, bat = true, toc = true, xml = true }

-- one changed path: true when it is small, else false plus why
function P.small(status, path, folders, notAuto)
	local s = status:sub(1, 1)
	if s ~= "A" and s ~= "M" then return false, "deletes or renames " .. path end
	if path:find("^Wuber/") or path:find("^%.github/") or path:find("^scrub") then return false, "gate or addon file: " .. path end
	if RULES[path] then return false, "a rule file (it can change what the gates do): " .. path end
	if path:find("^lab/") then return true end
	if path:find("^tests/") then
		local folder = path:match("^tests/([%w_]+)/[%w_]+_test%.lua$")
		if folder and s == "A" and folders[folder] and not notAuto[folder] then return true end
		return false, "test machinery or an existing test: " .. path
	end
	if path:find("^tools/") then
		for _, pat in ipairs(GATE) do if path:find(pat) then return false, "gate or CI machinery: " .. path end end
		return true
	end
	local ext = (path:match("%.([%w]+)$") or ""):lower()
	if path:find("^release/") then
		if ext == "md" or ext == "txt" or ext == "html" then return true end
		return false, "not a release text file: " .. path
	end
	if ext == "md" then return true end
	if path:find("^docs/") and not CODE[ext] then return true end
	return false, "not a docs, release text, lab, new test or tools file: " .. path
end

-- one changed path: "part", "doc" or nil plus the reason it needs the full gate
function P.classify(status, path, folders, notAuto)
	local s = status:sub(1, 1)
	if path:find("^Wuber/") or path:find("^lab/") then return nil, "changes addon code: " .. path end
	if path:match("%.md$") and s ~= "D" and s ~= "R" then return "doc" end
	local folder, name = path:match("^tests/([%w_]+)/([%w_]+_test)%.lua$")
	if folder then
		if s ~= "A" then return nil, "changes an existing test (" .. status .. "): " .. path end
		if notAuto[folder] then return nil, "a test in a folder run.lua loads by name: " .. path end
		if not folders[folder] then return nil, "a new tests folder: " .. path end
		return "part", folder .. "/" .. name
	end
	return nil, (s == "A" and "adds " or "changes ") .. path
end

function P.decide(lines, folders, notAuto)
	local parts, docs, why, layout, n, notSmall = {}, {}, nil, false, 0, nil
	for _, line in ipairs(lines) do
		local f = {}
		for x in (line:gsub("\r$", "") .. "\t"):gmatch("([^\t]*)\t") do f[#f + 1] = x end
		local status = f[1] or ""
		if status ~= "" then
			-- a rename or copy names old and new path: both count
			local paths = (status:find("^[RC]") and { f[2], f[3] }) or { f[2] }
			for _, path in ipairs(paths) do
				if path and path ~= "" then
					path = path:gsub("\\", "/")
					n = n + 1
					if P.layoutTouched(path) then layout = true end
					local sm, swhy = P.small(status, path, folders, notAuto)
					if not sm and not notSmall then notSmall = swhy end
					local kind, extra = P.classify(status, path, folders, notAuto)
					if kind == "part" then parts[#parts + 1] = extra
					elseif kind == "doc" then docs[#docs + 1] = path
					elseif not why then why = extra end
				end
			end
		end
	end
	local r = { parts = parts, docs = docs, layout = layout, files = n, notSmall = notSmall }
	r.fastOk = (why == nil and n > 0)
	if n > 0 and not notSmall then r.mode, r.reason = "small", n .. " small file(s): docs, release text, lab, new tests or tools scripts"
	elseif why then r.mode, r.reason = "full", why
	elseif n == 0 then r.mode, r.reason = "full", "no change found against the base"
	else r.mode, r.reason = "fast", #parts .. " new test file(s), " .. #docs .. " Markdown file(s), nothing else" end
	return r
end

if arg and arg[0] and arg[0]:match("pr%-scope%.lua$") then
	local lines = {}
	for line in io.lines() do lines[#lines + 1] = line end
	local r = P.decide(lines, folders, notAuto)
	print("mode=" .. r.mode)
	print("reason=" .. r.reason)
	-- small: may the stricter fast gate run instead (--mode fast)? small branches with no new test, lab or tools file are fast too
	if r.mode == "small" then print("fast=" .. (r.fastOk and "yes" or "no")) end
	if r.mode ~= "full" then
		for _, p in ipairs(r.parts) do print("part=" .. p) end
		for _, d in ipairs(r.docs) do print("doc=" .. d) end
	else
		print("layout=" .. (r.layout and "run" or "skip"))
	end
end
return P
