-- Tests of tools/zip-smoke.lua (the smoke check of an unpacked release zip) and, when WUBER_SMOKE_DIR names an unpacked
-- zip (tools/make_release_zip.py --smoke sets it), the load of that addon in the fake game.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local eq, ok = T.eq, T.ok

local chunk = loadfile(T.dir .. "/../tools/zip-smoke.lua")
local check = chunk and chunk("--lib") or function() error("tools/zip-smoke.lua is missing") end

-- Every process gets its own fixture folder in the OS temp folder (shards run as separate processes at the same time, and
-- a shared folder let one shard's files leak into another's fixture). Each test removes the folder when it ends.
local function tempBase()
	local t = os.getenv("TEMP") or os.getenv("TMPDIR") or os.getenv("TMP") or "/tmp"
	return (t:gsub("\\", "/"):gsub("/+$", ""))
end
local unique = os.tmpname()
os.remove(unique) -- only the name is wanted; on Windows tmpname makes a file in the drive root
local root = tempBase() .. "/wuber-zip-smoke-" .. os.time() .. "-" .. (tostring({}):gsub("%W", "")) .. "-"
	.. ((unique:gsub("\\", "/"):match("([^/]*)$")):gsub("%W", ""))
local function cleanup()
	if package.config:sub(1, 1) == "\\" then os.execute('rmdir /s /q "' .. root:gsub("/", "\\") .. '" 2>nul')
	else os.execute('rm -rf "' .. root .. '"') end
end
local function test(name, fn)
	T.test(name, function()
		local okRun, err = pcall(fn)
		cleanup()
		if not okRun then error(err, 0) end
	end)
end

local function mkdir(path)
	if package.config:sub(1, 1) == "\\" then os.execute('mkdir "' .. path:gsub("/", "\\") .. '" 2>nul')
	else os.execute('mkdir -p "' .. path .. '"') end
end
local function put(path, text)
	local f = assert(io.open(path, "wb"))
	f:write(text)
	f:close()
end

-- A small unpacked zip: a TOC listing three files, a Base.lua with W.VERSION, Bindings.xml. over: files to change.
local n = 0
local function fixture(over)
	over = over or {}
	n = n + 1
	local d = root .. "/f" .. n
	mkdir(root)
	mkdir(d)
	mkdir(d .. "/Wuber")
	mkdir(d .. "/Wuber/Core")
	local files = {
		["Wuber/Wuber.toc"] = "## Interface: 16001\n## Title: Wuber\n## Version: 2.4.4\nCore\\Base.lua\nCore\\More.lua\nMain.xml\n",
		["Wuber/Core/Base.lua"] = 'local _, W = ...\nW.VERSION = "2.4.4"\n',
		["Wuber/Core/More.lua"] = "local x = 1\n",
		["Wuber/Main.xml"] = "<Ui/>\n",
		["Wuber/Bindings.xml"] = "<Bindings/>\n",
	}
	for k, v in pairs(over) do files[k] = v end
	for path, text in pairs(files) do
		if text then put(d .. "/" .. path, text) end
	end
	return d
end
local function run(d, version, tocs)
	return check(d, version, { tocs = tocs or { "Wuber/Wuber.toc" }, top = { d .. "/Wuber" } })
end

-- guard: infra (a tool test; the tool is new)
test("zip smoke: a whole unpacked zip passes", function()
	local p = run(fixture(), "2.4.4")
	eq(#p, 0, table.concat(p, "; "))
end)

-- guard: infra
test("zip smoke: a TOC that says another version fails, and so does a Base.lua that does", function()
	local a = run(fixture({ ["Wuber/Wuber.toc"] = "## Version: 2.4.3\nCore\\Base.lua\nCore\\More.lua\nMain.xml\n" }), "2.4.4")
	eq(#a, 1)
	ok(a[1]:find("## Version: 2.4.3", 1, true), a[1])
	local b = run(fixture({ ["Wuber/Core/Base.lua"] = 'W.VERSION = "2.4.4-dev"\n' }), "2.4.4")
	eq(#b, 1)
	ok(b[1]:find("W.VERSION 2.4.4-dev", 1, true), b[1])
end)

-- guard: infra
test("zip smoke: every TOC in the folder must carry the release version", function()
	local d = fixture({ ["Wuber/Other.toc"] = "## Version: 1.0.0\n" })
	local p = run(d, "2.4.4", { "Wuber/Wuber.toc", "Wuber/Other.toc" })
	eq(#p, 1)
	ok(p[1]:find("Wuber/Other.toc", 1, true), p[1])
end)

-- guard: infra
test("zip smoke: a file the TOC lists that is not in the zip fails", function()
	local d = fixture({ ["Wuber/Wuber.toc"] = "## Version: 2.4.4\nCore\\Base.lua\nCore\\Gone.lua\n" })
	local p = run(d, "2.4.4")
	eq(#p, 1)
	ok(p[1]:find("Core\\Gone.lua", 1, true), p[1])
end)

-- guard: infra
test("zip smoke: a Lua file that does not compile fails, naming the file", function()
	local p = run(fixture({ ["Wuber/Core/More.lua"] = "local x = = 1\n" }), "2.4.4")
	eq(#p, 1)
	ok(p[1]:find("Wuber/Core/More.lua", 1, true), p[1])
end)

-- guard: infra
test("zip smoke: Bindings.xml must ship and must not be listed in the TOC", function()
	local noBind = run(fixture({ ["Wuber/Bindings.xml"] = false }), "2.4.4")
	eq(#noBind, 1)
	ok(noBind[1]:find("Bindings.xml is not in", 1, true), noBind[1])
	local listed = run(fixture({ ["Wuber/Wuber.toc"] = "## Version: 2.4.4\nCore\\Base.lua\nBindings.xml\n" }), "2.4.4")
	eq(#listed, 1)
	ok(listed[1]:find("loads it by itself", 1, true), listed[1])
end)

-- guard: infra
test("zip smoke: a folder next to Wuber/ in the unpacked zip fails", function()
	local d = fixture()
	local p = check(d, "2.4.4", { tocs = { "Wuber/Wuber.toc" }, top = { d .. "/Wuber", d .. "/tests" } })
	eq(#p, 1)
	ok(p[1]:find("tests", 1, true), p[1])
end)

-- guard: infra
test("zip smoke: no Wuber.toc at all fails with one problem", function()
	local d = root .. "/empty"
	mkdir(root)
	mkdir(d)
	local p = check(d, "2.4.4", { tocs = {}, top = {} })
	eq(#p, 1)
	ok(p[1]:find("Wuber.toc is not in", 1, true), p[1])
end)

-- guard: infra
test("zip smoke: the repository's own Wuber/ passes the file checks (what a built zip is made of)", function()
	local fh = assert(io.open(T.dir .. "/../Wuber/Wuber.toc", "rb"))
	local text = fh:read("*a")
	fh:close()
	local version = text:match("## Version:%s*(%S+)")
	ok(version, "the TOC has a version")
	local p = check(T.dir .. "/..", version, { tocs = { "Wuber/Wuber.toc" }, top = { T.dir .. "/../Wuber" } })
	eq(#p, 0, table.concat(p, "; "))
end)

-- The live part: make_release_zip.py --smoke unpacks the zip it built and names the folder in WUBER_SMOKE_DIR (and its
-- version in WUBER_SMOKE_VERSION); without them the repository's own folder stands in, so the test always runs.
-- guard: loads whatever folder it is given; a plain addon load passes on old code too, the zip's own files are what it proves
test("zip smoke live: the unpacked zip loads in the fake game, logs in, and says the release version", function()
	local smokeDir = os.getenv("WUBER_SMOKE_DIR")
	if not smokeDir or smokeDir == "" then smokeDir = T.dir .. "/.." end
	local version = os.getenv("WUBER_SMOKE_VERSION")
	local w = T.newWorld()
	local c = w:addClient(T.TESTCHAR, { spot = "Orgrimmar", class = "MAGE", addons = { "Wuber" },
		addonDirs = { Wuber = smokeDir .. "/Wuber" } })
	eq(#w.errors, 0, "no load errors: " .. T.list(w.errors, "\n"))
	ok(c.W.loggedIn, "the unpacked addon logged in")
	if version and version ~= "" then eq(c.W.VERSION, version, "W.VERSION of the unpacked zip") end
end)
