-- tests/v3_toasts/other_addons_test.lua (3.0.0): Wuber's small windows and toasts keep clear of what other addons draw in the place of the game's own:
-- Chattynator (which hides the game's chat frame and draws its own) and EllesmereUI's bars.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function world()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR)
	T.settle(w)
	return w, c, c.W.UI
end
local function frame(c, name, x, y, wd, h)
	local f = c.env.CreateFrame("Frame", name, c.env.UIParent)
	f:SetSize(wd, h)
	f:SetPoint("BOTTOMLEFT", c.env.UIParent, "BOTTOMLEFT", x, y)
	return f
end

test("other addons: Chattynator's chat is the chat to keep clear of while the game's own is hidden", function()
	local w, c, UI = world()
	local chat = c.env.DEFAULT_CHAT_FRAME
	chat:ClearAllPoints()
	chat:SetPoint("BOTTOMLEFT", c.env.UIParent, "BOTTOMLEFT", 20, 20)
	chat:SetSize(300, 150)
	chat:Show()
	local own = UI.ChatBox()
	ok(own, "the game's chat")
	frame(c, "ChattynatorHyperlinkHandler", 500, 60, 400, 200)
	eq(UI.ChatBox()[1], own[1], "the game's chat shows: that one")
	chat:Hide()
	local box = UI.ChatBox()
	ok(box and box[1] <= 500 and box[2] >= 900 and box[3] <= 60 and box[4] >= 260, "hidden: Chattynator's")
	local x, y, moved = UI.ClearOfChat(600, 100, 200, 60)
	eq(moved, true, "a toast over it moves away")
	ok(x + 200 <= box[1] or x >= box[2] or y + 60 <= box[3] or y >= box[4], "to a place beside it")
	c.env.ChattynatorHyperlinkHandler:Hide()
	eq(UI.ChatBox(), nil, "both hidden: nothing to keep clear of")
	T.clean(w)
end)

test("other addons: EllesmereUI's bars count as bars", function()
	local w, c, UI = world()
	local n = #UI.HudBoxes()
	frame(c, "EABBar_MainBar", 700, 10, 500, 40)
	frame(c, "EABBar_Bar2", 700, 60, 500, 40)
	frame(c, "ERFPartyHeader", 20, 500, 160, 240)
	eq(#UI.HudBoxes(), n + 3)
	T.clean(w)
end)
