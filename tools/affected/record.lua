-- tools/affected/record.lua: runs tests/run.lua and writes down what each test file used, for tools/affected/select.lua.
--
--   lua5.1 tools/affected/record.lua --out=<file> [--shard K/N | --files=a,b]     from the repository root
--   (all of it, joined: bash tools/affected/build-map.sh)
--
-- For every test file ("part", as in tests/run.lua --files=) it records:
--   * the functions of the addon and of the Lab (Wuber/, lab/) that ran while it ran, the start of every game window included:
--     tools/affected/chunks.lua puts a marker at the start of each function, on the same line;
--   * every other file it opened to read (a fixture, a document, a tool, an addon file read as text), every file it looked for
--     and did not find, and every folder it listed (H.listFiles);
--   * "spawns": it started another program (io.popen, os.execute), whose reading nobody sees;
--   * "measures": it looked at memory, processor time or the debug hook, which any change to the addon can move;
--   * "unsure": one of its tests failed or was pending under the markers, so its list may be short.
-- Test machinery is every file the fake game reads for itself, every file loaded while no test runs, and every file that comes
-- through require (which hands the first copy to everybody): a change to it means every test. A helper (tests/<folder>/lib.lua)
-- can keep what it read for the next part in the same process, so what a helper read is written down for the helper too ("helper"
-- lines), and select.lua gives it to every part that names the helper.
-- The run itself proves nothing: its passes and failures count for no gate.
-- Lua 5.1. The game's rules are in tests/harness.lua; nothing here changes what a test sees, except its own size and speed.

local out, rest = nil, {}
for _, a in ipairs(arg or {}) do
	if a:match("^%-%-out=") then out = a:sub(7) else rest[#rest + 1] = a end
end
assert(out, "record: --out=<file> is needed")
local root = ((arg[0] or ""):gsub("\\", "/"):match("^(.*)/tools/affected/[^/]*$")) or "."
local C = dofile(root .. "/tools/affected/chunks.lua")

local real = { open = io.open, lines = io.lines, popen = io.popen, execute = os.execute, loadfile = loadfile, loadstring = loadstring,
	require = require, dofile = dofile, collectgarbage = collectgarbage, clock = os.clock, sethook = debug.sethook, exit = os.exit,
	print = print, getinfo = debug.getinfo, getenv = os.getenv }

---------------------------------------------------------------------------
-- Names: every path from the repository root, "/" between folders, "a/../" taken out; nil outside it
---------------------------------------------------------------------------
local WINDOWS = package.config:sub(1, 1) == "\\"
local cwd
do
	local p = real.popen(WINDOWS and "cd" or "pwd")
	cwd = p and p:read("*l") or ""
	if p then p:close() end
	cwd = cwd:gsub("\\", "/"):gsub("%s+$", "")
end
local function norm(path)
	path = tostring(path):gsub("\\", "/")
	if WINDOWS and path:match("^/%a/") then path = path:sub(2, 2) .. ":" .. path:sub(3) end
	local a, b = path, cwd .. "/"
	if WINDOWS then a, b = a:lower(), b:lower() end
	if a:sub(1, #b) == b then path = path:sub(#b + 1) end
	if path:match("^/") or path:match("^%a:") then return nil end
	if root ~= "." and path:sub(1, #root + 1) == root .. "/" then path = path:sub(#root + 2) end
	local parts = {}
	for p in path:gmatch("[^/]+") do
		if p == ".." then
			if #parts == 0 then return nil end
			parts[#parts] = nil
		elseif p ~= "." then parts[#parts + 1] = p end
	end
	return table.concat(parts, "/")
end
-- what a run leaves behind is nobody's input
local function ignored(rel) return rel == nil or rel == "" or rel:find("^tests/out/") or rel == "tests/out" or rel:find("^%.git/") end
local function isAddon(rel) return rel and C.isAddon(rel) or false end

---------------------------------------------------------------------------
-- What the part now running used
---------------------------------------------------------------------------
local function fresh() return { ran = {}, read = {}, miss = {}, there = {}, list = {}, tests = 0 } end
local parts, order = {}, {}
local machinery = {} -- file -> true
local helpers = {} -- a Lua file of tests/ or tools/ that is no part -> what was read while its code was on the stack
local inTest = false -- one of tests/run.lua's own tests runs
local idle = fresh() -- while no part runs: the tests written in tests/run.lua itself ("run")
local cur, curName = idle, nil
parts.run, order[1] = idle, "run"
string.__ran = idle.ran -- the markers' table (chunks.lua)

local function callerFile(level)
	local i = real.getinfo(level + 1, "S")
	return i and tostring(i.source):gsub("\\", "/") or ""
end
local function byGame(level) return callerFile(level + 1):find("tests/harness%.lua$") ~= nil end
local function byRunner(level)
	local f = callerFile(level + 1)
	return f:find("tests/run%.lua$") or f:find("tests/lib/shard%.lua$") or f:find("tests/harness%.lua$") or f:find("^@Wuber/") or f:find("/Wuber/")
end
local relOf = {} -- a chunk's source -> its path from the root, or false
-- the helpers whose code is on the stack now
local function eachHelper(fn)
	local level = 3
	while true do
		local i = real.getinfo(level, "S")
		if not i then return end
		local rel = relOf[i.source]
		if rel == nil then
			rel = i.source:sub(1, 1) == "@" and norm(i.source:sub(2)) or false
			if rel and not (rel:find("^tests/") or rel:find("^tools/")) then rel = false end
			if rel and (rel:find("^tests/run%.lua$") or rel:find("^tests/harness%.lua$") or rel:find("^tools/affected/")) then rel = false end
			relOf[i.source] = rel
		end
		if rel and not parts[C.partOf(rel) or ""] then
			helpers[rel] = helpers[rel] or fresh()
			fn(helpers[rel])
		end
		level = level + 1
	end
end
-- a file read (kind "read"), found when asked for ("there"), looked for in vain ("miss") or a folder listed ("list")
local function note(kind, rel, shared)
	if ignored(rel) then return end
	cur[kind][rel] = true
	if shared and kind == "read" then machinery[rel] = true end
	eachHelper(function(h) h[kind][rel] = true end)
end
local function flag(name)
	cur[name] = true
	eachHelper(function(h) h[name] = true end)
end
-- no part runs, and no test of tests/run.lua either: what is read now is there for every test
local function outside() return curName == nil and not inTest end

-- the addon's functions, numbered over all files; a file is cut once for each text of it
local funcs, cut = {}, {} -- funcs[id] = { file, hash }
local function instrumented(rel, text)
	local k = rel .. "\0" .. text
	local hit = cut[k]
	if not hit then
		local first = #funcs + 1
		local code, list = C.instrument(text, first)
		for _, f in ipairs(list) do funcs[#funcs + 1] = { rel, f.hash } end
		hit = { code = code, first = first, n = #list }
		cut[k] = hit
	end
	return hit.code
end
local onDisk = {}
local function textOf(rel)
	if onDisk[rel] == nil then
		local f = real.open(root .. "/" .. rel, "r")
		onDisk[rel] = f and f:read("*a") or false
		if f then f:close() end
	end
	return onDisk[rel]
end

---------------------------------------------------------------------------
-- The ways a test reaches a file or another program
---------------------------------------------------------------------------
local existsFn -- H.exists
io.open = function(path, mode, ...)
	local f, err, code = real.open(path, mode, ...)
	if mode == nil or tostring(mode):find("^r") then
		local rel = norm(path)
		-- the fake game reading an addon file to load it is not a test reading its text: the markers say what ran
		if not (isAddon(rel) and byGame(2)) then
			if existsFn and real.getinfo(2, "f").func == existsFn then
				-- H.exists only asks whether a file is there (every picture a screen draws), and the fake game asks once a process
				-- (Linux opens a folder like a file, and only reading it fails: the folder is no file a test found)
				local one, why = nil, nil
				if f then one, why = f:read(1) f:seek("set", 0) end
				if one or not why then note(f and "there" or "miss", rel) end
			else
				-- an addon file read by the fake game's own set-up (tests/fixtures/alpha-known.txt): select.lua holds those lines
				note(f and "read" or "miss", rel, not isAddon(rel) and (byGame(2) or outside()))
			end
		end
	end
	return f, err, code
end
io.lines = function(path, ...)
	if path ~= nil then note("read", norm(path), outside()) end
	return real.lines(path, ...)
end
io.popen = function(...)
	if not byRunner(2) then flag("spawns") end
	return real.popen(...)
end
os.execute = function(...)
	if not byRunner(2) then flag("spawns") end
	return real.execute(...)
end
local function load_(path, byGameCode)
	if path == nil then return real.loadfile() end
	local rel = norm(path)
	if isAddon(rel) then
		local f = real.open(path, "r")
		if f then
			local text = f:read("*a")
			f:close()
			local ok, code = pcall(instrumented, rel, text)
			if ok then return real.loadstring(code, "@" .. path) end -- (a file that does not parse: the real loader says why)
		end
		note(f and "read" or "miss", rel)
	else note("read", rel, byGameCode or outside()) end
	return real.loadfile(path)
end
dofile = function(path)
	local chunk, err = load_(path, byGame(2))
	if not chunk then error(err, 0) end
	return chunk()
end
-- an addon file whose text a test changed first (client.rewrite) is compiled from a string
loadstring = function(text, name, ...)
	local rel = type(name) == "string" and name:sub(1, 1) == "@" and norm(name:sub(2)) or nil
	if isAddon(rel) and type(text) == "string" then
		if text:gsub("\r\n", "\n") ~= (textOf(rel) or "") then note("read", rel) end -- its functions are not the file's: the whole file counts
		local ok, code = pcall(instrumented, rel, text)
		if ok then return real.loadstring(code, name, ...) end
	end
	return real.loadstring(text, name, ...)
end
require = function(name, ...)
	if package.loaded[name] == nil and type(name) == "string" then
		for t in package.path:gmatch("[^;]+") do
			local path = t:gsub("%?", (name:gsub("%.", "/")))
			local f = real.open(path, "rb")
			if f then
				f:close()
				local rel = norm(path)
				if not ignored(rel) then machinery[rel] = true end
				break
			end
		end
	end
	local H = real.require(name, ...)
	if name == "harness" and type(H) == "table" and not H.affectedListing then
		H.affectedListing = true
		local listFiles = H.listFiles
		H.listFiles = function(dir, ext)
			local rel = norm(dir)
			-- (tests/run.lua looking for test files: select.lua finds new ones itself)
			if rel and not (outside() and rel:find("^tests")) then note("list", rel .. "|" .. (ext or "")) end
			return listFiles(dir, ext)
		end
		existsFn = H.exists
		local started = H.onTestStart
		H.onTestStart = function(name)
			inTest = true
			if started then return started(name) end
		end
	end
	return H
end
collectgarbage = function(opt, ...)
	if opt == "count" and not byRunner(2) then flag("measures") end
	return real.collectgarbage(opt, ...)
end
os.clock = function()
	if not byRunner(2) then flag("measures") end
	return real.clock()
end
debug.sethook = function(...)
	if not byRunner(2) then flag("measures") end
	return real.sethook(...)
end

---------------------------------------------------------------------------
-- Which part runs: tests/run.lua loads each with loadfile and calls it; its tests run at once, inside that call
---------------------------------------------------------------------------
loadfile = function(path, ...)
	local by = callerFile(2)
	local rel = norm(path)
	local part = curName == nil and by:find("tests/run%.lua$") and rel and C.partOf(rel)
	if part then
		local chunk, err = real.loadfile(path, ...)
		if not chunk then return chunk, err end
		return function(...)
			local before, beforeName = cur, curName
			if not parts[part] then parts[part] = fresh() order[#order + 1] = part end
			cur, curName = parts[part], part
			string.__ran = cur.ran
			cur.read[rel] = true
			inTest = false
			local r = { pcall(chunk, ...) }
			cur, curName = before, beforeName
			string.__ran = cur.ran
			if not r[1] then error(r[2], 0) end
			return unpack(r, 2)
		end
	end
	return load_(path, by:find("tests/harness%.lua$") ~= nil)
end
print = function(...)
	local line = tostring((...))
	if line:find("^PASS  ") then cur.tests, inTest = cur.tests + 1, false
	elseif line:find("^FAIL  ") or line:find("^PEND  ") then cur.tests, cur.unsure, inTest = cur.tests + 1, true, false end
	return real.print(...)
end
-- the Lab folder by its name from the root, however the caller gave it
os.getenv = function(name)
	if name == "WUBER_LAB_DIR" then return root .. "/lab/WuberLab" end
	return real.getenv(name)
end

---------------------------------------------------------------------------
-- The record: one line a fact, joined by tools/affected/select.lua --join
---------------------------------------------------------------------------
local written = false
local function write()
	if written then return end
	written = true
	local f = assert(real.open(out, "wb"))
	local function sorted(t) local k = {} for x in pairs(t) do k[#k + 1] = x end table.sort(k) return k end
	f:write("record 1\n")
	for _, m in ipairs(sorted(machinery)) do f:write("machinery\t", m, "\n") end
	local function record(kind, name, p)
		f:write(kind, "\t", name, "\t", p.tests, "\t", (p.spawns and "s" or "") .. (p.measures and "m" or "") .. (p.unsure and "u" or ""), "\n")
		for _, k in ipairs(sorted(p.read)) do f:write("read\t", k, "\n") end
		for _, k in ipairs(sorted(p.miss)) do if not p.read[k] then f:write("miss\t", k, "\n") end end
		for _, k in ipairs(sorted(p.there)) do f:write("there\t", k, "\n") end
		for _, k in ipairs(sorted(p.list)) do f:write("list\t", k, "\n") end
		local byFile = {}
		for id in pairs(p.ran) do
			local fn = funcs[id]
			byFile[fn[1]] = byFile[fn[1]] or {}
			byFile[fn[1]][fn[2]] = true
		end
		for _, file in ipairs(sorted(byFile)) do f:write("ran\t", file, "\t", table.concat(sorted(byFile[file]), " "), "\n") end
	end
	for _, name in ipairs(order) do record("part", name, parts[name]) end
	for _, name in ipairs(sorted(helpers)) do record("helper", name, helpers[name]) end
	f:write("end\n")
	f:close()
end
os.exit = function(code) write() real.exit(code) end

arg = { [-1] = arg[-1], [0] = root .. "/tests/run.lua" }
for i, a in ipairs(rest) do arg[i] = a end
real.dofile(root .. "/tests/run.lua")
write()
