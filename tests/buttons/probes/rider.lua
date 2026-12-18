-- tests/buttons/probes/rider.lua: one probe row per control returned by Lib.controls on
-- home, home_search, home_empty, home_bounty, confirm, worldmap, done_paid, done_unpaid, raincheck.
-- (anchors) srcMatch names a control's source line by its statement text (tests/lib/srctext.lua), never a line number
local S = dofile((debug.getinfo(1, "S").source:gsub("^@", ""):gsub("buttons[/\\]probes[/\\][%w_]+%.lua$", "")) .. "lib/srctext.lua")
local function ok(cond, msg)
	if not cond then error(msg or "probe assertion failed", 2) end
end

local function eq(a, b, msg)
	if a ~= b then
		error((msg or "mismatch") .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2)
	end
end

return {
	-- Shared header, tab bar, minimap and home controls (on home)
	{
		id = "[signal] <Frame> @Phone.lua",
		on = "home",
		does = "Clicking the signal badge opens the Helper copy box (when missing/stale) or the connection status Help page.",
		check = function(ctx)
			local hs = type(ctx.W.HelperStatus) == "function" and ctx.W.HelperStatus() or "mac"
			if hs == "none" or hs == "stale" then
				local box = ctx.W.UI.HelperCopyBox and ctx.W.UI.HelperCopyBox()
				eq(box and box:IsShown() == true, true, "Helper copy box opened when Helper is missing/stale")
			else
				eq(ctx.W.UI.HelpShown(), true, "Help overlay opened for connection status")
			end
		end,
	},
	{
		id = "Wide <Button> @Phone.lua",
		on = "home",
		does = "Clicking Wide unfolds the side pane when the window has room.",
		setup = function(ctx)
			if ctx.W.UI.Fold then ctx.W.UI.Fold.Fits = function() return true end end
		end,
		check = function(ctx)
			eq(ctx.W.UI.Fold.IsUnfolded(), true, "side pane unfolded")
		end,
	},
	{
		id = "(no label) Phone.lua <Button> @Phone.lua",
		on = "home",
		does = "Clicking the phone home indicator bar hides the Wuber window.",
		check = function(ctx)
			eq(ctx.W.UI.IsShown(), false, "window hidden by home bar")
		end,
	},
	{
		id = "[circle] <Button> @Window.lua",
		srcName = "Window.lua close", srcMatch = S.src("Wuber/UI/Window.lua", 'local close = T.RoundButton(top, "close"'),
		on = "home",
		does = "Clicking the window close button hides the Wuber window.",
		check = function(ctx)
			eq(ctx.W.UI.IsShown(), false, "window hidden by close button")
		end,
	},
	{
		id = "[circle] <Button> @Window.lua",
		srcName = "Window.lua gear", srcMatch = S.src("Wuber/UI/Window.lua", 'local gear = T.RoundButton(top, "gear"'),
		on = "home",
		does = "Clicking the settings gear button opens the Settings overlay.",
		check = function(ctx)
			eq(ctx.W.UI.SettingsShown(), true, "Settings overlay opened")
		end,
	},
	{
		id = "Ride <Button> @Window.lua",
		on = "home",
		does = "Clicking the Ride tab switches back to the Ride tab.",
		setup = function(ctx)
			ctx.W.UI.SelectTab("Trips")
			ctx.w:advance(0.2)
		end,
		check = function(ctx)
			eq(ctx.W.UI.state.tab, "Ride", "switched to Ride tab")
		end,
	},
	{
		id = "(no label) Cards.lua <EditBox> @Cards.lua",
		on = "home",
		does = "Clicking the destination search box gives it keyboard focus.",
		check = function(ctx)
			eq(ctx.ctl.f:HasFocus(), true, "search edit box gained focus")
		end,
	},
	{
		id = "Tell me when a driver opens <Button> @Home.lua",
		on = "home",
		does = "Clicking Tell me when a driver opens toggles watching for a driver in saved watch state.",
		check = function(ctx)
			ok(next(ctx.W.db.watch or {}) ~= nil, "saved watch table updated")
		end,
	},
	{
		id = "More <Button> @Home.lua",
		on = "home",
		does = "Clicking More opens the More menu with Pin a bounty, Ping drivers and Why can't I see anyone?.",
		check = function(ctx)
			local empty = ctx.ctl.f:GetParent()
			ok(empty and empty.moreMenu and empty.moreMenu:IsShown(), "More menu opened")
		end,
	},
	{
		id = "Drive with Wuber <Button> @Home.lua",
		on = "home",
		does = "Clicking Drive with Wuber switches to the Drive tab.",
		check = function(ctx)
			eq(ctx.W.UI.state.tab, "Drive", "switched to Drive tab")
		end,
	},
	{
		id = "Trips <Button> @Window.lua",
		on = "home",
		does = "Clicking the Trips tab switches to the Trips tab.",
		check = function(ctx)
			eq(ctx.W.UI.state.tab, "Trips", "switched to Trips tab")
		end,
	},
	{
		id = "Drive <Button> @Window.lua",
		on = "home",
		does = "Clicking the Drive tab switches to the Drive tab.",
		check = function(ctx)
			eq(ctx.W.UI.state.tab, "Drive", "switched to Drive tab")
		end,
	},
	{
		id = "Clickers <Button> @Window.lua",
		on = "home",
		does = "Clicking the Clickers tab (2.5.0, on by default) switches to the Clickers board.",
		check = function(ctx)
			eq(ctx.W.UI.state.tab, "Clickers", "switched to Clickers tab")
		end,
	},
	{
		id = "[circle] <Button> @Minimap.lua",
		on = "home",
		does = "Clicking the minimap button toggles the Wuber window closed.",
		check = function(ctx)
			eq(ctx.W.UI.IsShown(), false, "window toggled closed by minimap button")
		end,
	},

	-- home_search controls
	{
		id = "Undercity <EditBox> @Cards.lua",
		on = "home_search",
		does = "Clicking the populated search box gives it keyboard focus.",
		check = function(ctx)
			eq(ctx.ctl.f:HasFocus(), true, "populated search box gained focus")
		end,
	},
	{
		id = "[circle] <Button> @Cards.lua",
		on = "home_search",
		does = "Clicking the search clear button empties the destination filter.",
		check = function(ctx)
			local f = ctx.W.UI.state.filter
			eq(f and f.place or nil, nil, "destination filter cleared")
		end,
	},
	{
		id = "All <Button> @Home.lua",
		on = "home_search",
		does = "Clicking the All chip clears the active destination filter.",
		check = function(ctx)
			local f = ctx.W.UI.state.filter
			eq(f and f.place or nil, nil, "All chip cleared destination filter")
		end,
	},
	{
		id = "Undercity <Button> @Home.lua",
		on = "home_search",
		does = "Clicking the Undercity chip sets the destination filter to Undercity.",
		setup = function(ctx)
			local W = ctx.W
			W.drivers = {
				["mia runner"] = {
					name = "Mia Runner", key = "mia runner", dest = "Undercity",
					price = 5000, state = "open", heard = W.Now and W.Now() or 100,
				},
			}
			W.UI.SetSearch("")
			if W.UI.RefreshNow then W.UI.RefreshNow() end
			eq(W.UI.state.filter and W.UI.state.filter.place or nil, nil, "filter starts cleared before clicking Undercity")
		end,
		check = function(ctx)
			local f = ctx.W.UI.state.filter
			eq(f and f.place or nil, "Undercity", "Undercity filter active")
		end,
	},

	-- home_bounty controls
	{
		id = "Gadgetzan <EditBox> @Cards.lua",
		on = "home_bounty",
		does = "Clicking the Gadgetzan search box gives it keyboard focus.",
		check = function(ctx)
			eq(ctx.ctl.f:HasFocus(), true, "Gadgetzan search box gained focus")
		end,
	},
	{
		id = "50s <Button> @Home.lua",
		on = "home_bounty",
		does = "Clicking 50s selects 5000 copper as the bounty amount.",
		check = function(ctx)
			local bb = ctx.ctl.f:GetParent()
			eq(bb.copper, 5000, "bounty amount set to 50s (5000c)")
		end,
	},
	{
		id = "75s <Button> @Home.lua",
		on = "home_bounty",
		does = "Clicking 75s selects 7500 copper as the bounty amount.",
		check = function(ctx)
			local bb = ctx.ctl.f:GetParent()
			eq(bb.copper, 7500, "bounty amount set to 75s (7500c)")
		end,
	},
	{
		id = "1g <Button> @Home.lua",
		on = "home_bounty",
		does = "Clicking 1g selects 10000 copper as the bounty amount.",
		check = function(ctx)
			local bb = ctx.ctl.f:GetParent()
			eq(bb.copper, 10000, "bounty amount set to 1g (10000c)")
		end,
	},
	{
		id = "Custom <Button> @Home.lua",
		on = "home_bounty",
		does = "Clicking Custom reveals the custom bounty amount input.",
		check = function(ctx)
			local bb = ctx.ctl.f:GetParent()
			eq(bb.custom:IsShown(), true, "custom bounty input shown")
		end,
	},
	{
		id = "Pin 50s <Button> @Home.lua",
		on = "home_bounty",
		skip = "broadcasts a bounty to other players (and covered by toast in home_bounty)",
	},
	{
		id = "Gadgetzan <Button> @Home.lua",
		on = "home_bounty",
		does = "Clicking the Gadgetzan chip keeps the destination filter on Gadgetzan.",
		check = function(ctx)
			local f = ctx.W.UI.state.filter
			eq(f and f.place or nil, "Gadgetzan", "Gadgetzan filter active")
		end,
	},

	-- confirm controls
	{
		id = "[circle] <Button> @Confirm.lua",
		on = "confirm",
		does = "Clicking the Confirm back button returns to the home screen.",
		check = function(ctx)
			eq(ctx.W.UI.state.screen, "home", "returned to home screen")
		end,
	},
	{
		id = "Driver went offline <Button> @Confirm.lua",
		on = "confirm",
		does = "Clicking the disabled Driver went offline button leaves Confirm open.",
		check = function(ctx)
			eq(ctx.ctl.f.inactive, true, "offline button is disabled")
			eq(ctx.W.UI.state.screen, "confirm", "stayed on confirm screen")
		end,
	},
	{
		id = "(no label) Home.lua <Button> @Home.lua", -- (2.8.1) the map handle at the top of Home's sheet
		on = "home",
		does = "Clicking the handle at the top of the drivers' sheet hides the map (the sheet slides up); the choice is saved (W.db.homeMapHidden).",
		check = function(ctx)
			local W = ctx.W
			eq(W.db.homeMapHidden, true, "the handle's click hid the map (saved)")
			W.db.homeMapHidden = nil -- put back: the next refresh slides nothing, it places the sheet under the map again
			local m = W.Mod("UI.Rider.Home")
			local s = W.UI.state.screens and W.UI.state.screens.home
			if s and s.grab then s.grab:SetScript("OnUpdate", nil) s.grab.snapping = nil end
			if m and m.SyncSheet then m.SyncSheet(s) end
		end,
	},
	{
		id = "(no label) Home.lua <Button> @Home.lua", -- (2.8.1) the map handle at the top of Home's sheet
		on = "home_search",
		does = "Clicking the handle at the top of the drivers' sheet hides the map (the sheet slides up); the choice is saved (W.db.homeMapHidden).",
		check = function(ctx)
			local W = ctx.W
			eq(W.db.homeMapHidden, true, "the handle's click hid the map (saved)")
			W.db.homeMapHidden = nil -- put back: the next refresh slides nothing, it places the sheet under the map again
			local m = W.Mod("UI.Rider.Home")
			local s = W.UI.state.screens and W.UI.state.screens.home
			if s and s.grab then s.grab:SetScript("OnUpdate", nil) s.grab.snapping = nil end
			if m and m.SyncSheet then m.SyncSheet(s) end
		end,
	},
	{
		id = "(no label) Home.lua <Button> @Home.lua", -- (2.8.1) the map handle at the top of Home's sheet
		on = "home_empty",
		does = "Clicking the handle at the top of the drivers' sheet hides the map (the sheet slides up); the choice is saved (W.db.homeMapHidden).",
		check = function(ctx)
			local W = ctx.W
			eq(W.db.homeMapHidden, true, "the handle's click hid the map (saved)")
			W.db.homeMapHidden = nil -- put back: the next refresh slides nothing, it places the sheet under the map again
			local m = W.Mod("UI.Rider.Home")
			local s = W.UI.state.screens and W.UI.state.screens.home
			if s and s.grab then s.grab:SetScript("OnUpdate", nil) s.grab.snapping = nil end
			if m and m.SyncSheet then m.SyncSheet(s) end
		end,
	},
	{
		id = "(no label) Home.lua <Button> @Home.lua", -- (2.8.1) the map handle at the top of Home's sheet
		on = "home_bounty",
		does = "Clicking the handle at the top of the drivers' sheet hides the map (the sheet slides up); the choice is saved (W.db.homeMapHidden).",
		check = function(ctx)
			local W = ctx.W
			eq(W.db.homeMapHidden, true, "the handle's click hid the map (saved)")
			W.db.homeMapHidden = nil -- put back: the next refresh slides nothing, it places the sheet under the map again
			local m = W.Mod("UI.Rider.Home")
			local s = W.UI.state.screens and W.UI.state.screens.home
			if s and s.grab then s.grab:SetScript("OnUpdate", nil) s.grab.snapping = nil end
			if m and m.SyncSheet then m.SyncSheet(s) end
		end,
	},
	{
		id = "(no label) Home.lua <Button> @Home.lua", -- (2.8.1) the map handle at the top of Home's sheet
		on = "drivers_online_real",
		does = "Clicking the handle at the top of the drivers' sheet hides the map (the sheet slides up); the choice is saved (W.db.homeMapHidden).",
		check = function(ctx)
			local W = ctx.W
			eq(W.db.homeMapHidden, true, "the handle's click hid the map (saved)")
			W.db.homeMapHidden = nil -- put back: the next refresh slides nothing, it places the sheet under the map again
			local m = W.Mod("UI.Rider.Home")
			local s = W.UI.state.screens and W.UI.state.screens.home
			if s and s.grab then s.grab:SetScript("OnUpdate", nil) s.grab.snapping = nil end
			if m and m.SyncSheet then m.SyncSheet(s) end
		end,
	},
}