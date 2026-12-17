-- The fake game offers only what the 1.60.1 client has (H.GONE in tests/harness.lua), and spells the input style list as the
-- client does. The Gamepad UI check read a spelling only the tests knew, so it never saw a controller in the real game.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

test("gone names: the old globals are nil in the fake game, as in the client, and the C_ calls are there", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	for name, ns in pairs(H.GONE) do
		eq(r.env[name], nil, name .. " is gone")
		eq(r.env.rawget(r.env, name), nil, name .. " is gone for rawget too")
		if ns ~= "C_CurrencyInfo" then eq(type(r.env[ns][name]), "function", ns .. "." .. name .. " is there") end
	end
	T.clean(w)
end)

test("gone names: a message no client sends cannot be registered", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	local f = r.env.CreateFrame("Frame")
	for _, e in ipairs({ "PARTY_MEMBERS_CHANGED", "WORLD_MAP_CLOSE" }) do ok(not pcall(f.RegisterEvent, f, e), e .. " is unknown") end
	T.clean(w)
end)

test("gone names: W.GamepadUI sees the controller with the client's own list (Mkb 0, Gamepad 1)", function()
	local function ui(style)
		local w = T.newWorld()
		local r = T.rider(w, T.TESTCHAR, { prepare = function(env) env.C_InputInterfaceStyle = { GetCurrentStyle = function() return style end } end })
		local L = r.env.Enum.InputDeviceInterfaceType
		eq(L.Gamepad, 1, "the client's spelling") eq(L.Mkb, 0) eq(L.GamePad, nil, "no other spelling")
		local on = r.W.GamepadUI()
		T.clean(w)
		return on
	end
	eq(ui(1), true, "controller style")
	eq(ui(0), false, "mouse and keyboard")
end)
