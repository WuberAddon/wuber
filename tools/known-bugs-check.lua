-- tools/known-bugs-check.lua: checks docs/KNOWN-BUGS.md (the ledger of fixed bugs and the test that holds each).
-- guard: infra
--
--   lua5.1 tools/known-bugs-check.lua [ledger]      (from the repo root; exit 0 = fine, 1 = problems)
--
-- A ledger line starts with "KB-" and has five fields separated by " | ":
--   KB-nnn | source id | what the player saw | fixed in round | tests/x_test.lua :: exact test name
-- Fails on: a malformed line, a duplicated KB id, a test file that does not exist, a test name that is
-- not in that file (as "name"). The last field may be exactly "test not in this repo".
-- Library use: loadfile("tools/known-bugs-check.lua")("--lib") returns check(text, readFile) -> problems.
--
-- Closed-issue mode (every bug issue that was closed as fixed needs a test or a ledger line):
--   lua5.1 tools/known-bugs-check.lua --issues <file> [--tests <folder>] [--gaps <file>] [--version <x.y.z[-dev]>]
--   <file> is the output of:  gh issue list --state closed --limit 500 --json number,title,labels,stateReason
-- An issue counts when it has the label bug and was closed as COMPLETED. It is left out when it has a label duplicate, invalid, wontfix or
-- resolution:*, or a released:<version> label for a release that is already out (a number below the version in
-- Wuber/Wuber.toc; the same number counts as out only when the TOC has no -dev suffix). What is left must be named,
-- as #<number>, either in a line of docs/KNOWN-BUGS.md or in a Lua file under tests/, or listed in the gaps file
-- (tests/fixtures/closed-issue-gaps.txt: "<number><TAB><reason>", the reason is required). A gap whose issue now has a
-- test or a ledger line is reported as stale: delete that line.
-- Library use: loadfile("tools/known-bugs-check.lua")("--lib-issues") returns checkIssues(opts) -> problems, counted.
-- Lua 5.1; reads files only.

local NOTREPO = "test not in this repo"

local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

-- text: the ledger; readFile(path) -> contents or nil. Returns a list of problem strings.
local function check(text, readFile)
	local problems, seen, count = {}, {}, 0
	local n = 0
	for line in (text .. "\n"):gmatch("(.-)\r?\n") do
		n = n + 1
		if line:match("^KB%-") then
			count = count + 1
			local f, rest = {}, line
			for _ = 1, 4 do
				local a, b = rest:find(" | ", 1, true)
				if not a then break end
				f[#f + 1] = trim(rest:sub(1, a - 1))
				rest = rest:sub(b + 1)
			end
			f[#f + 1] = trim(rest)
			local id = f[1]
			if #f ~= 5 or f[2] == "" or f[3] == "" or f[4] == "" or f[5] == "" then
				problems[#problems + 1] = "line " .. n .. ": needs five fields (id | source | symptom | round | test)"
			elseif not id:match("^KB%-%d%d%d+$") then
				problems[#problems + 1] = "line " .. n .. ": bad id '" .. id .. "' (want KB-nnn)"
			else
				if seen[id] then
					problems[#problems + 1] = "line " .. n .. ": " .. id .. " is duplicated (first on line " .. seen[id] .. ")"
				end
				seen[id] = seen[id] or n
				local path, name = f[5]:match("^(.-) :: (.+)$")
				if f[5] ~= NOTREPO then
					if not path then
						problems[#problems + 1] = "line " .. n .. ": " .. id .. " last field must be 'file :: test name' or '" .. NOTREPO .. "'"
					else
						local body = readFile(path)
						if not body then
							problems[#problems + 1] = "line " .. n .. ": " .. id .. " test file does not exist: " .. path
						elseif not body:find('"' .. name .. '"', 1, true) and not body:find("'" .. name .. "'", 1, true) then
							problems[#problems + 1] = "line " .. n .. ": " .. id .. " test name not found in " .. path .. ": " .. name
						end
					end
				end
			end
		end
	end
	return problems, count
end


-- ---------------------------------------------------------------------------------------------------------------
-- Closed-issue mode.

-- A small JSON reader (the shape gh prints: arrays, objects, strings, numbers, true/false/null).
local function jsonDecode(s)
	local pos = 1
	local function skip() pos = s:find("[^ \t\r\n]", pos) or #s + 1 end
	local value
	local function str()
		local out, i = {}, pos + 1
		while true do
			local c = s:sub(i, i)
			if c == "" then error("unterminated string") end
			if c == '"' then pos = i + 1 return table.concat(out) end
			if c == "\\" then
				local n = s:sub(i + 1, i + 1)
				local map = { n = "\n", t = "\t", r = "\r", b = "\b", f = "\f" }
				if n == "u" then
					local code = tonumber(s:sub(i + 2, i + 5), 16) or 63
					out[#out + 1] = code < 128 and string.char(code) or "?"
					i = i + 6
				else
					out[#out + 1] = map[n] or n
					i = i + 2
				end
			else
				out[#out + 1] = c
				i = i + 1
			end
		end
	end
	function value()
		skip()
		local c = s:sub(pos, pos)
		if c == "{" then
			local t = {}
			pos = pos + 1
			skip()
			if s:sub(pos, pos) == "}" then pos = pos + 1 return t end
			while true do
				skip()
				local k = str()
				skip()
				if s:sub(pos, pos) ~= ":" then error("expected : at " .. pos) end
				pos = pos + 1
				t[k] = value()
				skip()
				local d = s:sub(pos, pos)
				pos = pos + 1
				if d == "}" then return t end
				if d ~= "," then error("expected , or } at " .. pos) end
			end
		elseif c == "[" then
			local t = {}
			pos = pos + 1
			skip()
			if s:sub(pos, pos) == "]" then pos = pos + 1 return t end
			while true do
				t[#t + 1] = value()
				skip()
				local d = s:sub(pos, pos)
				pos = pos + 1
				if d == "]" then return t end
				if d ~= "," then error("expected , or ] at " .. pos) end
			end
		elseif c == '"' then
			return str()
		else
			local lit = s:match("^[%w%.%+%-]+", pos)
			if not lit then error("bad json at " .. pos) end
			pos = pos + #lit
			if lit == "true" then return true elseif lit == "false" then return false elseif lit == "null" then return nil end
			return tonumber(lit) or error("bad literal " .. lit)
		end
	end
	local v = value()
	return v
end

local function versionParts(v)
	local a, b, c = tostring(v or ""):match("(%d+)%.(%d+)%.(%d+)")
	if not a then return nil end
	return { tonumber(a), tonumber(b), tonumber(c) }
end

-- -1, 0, 1 for a < b, a == b, a > b (both lists of three numbers)
local function versionCmp(a, b)
	for i = 1, 3 do
		if a[i] ~= b[i] then return a[i] < b[i] and -1 or 1 end
	end
	return 0
end

local LEFT_OUT = { duplicate = true, invalid = true, wontfix = true }

-- opts: issuesText (gh json), ledgerText, testTexts (list of file contents), gapsText, tocVersion ("2.4.4-dev").
-- Returns problems (list of strings) and how many closed bug issues were checked.
local function checkIssues(opts)
	local problems, checked = {}, 0
	local okj, issues = pcall(jsonDecode, opts.issuesText or "")
	if not okj or type(issues) ~= "table" then
		return { "the issues file is not the JSON gh prints: " .. tostring(issues) }, 0
	end
	local tocv = versionParts(opts.tocVersion)
	local tocDev = tostring(opts.tocVersion or ""):find("-", 1, true) ~= nil
	local function released(label)
		local v = versionParts(label:match("^released:v?(.+)$"))
		if not v or not tocv then return false end
		local c = versionCmp(v, tocv)
		return c < 0 or (c == 0 and not tocDev)
	end

	local named = {}
	local function scan(text)
		for n in (text or ""):gmatch("#(%d+)") do named[tonumber(n)] = true end
	end
	scan(opts.ledgerText)
	for _, t in ipairs(opts.testTexts or {}) do scan(t) end

	local gaps = {}
	local gn = 0
	for line in ((opts.gapsText or "") .. "\n"):gmatch("(.-)\r?\n") do
		gn = gn + 1
		if line:match("%S") and not line:match("^%s*#") then
			local num, reason = line:match("^%s*(%d+)\t(.*)$")
			if not num then
				problems[#problems + 1] = "gaps line " .. gn .. ": want '<issue number><TAB><reason>'"
			elseif not reason:match("%S") then
				problems[#problems + 1] = "gaps line " .. gn .. ": #" .. num .. " needs a reason"
			else
				gaps[tonumber(num)] = gn
			end
		end
	end

	local uncovered = {}
	for _, issue in ipairs(issues) do
		local exempt = issue.stateReason ~= "COMPLETED"
		local isBug = false
		for _, l in ipairs(issue.labels or {}) do
			local name = tostring(l.name or l)
			if name == "bug" then isBug = true end
			if LEFT_OUT[name] or name:match("^resolution:") or released(name) then exempt = true end
		end
		if isBug and not exempt then
			checked = checked + 1
			local n = issue.number
			if named[n] then
				if gaps[n] then
					problems[#problems + 1] = "gaps line " .. gaps[n] .. ": #" .. n .. " now has a test or a ledger line: delete the gap"
				end
			elseif not gaps[n] then
				uncovered[#uncovered + 1] = n
			end
		end
	end
	table.sort(uncovered)
	for _, n in ipairs(uncovered) do
		problems[#problems + 1] = "#" .. n .. " was closed as fixed but no KNOWN-BUGS line or test names it (add the id #" .. n .. " to a ledger line or a test, or list it with a reason in the gaps file)"
	end
	return problems, checked
end

if (...) == "--lib-issues" then return checkIssues end

if (...) == "--lib" then return check end

local function reader(path)
	local fh = io.open(path, "rb")
	if not fh then return nil end
	local s = fh:read("*a")
	fh:close()
	return s
end

local function flag(name)
	for i = 1, #(arg or {}) do if arg[i] == name then return arg[i + 1] end end
end

if flag("--issues") then
	local issuesText = reader(flag("--issues"))
	if not issuesText then
		io.stderr:write("known-bugs-check: cannot read " .. flag("--issues") .. "\n")
		os.exit(1)
	end
	local testsDir = flag("--tests") or "tests"
	local testTexts = {}
	local windows = package.config:sub(1, 1) == "\\"
	local cmd = windows and ('dir /s /b "' .. testsDir:gsub("/", "\\") .. '\\*.lua" 2>nul') or ('find "' .. testsDir .. '" -name "*.lua" 2>/dev/null')
	local p = io.popen(cmd)
	if p then
		for path in p:read("*a"):gmatch("[^\r\n]+") do
			if not path:find("[/\\]out[/\\]") then testTexts[#testTexts + 1] = reader(path) or "" end
		end
		p:close()
	end
	local toc = reader("Wuber/Wuber.toc") or ""
	local problems, checked = checkIssues({
		issuesText = issuesText,
		ledgerText = reader("docs/KNOWN-BUGS.md"),
		testTexts = testTexts,
		gapsText = reader(flag("--gaps") or "tests/fixtures/closed-issue-gaps.txt"),
		tocVersion = flag("--version") or toc:match("## Version:%s*(%S+)"),
	})
	for _, line in ipairs(problems) do print(line) end
	print(("known-bugs-check: %d closed bug issues checked, %d problems"):format(checked, #problems))
	os.exit(#problems == 0 and 0 or 1)
end

local ledger = arg and arg[1] or "docs/KNOWN-BUGS.md"
local text = reader(ledger)
if not text then
	io.stderr:write("known-bugs-check: cannot read " .. ledger .. "\n")
	os.exit(1)
end
local problems, count = check(text, reader)
for _, p in ipairs(problems) do print(p) end
print(("known-bugs-check: %d entries, %d problems"):format(count, #problems))
os.exit(#problems == 0 and 1 - 1 or 1)
