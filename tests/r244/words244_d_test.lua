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

test("words244 d: tips come only when they are asked for, so no line says they are off or names Login tips (3.0.0)", function()
	for _, p in ipairs({ "Wuber/UI/Tips.lua", "Wuber/UI/Commands.lua" }) do
		hasnt(p, "Tips are off")
		hasnt(p, "Login tips")
	end
	hasnt("Wuber/UI/Tips.lua", "Riding > Tips, or type")
	hasnt("Wuber/UI/Commands.lua", "Riding > Tips, or type")
end)

test("words244 d: auto-reply reasons read as sentences", function()
	local p = "Wuber/Drive/AutoReply.lua"
	has(p, '"Inviting riders who whisper you or ask in the app is off"')
	has(p, '"Listing people who ask for a summon in public chat is off"')
	has(p, '"Whisper back to public requests is off"')
	hasnt(p, '"auto mode is off"')
	hasnt(p, '"public chat is off"')
	hasnt(p, 'return false, "switched off"')
end)

test("words244 d: Crew is full says players, in every place that says it", function()
	for _, p in ipairs({ "Wuber/UI/Driver/Wizard.lua", "Wuber/UI/Driver/Sheets.lua" }) do -- (the Crew page's button runs the setup's act)
		has(p, 'W.Lf("Crew is full (%d players)", ')
		hasnt(p, '.. ")", "warn")')
	end
end)
