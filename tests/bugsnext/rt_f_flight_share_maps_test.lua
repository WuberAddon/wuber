-- Long sessions: the shared flight-price exchange (Net.Flights, kind F by whisper) keeps per-peer tables. Each Wuber user
-- who whispers us an F adds rows to W.FlyNet; none of them are ever forgotten, so a busy day of different players
-- (a driver in a capital city, a rider in a crowded hub) grows them for as long as the game stays open.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end

test("long session: flight-share per-peer tables stay bounded as other players come and go", function()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local c = T.driver(w, "Anita Lift", { class = "WARLOCK", zone = "Undercity", price = 5000, shards = 5 })
	T.settle(w)
	local W = c.W
	local side = W.Faction()
	for i = 1, 400 do
		local who = "Peer" .. string.char(65 + i % 26) .. string.char(97 + math.floor(i / 26) % 26) .. string.char(97 + math.floor(i / 676) % 26)
		w:inject(who .. " Stone", W.Encode("F", side, "Undercity:5000"), "WHISPER", c)
		w:advance(30)
	end
	w:advance(3600)
	local worst, which = 0, nil
	for name, map in pairs(W.FlyNet) do
		if type(map) == "table" then
			local n = count(map)
			if n > worst then worst, which = n, name end
		end
	end
	ok(worst > 0, "control: the flight exchange saw the peers (" .. tostring(worst) .. ")")
	ok(worst <= 100, "a per-peer table of the flight exchange holds " .. tostring(worst) .. " entries (" .. tostring(which) .. ") an hour after 400 different players whispered one F each")
	T.clean(w)
end)
