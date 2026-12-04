-- The minimap icon sits above the Wuber window. A player on a small game window drags the window to the
-- top right, over the minimap: a left-click on the icon must still reach the icon and close the window.
local T = ...
local test, ok = T.test, T.ok

local function nm(f) return f and f.GetName and (f:GetName() or "unnamed") or tostring(f) end

test("minimap icon: with the window dragged over it at the top right, a left-click on the icon closes the window", function()
	local w = T.newWorld()
	local a = w:addClient(T.ANITA, { spot = "Ratchet", class = "WARLOCK", addons = { "Wuber" } })
	w:advance(2)
	local env = a.env
	a.W.Drive.SetOpen(true)
	a.W.UI.Show("drive")
	w:advance(1)
	local f, b = env.WuberFrame, env.WuberMinimapButton
	ok(f and f:IsShown(), "the window is open while hosting")
	f:ClearAllPoints()
	f:SetPoint("TOPRIGHT", env.UIParent, "TOPRIGHT", 0, 0)
	w:advance(0.5)
	local hit = a:clickOn(b)
	ok(hit == b, "the click at the icon reaches the icon (got " .. nm(hit) .. ")")
	w:advance(2)
	ok(not f:IsShown(), "the window is closed after the click")
	ok(a.W.Drive.IsOpen() == true, "hosting goes on with the window closed")
	T.clean(w)
end)
