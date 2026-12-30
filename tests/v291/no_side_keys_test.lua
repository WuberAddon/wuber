-- 2.9.1: the phone's side keys (the thin strips beside the window, UI/Phone.lua sideKey) are built but never shown.
-- (3.0.0) The glass window has none; the 2.9 handset is still drawn until the game has loaded the new pictures.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function phone(old)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	if old then r.W.Theme.PICTURES = nil end
	T.settle(w)
	local UI = r.W.UI
	if not r.env.WuberFrame or not r.env.WuberFrame:IsShown() then UI.Toggle(true) w:advance(2.5) end
	return UI.state.phone
end

test("v291 no side keys: the phone's side strips are hidden", function()
	local keys = phone(true).keys
	ok(type(keys) == "table", "the side keys are built")
	eq(#(keys or {}), 4, "four side keys")
	for i, k in ipairs(keys or {}) do
		ok(not k:IsShown(), "side key " .. i .. " is hidden")
	end
	local ph = phone(false)
	ok(ph.glass ~= nil and ph.keys == nil, "the glass window has none")
end)
