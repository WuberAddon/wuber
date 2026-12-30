-- tests/buttons/probes/rider.lua: one probe row per control returned by Lib.controls on
-- home, home_search, home_empty, home_bounty, confirm, worldmap, done_paid, done_unpaid.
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
		does = "Clicking More opens the More menu with Ask for a summon, Ping drivers and Why can't I see anyone?.",
		check = function(ctx)
			local list = ctx.W.UI.state.screens.home.parts.more.list
			for _, id in ipairs({ "pin", "ping", "why" }) do ok(list:Row(id) and list:Row(id):IsVisible(), "More menu opened: " .. id) end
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
		id = "Eats <Button> @Window.lua",
		on = "home",
		does = "Clicking the Eats tab (3.0.0) switches to Wuber Eats.",
		check = function(ctx)
			eq(ctx.W.UI.state.tab, "Eats", "switched to Eats tab")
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
		id = "All <Button> @ListBar.lua",
		on = "home_search",
		does = "Clicking the All chip clears the active destination filter.",
		check = function(ctx)
			local f = ctx.W.UI.state.filter
			eq(f and f.place or nil, nil, "All chip cleared destination filter")
		end,
	},
	{
		id = "Undercity <Button> @ListBar.lua",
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
		id = "1g 50s <Button> @Confirm.lua",
		on = "home_bounty",
		does = "Clicking 1g 50s selects 15000 copper as the bounty amount.",
		check = function(ctx)
			eq(ctx.ctl.f.style, "violet", "1g 50s is the amount picked")
			ok(ctx.c:button("Ask for a summon · 1g 50s"), "the button that sends the wish says 1g 50s")
		end,
	},
	{
		id = "2g <Button> @Confirm.lua",
		on = "home_bounty",
		does = "Clicking 2g selects 20000 copper as the bounty amount.",
		check = function(ctx)
			eq(ctx.ctl.f.style, "violet", "2g is the amount picked")
			ok(ctx.c:button("Ask for a summon · 2g"), "the button that sends the wish says 2g")
		end,
	},
	{
		id = "1g <Button> @Confirm.lua",
		on = "home_bounty",
		does = "Clicking 1g selects 10000 copper as the bounty amount.",
		check = function(ctx)
			eq(ctx.ctl.f.style, "violet", "1g is the amount picked")
			ok(ctx.c:button("Ask for a summon · 1g"), "the button that sends the wish says 1g")
		end,
	},
	{
		id = "Custom <Button> @Confirm.lua",
		on = "home_bounty",
		does = "Clicking Custom reveals the custom bounty amount input.",
		check = function(ctx)
			eq(ctx.ctl.f.style, "violet", "Custom is picked")
			local first = ctx.c:button("1g")
			ok(first and first.style ~= "violet", "and 1g no longer (the box itself: tests/v3_slots_request/ask_test.lua)")
		end,
	},
	{
		id = "Ask for a summon · 1g <Button> @Confirm.lua",
		on = "home_bounty",
		skip = "broadcasts a bounty to other players (and covered by toast in home_bounty)",
	},
	{
		id = "Gadgetzan <Button> @ListBar.lua",
		on = "home_bounty",
		does = "Clicking the Gadgetzan chip keeps the destination filter on Gadgetzan.",
		check = function(ctx)
			local f = ctx.W.UI.state.filter
			eq(f and f.place or nil, "Gadgetzan", "Gadgetzan filter active")
		end,
	},

	-- confirm controls
	{
		id = "[circle] <Button> @Ride.lua",
		on = "confirm",
		does = "Clicking the Confirm back button returns to the home screen.",
		check = function(ctx)
			eq(ctx.W.UI.state.screen, "home", "returned to home screen")
		end,
	},
	{
		id = "See all drivers <Button> @Confirm.lua",
		on = "confirm",
		does = "The page of a driver who has gone: clicking See all drivers opens the list of drivers.",
		check = function(ctx)
			ok(not ctx.ctl.f.inactive, "the button is on")
			eq(ctx.W.UI.state.screen, "home", "back on Ride home")
		end,
	},
	{
		id = "Tell me when a driver opens <Button> @Confirm.lua", -- (effects.lua has it with the alert on: "We'll tell you when one's online")
		on = "where_to_empty",
		does = "\"Where to?\" with nobody open: clicking the big button puts the alert for any driver on.",
		check = function(ctx)
			ok((ctx.W.db.watch or {})[ctx.W.WATCH_ANY] ~= nil, "the alert for any driver is saved")
		end,
	},
	{
		id = "STOWAWAYS <Button> @FlightMap.lua", -- (2.8.1) the Stowaways row on Home
		on = "home",
		does = "Clicking the Stowaways row opens the Flight map / Stowaways screen.",
		check = function(ctx)
			eq(ctx.W.UI.state.screen, "flightmap", "opened the flightmap screen")
		end,
	},
}