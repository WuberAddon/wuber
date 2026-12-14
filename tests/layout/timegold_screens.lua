-- Layout scenes for "time is gold" (2.7.0). Installed by tests/layout/extra_screens.lua.
--   gold_place    the place page: the longest form of the card (fly, then ride) under the drivers
--   gold_unread   the place page before this continent's flight map was ever read
--   gold_costs    the same with a saving worth less than the fare (the other verdict)
--   gold_dial     the booking screen: the dial and the card for a flight path the character lacks
-- W.OwnWay is a shot stub (the numbers do not hang on where the tour's rider stands), put back at the next reset.
-- Returns install(L, W): adds the screens, returns the ids it added.
local X = {}

function X.install(L, W)
	local added = {}
	if not W.OwnWay then return added end
	local K = L.PhotoKit
	local function base(id)
		for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == id then return s end end
	end
	local function stubOwn(w, own)
		local t = K and type(K.tour) == "function" and K.tour()
		if not (t and type(K.stub) == "function") then return false end
		t.shotStubs = t.shotStubs or {}
		t.shotStubs[#t.shotStubs + 1] = { w, "OwnWay", w.OwnWay }
		K.stub(w, "OwnWay", function() return own end)
		return true
	end
	local walk = { state = "walk", from = "Thunder Bluff", flight = 420, ride = 660, total = 1020, about = true,
		next = 540, nextFrom = "Orgrimmar" }
	local function scene(id, baseId, title, own, show)
		local b = base(baseId)
		if not (b and type(b.run) == "function") then return end
		local e = {}
		for k, v in pairs(b) do e[k] = v end
		e.id, e.title, e.post = id, title, nil
		e.run = function(w, view)
			if not stubOwn(w, own) then return "no shot stub (L.PhotoKit)" end
			local r = b.run(w, view)
			if r ~= true then return r end
			if show then
				w.UI.Show("confirm", show)
				if w.UI.RefreshNow then w.UI.RefreshNow() end
			end
			return true
		end
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = e
		added[#added + 1] = id
	end
	scene("gold_place", "confirm_place", "Place page: fly to the nearest path you have, then ride", walk)
	scene("gold_unread", "confirm_place", "Place page before the flight map was read", { state = "unchecked" })
	scene("gold_costs", "confirm", "Booking: a small saving, so the fare is more than the time it saves",
		{ state = "walk", from = "Thunder Bluff", flight = 60, ride = 120, total = 180, about = false }, "mia runner")
	scene("gold_dial", "confirm", "Booking: the dial and verdict for a flight path the character lacks", walk, "mia runner")
	return added
end

return X
