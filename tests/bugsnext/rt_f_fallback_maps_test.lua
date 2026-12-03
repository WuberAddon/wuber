-- Long sessions: a client that hears many different players over hours keeps per-player maps that must not grow
-- without bound. Each map in W.fallback (Net.Base) is meant to be pruned by pruneFallback (Net.Discovery) or on lookup.
-- Here 300 different riders each book with another driver (B whisper), one every 40 s, with the window left shut.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end

test("long session: per-rider maps of the whisper fallback stay bounded as riders come and go", function()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local c = T.driver(w, "Anita Lift", { class = "WARLOCK", zone = "Undercity", price = 5000, shards = 5 })
	T.settle(w)
	local W = c.W
	local fb = W.fallback
	for i = 1, 300 do
		local who = "Rider" .. string.char(65 + i % 26) .. string.char(97 + math.floor(i / 26) % 26) .. string.char(97 + math.floor(i / 676) % 26)
		w:inject(who .. " Stone", W.Encode("B"), "WHISPER", c)
		w:advance(40)
	end
	w:advance(1800)
	local worst, which = 0, nil
	for name, map in pairs(fb) do
		if type(map) == "table" then
			local n = count(map)
			if n > worst then worst, which = n, name end
		end
	end
	ok(worst <= 60, "a per-player map of the whisper fallback holds " .. tostring(worst) .. " entries (" .. tostring(which) .. ") after 300 riders passed through and the last was 30 minutes ago")
	T.clean(w)
end)
