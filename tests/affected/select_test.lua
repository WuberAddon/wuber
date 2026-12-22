-- tests/affected/select_test.lua: tools/affected/select.lua on a small checkout of its own (tests/out/affected-mini-...): the map is joined
-- from hand-written records, then one thing changes at a time. Each change must pick the test files that used it; every doubt means
-- everything. A case that is left out here on purpose shows that the choice is a choice.
local T = ...
local ok, eq = T.ok, T.eq
local ROOT = T.dir .. "/.."
local Sel = dofile(ROOT .. "/tools/affected/select.lua")
local C = dofile(ROOT .. "/tools/affected/chunks.lua")
local WINDOWS = package.config:sub(1, 1) == "\\"
-- (four shards run at once in one checkout, tools/ci-shard.sh: every process works in a folder of its own, gone after each test)
local MINI = T.dir .. "/out/affected-mini-" .. os.time() .. "-" .. tostring({}):gsub("%W", ""):sub(-10)

local A = [[
local _, W = ...
local GAP = 4
local STEP = 7
local UI = {}
W.UI = UI
local function pad(n) return n + GAP end
function W.Fare(n) return pad(n) * 2 end
function W.Tip(n) return n end
UI.WIDTH = 100
UI.STEP = STEP
W.On("LOGIN", function() W.ready = true end)
function W.Pages() local n = 0 for _ in pairs(W.UI) do n = n + 1 end return n end
]]
local B = [[
local _, W = ...
local STEP = W.UI.STEP
local EDGE = 3
W.Kit = { edge = EDGE }
function W.Walk() return STEP end
function W.Edge() return W.Kit.edge end
function W.Box() return W.UI.WIDTH + 1 end
function W.Quiet() return 0 end
]]
local FILES = {
	["Wuber/A.lua"] = A, ["Wuber/B.lua"] = B, ["Wuber/Wuber.toc"] = "A.lua\nB.lua\n",
	["tests/run.lua"] = 'for _, p in ipairs({ "t/old_test" }) do load(p) end\nlocal NOT_AUTO = { lib = true, fixtures = true, out = true }\n',
	["tests/harness.lua"] = "return {}\n",
	["tests/fixtures/alpha-known.txt"] = "Wuber/B.lua | return 0\n",
	["tests/fixtures/data.txt"] = "one\n",
	["tests/safety-tests.txt"] = "safe/* 1\nlater/* 0\n",
	["tests/lib/deep.lua"] = "return 1\n",
	["tests/t/lib.lua"] = "return 't'\n", ["tests/safe/lib.lua"] = "return 's'\n",
	["tests/t/named_test.lua"] = 'dofile(T.dir .. "/t/lib.lua")\n',
	["tests/t/bare_test.lua"] = 'dofile(here .. "/lib.lua")\n',
	["tests/lib/ride.lua"] = 'return dofile(dir .. "/lib/deep.lua")\n',
	["tests/safe/ride_test.lua"] = "-- the safety test\n",
	["tests/t/fare_test.lua"] = "eq(W.Fare(1), 10)\n",
	["tests/t/tip_test.lua"] = "eq(W.Tip(1), 1)\n",
	["tests/t/box_test.lua"] = "eq(W.Box(), 101)\n",
	["tests/t/walk_test.lua"] = "eq(W.Walk(), 7)\n",
	["tests/t/edge_test.lua"] = "eq(W.Edge(), 3)\n",
	["tests/t/quiet_test.lua"] = "eq(W.Quiet(), 0)\n",
	["tests/t/pages_test.lua"] = "eq(W.Pages(), 1)\n",
	["tests/t/patch_test.lua"] = "W.UI.WIDTH = 3 eq(W.Quiet(), 0)\n",
	["tests/t/data_test.lua"] = 'read("fixtures/data.txt")\n',
	["tests/t/help_test.lua"] = 'dofile(T.dir .. "/lib/ride.lua")\n',
	["tests/t/spawn_test.lua"] = "os.execute(x)\n",
	["tests/t/memory_test.lua"] = 'collectgarbage("count")\n',
	["tests/t/clock_test.lua"] = "local t = os.clock()\n",
	["tests/t/plain_test.lua"] = "eq(1, 1)\n",
	["tests/t/pic.txt"] = "a picture\n",
	["tests/t/old_test.lua"] = "eq(2, 2)\n",
	["Wuber/Features/Mark/tests/mark_test.lua"] = "eq(3, 3)\n", -- (a feature's test lives in the feature's folder)
}
local function write(rel, text)
	if text == nil then os.remove(MINI .. "/" .. rel) return end
	local f = assert(io.open(MINI .. "/" .. rel, "wb"))
	f:write(text)
	f:close()
end
local function folders()
	local dirs = { "Wuber", "tests/fixtures", "tests/lib", "tests/safe", "tests/t", "tests/new", "rec", "Wuber/Features/Mark/tests" }
	for i, d in ipairs(dirs) do
		local p = MINI .. "/" .. d
		dirs[i] = WINDOWS and ('if not exist "' .. p:gsub("/", "\\") .. '" mkdir "' .. p:gsub("/", "\\") .. '"') or ('mkdir -p "' .. p .. '"')
	end
	os.execute(table.concat(dirs, WINDOWS and " & " or " && "))
end
local function hashes(text) local by = {} for _, f in ipairs(C.functions(text)) do by[f.key] = f.hash end return by end

local map, made -- the joined map, made once; the folder, once a test
local function fresh()
	if not made then folders() made = true end
	for _, new in ipairs({ "tests/new/x_test.lua", "Wuber/Features/Mark/tests/two_test.lua", "tests/fixtures/gone.txt", "tests/t/extra.txt" }) do write(new, nil) end
	for rel, text in pairs(FILES) do write(rel, text) end
	if map then return end
	local a, b = hashes(A), hashes(B)
	local function key(t, want) for k, h in pairs(t) do if k:find(want, 1, true) then return h end end error("no function " .. want) end
	local mainA, mainB = C.functions(A)[1].hash, C.functions(B)[1].hash
	local function ran(...) return "ran\tWuber/A.lua\t" .. table.concat({ mainA, ... }, " ") .. "\nran\tWuber/B.lua\t" .. mainB end
	local boot = ran()
	local parts = {
		{ "t/fare_test", "", ran(key(a, "Fare"), key(a, "pad")) }, { "t/tip_test", "", ran(key(a, "Tip")) },
		{ "t/box_test", "", boot .. " " .. key(b, "Box") }, { "t/quiet_test", "", boot .. " " .. key(b, "Quiet") },
		{ "t/walk_test", "", boot .. " " .. key(b, "Walk") }, { "t/edge_test", "", boot .. " " .. key(b, "Edge") },
		{ "t/pages_test", "", ran(key(a, "Pages")) }, { "t/patch_test", "", boot .. " " .. key(b, "Quiet") },
		{ "t/data_test", "", "read\ttests/fixtures/data.txt\nmiss\ttests/fixtures/gone.txt\nthere\ttests/harness.lua\nthere\ttests/fixtures\nthere\ttests/t/pic.txt" },
		{ "t/help_test", "", "" }, { "t/named_test", "", "" }, { "t/bare_test", "", "" }, { "t/spawn_test", "s", "" }, { "t/memory_test", "m", boot }, { "t/clock_test", "m", boot },
		{ "t/plain_test", "", "" }, { "t/old_test", "", "miss\ttests/v3_new/retired.txt" }, { "features/Mark/mark_test", "", "" }, { "safe/ride_test", "", "" },
	}
	local out = { "record 1", "machinery\ttests/harness.lua", "machinery\tWuber/Wuber.toc", "machinery\ttests/t/old_test.lua", "machinery\ttests/safety-tests.txt", "machinery\ttests/v3_old/retired.txt" }
	for _, p in ipairs(parts) do
		out[#out + 1] = "part\t" .. p[1] .. "\t1\t" .. p[2]
		out[#out + 1] = "read\t" .. C.partFile(p[1])
		if p[3] ~= "" then out[#out + 1] = p[3] end
	end
	out[#out + 1] = "part\trun\t1\t\nlist\ttests/t|lua"
	for _, h in ipairs({ "lib/ride", "lib/deep", "t/lib", "safe/lib" }) do out[#out + 1] = "helper\ttests/" .. h .. ".lua\t0\t" end
	out[#out + 1] = "end"
	write("rec/record-1-of-1.txt", table.concat(out, "\n") .. "\n")
	local text = Sel.join(MINI, 1, MINI .. "/rec")
	map = assert(Sel.read(text))
	map.text = text
end

local function test(name, body)
	T.test(name, function()
		local good, err = xpcall(body, function(e) return debug.traceback(tostring(e), 2) end)
		if made then
			os.execute(WINDOWS and 'rmdir /s /q "' .. MINI:gsub("/", "\\") .. '"' or 'rm -rf "' .. MINI .. '"')
			made = false
		end
		if not good then error(err, 0) end
	end)
end

-- what runs after the changes ({ path = new text, or false: deleted }): "all: why", or the names but the ones that always run
local function after(changes)
	fresh()
	for rel, text in pairs(changes or {}) do write(rel, text or nil) end
	local r = Sel.decide(map, MINI)
	fresh()
	if r.all then return "all: " .. r.all end
	local out, always = {}, { ["safe/ride_test"] = true, ["t/spawn_test"] = true }
	for _, name in ipairs(r.list) do if always[name] then always[name] = nil else out[#out + 1] = name end end
	eq(next(always), nil, "the safety test and the one that starts a program always run")
	return table.concat(out, " ")
end
local function swap(text, from, to)
	local a, b = text:find(from, 1, true)
	assert(a, "no " .. from)
	return text:sub(1, a - 1) .. to .. text:sub(b + 1)
end
local function all(changes, why, what)
	local got = after(changes)
	ok(got:find("^all: ") and got:find(why, 1, true), what .. ": expected everything (" .. why .. "), got " .. got)
end

test("affected tests: nothing changed, or only words and spaces: the safety tests and the ones nobody can judge", function()
	eq(after(), "", "nothing changed")
	eq(after({ ["Wuber/A.lua"] = "-- a new line of words\n" .. swap(A, "return pad(n) * 2", "return  pad(n)*2 --[[ twice ]]") }), "", "comments and spaces")
end)

test("affected tests: a test file the runner only looked for, and one more line on the safety list, change no other test", function()
	eq(after({ ["tests/t/old_test.lua"] = "eq(2, 3)\n" }), "t/old_test")
	eq(after({ ["tests/safety-tests.txt"] = "safe/* 1\nlater/* 0\nt/plain_test 1\n" }), "t/plain_test", "the new one runs from now on")
	eq(after({ ["tests/t/old_test.lua"] = false, ["tests/t/tip_test.lua"] = false }), "run", "old test files taken away: only the runner, which lists them (tests/v3_<part>/retired.txt)")
end)

test("affected tests: a changed function picks the test files it ran in, and the ones that measure", function()
	eq(after({ ["Wuber/A.lua"] = swap(A, "* 2 end", "* 3 end") }), "t/fare_test t/memory_test", "W.Fare")
	eq(after({ ["Wuber/A.lua"] = swap(A, "return n + GAP", "return n - GAP") }), "t/fare_test t/memory_test", "a local function under it")
	eq(after({ ["Wuber/B.lua"] = swap(B, "return W.UI.WIDTH + 1", "return W.UI.WIDTH") }), "t/box_test t/memory_test", "W.Box")
end)

test("affected tests: a changed value picks the test files whose code writes its name", function()
	eq(after({ ["Wuber/A.lua"] = swap(A, "GAP = 4", "GAP = 5") }), "t/fare_test t/memory_test", "a local of the file")
	eq(after({ ["Wuber/A.lua"] = swap(A, "WIDTH = 100", "WIDTH = 90") }), "t/box_test t/memory_test t/pages_test t/patch_test",
		"a field: the code of another file, a walk over its table, a test that writes the name")
	eq(after({ ["Wuber/A.lua"] = swap(A, "UI.WIDTH = 100\n", "") }), "t/box_test t/memory_test t/pages_test t/patch_test", "the field is gone")
	eq(after({ ["Wuber/A.lua"] = A .. "function UI.New() end\n" }), "t/memory_test t/pages_test", "a new field: only a walk can meet it")
	eq(after({ ["Wuber/A.lua"] = swap(A, "function W.Tip(n) return n end\n", "") }), "t/memory_test t/tip_test", "a function is gone")
end)

test("affected tests: a changed local is followed through the statements that hand it on, also under its own name", function()
	-- local STEP (A) -> UI.STEP = STEP (A) -> local STEP = W.UI.STEP (B) -> W.Walk (B)
	eq(after({ ["Wuber/A.lua"] = swap(A, "local STEP = 7", "local STEP = 8") }), "t/memory_test t/pages_test t/walk_test", "exported and taken in under the same name")
	eq(after({ ["Wuber/A.lua"] = swap(A, "UI.STEP = STEP", "UI.STEP = 8") }), "t/memory_test t/pages_test t/walk_test", "the export itself")
	eq(after({ ["Wuber/B.lua"] = swap(B, "local STEP = W.UI.STEP", "local STEP = 7") }), "t/memory_test t/walk_test", "the taking in: nothing before it")
	eq(after({ ["Wuber/B.lua"] = swap(B, "EDGE = 3", "EDGE = 4") }), "t/edge_test t/memory_test", "through a table")
end)

test("affected tests: a changed statement that acts while the file loads picks every test file that loaded it", function()
	local loaders = "t/box_test t/clock_test t/edge_test t/fare_test t/memory_test t/pages_test t/patch_test t/quiet_test t/tip_test t/walk_test"
	eq(after({ ["Wuber/A.lua"] = swap(A, '"LOGIN"', '"LOGOUT"') }), loaders, "changed")
	eq(after({ ["Wuber/A.lua"] = A .. "W.UI = nil\nif W.old then W.Fare = nil end\n" }), loaders, "added")
	eq(after({ ["Wuber/A.lua"] = "local early = ...\n" .. A .. "error(early)\n" }), loaders, "an error at the end")
end)

test("affected tests: files a test reads, helpers it names (through a helper too), folders it lists, itself, and new ones", function()
	eq(after({ ["tests/fixtures/data.txt"] = "two\n" }), "t/data_test", "a fixture")
	eq(after({ ["tests/lib/ride.lua"] = 'return dofile(dir .. "/lib/deep.lua") + 1\n' }), "t/help_test", "a helper")
	eq(after({ ["tests/lib/deep.lua"] = "return 2\n" }), "t/help_test", "the helper's helper")
	eq(after({ ["tests/t/lib.lua"] = "return 2\n" }), "t/bare_test t/named_test", "one of two helpers with the same file name")
	eq(after({ ["tests/safe/lib.lua"] = "return 2\n" }), "t/bare_test", "the other one: only the test that does not say which")
	eq(after({ ["tests/t/plain_test.lua"] = "eq(1, 2)\n" }), "t/plain_test", "the test itself")
	eq(after({ ["tests/new/x_test.lua"] = "eq(1, 1)\n" }), "new/x_test", "a new test file")
	eq(after({ ["tests/t/plain_test.lua"] = false }), "run", "a test file is gone: only the folder's reader")
	eq(after({ ["tests/run.lua"] = swap(FILES["tests/run.lua"], '"t/old_test"', '"t/old_test", "t/plain_test"') }), "", "a name in the runner's list")
end)

test("affected tests: every doubt means everything", function()
	all({ ["tests/run.lua"] = FILES["tests/run.lua"] .. "x = 1\n" }, "machinery", "the runner")
	all({ ["tests/harness.lua"] = "return { 1 }\n" }, "machinery", "the fake game")
	all({ ["Wuber/Wuber.toc"] = "B.lua\nA.lua\n" }, "machinery", "the file list")
	all({ ["tests/fixtures/gone.txt"] = "here\n" }, "looked for in vain", "a file appears")
	all({ ["tests/t/pic.txt"] = false }, "a file a test found is gone", "a file goes")
	all({ ["Wuber/B.lua"] = B .. "local x = (\n" }, "does not compile", "code that cannot be cut up")
	all({ ["Wuber/B.lua"] = B .. "function W.Open()\n" }, "cannot cut up", "a function without its end")
	all({ ["Wuber/B.lua"] = B .. 'local s = "return 0"\n' }, "alpha-known", "a line the fake game looks up is there twice")
	all({ ["tests/safety-tests.txt"] = "# none\n" }, "no safety test is named", "an empty safety list")
	all({ ["tests/safety-tests.txt"] = false }, "no safety test is named", "no safety list")
	all({ ["tests/safety-tests.txt"] = "safe/ride_test\n" }, "a safety test is not there", "a line without its number")
	all({ ["tests/safe/ride_test.lua"] = false }, "a safety test is not there", "a safety test is gone")
	eq((Sel.read(nil)), nil, "no map")
	eq((Sel.read("affected-map 0\t-\nP\tx\t\n")), nil, "another format")
	fresh()
	eq((Sel.read((map.text:gsub("t/tip_test", "t/tap_test", 1)))), nil, "a damaged map")
	eq((Sel.read(map.text:sub(1, #map.text - 40))), nil, "a cut map")
end)

test("affected tests: the sets of the map come back as they were written", function()
	local n = 60
	for seed = 1, 40 do
		local set, x = {}, seed * 7919
		for i = 1, n do
			x = (x * 1103515245 + 12345) % 2147483648
			if x / 2147483648 < seed / 41 then set[i] = true end
		end
		local back = Sel.openSet(Sel.packSet(set, n), n)
		for i = 1, n do eq(back[i] == true, set[i] == true, "seed " .. seed .. ", part " .. i) end
	end
end)

test("affected tests: a feature's test in the feature's own folder is picked when it is new or changed, and is no addon code", function()
	local mark, two = "Wuber/Features/Mark/tests/mark_test.lua", "Wuber/Features/Mark/tests/two_test.lua"
	eq(after({ [mark] = "eq(3, 4)\n" }), "features/Mark/mark_test", "changed")
	eq(after({ [two] = "eq(1, 1)\n" }), "features/Mark/two_test", "new")
	eq(C.partOf(mark), "features/Mark/mark_test")
	eq(C.partFile("features/features_test"), "tests/features/features_test.lua", "the tests of the feature folders themselves")
	eq(C.partOf("tests/lib/files.lua"), nil, "a helper")
	eq(C.isAddon(mark), false)
	eq(C.isAddon("Wuber/Features/Mark/Main.lua"), true)
end)
