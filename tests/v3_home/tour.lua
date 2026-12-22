-- The extra shots of the part "home" in the photo tour and the layout check. tests/layout/extra_screens.lua finds this file by
-- itself and says what an entry looks like. `at` is the place in the tour: a shot finds the game as the shot before left it.
local TOUR = {}

TOUR[#TOUR + 1] = { at = 50, install = function(L, W, X, added)
	local mod, shotStub = X.mod, X.shotStub(L)
	-- (round 46, FEAT-01 b) the usual summon said: on the rider's list (the tour's home shot, the open drivers sending
	-- 59 s and 900 s, nobody waiting) and at the end of the booking card's grey line with a long place (Bob, two friends)
	local homeBase = X.shot(L, "home")
	if homeBase and type(homeBase.run) == "function" and mod(W, "UI.Rider.Cards") then
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "home_usual", side = "rider", unfold = true,
			title = "Rider home: open drivers' cards say Usually about 59 sec and Usually about 15 min",
			run = function(w)
				local r = homeBase.run(w)
				if r ~= true then return r end
				local set = { ["mia runner"] = 59, ["bob stone"] = 900, ["anita lift"] = 59 }
				for key, secs in pairs(set) do
					local d = type(w.drivers) == "table" and w.drivers[key]
					if d then
						shotStub(d, "avgSummon", secs)
						shotStub(d, "queue", 0)
						shotStub(d, "state", "open")
					end
				end
				w.UI.Show("home")
				if w.UI.RefreshNow then w.UI.RefreshNow() end
				return true
			end }
		added[#added + 1] = "home_usual"
	end
end }

TOUR[#TOUR + 1] = { at = 160, install = function(L, W, X, added)
	local mod, shotStub = X.mod, X.shotStub(L)
	local homeBase = X.shot(L, "home")
	-- (round 47, AUD-168) busy driver cards with the longest sub line ("To Feathermoon Stronghold · Summoned by
	-- Bartholomewx") beside the amber state text: busy with a long queue, busy and the group full
	if homeBase and type(homeBase.run) == "function" and mod(W, "UI.Rider.Cards") then
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "home_busy_long", side = "rider", unfold = true,
			title = "Rider home: busy cards with the longest place and Warlock name beside Busy, N waiting",
			run = function(w)
				local r = homeBase.run(w)
				if r ~= true then return r end
				local mix = { ["mia runner"] = { "busy", 12, 3 }, ["bob stone"] = { "busy", 99, 0 } }
				local n = 0
				for key, v in pairs(mix) do
					local d = type(w.drivers) == "table" and w.drivers[key]
					if d then
						n = n + 1
						shotStub(d, "state", v[1])
						shotStub(d, "queue", v[2])
						shotStub(d, "seats", v[3])
						shotStub(d, "dest", "Feathermoon Stronghold")
						shotStub(d, "summoner", "Bartholomewx")
					end
				end
				if n == 0 then return "the tour has no drivers to make busy" end
				-- (2.7.0) this scene is about the driver cards and scrolls to the list's end: the flight map row (there once an
				-- earlier shot's flight map was read; it has shots of its own) would be left half above the view
				shotStub(w.db, "flightMapCard", false)
				-- (2.7.0) the same for the Stowaway row: the rider stands in a capital and a spot of the day is often right
				-- there, so the row would stand above the Sort chips and the scroll to the end would cut them (zhTW, 10 px)
				shotStub(w.db, "stowOff", true)
				w.UI.Show("home")
				if w.UI.RefreshNow then w.UI.RefreshNow() end
				-- the list scrolls and the tour's window puts a card across its bottom edge: scroll to the end. The tour
				-- then changes the window's size (folded, unfolded, the scale), which changes the list's room, so the
				-- scroll is taken again from the list's own numbers at every step until the tour has shot it
				local kit = mod(w, "UI.Kit")
				local kui = kit and kit.ui
				local function toEnd()
					if type(kui) ~= "table" or type(kui.cards) ~= "table" then return end
					-- (round 47 lead) only while this scene's own stub is up: once the tour has put Bob back, the
					-- timers below do nothing, so no later scene is scrolled by them
					local bob = type(w.drivers) == "table" and w.drivers["bob stone"]
					if not (type(bob) == "table" and bob.queue == 99) then return end
					local any = next(kui.cards)
					-- (design 2) a driver is a row of one card: the row's parent is that card, the card's is the content
					local row = any and kui.cards[any]
					local content = row and (row.group and row.group:GetParent() or row:GetParent())
					local clip = content and content:GetParent()
					if not (clip and clip.GetHeight and content.GetHeight) then return end
					local gap = row.group and 0 or (kit.CARD_GAP or 8)
					local endH = (row.group and row.group.GetBottom and content.GetTop and content:GetTop() and row.group:GetBottom())
						and (content:GetTop() - row.group:GetBottom()) or content:GetHeight()
					local fullMx = math.max(0, content:GetHeight() - gap - clip:GetHeight())
					local mx = math.max(0, endH - gap - clip:GetHeight())
					if mx > 0 and mx < 48 then mx = fullMx end
					kui.scrollMax, kui.scroll, kui.scrollTarget = mx, mx, mx
					content:ClearAllPoints()
					content:SetPoint("TOPLEFT", clip, "TOPLEFT", 0, mx)
				end
				toEnd()
				if type(w.After) == "function" then
					for i = 1, 40 do w.After(i * 0.25, toEnd) end
				end
				return true
			end }
		added[#added + 1] = "home_busy_long"
	end
end }

TOUR[#TOUR + 1] = { at = 170, install = function(L, W, X, added)
	local shotStub = X.shotStub(L)
	-- (round 47, REV-r47-1) Home searched for the longest place: "Drivers to Feathermoon Stronghold" beside "N open · M online"
	local hb = X.shot(L, "home")
	if hb and type(hb.run) == "function" then
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "home_search_long", side = "rider", unfold = true,
			title = "Rider home: a search for the longest place, the heading beside its count and the bell",
			run = function(w)
				local r = hb.run(w)
				if r ~= true then return r end
				local n = 0
				local d = type(w.drivers) == "table" and w.drivers["bob stone"]
				if d then n = 1 shotStub(d, "dest", "Feathermoon Stronghold") end
				if n == 0 then return "the tour has no drivers" end
				shotStub(w, "PlaceForMe", function() return true end) -- (an Alliance town on a Horde tour: name it anyway)
				w.UI.Show("home")
				if w.UI.SetSearch then w.UI.SetSearch("Feathermoon Stronghold") end
				if w.UI.RefreshNow then w.UI.RefreshNow() end
				return true
			end }
		added[#added + 1] = "home_search_long"
	end
end }

-- (Group Finder, group D) the tallest card on the empty Home with a bounty to pin
TOUR[#TOUR + 1] = { at = 470, file = "gf_d_screens.lua" }

-- (2.6.3 step 05a) For you suggestions row on Ride home + Simple Where to? tiles
TOUR[#TOUR + 1] = { at = 590, file = "for_you_screens.lua" }

-- (2.6.3 step 10a) Empty Ride screen "Seen earlier today" block (0, 1 and 3 rows)
TOUR[#TOUR + 1] = { at = 640, file = "empty_ride_screens.lua" }

-- (2.8.1) more room on Ride home: the smaller map and the map hidden ()
TOUR[#TOUR + 1] = { at = 900, file = "ride_home_room_screens.lua" }

return TOUR
