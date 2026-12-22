-- Cases taken out of tests/mutation/b5_ui_rider_home_guards_test.lua when version 3 was split up: they look at the screens of the part "riderparts" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function openHome(opts)
	opts = opts or {}
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080 })
	w:advance(15)
	local W = c.W
	local UI = W.UI
	W.db.coach = true
	if opts.withDriver then
		W.drivers["dan driver"] = {
			name = "Dan Driver",
			key = "dan driver",
			dest = "Gadgetzan",
			price = 5000,
			state = "open",
			team = 1,
			service = "Dan's Rides",
			heard = c.env.GetTime(),
		}
	end
	UI.Toggle(true)
	w:advance(2.5)
	local s = UI.state and UI.state.screens and UI.state.screens.home
	return w, c, W, UI, s
end

-- guards Wuber/UI/Rider/Home.lua:83 (cmp ==->~=: empty key from WatchKey/PlaceKey returned instead of lowercase fallback)
-- guards Wuber/UI/Rider/Home.lua:85 (swap and->or: lowercase fallback returns nil when place is set)
-- guards Wuber/UI/Rider/Home.lua:91 (local value -> nil: W.db.watch not read)
-- guards Wuber/UI/Rider/Home.lua:92 (cmp ~=->==: returns false when W.db.watch is a table)
-- guards Wuber/UI/Rider/Home.lua:93 (return -> nil: IsWatching returns nil instead of checking watch table)
-- guards Wuber/UI/Rider/Home.lua:104 (cmp ~=->==: W.db.watch not initialized when nil)
-- guards Wuber/UI/Rider/Home.lua:106 (drop statement: ToggleWatch fails to flip watch state)
-- guards Wuber/UI/Rider/Home.lua:107 (swap or->and: unwatching leaves key in W.db.watch)
-- guards Wuber/UI/Rider/Home.lua:108 (drop statement: SETTINGS watch event not fired)
test("mutation b5 ui rider home: watchKey, IsWatching and ToggleWatch fallback to W.db.watch", function()
	local w, c, W, UI = openHome()
	local origIsWatched = W.IsWatched
	local origToggleWatch = W.ToggleWatch
	local origWatchKey = W.WatchKey
	local origPlaceKey = W.PlaceKey
	W.IsWatched = nil
	W.ToggleWatch = nil
	W.WatchKey = nil
	W.PlaceKey = function(p) return "" end
	W.db.watch = nil

	local fired = 0
	W.Listen("SETTINGS", function(k) if k == "watch" then fired = fired + 1 end end)

	eq(UI.IsWatching("Stormwind"), false, "not watching before toggle")
	local on = UI.ToggleWatch("Stormwind")
	eq(on, true, "ToggleWatch turns watch on")
	eq(type(W.db.watch), "table", "W.db.watch initialized as table")
	eq(W.db.watch["stormwind"], true, "empty PlaceKey falls back to lowercase key")
	eq(UI.IsWatching("Stormwind"), true, "IsWatching sees watched place")
	eq(fired, 1, "SETTINGS watch fired on enable")

	-- Also verify WatchKey/PlaceKey non-empty string is honoured when present
	W.PlaceKey = function(p) return "custom_sw" end
	UI.ToggleWatch("Stormwind")
	eq(W.db.watch["custom_sw"], true, "non-empty PlaceKey is used")
	local off = UI.ToggleWatch("Stormwind")
	eq(off, false, "ToggleWatch turns watch off")
	eq(W.db.watch["custom_sw"], nil, "unwatching clears key from W.db.watch")
	eq(fired, 3, "SETTINGS watch fired on each toggle")

	W.IsWatched = origIsWatched
	W.ToggleWatch = origToggleWatch
	W.WatchKey = origWatchKey
	W.PlaceKey = origPlaceKey
	T.clean(w)
end)
