-- tests/lib/oldwuber.lua: a released Wuber as a running game had it, and the /reload into this tree's files.
--
-- local Old = dofile(dir .. "/lib/oldwuber.lua")(H)        (H = tests/harness.lua's table)
--   Old.versions                 the packed releases, oldest first (tests/fixtures/reload/, tools/reload-pack.py)
--   Old.get("2.9.0")             { version, list = code files in .toc order, code = set, media = set, known = set (lower case) }
--   Old.opts("2.9.0", opts)      options for a client that runs that release: its own code, and a game that knows only its files
--   Old.update(w, client, how)   the player replaces the folder and types /reload: this tree's files, but only those the game
--                                knew. Returns the new window. how.order = "old": the game keeps the old file order instead of
--                                the new .toc's; how.rewrite(addon, file, text): a changed copy of this tree;
--                                how.gap: seconds the /reload takes, with everything sent meanwhile lost;
--                                how.dir: another folder than Wuber/; how.extra: lower-case names the game knows as well
--   Old.missing(version)         this tree's code files that game does not load
--   Old.throughDisk(v)           what the game's saved file keeps of a table
--
-- What is measured, what the game's own interface code says and what only the game can show: docs/RELOAD-PROOF.md.
return function(H)
local Old = {}
local DIR = (debug.getinfo(1, "S").source or ""):gsub("^@", ""):gsub("\\", "/"):match("^(.*)/lib/[^/]*$") or "tests"
Old.DIR = DIR .. "/fixtures/reload"

-- the packs that must be there: a missing one is an error, never a skipped proof
Old.versions = { "2.9.0", "2.9.5", "2.9.6", "2.9.33", "3.0.0", "3.0.1", "3.0.2", "3.0.3" }

local function split(text)
	local out = {}
	for line in text:gmatch("(.-)\n") do out[#out + 1] = line end
	return out
end

-- (every test file loads this library anew: what was read is kept with the fake game, once per test program)
H.oldWubers = H.oldWubers or { packs = {}, lists = {} }
local cache, lists = H.oldWubers.packs, H.oldWubers.lists

local function dirOf(version) return H.ADDONS.Wuber .. "@" .. version .. "/Wuber" end -- (the folder's name starts as this tree's does, so the fake game takes the old code for Wuber's too)
local function openPack(version)
	local path = Old.DIR .. "/wuber-" .. version .. ".pack"
	local f = io.open(path, "rb")
	if not f then error("no pack of the released " .. version .. ": " .. path .. " (python tools/reload-pack.py --add " .. version .. ")", 0) end
	return f, path
end

-- the code files of a release, lower case, in a set: read from the pack's first block (its .toc) alone. A test file asks this while
-- the test program collects its tests, also when none of them will run, so it must cost nothing.
local function listed(version)
	if lists[version] then return lists[version] end
	local f, path = openPack(version)
	local head, name, block = f:read("*l"), f:read("*l"), f:read("*l")
	local n = tonumber(tostring(block):match("^text (%d+) Wuber%.toc$"))
	if head ~= "wuber-pack 1" or name ~= "version " .. version or not n then error("not a pack of " .. version .. ": " .. path, 0) end
	local toc = {}
	for i = 1, n do toc[i] = f:read("*l") end
	f:close()
	H.memFiles[dirOf(version) .. "/Wuber.toc"] = table.concat(toc, "\n") .. "\n"
	local set = {}
	for _, file in ipairs(H.tocFiles("Wuber", dirOf(version))) do set[file:lower()] = true end
	lists[version] = set
	return set
end

function Old.get(version)
	if cache[version] then return cache[version] end
	local f, path = openPack(version)
	local lines = split(f:read("*a"))
	f:close()
	if lines[1] ~= "wuber-pack 1" or lines[2] ~= "version " .. version then error("not a pack of " .. version .. ": " .. path, 0) end
	local o = { version = version, dir = dirOf(version), code = {}, media = {}, known = {}, list = {} }
	local i = 3
	while i <= #lines do
		local kind, a, b = lines[i]:match("^(%a+) (%S+) ?(.*)$")
		i = i + 1
		if kind == "text" then
			local n = tonumber(a)
			H.memFiles[o.dir .. "/" .. b] = table.concat(lines, "\n", i, i + n - 1) .. "\n"
			o.known[b:lower()] = true
			i = i + n
		elseif kind == "empty" then
			H.memFiles[o.dir .. "/" .. a] = ""
			o.known[a:lower()] = true
		elseif kind == "file" then
			o.media[b] = a
			o.known[b:lower()] = true
		else
			error("a line the pack reader does not know in " .. path .. ": " .. tostring(lines[i - 1]):sub(1, 80), 0)
		end
	end
	o.list = H.tocFiles("Wuber", o.dir)
	for _, file in ipairs(o.list) do
		o.code[file] = true
		if H.memFiles[o.dir .. "/" .. file] == nil then error("the pack of " .. version .. " lists " .. file .. " and does not hold it", 0) end
	end
	cache[version] = o
	return o
end

function Old.opts(version, opts)
	local o = Old.get(version)
	opts = opts or {}
	opts.addonDirs = { Wuber = o.dir }
	opts.knownFiles = { Wuber = o.known }
	opts.savedAfterFiles = true
	return opts
end

-- A changed copy of this tree: files = { ["UI/New.lua"] = text (new or instead of the real one) }, after = { [new file] = the
-- file it stands behind in the .toc }. A picture is any other name. Gives the folder for how.dir.
-- (counted on the fake game, not here: every test file loads this file anew, and two copies in one process may never share a folder,
-- or the second plays with files the first left there)
function Old.copy(files, after)
	H.memCopies = (H.memCopies or 0) + 1
	local dir = H.ADDONS.Wuber .. "@copy" .. H.memCopies .. "/Wuber"
	local f = assert(io.open(H.ADDONS.Wuber .. "/Wuber.toc", "rb"))
	local toc = f:read("*a"):gsub("\r\n", "\n")
	f:close()
	for new, at in pairs(after or {}) do
		local line = at:gsub("/", "\\") .. "\n"
		local s, e = toc:find("\n" .. line, 1, true)
		assert(s, "Old.copy: the .toc has no " .. at)
		toc = toc:sub(1, e) .. new:gsub("/", "\\") .. "\n" .. toc:sub(e + 1)
	end
	H.memBase[dir] = H.ADDONS.Wuber
	H.memFiles[dir .. "/Wuber.toc"] = toc
	for path, text in pairs(files) do H.memFiles[dir .. "/" .. path] = text end
	return dir
end
-- the text of one of this tree's files with one place changed (it must be there exactly once)
function Old.changed(path, from, to)
	local f = assert(io.open(H.ADDONS.Wuber .. "/" .. path, "rb"))
	local text = f:read("*a")
	f:close()
	local s, e = text:find(from, 1, true)
	assert(s and not text:find(from, e + 1, true), "Old.changed: not exactly one place in " .. path .. ": " .. from)
	return text:sub(1, s - 1) .. to .. text:sub(e + 1)
end

-- The game writes a saved global as text and reads it again: functions, frames and everything under a key it cannot
-- write are gone, and a table that was in two places comes back as two tables.
function Old.throughDisk(v)
	local open = {}
	local function text(x)
		local t = type(x)
		if t == "string" then return ("%q"):format(x):gsub("\\\n", "\\n"):gsub("\r", "\\r") end
		if t == "number" then
			if x ~= x or x == math.huge or x == -math.huge then return nil end
			return ("%.17g"):format(x)
		end
		if t == "boolean" then return tostring(x) end
		if t ~= "table" or open[x] or H.state[x] ~= nil then return nil end
		open[x] = true
		local out = {}
		for k, val in pairs(x) do
			local kt = type(k)
			local ks = (kt == "string" or kt == "number" or kt == "boolean") and text(k) or nil
			local vs = ks and text(val)
			if vs then out[#out + 1] = "[" .. ks .. "]=" .. vs end
		end
		open[x] = nil
		return "{" .. table.concat(out, ",\n") .. "}"
	end
	local s = text(v)
	if s == nil then return nil end
	return assert(loadstring("return " .. s, "@SavedVariables/Wuber.lua"))()
end

-- this tree's code files (or those of a copy in dir) a game started with that release does not load; extra: names it knows as well
function Old.missing(version, dir, extra)
	local known, out = listed(version), {}
	local more = {}
	for _, k in ipairs(extra or {}) do more[k:lower()] = true end
	for _, file in ipairs(H.tocFiles("Wuber", dir)) do
		if not known[file:lower()] and not more[file:lower()] then out[#out + 1] = file end
	end
	return out
end

function Old.update(w, client, how)
	how = how or {}
	local known = {}
	for k in pairs(client.knownFiles and client.knownFiles.Wuber or error("Old.update: this window's game knows every file (make it with Old.opts)", 2)) do known[k] = true end
	for _, k in ipairs(how.extra or {}) do known[k:lower()] = true end
	local order
	if how.order == "old" then
		order = {}
		for _, file in ipairs(Old.get(how.from).list) do
			if H.exists((how.dir or H.ADDONS.Wuber) .. "/" .. file) then order[#order + 1] = file end
		end
	end
	return w:reload(client, {
		addonDirs = { Wuber = how.dir or H.ADDONS.Wuber }, knownFiles = { Wuber = known }, rewrite = how.rewrite,
		tocOrder = order and { Wuber = order } or nil, savedAfterFiles = true, throughDisk = Old.throughDisk, simple = true, gap = how.gap,
	})
end

return Old
end
