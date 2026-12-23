-- Rider: Azeroth Wrapped, the month's story over the Trips page, on made-up data.
local PLACES, CREW = { "Undercity", "Booty Bay", "Ratchet", "Thunder Bluff" }, { "Mia Runner", "Mia Runner", "Nia Walker" }
local STORY = "UI.Rider.Wrapped"

-- g.data: rides (how many last month), drove (how many summons given), long (a driver's name of twelve letters, far places), capped (the
-- list of 100 is full)
local function data(g)
	local W, d = g.W, g.data or {}
	W.SetAdvanced(true)
	W.db.rides, W.db.milestones, W.db.tierSeen, W.db.wrapped = {}, {}, nil, nil
	local now = g.env.date("*t", g.env.GetServerTime())
	local function on(day, hour) return g.env.time({ year = now.year, month = now.month - 1, day = day, hour = hour or 12 }) end
	for i = 1, d.rides or 0 do
		W.db.rides[i] = { at = on(1 + (i - 1) % 27, 1 + math.floor((i - 1) / 27)), dest = d.long and "Light's Hope Chapel" or PLACES[(i - 1) % #PLACES + 1], fromZone = "Orgrimmar",
			driver = d.long and "Abcdefghijkl Runner" or CREW[(i - 1) % #CREW + 1], saved = 840, savedHow = not d.long and "own" or nil, price = 5000,
			flightCost = not d.long and 8730 or nil, flightExact = 1 }
	end
	table.sort(W.db.rides, function(x, y) return x.at < y.at end)
	local log = {}
	for i = 1, d.drove or 0 do log[i] = on(2 + i % 20, 20) .. ",15000,Rider" .. string.char(96 + i % 9 + 1) .. ",Ratchet,t,5000" end
	W.db.drive = W.db.drive or {}
	W.db.drive.log = { rides = log }
	W.RebuildTotals()
end
local function open(g)
	g.UI.SelectTab("Trips")
	local now = g.env.date("*t", g.env.GetServerTime())
	g.W.Mod(STORY).Open(now.year, now.month - 1)
	g.W.Mod(STORY).Story().paused = true -- (as under the mouse: the slide of this state stays, however long the looks take)
end
local function slide(n)
	return function(g)
		for _ = 2, n do g.W.Mod(STORY).Next() end
		g.wait(1)
	end
end
local function share(g) -- (in a group: the summary has its button)
	g.W.InGroup = function() return true end
	slide(6)(g)
end

local FULL, DROVE = { rides = 14, drove = 23 }, { drove = 23 }
return {
	id = "recap",
	title = "Azeroth Wrapped",
	side = "rider",
	files = { "UI/Rider/Wrapped.lua" },
	parent = "window",
	open = open,
	frame = function(g) return g.W.Mod(STORY).Story() end,
	data = data,
	states = {
		{ id = "month", title = "the month's summons", data = FULL, shows = { "Your %s in Azeroth", { "most of all %s", part = true } } },
		{ id = "saved", title = "the time saved", data = FULL, after = slide(2), shows = { "Time saved", "Flying you didn't have to do." } },
		{ id = "driver", title = "the favourite driver", data = FULL, after = slide(3), shows = { "Favourite driver", "%s rides together" } },
		{ id = "new", title = "new places", data = FULL, after = slide(4), shows = { "New this month" } },
		{ id = "drove", title = "the month as a driver", data = FULL, after = slide(5), shows = { "Behind the portal" } },
		{ id = "short", title = "in short, alone", data = FULL, after = slide(6), shows = { "%s in short", "Favourite driver" } },
		{ id = "share", title = "in short, in a group: it can be shared", data = FULL, after = share, shows = { "%s in short", "Share" } },
		{ id = "long", title = "a long name, a hundred rides, estimated time", data = { rides = 100, long = true }, after = slide(5),
			shows = { "%s in short", "From your last 100 rides" } },
		{ id = "long_driver", title = "a long name alone", data = { rides = 100, long = true }, after = slide(3), shows = { "Favourite driver" } },
		{ id = "only_drove", title = "a month of only driving", data = DROVE, shows = { "Your %s in Azeroth", "Riders served: %s" } },
		{ id = "only_drove_short", title = "a month of only driving, in short", data = DROVE, after = slide(3), shows = { "%s in short" } },
	},
}
