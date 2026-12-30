-- The minimap icon and Wuber's window. The icon lay above the window (DIALOG over HIGH), so that a click on it still reached it when a
-- player had dragged the window over the minimap; but then it was drawn over the window's rows and cards as if it were a part of them.
-- (3.0.0) It lies under the window, in the layer of every other button round the minimap: the window covers it whole or in part, its
-- own x shuts the window there, and the icon can be clicked again as soon as it shows.
local T = ...
local test, ok, eq = T.test, T.ok, T.eq

local function nm(f) return f and f.GetName and (f:GetName() or "unnamed") or tostring(f) end

test("minimap icon: a window dragged over it covers it, every part of it, and is shut with its own x; where the icon shows, a click on it closes the window", function()
	local w = T.newWorld()
	local a = w:addClient(T.ANITA, { spot = "Ratchet", class = "WARLOCK", addons = { "Wuber" } })
	w:advance(2)
	local env = a.env
	a.W.Drive.SetOpen(true)
	a.W.UI.Show("drive")
	w:advance(1)
	local f, b = env.WuberFrame, env.WuberMinimapButton
	ok(f and f:IsShown(), "the window is open while hosting")
	-- away from the icon: the icon answers
	local hit = a:clickOn(b)
	ok(hit == b, "the window stands somewhere else: the click reaches the icon (got " .. nm(hit) .. ")")
	w:advance(2)
	ok(not f:IsShown(), "and closes the window")
	hit = a:clickOn(b)
	w:advance(2)
	ok(hit == b and f:IsShown(), "and opens it")
	-- dragged over it: nothing of the icon lies over the window
	f:ClearAllPoints()
	f:SetPoint("TOPRIGHT", env.UIParent, "TOPRIGHT", 0, 0)
	w:advance(0.5)
	local S, rank = T.H.state, T.H.STRATA_RANK
	local parts = 0
	for _, o in ipairs(a.widgets) do
		if S[o].kind == "frame" and (o == b or T.H.visible(o) and (function(p) while p do if p == b then return true end p = S[p].parent end end)(S[o].parent)) then
			parts = parts + 1
			ok(rank(o:GetFrameStrata()) < rank(f:GetFrameStrata()), "a part of the icon lies above the window: " .. tostring(o:GetFrameStrata()))
		end
	end
	ok(parts >= 2, "control: the icon has parts of its own (" .. parts .. ")")
	hit = a:clickOn(b)
	ok(hit ~= b, "the window takes the click at the icon's place")
	ok(f:IsShown(), "control: still open")
	a:clickOn(a.W.UI.state.close)
	w:advance(2)
	ok(not f:IsShown(), "the window is closed with its x")
	eq(a.W.Drive.IsOpen(), true, "hosting goes on with the window closed")
	hit = a:clickOn(b)
	w:advance(2)
	ok(hit == b and f:IsShown(), "and with the window gone the icon opens it again (got " .. nm(hit) .. ")")
	T.clean(w)
end)
