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
-- Output, one per line:
--   mode=fast | mode=full
--   reason=<why full, or what fast covers>
--   part=<folder>/<name>_test     (fast: each new test, for run.lua --files=)
--   doc=<path>                    (fast: each changed Markdown file; the caller runs the test files that name it)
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
	local parts, docs, why, layout, n = {}, {}, nil, false, 0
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
					local kind, extra = P.classify(status, path, folders, notAuto)
					if kind == "part" then parts[#parts + 1] = extra
					elseif kind == "doc" then docs[#docs + 1] = path
					elseif not why then why = extra end
				end
			end
		end
	end
	local r = { parts = parts, docs = docs, layout = layout, files = n }
	if why then r.mode, r.reason = "full", why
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
	if r.mode == "fast" then
		for _, p in ipairs(r.parts) do print("part=" .. p) end
		for _, d in ipairs(r.docs) do print("doc=" .. d) end
	else
		print("layout=" .. (r.layout and "run" or "skip"))
	end
end
return P
