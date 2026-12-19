-- Layout scenes for 2.8.2 "Guild rides on the house" (the driver's setting, Settings, Driving):
--   confirm_guild     the rider's request card for a driver whose guild rides are on the house, the rider in that
--                     guild: no fare in the price's place; the pay line "On the house (guild): nothing to pay, no trade."
--   pay_guild         landed on a guild ride: the pay card says nothing is owed, no tip keys, BALLER MODE still there
--   pay_guild_baller  the same with BALLER MODE on: +5g is all there is to type
--   home_guild        the driver list with guild drivers: "On the house (guild)" in each card's price place
--   tracker_guild     the ride screen on a guild ride before landing: the driver row's fare reads the same
-- Installed by tests/layout/extra_screens.lua, so each works alone (--screen pay_guild) and in a sweep; its words are
-- then drawn in the sweep (tests/locale/fit_coverage.txt). Each builds on the lab's own scene (confirm, arrived) and
-- checks its words itself: a shot without them would prove nothing.
local X = {}

function X.install(L, W)
	local added = {}
	local byId, at = {}, {}
	for i, s in ipairs(L.PHOTO_SCREENS or {}) do byId[s.id], at[s.id] = s, i end
	if not (byId.confirm and byId.arrived and type(W) == "table" and type(W.GuildRideWith) == "function") then return added end
	local K = L.PhotoKit
	local function shotStub(tbl, key, value)
		local t = K and type(K.tour) == "function" and K.tour()
		if not (t and type(K.stub) == "function") then return false end
		t.shotStubs = t.shotStubs or {}
		t.shotStubs[#t.shotStubs + 1] = { tbl, key, tbl[key] }
		return K.stub(tbl, key, value)
	end
	local function screen(w, id)
		local s = type(w.UI.state) == "table" and type(w.UI.state.screens) == "table" and w.UI.state.screens[id]
		if type(s) == "table" and type(s.update) == "function" then s.update() end
		return s
	end

	table.insert(L.PHOTO_SCREENS, at.confirm + 1, { id = "confirm_guild", side = "rider", unfold = true,
		title = "Confirm: a driver whose guild rides are on the house, and we are in that guild (2.8.2)",
		run = function(w)
			shotStub(w, "GuildRideWith", function() return true end)
			local r = byId.confirm.run(w)
			if r ~= true then return r end
			if type(w.UI.Refresh) == "function" then w.UI.Refresh(true) end
			local s = screen(w, "confirm")
			local price = type(s) == "table" and s.card and s.card.price
			if not price then return "no confirm card" end
			if (price:GetText() or "") ~= "" then return "the card's price reads: " .. tostring(price:GetText()) end
			if not (s.note and s.note:GetText() == w.L["On the house (guild): nothing to pay, no trade."]) then
				return "the pay line reads: " .. tostring(s.note and s.note:GetText())
			end
			return true
		end })
	added[#added + 1] = "confirm_guild"
	for i, s in ipairs(L.PHOTO_SCREENS) do at[s.id] = i end

	-- the driver list (Home) with every demo driver a guild driver: "On the house (guild)" in each card's price place
	if byId.home then
		table.insert(L.PHOTO_SCREENS, at.home + 1, { id = "home_guild", side = "rider",
			title = "Home: drivers whose guild rides are on the house, we are in their guild (2.8.2)",
			run = function(w)
				shotStub(w, "GuildRideWith", function() return true end)
				return byId.home.run(w)
			end })
		added[#added + 1] = "home_guild"
		for i, s in ipairs(L.PHOTO_SCREENS) do at[s.id] = i end
	end
	-- the ride tracker on a guild ride before landing: the driver row's fare reads "On the house (guild)"
	if byId.tracker then
		table.insert(L.PHOTO_SCREENS, at.tracker + 1, { id = "tracker_guild", side = "rider",
			title = "Driver found, on a guild ride on the house (2.8.2)",
			run = function(w)
				local r = byId.tracker.run(w)
				if r ~= true then return r end
				local ride = w.ride
				if type(ride) ~= "table" then return "no demo ride" end
				ride.price, ride.gifted, ride.guildRide = 0, true, true
				w.Fire("RIDE")
				if type(w.UI.Refresh) == "function" then w.UI.Refresh(true) end
				local s = screen(w, "found")
				local price = type(s) == "table" and s.card and s.card.price
				if price and price:IsVisible() and price:GetText() ~= w.L["On the house (guild)"] then
					return "the driver row's fare reads: " .. tostring(price:GetText())
				end
				return true
			end })
		added[#added + 1] = "tracker_guild"
		for i, s in ipairs(L.PHOTO_SCREENS) do at[s.id] = i end
	end

	local function payScene(id, title, baller)
		return { id = id, side = "rider", title = title, run = function(w)
			local r = byId.arrived.run(w)
			if r ~= true then return r end
			local ride = w.ride
			if type(ride) ~= "table" then return "no demo ride" end
			ride.price, ride.gifted, ride.guildRide, ride.baller, ride.payee, ride.payto = 0, true, true, baller or nil, nil, nil
			w.Fire("RIDE")
			if type(w.UI.Refresh) == "function" then w.UI.Refresh(true) end
			local s = screen(w, "found")
			if type(s) ~= "table" then return "no ride screen" end
			if not (s.pay and s.pay:IsShown()) then return "the pay card is not up" end
			if not (s.ballerBtn and s.ballerBtn:IsShown()) then return "BALLER MODE is not offered" end
			for _, b in ipairs(s.tipKeys or {}) do
				if b:IsShown() then return "a tip key shows on a ride with no fare" end
			end
			local sub = s.pay.sub and s.pay.sub:GetText() or ""
			if not sub:find(w.L["On the house (guild)"], 1, true) then return "the pay card's line reads: " .. sub end
			local big = s.pay.big and s.pay.big:GetText()
			local wantBig = baller and w.Money(w.BALLER_TIP or 50000) or w.L["Nothing to pay"]
			if big ~= wantBig then return "the pay card's amount reads: " .. tostring(big) end
			return true
		end }
	end
	table.insert(L.PHOTO_SCREENS, at.arrived + 1, payScene("pay_guild", "Landed on a guild ride: nothing to pay, BALLER MODE still offered (2.8.2)", false))
	table.insert(L.PHOTO_SCREENS, at.arrived + 2, payScene("pay_guild_baller", "A guild ride with BALLER MODE on: only the +5g tip (2.8.2)", true))
	added[#added + 1] = "pay_guild"
	added[#added + 1] = "pay_guild_baller"
	return added
end

return X
