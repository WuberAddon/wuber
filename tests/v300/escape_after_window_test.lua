-- A card is open, the player shuts the window with its icon and opens it again: the card is still there, and Escape closes the card, not
-- the whole window.
local T = ...
local test, ok = T.test, T.ok

test("v300 escape after the window: the card that came back with the window closes first", function()
	local w = T.newWorld()
	local c = T.rider(w, "Pat Rider", { screenW = 1920, screenH = 1080 })
	w:advance(15)
	local UI = c.W.UI
	UI.Toggle(true)
	w:advance(3)
	-- a card that lies in the window, as the pages' own do
	local win = c.W.Mod("UI.Kit").ui.win
	local holder = c.env.CreateFrame("Frame", nil, win)
	holder:SetFrameStrata("FULLSCREEN_DIALOG")
	holder:SetFrameLevel(400)
	holder:SetAllPoints(win)
	local f = c.W.Theme.Sheet(holder, 200, "A card", { head = UI.HEAD_H })
	f:Open()
	w:advance(1)
	ok(f:IsVisible(), "control: the card is open")
	UI.Toggle()
	w:advance(1)
	ok(not UI.IsShown(), "control: the window is shut")
	UI.Toggle()
	w:advance(1)
	ok(f:IsVisible(), "control: the card is back")
	c:pressEscape()
	w:advance(1)
	ok(not f:IsVisible(), "Escape closed the card")
	ok(UI.IsShown(), "and not the window")
	c:pressEscape()
	w:advance(1)
	ok(not UI.IsShown(), "the next one closes the window")
	T.clean(w)
end)
