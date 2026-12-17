-- The bookkeeping gates (tools/gates.lua) and their updates (tools/update-gates.lua): what each gate watches, that the local quick
-- check leaves a gate out only when nothing it watches changed, and that the hosted suite and every whole run keep every gate.
-- (Item 2 of the test-value review: self-updating gates, run locally only when their inputs change; no gate loses a check on the
-- hosted side.)
local T = ...
local H, test, eq, ok = T.H, T.testOutside or T.test, T.eq, T.ok

local ROOT = T.dir .. "/.."
local WIN = package.config:sub(1, 1) == "\\"
local G = dofile(ROOT .. "/tools/gates.lua")
local U = dofile(ROOT .. "/tools/update-gates.lua")

local function slurp(p) local f = io.open(p, "rb") if not f then return nil end local s = f:read("*a") f:close() return s end
local function run(cmd) local p = assert(io.popen(WIN and ('"' .. cmd .. ' 2>&1"') or (cmd .. " 2>&1"), "r")) local s = p:read("*a") p:close() return s end
local function luaExe() local a = rawget(_G, "arg") return (a and a[-1]) or "lua5.1" end
local function ids(set) local l = {} for k in pairs(set) do l[#l + 1] = k end table.sort(l) return table.concat(l, ",") end

-- every .lua under tests/ (not tests/out)
local function testFiles()
	local out = {}
	local function walk(dir, rel)
		for _, path in ipairs(H.listFiles(dir)) do
			local name = path:match("([^/\\]+)$")
			if name:match("%.lua$") then out[#out + 1] = rel .. name
			elseif not name:find("%.") and name ~= "out" then walk(dir .. "/" .. name, rel .. name .. "/") end
		end
	end
	walk(T.dir, "tests/")
	return out
end

-- the literal start of every test name in a file: test("...", T.test("...", testOutside("..., and fakepins2's test = "..."
local function nameStarts(text)
	local l = {}
	for _, pat in ipairs({ '[^%w_]test%(%s*"([^"]*)"', '[^%w_]testOutside%(%s*"([^"]*)"', '%f[%w_]test%s*=%s*"([^"]*)"' }) do
		for s in ("\n" .. text):gmatch(pat) do l[#l + 1] = s end
	end
	return l
end

test("gate scope: every gate names its tests, what it watches, and how its rows are rewritten or why nothing can be", function()
	ok(#G.GATES >= 8, "the gates: " .. #G.GATES)
	local seen = {}
	for _, g in ipairs(G.GATES) do
		ok(not seen[g.id], g.id .. ": one entry") seen[g.id] = true
		ok(#g.files >= 1 and #g.names >= 1 and #g.watches >= 1, g.id .. ": files, names and watches")
		for _, f in ipairs(g.files) do ok(slurp(ROOT .. "/" .. f) ~= nil, g.id .. ": " .. f .. " exists") end
		if g.update then
			ok(type(U.UPDATE[g.id]) == "function", g.id .. ": tools/update-gates.lua has its update")
			ok(type(g.about) == "string" and g.about ~= "", g.id .. ": says what the update rewrites")
		else
			ok(type(g.noUpdate) == "string" and #g.noUpdate > 20, g.id .. ": says why nothing can be rewritten")
		end
	end
	for _, id in ipairs({ "click-ratchet", "guess-ratchet", "api-ledger", "tour-probes", "b20-probes", "evidence-ledger", "lab-auto-coverage", "fakepins2" }) do
		ok(seen[id], "the registry lists " .. id)
	end
end)

test("gate scope: the light gates are files of their gate, and --light names them only when something they watch changed", function()
	for _, g in ipairs(G.GATES) do
		local own = {}
		for _, f in ipairs(g.files) do own[f] = true end
		for _, f in ipairs(g.light or {}) do ok(own[f], g.id .. ": light file " .. f .. " is one of its files") end
	end
	local lua = '"' .. luaExe() .. '" "' .. ROOT .. '/tools/gates.lua" --light '
	ok(run(lua .. "Wuber/Theme/Forms.lua"):find("part: fakegame/google_b4_api_gate_test", 1, true), "a changed addon file runs the API ledger gate in the light gate")
	eq(run(lua .. "docs/x.md"), "", "a document runs none")
end)

test("gate scope: each gate's failure message names its update command", function()
	for _, g in ipairs(G.GATES) do
		if g.update then
			local named = false
			for _, f in ipairs(g.files) do
				if (slurp(ROOT .. "/" .. f) or ""):find('GF.hint("' .. g.id .. '")', 1, true) then named = true end
			end
			ok(named, g.id .. ": a test of it ends its failure with GF.hint(\"" .. g.id .. "\")")
		end
	end
end)

test("gate scope: every test in a gate's files starts with one of its names, and no other test does", function()
	local mine, bad = {}, {}
	local function starts(name, g)
		for _, p in ipairs(g.names) do if name:lower():sub(1, #p) == p:lower() then return true end end
		return false
	end
	for _, g in ipairs(G.GATES) do
		for _, f in ipairs(g.files) do
			mine[f] = true
			local list = nameStarts(slurp(ROOT .. "/" .. f) or "")
			ok(#list >= 1, f .. ": test names found")
			for _, n in ipairs(list) do if not starts(n, g) then bad[#bad + 1] = f .. ": " .. n end end
		end
	end
	for _, f in ipairs(testFiles()) do
		if not mine[f] then
			for _, n in ipairs(nameStarts(slurp(ROOT .. "/" .. f) or "")) do
				for _, g in ipairs(G.GATES) do
					if starts(n, g) then bad[#bad + 1] = f .. " (not " .. g.id .. "'s): " .. n end
				end
			end
		end
	end
	eq(#bad, 0, "test names: " .. table.concat(bad, " | "))
end)

test("gate scope: a docs-only change runs no gate; a watched input, a gate's own test or the test machinery runs it", function()
	eq(ids(G.affected({ "README.md", "docs/POLITE-SENDING.md", "release/notes.md" })), "", "docs only")
	local api = G.affected({ "tests/fixtures/client/api/chat.lua" })
	ok(api["api-ledger"] and api["guess-ratchet"] and not api["tour-probes"] and not api["lab-auto-coverage"], "an API ledger file: " .. ids(api))
	local ui = G.affected({ "Wuber/UI/Rider/Home.lua" })
	for _, id in ipairs({ "api-ledger", "tour-probes", "b20-probes", "lab-auto-coverage", "evidence-ledger", "fakepins2" }) do ok(ui[id], "an addon file runs " .. id) end
	ok(not ui["guess-ratchet"], "an addon file does not run the guess ratchet")
	local lab = G.affected({ "lab/WuberLab/AutoLayout.lua" })
	ok(lab["lab-auto-coverage"] and lab["tour-probes"] and not lab["api-ledger"], "a Lab file: " .. ids(lab))
	local all = G.affected({ "tests/harness.lua" })
	for _, g in ipairs(G.GATES) do
		ok(all[g.id], "the harness runs " .. g.id)
		for _, f in ipairs(g.files) do ok(G.affected({ f })[g.id], g.id .. ": its own test " .. f .. " runs it") end
		ok(G.affected({ "tools/gates.lua" })[g.id], "a change to the registry runs " .. g.id)
	end
	ok(G.affected({ "tests\\fixtures\\client\\guess-ratchet.txt" })["guess-ratchet"], "a Windows path counts too")
end)

test("gate scope: the hosted suite, the hosted quick check and every whole run keep every gate", function()
	-- the whole-suite runners never read the registry, so they run every test of every gate
	for _, f in ipairs({ "tests/run.lua", "tools/ci-shard.sh", "tools/suite-par.sh", "tools/suite.sh", "tools/fresh-suite.sh", "tools/suite-win.sh" }) do
		local text = slurp(ROOT .. "/" .. f)
		if text then
			ok(not text:find("gates.lua", 1, true) and not text:find("skip-prefix", 1, true) and not text:find("QC_GATES", 1, true),
				f .. " does not leave gates out")
		end
	end
	-- the quick check leaves gates out only on this PC: on a hosted runner (GITHUB_ACTIONS=true) it keeps them all
	local qc = slurp(ROOT .. "/tools/quick-check.sh") or ""
	ok(qc:find('[ "${GITHUB_ACTIONS:-}" = true ] && gates=all', 1, true), "quick-check.sh: all gates on a hosted runner")
	ok(qc:find('if [ "$gates" != all ] && [ -f tools/gates.lua ]', 1, true), "quick-check.sh: leaves gates out only when scoped")
	local y = slurp(ROOT .. "/.github/workflows/ci.yml") or ""
	ok(y ~= "" and not y:find("QC_GATES=scoped", 1, true) and not y:find("--skip-prefix", 1, true), "ci.yml does not scope the gates")
end)

test("gate scope: tools/gates.lua --skip and quick-select --skip-prefix leave out only the untouched gates' tests", function()
	local skip = run('"' .. luaExe() .. '" ' .. ROOT .. "/tools/gates.lua --skip tests/fixtures/client/api/chat.lua")
	ok(skip:find("gate: tour-probes", 1, true) and skip:find("prefix: b4 probe", 1, true) and skip:find("part: buttons/google_b4_button_gate_test", 1, true),
		"an API ledger change leaves the tour probes out: " .. skip:sub(1, 200))
	ok(not skip:find("gate: api-ledger", 1, true) and not skip:find("gate: guess-ratchet", 1, true), "and keeps the API gates")
	local outDir = T.dir .. "/out/gate-scope"
	os.execute(WIN and ('if not exist "' .. outDir:gsub("/", "\\") .. '" mkdir "' .. outDir:gsub("/", "\\") .. '" >nul 2>&1') or ('mkdir -p "' .. outDir .. '"'))
	local map = outDir .. "/map.txt"
	local f = assert(io.open(map, "wb"))
	f:write("b4 probe: Ride <Button> (home)\tUI/Window.lua\nb4 api gate: every called client API\tUI/Window.lua\nwindow opens\tUI/Window.lua\n")
	f:close()
	local said = run('"' .. luaExe() .. '" ' .. ROOT .. '/tools/quick-select.lua --map=' .. map .. ' --out=' .. outDir .. ' --jobs=1 "--skip-prefix=b4 probe" Wuber/UI/Window.lua')
	local names = slurp(outDir .. "/names-1.txt") or ""
	ok(said:find("1 gate tests left to the hosted suite", 1, true), "quick-select says what it left out: " .. said)
	ok(not names:find("b4 probe", 1, true) and names:find("b4 api gate", 1, true) and names:find("window opens", 1, true), "selected: " .. names)
end)

test("gate scope: the row writer removes and adds rows and keeps the file loadable", function()
	local text = table.concat({
		"-- a probe file",
		"local function helper() return { a = 1 } end -- a brace in code before the table",
		"return {",
		"\tsettingsGate = \"x\",",
		"\t{ id = \"Keep <Button> @A.lua\", on = \"home\", skip = \"a } in a string\" },",
		"\t{ id = \"Gone <Button> @B.lua\", on = \"home\",",
		"\t\tcheck = function(ctx) return { ok = true } end },",
		"\t{ id = \"Last <Button> @C.lua\", screen = \"home\" } -- no comma",
		"}",
		"",
	}, "\n")
	local info = assert(U.rows(text))
	eq(#info.rows, 3, "three rows")
	eq(info.rows[2].fields.id, "Gone <Button> @B.lua", "the row's id")
	eq(info.rows[3].fields.screen, "home", "the row's screen")
	local gone = U.removeRows(text, { info.rows[2] })
	ok(not gone:find("Gone", 1, true) and gone:find("Keep", 1, true) and gone:find("helper", 1, true), "only that row went")
	local added = assert(U.appendRows(gone, "\t{ id = \"New <Button> @D.lua\", screen = \"home\" },\n"))
	local list = assert(loadstring(added))()
	eq(#list, 3, "rows after: Keep, Last, New")
	eq(list[3].id, "New <Button> @D.lua", "the new row is last")
	eq(list.settingsGate, "x", "other fields stay")
end)

test("gate scope: the guess ratchet update lowers freely and raises only with --raise", function()
	local store = "# comment\nchat = 7\nframes = 31\nunits = 15\nworld = 38\n"
	local low, refused = U.ratchetText(store, { chat = 6, frames = 31, units = 15, world = 38 }, false)
	ok(low:find("chat = 6", 1, true) and low:find("# comment", 1, true), "lowered, comment kept")
	eq(#refused, 0, "nothing refused")
	local same, r2 = U.ratchetText(store, { chat = 8, frames = 31, units = 15, world = 38 }, false)
	ok(same:find("chat = 7", 1, true) and #r2 == 1 and r2[1]:find("--raise", 1, true), "a rise is refused and says --raise")
	local up = U.ratchetText(store, { chat = 8, frames = 31, units = 15, world = 38 }, true)
	ok(up:find("chat = 8", 1, true), "--raise lets it rise")
	eq(U.family("C_ChatInfo.SendAddonMessage"), "chat", "family: chat")
	eq(U.family(":SetPoint"), "frames", "family: a method")
	eq(U.family("UnitName"), "units", "family: units")
	eq(U.family("GetTime"), "world", "family: the rest")
end)
