-- The tooltip of "Show sellers heard in chat" tells the truth: since "Say thanks" Wuber keeps, on this PC, who the player already
-- thanked (W.db.sellersThanked), so the old "Nothing about them is saved or sent." must be gone from the code, the nine languages and
-- the player texts, and the new sentence must be there instead.
-- Run: lua5.1 tests/run.lua --files=heard/f_tooltip_true_test
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local OLD = "Nothing about them is saved or sent."
local NEW = "Nothing about them is sent. On this PC Wuber only remembers who you already thanked."
local LANGS = { "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }

local function readAll(path)
	local f = io.open(path, "rb")
	if not f then return nil end
	local s = f:read("*a")
	f:close()
	return s
end

local function count(s, plain)
	local n, at = 0, 1
	while true do
		local a, b = s:find(plain, at, true)
		if not a then return n end
		n, at = n + 1, b + 1
	end
end

test("heard tooltip: the English tooltip says what is kept, the old claim is gone", function()
	local rows = readAll("Wuber/UI/Settings/Rows.lua")
	ok(rows, "Rows.lua is readable")
	eq(count(rows, NEW), 1, "the new sentence is in the heardSellers tooltip once")
	eq(count(rows, OLD), 0, "the old sentence is gone from Rows.lua")
end)

test("heard tooltip: every language has the new key and not the old one", function()
	local key = "Lists players who offer a summon in public chat you can already see, even if they don't use Wuber. They are not Wuber drivers and Wuber can't check them. " .. NEW
	for _, lang in ipairs(LANGS) do
		local s = readAll("Wuber/Locales/" .. lang .. ".lua")
		ok(s, lang .. " is readable")
		eq(count(s, 'L["' .. key), 1, lang .. ": one real line with the new key")
		eq(count(s, OLD), 0, lang .. ": the old key is gone")
		-- the translated line is not the English again
		local a = s:find('\nL["' .. key, 1, true)
		local line = a and s:match('^[^\n]-"%] = "([^\n]*)"', a + 1)
		ok(line and line ~= "" and not line:find("Nothing about them", 1, true), lang .. ": translated by hand")
	end
end)

test("heard tooltip: the player texts no longer claim nothing is saved", function()
	for _, path in ipairs({ "docs/PLAYER-GUIDE.md", "site/pages/privacy.html" }) do
		local s = readAll(path)
		ok(s, path .. " is readable")
		ok(not s:find("nothing about them is saved or sent", 1, true), path .. ": old claim gone")
		ok(not s:find("nothing about them is sent or saved", 1, true), path .. ": old claim gone (other order)")
		ok(s:find("only remembers who you already thanked", 1, true), path .. ": new claim there")
	end
end)
