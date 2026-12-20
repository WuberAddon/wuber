-- 2.9.1: the phone's side keys (the thin strips beside the window, UI/Phone.lua sideKey) are built but never shown.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("v291 no side keys: the phone's side strips are hidden", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	local UI = r.W.UI
	if not r.env.WuberFrame or not r.env.WuberFrame:IsShown() then UI.Toggle(true) w:advance(2.5) end
	local keys = UI.state.phone and UI.state.phone.keys
	ok(type(keys) == "table", "the side keys are built")
	eq(#(keys or {}), 4, "four side keys")
	for i, k in ipairs(keys or {}) do
		ok(not k:IsShown(), "side key " .. i .. " is hidden")
	end
end)
