-- Cases taken out of tests/r244/words244_d_test.lua when version 3 was split up: they look at the screens of the part "setrows" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, ok = T.test, T.ok
local root = T.dir .. "/.."
-- 2.4.4 words page, group D: Login tips, Skip the bird off line, auto-reply reasons, Crew is full, "my window".

local function src(p)
	local f = assert(io.open(root .. "/" .. p, "rb"))
	local s = f:read("*a")
	f:close()
	return s
end
local function has(p, s) ok(src(p):find(s, 1, true) ~= nil, p .. " has: " .. s) end

test("words244 d: the Settings row is called Login tips, tooltip unchanged", function()
	-- (localisation) the same name and tooltip, now W.L keys
	has("Wuber/UI/Settings/Rows.lua", '"tips", W.L["Login tips"], W.L["A short tip inside Wuber the next time you open it."]')
end)
