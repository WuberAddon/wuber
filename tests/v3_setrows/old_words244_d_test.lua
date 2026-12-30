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

test("words244 d: the Login tips and their Settings row are gone, its place has No pop-ups", function()
	-- (3.0.0) nothing opens by itself any more
	ok(not src("Wuber/UI/Settings/Rows.lua"):find("Login tips", 1, true), "no row Login tips")
	has("Wuber/UI/Settings/Rows.lua", '"onlyWhenOpened", W.L["No pop-ups"], W.L["Only your rides, payments, invites, watched places and warnings still come up."]')
end)
