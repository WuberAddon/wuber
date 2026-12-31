-- tests/layout/closed.lua: the files the layout check may not open. When a release's second push changes nothing but these, the hosted
-- checks lean on the layout jobs of the push before (tools/ci-reuse.py, harmless(): the same rule, tools/test_ci_reuse.py compares the
-- two). That is only right while the check really never reads them, so tools/layout-check.lua refuses to: a scene that needs something
-- out of a test file gets it from a helper file instead.
--   local closed = dofile("tests/layout/closed.lua")
--   closed.is("tests/x/y_test.lua") -> true        a path from the root of the repository, with /
--   closed.lock(root)                              from now on io.open, io.lines, loadfile and dofile stop on such a file
local M = {}

function M.is(p)
	if p == "tests/safety-tests.txt" then return true end
	if p:find("^tests/") and p:find("_test%.lua$") then
		for _, folder in ipairs({ "tests/layout/", "tests/gallery/", "tests/lib/", "tests/fixtures/" }) do
			if p:sub(1, #folder) == folder then return false end
		end
		return not p:find("/fixtures/", 1, true)
	end
	return p:find("%.md$") ~= nil and (p:find("^docs/") ~= nil or p:find("^release/") ~= nil)
end

-- "<root>\tests\layout\..\x\y_test.lua" -> "<root>/tests/x/y_test.lua"
local function plain(p)
	local out = {}
	for part in (p:gsub("\\", "/")):gmatch("[^/]+") do
		if part == ".." and #out > 0 and out[#out] ~= ".." then out[#out] = nil
		elseif part ~= "." then out[#out + 1] = part end
	end
	return table.concat(out, "/")
end

function M.lock(root)
	local base = plain(root)
	base = base ~= "" and base .. "/" or ""
	local function ask(p)
		if type(p) ~= "string" then return end
		local q = plain(p)
		if q:sub(1, #base) == base then q = q:sub(#base + 1) end
		q = q:gsub("^%.%./.*", "")
		if M.is(q) then
			error("the layout check may not read " .. q .. ": the hosted checks lean on that (tests/layout/closed.lua)", 0)
		end
	end
	for _, at in ipairs({ { io, "open" }, { io, "lines" }, { _G, "loadfile" }, { _G, "dofile" } }) do
		local t, k = at[1], at[2]
		local was = t[k]
		t[k] = function(p, ...) ask(p) return was(p, ...) end
	end
end

return M
