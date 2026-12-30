-- tests/attacks/screens.lua: the screens with a summon button, for tests/attacks/contracts.lua (its header says what a screen is).
-- A rebuilt screen changes its entry here (or adds one); the promises stay the same.
return function(T)
	local H = T.H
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
			other = function(S) S.r.W.UI.Show("confirm", S.bkey) end },
		-- a place's page: "Summon me, up to ..."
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
		-- the look whose status line is drawn inside the window: a live island, only while a ride runs, and no line with the time.
		-- look(S) chooses it, with nothing in the island yet; line(S, on) puts the ride's words up in it or takes them away
		status = {
			look = function(S)
				local W = S.r.W
				local Phone, Theme = W.Mod("UI.Phone"), W.Theme
				S.pillWords = S.pillWords or Phone.pillWords
				Phone.pillWords = function() return nil end
				Theme.SetLookValue("island", "ride")
				Theme.SetLookValue("clock", false)
				W.UI.UpdateStatusBar()
				S.w:advance(1)
				local island = ui(S).phone.island
				return Theme.Look("island") == "ride" and Theme.Look("clock") == false and not H.visible(island)
			end,
			line = function(S, on)
				local W = S.r.W
				W.Mod("UI.Phone").pillWords = on and S.pillWords or function() return nil end
				W.UI.UpdateStatusBar()
				S.w:advance(1)
				T.eq(H.visible(ui(S).phone.island), on, "control: the status line is " .. (on and "up" or "away"))
			end,
		},
		-- "Ask for a summon": a block on Ride home while nobody goes to the place that was typed (UI/Rider/Confirm.lua)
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
			button = function(S) return S.r:button("^Ask for a summon", { pattern = true }) end,
			-- the player picks a price and asks; for a zone the first of its towns before that
			ask = function(S, copper)
				local towns = S.r.W.Mod("UI.Rider.Confirm").Data({ view = "ask", place = ui(S).filter and ui(S).filter.place }).towns
				if towns then
					S.r:clickOn(S.r:button(towns[1].label) or error("control: no button for " .. towns[1].label, 2))
					S.w:advance(0.5)
				end
				S.r:clickOn(S.r:button(S.r.W.Money(copper)) or error("control: no button for " .. S.r.W.Money(copper), 2))
				S.w:advance(0.2)
				S.r:clickOn(S.r:button("^Ask for a summon", { pattern = true }) or error("control: no button that asks", 2))
				S.w:advance(1)
			end,
			-- the Request button for the driver who opened there, on whatever page the ask left the player
			leads = function(S) return S.r.W.UI.SlotButtons().request end,
		},
	}
end
