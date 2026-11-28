-- tools/zip-smoke.lua: smoke check of an UNPACKED release zip (the folder that would be Interface\AddOns).
--
--   lua5.1 tools/zip-smoke.lua <unpacked folder> [version]        (exit 0 = fine, 1 = problems)
--
-- tools/make_release_zip.py --smoke unpacks the zip it just built into an empty folder and runs this, then loads the
-- unpacked addon in the fake game (tests/zipsmoke/zip_smoke_test.lua, with WUBER_SMOKE_DIR set).
-- What it checks, on the files as unpacked (never on the repository):
--   - the folder holds Wuber/ and nothing else;
--   - Wuber/Wuber.toc exists, and EVERY .toc in the folder has ## Version: <version> (the TOC's own when none is given);
--   - Wuber/Core/Base.lua has W.VERSION = "<version>";
--   - every file the TOC lists is there, and every Lua file in it compiles;
--   - Wuber/Bindings.xml is there and the TOC does not list it (the game loads it itself).
-- Library use: loadfile("tools/zip-smoke.lua")("--lib") returns check(dir, version, opts) -> problems, counted
--   (opts.tocs: the list of .toc paths relative to dir, for a caller with no shell; default: found with dir / find).
-- Lua 5.1; reads files only.

local function reader(path)
	local fh = io.open(path, "rb")
	if not fh then return nil end
	local s = fh:read("*a")
	fh:close()
	return s
end

local function listDir(dir, pattern)
	local windows = package.config:sub(1, 1) == "\\"
	local cmd = windows and ('dir /s /b "' .. dir:gsub("/", "\\") .. '" 2>nul') or ('find "' .. dir .. '" 2>/dev/null')
	local p = io.popen(cmd)
	local out = {}
	if not p then return out end
	for path in p:read("*a"):gmatch("[^\r\n]+") do
		path = path:gsub("\\", "/")
		if not pattern or path:lower():match(pattern) then out[#out + 1] = path end
	end
	p:close()
	table.sort(out)
	return out
end

local function check(dir, version, opts)
	opts = opts or {}
	dir = dir:gsub("\\", "/"):gsub("/+$", "")
	local problems, count = {}, 0
	local function bad(msg) problems[#problems + 1] = msg end

	-- the folder holds Wuber/ and nothing else
	local top = {}
	for _, p in ipairs(opts.top or listDir(dir)) do
		local rel = p:sub(#dir + 2)
		if rel ~= "" and not rel:find("/", 1, true) then top[#top + 1] = rel end
	end
	for _, name in ipairs(top) do
		if name ~= "Wuber" then bad("the unpacked folder holds " .. name .. ", not only Wuber/") end
	end

	local toc = reader(dir .. "/Wuber/Wuber.toc")
	if not toc then
		bad("Wuber/Wuber.toc is not in the unpacked zip")
		return problems, count
	end
	version = version or toc:match("\n## Version:%s*(%S+)") or toc:match("^## Version:%s*(%S+)")
	if not version then
		bad("Wuber/Wuber.toc has no ## Version")
		return problems, count
	end

	-- every TOC in the folder carries the version
	local tocs = opts.tocs
	if not tocs then
		tocs = {}
		for _, p in ipairs(listDir(dir, "%.toc$")) do tocs[#tocs + 1] = p:sub(#dir + 2) end
	end
	for _, rel in ipairs(tocs) do
		count = count + 1
		local text = reader(dir .. "/" .. rel) or ""
		local v = text:match("\n## Version:%s*(%S+)") or text:match("^## Version:%s*(%S+)")
		if v ~= version then bad(rel .. " says ## Version: " .. tostring(v) .. ", the release is " .. version) end
	end

	local base = reader(dir .. "/Wuber/Core/Base.lua")
	if not base then
		bad("Wuber/Core/Base.lua is not in the unpacked zip")
	else
		local v = base:match('\nW%.VERSION = "([^"\r\n]*)"') or base:match('^W%.VERSION = "([^"\r\n]*)"')
		if v ~= version then bad("Wuber/Core/Base.lua says W.VERSION " .. tostring(v) .. ", the release is " .. version) end
	end

	-- the files the TOC lists: present, and the Lua ones compile
	local listed = 0
	for line in (toc .. "\n"):gmatch("(.-)\r?\n") do
		line = line:gsub("^%s+", ""):gsub("%s+$", "")
		if line ~= "" and not line:match("^#") then
			listed = listed + 1
			local rel = "Wuber/" .. line:gsub("\\", "/")
			local text = reader(dir .. "/" .. rel)
			if not text then
				bad("the TOC lists " .. line .. " but " .. rel .. " is not in the unpacked zip")
			elseif rel:lower():match("%.lua$") then
				local _, err = loadstring(text, "@" .. rel)
				if err then bad(err) end
			end
			if rel:lower():match("bindings%.xml$") then bad("the TOC lists Bindings.xml: the game loads it by itself") end
		end
	end
	if not reader(dir .. "/Wuber/Bindings.xml") then bad("Wuber/Bindings.xml is not in the unpacked zip") end
	count = count + listed
	return problems, count
end

if (...) == "--lib" then return check end

local folder, version = arg and arg[1], arg and arg[2]
if not folder then
	io.stderr:write("usage: lua5.1 tools/zip-smoke.lua <unpacked folder> [version]\n")
	os.exit(2)
end
local problems, count = check(folder, version)
for _, p in ipairs(problems) do print(p) end
print(("zip-smoke: %d tocs and listed files checked, %d problems"):format(count, #problems))
os.exit(#problems == 0 and 0 or 1)
