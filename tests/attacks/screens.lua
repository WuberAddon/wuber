-- tests/attacks/screens.lua: the screens with a summon button, for tests/attacks/contracts.lua (its header says what a screen is).
-- A rebuilt screen changes its entry here (or adds one); the promises stay the same.
return function(T)
	local function ui(S) return S.r.W.UI.state end
	local function home(S) return ui(S).screens.home end
	local function tapTile(S, place)
		for _, tile in ipairs(home(S).where.tiles) do
			if tile.place == place and T.H.visible(tile) then S.r:clickOn(tile) return end
		end
		error("control: no tile for " .. place, 2)
	end
	return {
		-- a driver's page
		confirm = { id = "page", name = "the driver's page", kind = "driver", overlay = "WuberRequestButton",
			open = function(S) S.r.W.UI.Show("confirm", S.akey) end,
			button = function(S) return ui(S).screens.confirm.request end,
			words = function(S) return ui(S).screens.confirm.card.price:GetText() or "" end,
			raincheck = function(S) S.r:clickOn(ui(S).screens.confirm.rc.toggle) end,
			other = function(S) S.r.W.UI.Show("confirm", S.bkey) end },
		-- a place's page: "Request summon, up to ..."
		place = { id = "place", name = "the place's page", kind = "place", overlay = "WuberRequestButton",
			open = function(S) S.r.W.UI.Show("place", "Ratchet") end,
			button = function(S) return ui(S).screens.confirm.request end,
			words = function(S) return ui(S).screens.confirm.request.label:GetText() or "" end,
			other = function(S) S.r.W.UI.Show("place", "Booty Bay") end },
		-- "Where to?": Summon me
		home = { id = "home", name = "Where to?", kind = "place", simple = true, overlay = "WuberRequestButton",
			open = function(S) ui(S).wherePlace = "Ratchet" S.r.W.UI.Show("home") end,
			button = function(S) return ui(S).screens.home.where.go end,
			words = function(S) return ui(S).screens.home.where.go.sub:GetText() or "" end,
			tap = tapTile,
			other = function(S) tapTile(S, "Booty Bay") end },
		-- a driver's row in the list: row(S, key) the part that is clicked; ride(S, key) its small Ride button
		rows = {
			open = function(S) S.r.W.UI.Show("home") end,
			row = function(S, key) return ui(S).cards[key] end,
			ride = function(S, key) return ui(S).cards[key].ride end,
		},
		-- the look whose status line is drawn inside the window (a live island, no status bar): look(S) chooses it, or false (today);
		-- line(S, on) puts the line up or takes it away
		status = { look = function() return false end, line = function() end },
		-- "Ask for a summon", today the bounty card of the empty driver list
		ask = {
			-- the player types a place
			type = function(S, place)
				S.r.W.SetAdvanced(true)
				S.r.W.UI.Show("home")
				S.w:advance(2.5)
				S.r.W.UI.SetSearch(place)
				S.r.W.UI.RefreshNow()
				S.w:advance(0.5)
			end,
			-- the button that asks, or nil when none is offered
			button = function(S)
				local bounty = home(S).empty and home(S).empty.bounty
				return bounty and T.H.visible(bounty.pin) and bounty.pin or nil
			end,
			-- the player picks a price and asks
			ask = function(S, copper)
				local bounty = home(S).empty.bounty
				for _, pick in ipairs(bounty.picks) do if pick.copper == copper then S.r:clickOn(pick) end end
				S.r:clickOn(bounty.pin)
				S.w:advance(1)
			end,
			-- the Request button for the driver who opened there, on whatever page the ask left the player; none today
			leads = function() return nil end,
		},
	}
end
