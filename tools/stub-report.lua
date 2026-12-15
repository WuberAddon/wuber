-- tools/stub-report.lua: WARNING ONLY. Counts the places where a test replaces one of Wuber's own functions.
--
--   lua5.1 tools/stub-report.lua [--base REF]     from the repository root; REF defaults to origin/main
--
-- A test that sets W.Faction to a function returning "Horde" (the real one says "H") passes while the addon is
-- broken. A stub that is needed says so, on its line or the line above:
--   -- stub: <what the real function returns, and why the fake game cannot do it>
-- The report prints how many stubs have no such comment (per folder), which of them this branch added, and how
-- many assignments replace the game's API (env.X). It has no list of known stubs and ALWAYS EXITS 0: it never
-- changes a gate's result. Pure Lua 5.1; runs git to list the test files. Tests: tests/tools/stub_report_test.lua.

local S = {}

-- the code with strings and comments blanked (same lines), and the comments that start on each line
local function strip(text)
	local out, comments, line, i, n = {}, {}, 1, 1, #text
	local function blank(to) -- text[i..to] leaves only its newlines
		for _ in text:sub(i, to):gmatch("\n") do out[#out + 1] = "\n"; line = line + 1 end
		i = to + 1
	end
	local function longEnd(at) -- the last byte of the long bracket that opens at 'at', or nil
		local eqs = text:match("^%[(=*)%[", at)
		if not eqs then return nil end
		local _, e = text:find("]" .. eqs .. "]", at + #eqs + 2, true)
		return e or n
	end
	while i <= n do
		local c = text:sub(i, i)
		if text:sub(i, i + 1) == "--" then
			local e = longEnd(i + 2) or ((text:find("\n", i, true) or n + 1) - 1)
			local alone = true -- nothing but blanks before it on its line
			for k = #out, 1, -1 do
				if out[k] == "\n" then break end
				if not out[k]:match("%s") then alone = false break end
			end
			comments[line] = { text = text:sub(i, e), alone = alone }
			blank(e)
		elseif c == '"' or c == "'" then
			local j = i + 1
			while j <= n do
				local d = text:sub(j, j)
				if d == "\\" then j = j + 2 elseif d == c or d == "\n" then break else j = j + 1 end
			end
			out[#out + 1] = '""'
			blank(math.min(j, n))
		elseif c == "[" and longEnd(i) then
			out[#out + 1] = '""'
			blank(longEnd(i))
		else
			out[#out + 1] = c
			if c == "\n" then line = line + 1 end
			i = i + 1
		end
	end
	return table.concat(out), comments
end

local function has(path, part) return ("." .. path .. "."):find("." .. part .. ".", 1, true) ~= nil end

-- { stubs = { {line, name, explained} }, env = { {line, name} } }
function S.scan(text)
	local code, comments = strip(text)
	local res, alias, line = { stubs = {}, env = {} }, {}, 0
	local function kind(path) -- "env": the game's API; "W": under the addon table; nil: a test's own table
		if has(path, "env") then return "env" end
		if has(path, "W") then return "W" end
		local head, rest = path:match("^([%a_][%w_]*)(.*)$")
		if rest ~= "" then return alias[head] end
	end
	local function explained(at)
		for _, l in ipairs({ at, at - 1 }) do
			local c = comments[l]
			-- the line above counts only when the comment has that line to itself (else it speaks for that line)
			if c and (l == at or c.alone) and c.text:match("^%-%-%s*stub:%s*%S") then return true end
		end
		return false
	end
	local function found(path)
		local k = (path:find("[%.:]")) and kind(path)
		if k == "env" then
			res.env[#res.env + 1] = { line = line, name = path }
		elseif k == "W" then
			res.stubs[#res.stubs + 1] = { line = line, name = path, explained = explained(line) }
		end
	end
	for l in (code .. "\n"):gmatch("([^\n]*)\n") do
		line = line + 1
		-- "local DR = a.W.Drive": DR.X is under the addon table too
		for name, value in l:gmatch("local%s+([%a_][%w_]*)%s*=%s*([%a_][%w_%.]*)") do
			local rest = l:match("local%s+" .. name .. "%s*=%s*[%a_][%w_%.]*%s*([^%s;]?)")
			alias[name] = (rest ~= "(" and rest ~= "[") and kind(value) or nil
		end
		for path in l:gmatch("([%a_][%w_%.]*)%s*=%s*function%f[^%w_]") do found(path) end
		for path in l:gmatch("%f[%w_]function%s+([%a_][%w_%.:]*)%s*%(") do found(path) end
	end
	return res
end

-- "git diff -U0" output -> { path = { line = true } } of the lines the branch added
function S.addedLines(diff)
	local added, path = {}, nil
	for l in (diff .. "\n"):gmatch("([^\n]*)\n") do
		local p = l:match("^%+%+%+ b/(.-)%s*$")
		if p then path = p; added[path] = added[path] or {} end
		local from, count = l:match("^@@ %-[%d,]+ %+(%d+),?(%d*) @@")
		if from and path then
			for i = tonumber(from), tonumber(from) + (tonumber(count) or 1) - 1 do added[path][i] = true end
		end
	end
	return added
end

local NAMED = 20 -- new stubs listed by name, at most

-- the report's lines. read(path) -> the file's text or nil; added: S.addedLines' table, true for a new file, or nil
function S.report(files, read, added)
	local bare, said, env, folders, order, new = 0, 0, 0, {}, {}, {}
	for _, path in ipairs(files) do
		local text = read(path)
		local res = text and S.scan(text)
		if res then
			env = env + #res.env
			for _, s in ipairs(res.stubs) do
				if s.explained then
					said = said + 1
				else
					bare = bare + 1
					local dir = path:match("^(.*)/") or "."
					if not folders[dir] then folders[dir] = 0; order[#order + 1] = dir end
					folders[dir] = folders[dir] + 1
					local a = added and added[path]
					if a == true or (a and a[s.line]) then new[#new + 1] = path .. ":" .. s.line .. " " .. s.name end
				end
			end
		end
	end
	table.sort(order, function(a, b)
		if folders[a] ~= folders[b] then return folders[a] > folders[b] end
		return a < b
	end)
	local per = {}
	for _, dir in ipairs(order) do per[#per + 1] = dir .. " " .. folders[dir] end
	local out = {
		("stub report (warning only, never fails a check): test stubs of Wuber's own functions: %d without a '-- stub:' comment, %d with one; game API assignments: %d"):format(bare, said, env),
		"stub report: without a comment, per folder: " .. (per[1] and table.concat(per, ", ") or "none"),
	}
	if added then
		out[#out + 1] = "stub report: added by this branch without one: " .. #new
			.. (new[1] and " (say what the real function returns and why the fake game cannot do it)" or "")
		for i = 1, math.min(#new, NAMED) do out[#out + 1] = "  " .. new[i] end
		if #new > NAMED then out[#out + 1] = "  ... and " .. (#new - NAMED) .. " more" end
	end
	return out
end

if ... == "--lib" then return S end

local function main()
	local base = "origin/main"
	for i, a in ipairs(arg or {}) do if a == "--base" then base = arg[i + 1] or base end end
	base = base:gsub("[^%w_%./%-]", "") -- it goes into a command line
	local function run(cmd)
		local p = assert(io.popen(cmd))
		local s = p:read("*a")
		p:close()
		return (s:gsub("\r", ""))
	end
	local function paths(cmd)
		local list = {}
		for l in run(cmd):gmatch("[^\n]+") do
			if l:match("_test%.lua$") then list[#list + 1] = l end
		end
		return list
	end
	local files = paths('git ls-files --cached --others --exclude-standard -- "tests/*.lua"')
	if not files[1] then print("stub report (warning only): no test files listed (not run from a git checkout?)") return end
	local added
	local from = run("git merge-base " .. base .. " HEAD"):match("%x+")
	if from then
		added = S.addedLines(run('git diff -U0 --no-color --no-ext-diff --src-prefix=a/ --dst-prefix=b/ ' .. from .. ' -- "tests/*.lua"'))
		for _, path in ipairs(paths('git ls-files --others --exclude-standard -- "tests/*.lua"')) do added[path] = true end
	end
	local function read(path)
		local f = io.open(path, "rb")
		if not f then return nil end
		local s = f:read("*a")
		f:close()
		return (s:gsub("\r\n", "\n"))
	end
	for _, l in ipairs(S.report(files, read, added)) do print(l) end
end

local okRun, err = pcall(main)
if not okRun then print("stub report (warning only): could not run: " .. tostring(err)) end
os.exit(0)
