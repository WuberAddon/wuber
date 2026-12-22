-- The /reload proof, after the ride's own steps: a driver's no reaches the rider, ten quiet minutes, and every chat command
-- (tests/lib/reload_ride.lua, docs/RELOAD-PROOF.md).
local T = ...
local test, ok, eq = T.test, T.ok, T.eq
local Ride = dofile(T.dir .. "/lib/reload_ride.lua")(T)
local Old = Ride.Old

for _, o in ipairs({ { from = "2.9.0", who = "rider" }, { from = "2.9.5", who = "rider" }, { from = "2.9.0", who = "driver" } }) do
	o.at, o.closes = "queued", true
	test(Ride.name(o) .. "; then the driver closes", function() Ride.play(o) end)
end

-- both windows, updated, and nobody touches them for ten minutes: whatever waits for minutes has come by then
for _, at in ipairs({ "queued", "landed" }) do
	local o = { from = "2.9.0", who = "both", at = at, quiet = 600 }
	test(Ride.name(o) .. "; ten quiet minutes later there is no Lua error", function() Ride.play(o) end)
end

-- every word the chat command knows (UI/Commands.lua), read from its source so that none is forgotten
test("reload 2.9.0: every chat command answers without a Lua error", function()
	local f = assert(io.open(T.H.ADDONS.Wuber .. "/UI/Commands.lua", "rb"))
	local src = f:read("*a")
	f:close()
	local words, seen = { "" }, {}
	for word in src:gmatch('cmd == "(%l+)"') do if not seen[word] then seen[word], words[#words + 1] = true, word end end
	ok(#words > 20 and seen.price and seen.status and seen.test, "control: the commands were found: " .. #words)
	local _, n, w = Ride.restartMessage({ from = "2.9.0" })
	ok(#n.notLoaded > 0, "control: a file is missing")
	for _, word in ipairs(words) do
		for _, rest in ipairs({ "", " on", " off", " 70s", " clear" }) do
			n:slash("/wuber " .. word .. rest)
			w:advance(1)
			local e = n.W.errorLog[1]
			ok(not e, "/wuber " .. word .. rest .. ": " .. (e and tostring(e.where) .. ": " .. tostring(e.text) or ""))
		end
	end
	T.clean(w)
end)
