-- tools/gates.lua: the bookkeeping gates, what each one watches, and how its rows are rewritten (Lua 5.1).
-- A bookkeeping gate is a test that compares the code with a list kept by hand (probe rows, API ledger rows, ratchet counts,
-- the Lab's Auto check list). Its failure is mostly "the list is behind", not "the addon is wrong", so:
--   * each gate with rows of its own has an update: bash tools/update-gates.sh <id> rewrites them, and a human reads the diff;
--     its failure message names that command (tests/lib/gatefix.lua);
--   * the LOCAL quick check (tools/quick-check.sh, so tools/pr-checks.sh) runs a gate only when a file it watches changed;
--   * the hosted full suite, the hosted quick-changed job (GITHUB_ACTIONS), rounds and releases run every gate every time:
--     tests/run.lua and tools/ci-shard.sh never read this file (tests/fakegame/gate_scope_test.lua proves it).
-- Fields of a gate:
--   id       the name tools/update-gates.sh takes
--   files    its test files (tests/<folder>/<name>_test.lua): the parts quick-check drops when nothing watched changed
--   names    the start of every test name in those files (quick-select.lua --skip-prefix): the coverage map selects by name
--   watches  Lua patterns over repository paths; a changed path that matches one makes the gate run (COMMON is added to each)
--   update   "findings": tools/update-gates.lua runs the gate's tests with WUBER_GATE_FINDINGS set and rewrites the rows they
--            report; "tool": a command of its own (cmd); nil: nothing to rewrite, and noUpdate says why
--   light    the test files of the gate that take a few seconds: the LIGHT gate (quick-check.sh --no-map) runs them when something
--            the gate watches changed (17 Dec 2026: a new client API call passed the light gate and failed the hosted suite)
-- Usage: lua5.1 tools/gates.lua --list | --affected <changed path>... | --skip <changed path>... | --light <changed path>...
--   --affected  the ids of the gates the changed paths make run
--   --light     "part: <folder>/<name>_test" for every light test file of the gates the changed paths make run
--   --skip      for every gate that need NOT run: "prefix: <name start>" and "part: <folder>/<name>_test" lines (quick-check.sh)
-- As a library: local G = dofile("tools/gates.lua"); G.GATES, G.COMMON, G.affected(paths) -> { [id] = true }.
local G = {}

-- every gate also runs when the test machinery or this registry changes
G.COMMON = { "^tests/run%.lua$", "^tests/harness", "^tests/lib/", "^tests/fakes", "^tools/gates%.lua$", "^tools/update%-gates%." }

G.GATES = {
	{ id = "click-ratchet",
		files = { "tests/fakegame/click_ratchet_test.lua" },
		names = { "click ratchet" },
		-- the store counts direct clicks in every test file; the proofs click the back chevron of UI/Window.lua
		watches = { "^tests/.*%.lua$", "^tests/click%-ratchet%.txt$", "^tools/click%-ratchet%.lua$", "^Wuber/UI/Window%.lua$",
			"^tests/fixtures/old/" },
		update = "tool", cmd = "tools/click-ratchet.lua --update",
		about = "tests/click-ratchet.txt: direct clicks per test file (only ever lowered)" },
	{ id = "guess-ratchet",
		files = { "tests/fakegame/b5_ledger_guess_ratchet_test.lua" },
		names = { "guess ratchet" },
		light = { "tests/fakegame/b5_ledger_guess_ratchet_test.lua" },
		watches = { "^tests/fixtures/client/api/", "^tests/fixtures/client/guess%-ratchet%.txt$" },
		update = "tool",
		about = "tests/fixtures/client/guess-ratchet.txt: guess rows per API family (lowered freely; raised only with --raise)" },
	{ id = "api-ledger",
		files = { "tests/fakegame/google_b4_api_gate_test.lua", "tests/fakegame/google_b4_api_chat_test.lua",
			"tests/fakegame/google_b4_api_frames_test.lua", "tests/fakegame/google_b4_api_units_test.lua",
			"tests/fakegame/google_b4_api_world_test.lua" },
		names = { "b4 api gate", "b4 api chat", "b4 api frames", "b4 api units", "b4 api world" }, -- ("b4 api facts" is the Lab's, not this gate)
		light = { "tests/fakegame/google_b4_api_gate_test.lua" },
		-- any addon Lua file can call a new client API; the conformance tests read the fake game
		watches = { "^Wuber/.*%.lua$", "^Wuber/.*%.toc$", "^tests/fixtures/client/api/", "^tests/surface/" },
		update = "findings",
		about = "tests/fixtures/client/api/*.lua: one row per client API Wuber calls (new rows are stubs to finish by hand)" },
	{ id = "evidence-ledger",
		files = { "tests/fakegame/evidence_ledger_test.lua" },
		names = { "ledger: " },
		-- its last test runs the back-arrow tests of the addon
		watches = { "^tests/fixtures/client/rules%.lua$", "^tools/evidence%-report%.lua$", "^tests/fixtures/probe/", "^Wuber/" },
		noUpdate = "its rows (tests/fixtures/client/rules.lua) say how well a rule is known: a person decides that, nothing is counted" },
	{ id = "tour-probes",
		files = { "tests/buttons/google_b4_button_gate_test.lua", "tests/buttons/google_b4_driver_probes_test.lua",
			"tests/buttons/google_b4_rest_probes_test.lua", "tests/buttons/google_b4_rider_probes_test.lua" },
		names = { "b4 button gate", "b4 probe" },
		updateFilter = "gate", -- (the update needs only the gate tests, not the 85 click probes)
		-- the tour screens are drawn from the addon, the Lab tour and the layout check's extra screens
		watches = { "^Wuber/", "^tests/buttons/", "^tests/layout/", "^tools/preview/", "^lab/" },
		update = "findings",
		about = "tests/buttons/probes/*.lua and TODO.lua: a row per tour control (new rows are skip rows or TODO lines to finish)" },
	{ id = "b20-probes",
		files = { "tests/probes2/b20_probe_gate_test.lua" },
		names = { "probes2 b20 gate" },
		watches = { "^Wuber/", "^tests/buttons/", "^tests/probes2/", "^tests/layout/", "^tools/preview/", "^lab/" },
		update = "findings",
		about = "tour controls with no probe get a TODO.lua line; a dynamic button or a Settings row needs a real probe (reported)" },
	{ id = "lab-auto-coverage",
		files = { "tests/lessons/l26_lab_auto_coverage_test.lua" },
		names = { "lab auto coverage" },
		watches = { "^lab/", "^tests/layout/", "^tools/layout%-check%.lua$", "^tools/preview/", "^Wuber/" },
		noUpdate = "an Auto check row is a hand port of a layout screen (side, title, views, run): nothing can be written for it" },
	{ id = "fakepins2",
		files = { "tests/fakepins2/pinned_apis_test.lua" },
		names = { "fakepins2 " },
		light = { "tests/fakepins2/pinned_apis_test.lua" },
		-- it reads the fake game, the API surface, the client API ledgers and the addon files it cites
		watches = { "^tests/fakepins2/", "^tests/surface/", "^tests/fixtures/client/", "^Wuber/" },
		noUpdate = "its citations are proofs written by hand (moving them from line numbers to statement text is separate work): nothing to recount" },
}

local function all(g)
	local out = {}
	for _, p in ipairs(g.watches) do out[#out + 1] = p end
	for _, p in ipairs(G.COMMON) do out[#out + 1] = p end
	for _, f in ipairs(g.files) do out[#out + 1] = "^" .. f:gsub("[%-%.%+%*%?%[%]%^%$%%]", "%%%0") .. "$" end
	return out
end
G.watchesOf = all

-- the gates a list of changed paths (repo-relative, / or \\) makes run: { [id] = the first path that did it }
function G.affected(paths)
	local hit = {}
	for _, g in ipairs(G.GATES) do
		for _, p in ipairs(paths) do
			p = p:gsub("\\", "/")
			for _, pat in ipairs(all(g)) do
				if p:find(pat) then hit[g.id] = p break end
			end
			if hit[g.id] then break end
		end
	end
	return hit
end

-- a test file as the part name run.lua --files= takes (tests/fakegame/x_test.lua -> fakegame/x_test)
function G.part(file) return (file:gsub("^tests/", ""):gsub("%.lua$", "")) end

function G.byId(id) for _, g in ipairs(G.GATES) do if g.id == id then return g end end end

local function main(argv)
	local mode, paths = argv[1], {}
	for i = 2, #argv do paths[#paths + 1] = argv[i] end
	if mode == "--list" then
		for _, g in ipairs(G.GATES) do
			print(g.id .. "\t" .. (g.update and ("update: " .. g.update) or ("no update: " .. g.noUpdate)))
			print("  tests:   " .. table.concat(g.files, " "))
			print("  watches: " .. table.concat(g.watches, " ") .. " (and the test machinery)")
		end
		return 0
	elseif mode == "--affected" then
		local hit = G.affected(paths)
		for _, g in ipairs(G.GATES) do if hit[g.id] then print(g.id .. "\t" .. hit[g.id]) end end
		return 0
	elseif mode == "--light" then
		local hit = G.affected(paths)
		for _, g in ipairs(G.GATES) do
			if hit[g.id] then for _, f in ipairs(g.light or {}) do print("part: " .. G.part(f)) end end
		end
		return 0
	elseif mode == "--skip" then
		local hit = G.affected(paths)
		for _, g in ipairs(G.GATES) do
			if not hit[g.id] then
				print("gate: " .. g.id)
				for _, n in ipairs(g.names) do print("prefix: " .. n) end
				for _, f in ipairs(g.files) do print("part: " .. G.part(f)) end
			end
		end
		return 0
	end
	io.write("usage: lua5.1 tools/gates.lua --list | --affected <changed path>... | --skip <changed path>... | --light <changed path>...\n")
	return (mode == "--help" or mode == "-h") and 0 or 2
end

if arg and arg[0] and arg[0]:gsub("\\", "/"):match("tools/gates%.lua$") then os.exit(main(arg)) end
return G
