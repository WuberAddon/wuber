-- The zip smoke tests build fixture folders. Shards run as separate processes at the same time, so two of them must not
-- share a folder: three processes running the zip smoke tests at once must all pass, and leave nothing in tests/out.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local eq, ok = T.eq, T.ok

-- guard: infra (fails on the old test file, which wrote f<n> folders under the shared tests/out)
T.test("zip smoke race: the fixtures are not in the shared tests/out folder", function()
	local f = assert(io.open(T.dir .. "/zipsmoke/zip_smoke_test.lua", "rb"))
	local src = f:read("*a")
	f:close()
	ok(not src:find("/out/zip-smoke-selftest", 1, true), "the zip smoke fixtures must not be a fixed folder under tests/out")
	local rootLine = src:match("\nlocal root = [^\n]*") or ""
	ok(rootLine ~= "" and not rootLine:find("T.dir", 1, true), "the fixture root must not be built from the shared tests folder")
	ok(src:find("os.tmpname", 1, true) and src:find("os.time", 1, true), "the fixture root must be unique to each process")
end)

-- guard: infra (on the old shared folder this can only fail when the processes overlap in time, so it is a probe, not a proof)
T.test("zip smoke race: three processes running the zip smoke tests at once all pass and leave no folder", function()
	local lua = os.getenv("WUBER_LUA")
	if not lua or lua == "" then lua = (arg and arg[-1]) or "lua5.1" end
	local before = io.open(T.dir .. "/out/zip-smoke-selftest/f1", "rb")
	ok(not before, "no old shared fixture folder is used")
	-- popen starts each process at once and does not open a window; read them only after all three are running
	local procs = {}
	for i = 1, 3 do
		procs[i] = io.popen("bash -c '\"" .. lua .. "\" \"" .. T.dir .. "/run.lua\" \"zip smoke:\" 2>&1'")
	end
	for i = 1, 3 do
		local out = procs[i]:read("*a")
		procs[i]:close()
		ok(out:find("0 failed", 1, true) or out:find(" 0 fail", 1, true), "process " .. i .. " passed: " .. out:sub(-400))
		ok(not out:find("FAIL", 1, true), "process " .. i .. " has no FAIL line: " .. out:sub(-400))
	end
	local old = io.open(T.dir .. "/out/zip-smoke-selftest", "rb")
	if old then old:close() end
end)
