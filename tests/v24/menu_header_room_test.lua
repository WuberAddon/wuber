-- The row menu (hold a rider's name) never covers the Sell / Raid summons switch in the header.
-- Found by the bug hunt (universal.layout after b4console.row_hold_opens_menu): in Advanced, a joined rider who asked in
-- chat gets 8 options (one of them two lines), the sheet grew to 516 in a 544 high page and its card covered the lower
-- half of the "Sell summons" label. Every option must stay reachable inside the sheet.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local DAN = "Dan Miller"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function vis(f) return f ~= nil and f.IsVisible ~= nil and f:IsVisible() == true end

test("v24 menu room: the row menu of a joined rider stays under the Sell / Raid switch and every option is reachable", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Orgrimmar", shards = 10 })
	T.settle(w)
	local W = a.W
	if W.UI.WindowWide then W.UI.WindowWide(false) end
	if W.SetAdvanced then W.SetAdvanced(true) end
	T.openDrive(a)
	W.UI.ShowDrive("console")
	W.Drive.opts().autoInvite = true
	ok(W.Drive.SetOpen(true), "driver open in Orgrimmar")
	w:advance(3)
	w:addBot(DAN, { spot = "Ratchet" })
	w:advance(1)
	w:botWhisper(DAN, a, "summon pls")
	w:advance(6)
	local dan = W.Drive.customers[key(DAN)]
	ok(dan ~= nil, "Dan is on the list")
	eq(W.Advanced(), true, "Advanced is on")
	ok(W.Driver.OpenMenu(dan), "open Dan's row menu")
	w:advance(1.5)
	local v = W.Driver.ui.console
	local bar = v and v.modeBar
	ok(vis(bar), "the Sell / Raid switch is shown in Advanced")
	local menu = W.UI.drive and (W.UI.drive.menu or (W.UI.drive.screens and W.UI.drive.screens.menu))
	ok(menu and menu.frame and menu.frame.card, "the menu sheet exists")
	local card = menu.frame.card
	local shown = 0
	for _, r in pairs(menu.items) do if r:IsShown() then shown = shown + 1 end end
	ok(shown >= 8, "Dan's menu has at least 8 options (got " .. shown .. ")")
	-- the promise: the sheet's card stays below the switch (it may dim it, never cut it)
	ok(card:GetTop() <= bar:GetBottom() + 0.01,
		("the menu's top (%.1f) stays below the Sell / Raid switch (bottom %.1f)"):format(card:GetTop(), bar:GetBottom()))
	-- and no option is lost: each one lies inside the sheet, or the menu scrolls to it
	local scroll = menu.scroll
	for id, r in pairs(menu.items) do
		if r:IsShown() then
			ok(r:GetTop() <= card:GetTop() + 0.01 or (scroll and scroll.max and scroll.max > 0),
				"option " .. tostring(id) .. " is not above the sheet")
			local inside = r:GetBottom() >= card:GetBottom() - 0.01
			if not inside and scroll and scroll.ScrollTo then
				scroll:ScrollTo(scroll.max, true)
				inside = r:GetBottom() >= card:GetBottom() - 0.01
				scroll:ScrollTo(0, true)
			end
			ok(inside, "option " .. tostring(id) .. " can be seen inside the sheet")
		end
	end
	menu.frame:Close(true)
end)
