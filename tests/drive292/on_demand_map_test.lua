-- The ordinary station and queue rules stay in force. On-call pins are enquiries.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local places = { "Gadgetzan", "Thunder Bluff", "Everlook", "Booty Bay", "Undercity" }
local locks = { "Ash Birch", "Beech Fir", "Cedar Pine", "Elm Oak", "Maple Yew" }

local function crew()
	local w = T.newWorld()
	local saved = { Wuber = { chars = { ["blue sky"] = { captain = "", wizard = true, runner = true } } } }
	local a = w:addClient("Blue Sky", { class = "SHAMAN", spot = "Orgrimmar", saved = saved, crewRule = true })
	local r = T.rider(w, "Red Moon", { spot = "Ratchet" })
	local d = a.W.Drive
	local group = { "Blue Sky" }
	for i, name in ipairs(locks) do
		w:addBot(name, { class = "WARLOCK", spot = places[i] })
		group[#group + 1] = name
		d.SetCrewMember(name, "lock", true)
	end
	d.SetSummoners(locks)
	d.SetOpt("crewOnCall", true)
	w:group(group)
	T.settle(w)
	local connected = a.env.UnitIsConnected
	local online = true
	a.env.UnitIsConnected = function(u)
		if not online and u ~= "player" then return false end
		return connected(u)
	end
	for i, name in ipairs(locks) do
		d.peers[a.W.Key(name)] = { name = name, role = "L", ritual = true, place = places[i], at = a.env.GetTime() }
	end
	ok(d.SetOpen(true), "captain can open")
	return w, a, r, d, function() online = false end
end

test("on demand map: five offline spots, one sender, no automatic request or invented captain spot", function()
	local w, a, r, d, disconnect = crew()
	ok(not d.NetBeacon().mapSpots, "off by default")
	d.Command("stations map on")
	local live = d.NetBeacon()
	ok(live and live.mapSpots, "map opt-in includes the other selected summoners")
	disconnect()
	w:advance(50)
	local b = d.NetBeacon()
	ok(b and b.onCall and b.state == "busy", "offline cannot claim instant availability")
	ok(d.CrewHold(), "no cast")
	a.W.SendBeacon()
	w:advance(9)
	local W = r.W
	local row = W.drivers["blue sky"]
	ok(row and row.mapSpots, "a real beacon reached the rider")
	eq(#row.mapSpots, 5, "one pin per spot")
	local mod = W.Mod("UI.Rider.WorldMap")
	W.UI.Fold.IsUnfolded = function() return true end -- stub: the standalone map holder has no phone to unfold
	local holder = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	holder:SetSize(360, 544)
	holder:SetPoint("TOPLEFT", r.env.UIParent, "TOPLEFT", 400, -100)
	mod.Build(holder)
	mod.Show("world")
	local wm = mod.cache.maps[holder]
	eq(wm.pinCount, 5)
	for i = 1, 5 do
		local pin = wm.pins[i]
		eq(pin.key, "blue sky")
		ok(pin.askPlace and pin.askPlace ~= "Orgrimmar")
		r:clickOn(pin)
		eq(r.chatBox, "/w Blue-Sky " .. pin.askPlace .. "?", "draft names the captain and the clicked spot")
	end
	ok(not W.ride, "no booking without a rider decision")
	d.SetStation(places[2], false)
	d.DropCrewMember(a.W.Key(locks[3]))
	w:advance(12)
	eq(#W.drivers["blue sky"].mapSpots, 3, "disabled and removed stations disappear")
	d.Command("stations map off")
	ok(not d.NetBeacon() or not d.NetBeacon().mapSpots)
	T.clean(w)
end)

test("on demand map: moves replace old pins, shared locations collapse and the captain alone adds nothing", function()
	local w, a, _, d, disconnect = crew()
	d.Command("stations map on")
	local b = d.NetBeacon()
	eq(b.dest, places[1])
	eq(#b.mapSpots, 5)
	local peer = d.peers[a.W.Key(locks[1])]
	peer.place = places[2]
	eq(#d.NetBeacon().mapSpots, 4, "shared destination")
	peer.place = "Orgrimmar"
	local near = d.Here
	d.Here = function() return false end -- stub: simulate a distant unit in the same zone
	eq(#d.NetBeacon().mapSpots, 4, "no nearby Warlock")
	d.Here = function() return true end -- stub: move it into view without changing the reported zone
	eq(#d.NetBeacon().mapSpots, 5, "nearby live Warlock")
	d.Here = near
	disconnect()
	b = d.NetBeacon()
	eq(#b.mapSpots, 4)
	eq(b.dest, places[2])
	for _, p in ipairs(b.mapSpots) do ok(p ~= places[1] and p ~= "Orgrimmar") end
	d.SetPaused(true)
	ok(not d.NetBeacon().mapSpots, "pause withdraws extra pins")
	d.SetPaused(false)
	d.Command("stations map off")
	eq(d.char().stationMemory, nil)
	d.Command("stations map on")
	ok(not d.NetBeacon(), "no locations invented from an empty book")
	T.clean(w)
end)

test("on demand map: packets stay bounded and legacy or malformed updates clear pins", function()
	local w, a, r, d, disconnect = crew()
	local W = a.W
	d.Command("stations map on")
	d.NetBeacon()
	disconnect()
	local fields = { W.Mod("Net.Beacons").beaconArgs(W.DriverBeacon()) }
	local wire = fields[36]
	ok(wire and #wire == 26)
	local function receive(data)
		fields[36] = data
		local text = W.Encode("D", unpack(fields, 1, data and 36 or 34))
		ok(#text <= 250)
		w:inject("Blue Sky", text, "WHISPER", r)
		return r.W.drivers["blue sky"].mapSpots
	end
	eq(#receive(wire), 5)
	eq(receive(wire .. wire:sub(2, 6)), nil, "duplicate")
	eq(receive(wire:sub(1, -2)), nil, "truncated")
	eq(receive("q00bad"), nil, "unknown place")
	eq(#receive(wire), 5)
	eq(receive(nil), nil, "older client")
	T.clean(w)
end)

test("on demand map: the five zone destinations survive a rider round trip", function()
	local w, a, r, d, disconnect = crew()
	local zones = { "Westfall", "Loch Modan", "The Barrens", "Arathi Highlands", "Stonetalon Mountains" }
	for i, name in ipairs(locks) do d.peers[a.W.Key(name)].place = zones[i] end
	d.Command("stations map on")
	d.NetBeacon()
	disconnect()
	local b = a.W.DriverBeacon()
	local text = a.W.Encode("D", a.W.Mod("Net.Beacons").beaconArgs(b))
	w:inject("Blue Sky", text, "WHISPER", r)
	local row = r.W.drivers["blue sky"]
	eq(table.concat(row.mapSpots, ","), table.concat(zones, ","))
	local again = w:reload(a)
	local restored = again.W.Drive
	again.env.UnitIsConnected = function(unit) return unit == "player" end
	ok(restored.char().stationMap)
	local pins = restored.MapStations(restored.Summoners())
	eq(table.concat(pins, ","), table.concat(zones, ","), "saved zones survive reload")
	T.clean(w)
end)
