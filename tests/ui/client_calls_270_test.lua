-- Two calls Wuber makes that the fake game did not model, so no test saw them. Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local LONG = "Aaaaaaaaaaaaaaa-Bbbbbbbbbbbbbbbbbbb of the Very Long Realm Name"

local function setup()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	return w, d, d.W
end

-- SetPropagateMouseClicks is restricted in a fight (Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua,
-- 1.60.1): a cut label met in combat must not call it, and its whole-text hover still has to work.
test("client calls 270: a cut label made in a fight gets its hover without a blocked call", function()
	local w, d, W = setup()
	local env = d.env
	local row = env.CreateFrame("Frame", nil, env.UIParent)
	row:SetSize(120, 30)
	row:SetPoint("CENTER")
	row:Show()
	d.player.combat = true
	local before = #w.violations
	local fs = W.Theme.Text(row, "body", "white", "LEFT", "bold")
	fs:SetPoint("LEFT", row, "LEFT", 4, 0)
	fs:SetWidth(100)
	fs:SetText(LONG)
	w:advance(1)
	ok(fs:IsTruncated(), "setup: the label is cut")
	eq(#w.violations, before, "nothing restricted was called: " .. tostring(w.violations[before + 1]))
	ok(fs.wuberWhole ~= nil, "the whole text can still be hovered")
	d.player.combat = false
	T.clean(w)
end)

-- FCF_GetCurrentChatFrame is the tab whose menu was last opened (a right click), not the tab on screen
-- (Blizzard_ChatFrameBase/Mainline/FloatingChatFrame.lua, FCF_Tab_OnClick and FCF_SelectDockFrame, 1.60.1).
test("client calls 270: the chat box is still seen after another tab's menu was opened", function()
	local w, d, W = setup()
	local env = d.env
	local cf1, cf2 = env.DEFAULT_CHAT_FRAME, env.ChatFrame2
	cf1.isDocked, cf2.isDocked = 1, 1
	cf1:ClearAllPoints()
	cf1:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 20, 20)
	cf1:SetSize(400, 160)
	cf1:Show()
	cf2:ClearAllPoints()
	cf2:SetAllPoints(cf1)
	-- the second tab is on screen (left click), then the first tab's menu was opened (right click)
	cf1:Hide()
	cf2:Show()
	env.SELECTED_DOCK_FRAME, env.SELECTED_CHAT_FRAME = cf2, cf2
	ok(W.UI.ChatBox() ~= nil, "setup: seen while no tab menu was opened")
	env.CURRENT_CHAT_FRAME_ID = 1
	eq(env.FCF_GetCurrentChatFrame(), cf1, "setup: the game names the tab whose menu was opened")
	ok(W.UI.ChatBox() ~= nil, "the chat on screen is still seen")
	T.clean(w)
end)

-- With no selected tab to go by, the tab whose menu was opened is the one place left to look: the chat box is there
-- while that other tab shows, and gone when it does not.
test("client calls 270: the other tab's menu is open: the chat box is seen only while that tab shows", function()
	local w, d, W = setup()
	local env = d.env
	local cf1, cf2 = env.DEFAULT_CHAT_FRAME, env.ChatFrame2
	cf1.isDocked, cf2.isDocked = 1, 1
	cf1:ClearAllPoints()
	cf1:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 20, 20)
	cf1:SetSize(400, 160)
	cf1:Hide()
	env.SELECTED_DOCK_FRAME, env.SELECTED_CHAT_FRAME = nil, nil
	env.CURRENT_CHAT_FRAME_ID = 2 -- what a right click on the second tab leaves behind
	cf2:Show()
	ok(W.UI.ChatBox() ~= nil, "the other tab shows: there is a chat box to keep clear of")
	cf2:Hide()
	eq(W.UI.ChatBox(), nil, "the other tab is hidden too: nothing to keep clear of")
	T.clean(w)
end)
