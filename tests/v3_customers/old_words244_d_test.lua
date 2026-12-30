-- Cases taken out of tests/r244/words244_d_test.lua when version 3 was split up: they look at the screens of the part "customers" and nothing else,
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
local function hasnt(p, s) ok(src(p):find(s, 1, true) == nil, p .. " still has: " .. s) end

test("words244 d: the Crew card says my window", function()
	-- (3.0.0: the Crew page draws the switch itself, UI/Driver/Crew.lua; Customers.lua keeps the words of the switch's data)
	local p, q = "Wuber/UI/Driver/Crew.lua", "Wuber/UI/Driver/Customers.lua"
	has(p, 'W.L["This is my own character"]')
	has(p, 'it.own.title, it.own.on = W.L["My own window"], on')
	has(q, 'local ownTip = W.L["My own window"]')
	for _, f in ipairs({ p, q }) do
		hasnt(f, '"my account"')
		hasnt(f, 'W.L["My own account"')
	end
end)
