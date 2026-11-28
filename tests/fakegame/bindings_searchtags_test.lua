-- Keeps search words out of Wuber's key bindings (Wuber/Bindings.xml). A searchTags attribute on a binding makes the
-- game's Options search read those words, and a tag word that an addon wrote taints that search (the Discord sign-in row
-- then fails with ADDON_ACTION_FORBIDDEN). Wuber has none today; these tests keep it that way. Run from the repository
-- root, like the other tests: lua5.1 tests/run.lua "bindings:"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local REASON = "searchTags on a key binding taints the game's Options search (the Discord sign-in row then fails with " ..
	"ADDON_ACTION_FORBIDDEN): remove the attribute from the binding in Wuber/Bindings.xml"

-- Every line of a Bindings.xml text that carries searchTags, as {line = number, text = the line}.
local function searchTagHits(text)
	local hits, n = {}, 0
	for line in (text .. "\n"):gmatch("(.-)\r?\n") do
		n = n + 1
		if line:find("searchTags", 1, true) then hits[#hits + 1] = { line = n, text = line } end
	end
	return hits
end

local function describe(hits)
	local out = {}
	for _, h in ipairs(hits) do
		out[#out + 1] = "line " .. h.line .. ": " .. (h.text:gsub("^%s+", ""))
	end
	return table.concat(out, "; ")
end

local function readFile(path)
	local f = io.open(path, "rb")
	if not f then return nil end
	local s = f:read("*a")
	f:close()
	return s
end

-- guard: the real Bindings.xml has no searchTags on the old addon either; this keeps it that way
test("bindings: Wuber/Bindings.xml has no searchTags attribute on any binding", function()
	local text = readFile("Wuber/Bindings.xml")
	ok(text ~= nil, "Wuber/Bindings.xml could not be read (run from the repository root)")
	if not text then return end
	local hits = searchTagHits(text)
	ok(#hits == 0, #hits .. " searchTags found: " .. describe(hits) .. ". " .. REASON)
end)

-- guard: a self-check of the detector above, on a fixture; it passes on the old addon as well
test("bindings: the searchTags check flags a fixture binding that carries searchTags", function()
	local fixture = '<Bindings>\n\t<Binding name="WUBER_TOGGLE" header="WUBER" category="ADDONS" searchTags="wuber">\n</Bindings>\n'
	local hits = searchTagHits(fixture)
	eq(#hits, 1, "one searchTags hit in the fixture")
	eq(hits[1] and hits[1].line, 2, "the hit is on the binding's line")
end)
