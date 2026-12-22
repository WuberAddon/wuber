-- Cases taken out of tests/mutation/b15_rider_ui_guards_test.lua when version 3 was split up: they look at the screens of the part "toasts" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function makeBoxFrame(l, r, b, t, visible, scale)
	return {
		GetLeft = function() return l end,
		GetRight = function() return r end,
		GetBottom = function() return b end,
		GetTop = function() return t end,
		GetEffectiveScale = function() return scale or 1 end,
		IsVisible = function() return visible ~= false end,
	}
end

---------------------------------------------------------------------------
-- Wuber/UI/Toasts.lua guards
---------------------------------------------------------------------------

-- guards Wuber/UI/Toasts.lua:56 (negate if: hidden undocked DEFAULT_CHAT_FRAME does not fall back to SELECTED_CHAT_FRAME)
-- guards Wuber/UI/Toasts.lua:77 (drop/negate if: ChatBox(true) expands to include visible editBox)
test("mutation b15 toasts ChatBox checks dock state and includes visible editBox when requested", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local UI = r.W.UI
	local env = r.env

	local origChat = env.DEFAULT_CHAT_FRAME
	local origSel = env.SELECTED_CHAT_FRAME
	local origCur = env.FCF_GetCurrentChatFrame

	local chat = makeBoxFrame(20, 320, 40, 200, false)
	chat.isDocked = false
	local sel = makeBoxFrame(20, 320, 40, 200, true)
	sel.isDocked = true
	env.DEFAULT_CHAT_FRAME = chat
	env.SELECTED_CHAT_FRAME = sel
	env.FCF_GetCurrentChatFrame = function() return sel end

	eq(UI.ChatBox(), nil, "hidden undocked default chat returns nil even if selected chat is docked")

	chat.isDocked = true
	local dockedBox = UI.ChatBox()
	ok(dockedBox ~= nil, "hidden docked default chat uses dock when selected docked tab is visible")

	chat.IsVisible = function() return true end
	chat.editBox = makeBoxFrame(10, 350, 10, 36, true)
	local plain = UI.ChatBox(false)
	local withEdit = UI.ChatBox(true)
	ok(plain and withEdit, "both boxes returned")
	ok(withEdit[3] < plain[3], "edit=true expands bottom to include editBox")
	ok(withEdit[2] > plain[2], "edit=true expands right to include editBox")

	env.DEFAULT_CHAT_FRAME = origChat
	env.SELECTED_CHAT_FRAME = origSel
	env.FCF_GetCurrentChatFrame = origCur
	T.clean(w)
end)

-- guards Wuber/UI/Toasts.lua:144 (cmp <=-> >: HudBoxes ignores huge holder frames >40% of screen)
-- guards Wuber/UI/Toasts.lua:172 (cmp >-> <: ClearOfHud never places a box over an avoid box)
test("mutation b15 toasts HudBoxes filters huge holders and ClearOfHud respects avoid boxes", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local UI = r.W.UI
	local env = r.env

	local origBar = env.MainMenuBar
	local origMulti = env.MultiBarBottomLeft
	local sw = env.UIParent:GetWidth()
	local sh = env.UIParent:GetHeight()

	env.MainMenuBar = makeBoxFrame(0, sw * 0.9, 0, sh * 0.9, true)
	env.MultiBarBottomLeft = makeBoxFrame(100, 300, 10, 50, true)
	local boxes = UI.HudBoxes()
	local foundSmall, foundHuge = false, false
	for _, b in ipairs(boxes) do
		if b[1] == 100 and b[2] == 300 then foundSmall = true end
		if b[2] - b[1] > sw * 0.8 then foundHuge = true end
	end
	ok(foundSmall, "normal-sized action bar is included")
	ok(not foundHuge, "huge holder frame >40% of screen is excluded")

	local avoid = { { 0, sw, 0, sh } }
	local nl, nb, moved, clear = UI.ClearOfHud(120, 20, 200, 40, avoid, false)
	eq(moved, false, "cannot move when avoid covers the entire screen")
	eq(clear, false, "reports not clear when overlapping HUD and avoid")
	eq(nl, 120, "stays at original x")
	eq(nb, 20, "stays at original y")

	env.MainMenuBar = origBar
	env.MultiBarBottomLeft = origMulti
	T.clean(w)
end)

-- guards Wuber/UI/Toasts.lua:472 (cmp ~=->==: held fav toast is queued via WhenMayOpen, update toast is not)
test("mutation b15 toasts held fav toast queues for later while update toast is dropped", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local UI = r.W.UI

	local origMay = UI.MayOpen
	local origWhen = UI.WhenMayOpen
	local queued = {}
	UI.MayOpen = function() return false end
	UI.WhenMayOpen = function(what, fn, opts)
		queued[#queued + 1] = { what = what, fn = fn, key = opts and opts.key }
	end

	eq(UI.Toast("Update available", "update"), nil, "update toast held when MayOpen is false")
	eq(#queued, 0, "update toast is not queued in WhenMayOpen")

	eq(UI.Toast("Fav driver online", "fav"), nil, "fav toast held when MayOpen is false")
	eq(#queued, 1, "fav toast is queued in WhenMayOpen")
	eq(queued[1].what, "toast", "fav toast uses background toast gate")

	UI.MayOpen = origMay
	UI.WhenMayOpen = origWhen
	T.clean(w)
end)

-- guards Wuber/UI/Toasts.lua:492 (cmp ~=->==: undo toast stacks under sticky portal toast, info toast is dropped)
-- guards Wuber/UI/Toasts.lua:577 (return true: UndoPending reflects live undo toast state)
test("mutation b15 toasts undo toast stacks under sticky portal toast and UndoPending tracks it", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local UI = r.W.UI

	local p = UI.Toast("CLICK THE PORTAL", "portal")
	ok(p ~= nil, "sticky portal toast shown")
	eq(UI.Toast("Minor info", "info"), nil, "info toast dropped while sticky portal toast is up")
	eq(UI.UndoPending(), false, "no undo pending before UndoToast")

	local undone = false
	local u = UI.UndoToast("3 settings reset.", function() undone = true end)
	ok(u ~= nil, "undo toast stacks under sticky portal toast")
	eq(UI.UndoPending(), true, "UndoPending is true while undo toast is up")

	r:clickOn(u.undo)
	ok(undone, "clicking Undo button runs undo callback")
	eq(UI.UndoPending(), false, "UndoPending is false after Undo is clicked")
	T.clean(w)
end)
