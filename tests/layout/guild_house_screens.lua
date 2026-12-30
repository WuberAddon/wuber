-- Layout scenes for 2.8.2 "Guild rides on the house" (the driver's setting, Settings, Driving):
--   confirm_guild     the rider's request card for a driver whose guild rides are on the house, the rider in that
--                     guild: no fare in the price's place; the pay line "On the house (guild): nothing to pay, no trade."
--   pay_guild         landed on a guild ride: the pay card says nothing is owed, no tip keys, BALLER MODE still there
--   pay_guild_baller  the same with BALLER MODE on: +5g is all there is to type
--   tracker_guild     the ride screen on a guild ride before landing: no fare in the driver row's slot
--   console_guild     the driver console with a landed guild rider: "Guildie: on the house", and (3.0.0) one who did not book: the
--                     note "Guildie: free with Wuber"
--   trips_guild       Trips with the newest trip a guild ride: "On the house"
--   settings_guild_seen  Settings, Driving: "What riders see about you" with its guild line, the setting on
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
			if price:GetText() ~= w.L["On the house"] then -- (3.0.0: said where the fare stands)
				return "the card's price reads: " .. tostring(price:GetText())
			end
			if not (s.pay and s.pay:IsVisible() and s.pay.text:GetText() == w.L["On the house (guild): nothing to pay, no trade."]) then
				return "the pay line reads: " .. tostring(s.pay and s.pay.text:GetText())
			end
			return true
		end })
	added[#added + 1] = "confirm_guild"
	for i, s in ipairs(L.PHOTO_SCREENS) do at[s.id] = i end

	-- the ride tracker on a guild ride before landing: no fare in the driver row's fare slot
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
				if price and (price:GetText() or ""):find("%d") then
					return "the driver row's fare reads: " .. tostring(price:GetText())
				end
				return true
			end })
		added[#added + 1] = "tracker_guild"
		for i, s in ipairs(L.PHOTO_SCREENS) do at[s.id] = i end
	end

	-- a text drawn anywhere under the screen (nil when no frame tree can be walked here)
	local function drawn(text)
		local root = rawget(_G, "UIParent")
		if type(root) ~= "table" or type(root.GetChildren) ~= "function" then return nil end
		local seen = {}
		local function walk(f, depth)
			if depth > 30 or seen[f] then return false end
			seen[f] = true
			if type(f.GetRegions) == "function" then
				for _, r in ipairs({ f:GetRegions() }) do
					if type(r.GetText) == "function" and r:GetText() == text and (type(r.IsVisible) ~= "function" or r:IsVisible()) then return true end
				end
			end
			if type(f.GetChildren) == "function" then
				for _, ch in ipairs({ f:GetChildren() }) do if walk(ch, depth + 1) then return true end end
			end
			return false
		end
		return walk(root, 0)
	end

	-- the driver console with a landed guild rider: the row says "Guildie: on the house", no fare to collect
	-- (last in the list: a click on its rows must not leave anything open for a later console scene's own clicks)
	if byId.console_open then
		table.insert(L.PHOTO_SCREENS, #L.PHOTO_SCREENS + 1, { id = "console_guild", side = "driver", unfold = true,
			title = "Driver console: a guild rider landed on a ride on the house (2.8.2)",
			run = function(w)
				local r = byId.console_open.run(w)
				if r ~= true then return r end
				local cs = type(w.Drive) == "table" and w.Drive.customers
				local c = type(cs) == "table" and cs["eve night"]
				if type(c) ~= "table" then return "no landed demo rider" end
				shotStub(c, "gifted", true)
				shotStub(c, "guildHouse", true)
				local note = w.L["Guildie: free with Wuber"]
				local other
				for _, o in pairs(cs) do if o ~= c and o.state == "joined" and not o.crewRide and (not other or o.key < other.key) then other = o end end
				if not other then return "no demo rider who is ready to summon" end
				shotStub(w.Drive, "GuildHouseHint", function(x) return x == other and note or nil end)
				local D = w.Driver
				if type(D) == "table" and type(D.RefreshNow) == "function" then D.RefreshNow() elseif type(D) == "table" and type(D.Refresh) == "function" then D.Refresh(true) end
				if drawn(w.L["Guildie: on the house"]) == false then return "no \"Guildie: on the house\" on the console" end
				if drawn(note) == false then return "no \"Guildie: free with Wuber\" on the console" end
				return true
			end })
		added[#added + 1] = "console_guild"
		for i, s in ipairs(L.PHOTO_SCREENS) do at[s.id] = i end
	end
	-- Trips with the newest trip a guild ride: its price place reads "On the house"
	if byId.trips then
		table.insert(L.PHOTO_SCREENS, at.trips + 1, { id = "trips_guild", side = "rider", unfold = true,
			title = "Trips: the newest trip a guild ride on the house (2.8.2)",
			run = function(w)
				local r = byId.trips.run(w)
				if r ~= true then return r end
				local rides = type(w.db) == "table" and w.db.rides
				local t = type(rides) == "table" and rides[#rides]
				if type(t) ~= "table" then return "no demo trips" end
				shotStub(t, "guild", true)
				shotStub(t, "unpaid", nil)
				if type(w.UI.UpdateTrips) == "function" then w.UI.UpdateTrips() end
				local tr = w.UI.trips
				local row = type(tr) == "table" and type(tr.rows) == "table" and tr.rows[1]
				if not (row and row.price and row.price:GetText() == w.L["On the house"]) then
					return "the newest trip's price reads: " .. tostring(row and row.price and row.price:GetText())
				end
				return true
			end })
		added[#added + 1] = "trips_guild"
		for i, s in ipairs(L.PHOTO_SCREENS) do at[s.id] = i end
	end

	-- a text in the tooltip of the row "What riders see about you" (3.0.0: the row says it in short, its tooltip in full)
	local function saidInTip(w, text)
		local st = w.UI.settings
		for _, r in ipairs(type(st) == "table" and type(st.rows) == "table" and st.rows or {}) do
			local tip = type(r.wuberTip) == "table" and r.wuberTip.text
			if type(tip) == "string" and tip:find(text, 1, true) then return true end
		end
		return false
	end
	-- Settings, Driving: the privacy block "What riders see about you" with the setting on; its guild line (the beacon's
	-- guild flag, D field 31) is drawn as the block's last sentence, so the text fit pass measures it in every language
	local settingsBase = nil
	for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == "settings" then settingsBase = s end end
	if settingsBase and type(settingsBase.run) == "function" and type(L.PhotoOpenSetting) == "function" then
		local entry = { id = "settings_guild_seen", side = "settings", unfold = true,
			title = "Settings: Driving, what riders see about you with guild rides on the house on (2.8.2)",
			run = function(w)
				local r = settingsBase.run(w)
				if r ~= true then return r end
				local DR = w.Drive
				local o = type(DR) == "table" and type(DR.opts) == "function" and DR.opts()
				if type(o) == "table" then shotStub(o, "guildHouse", true) end
				local okp, P = pcall(w.Mod, "UI.Settings.Panel")
				if not okp then P = nil end
				r = L.PhotoOpenSetting(w.UI, P, w.L["What riders see about you"])
				if r ~= true then return r end
				local line = w.L["While you are open with \"Guild rides on the house\" on, every Wuber user on your realm and faction can also see that guildies who book you with Wuber ride free."]
				if not saidInTip(w, line) then return "the guild line is not in the row's tooltip" end
				return true
			end }
		if at.settings_invite then
			table.insert(L.PHOTO_SCREENS, at.settings_invite + 1, entry)
		else
			L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = entry
		end
		added[#added + 1] = "settings_guild_seen"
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
			if not (s.data and s.data.pay) then return "the pay page is not up" end
			if not (s.ballerBtn and s.ballerBtn:IsShown()) then return "BALLER MODE is not offered" end
			for _, b in ipairs(s.tipKeys or {}) do
				if b:IsShown() then return "a tip key shows on a ride with no fare" end
			end
			local sub = s.payLine and s.payLine:GetText() or ""
			if not baller then sub = s.card.note:IsShown() and s.card.note:GetText() or "" end -- (with no tip the words stand under the sum)
			if not sub:find(w.L["On the house (guild)"], 1, true) then return "the pay page's line reads: " .. sub end
			local sum = baller and s.card.big or s.card.price
			local big = sum:IsShown() and sum:GetText()
			local wantBig = baller and w.Money(w.BALLER_TIP or 50000) or w.L["Nothing to pay"]
			if big ~= wantBig then return "the pay page's amount reads: " .. tostring(big) end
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
