-- 3.0.0: what a window keeps of the words of others stays small: a name counts once in a crew's hello, a word on the channel counts
-- under the channel's limit, and places once looked up are forgotten after a while.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local function key(n) return (n:lower():gsub("[%s%-]+", " ")) end

test("v300 heard limits: a name counts once in a crew's hello, so my other drivers stay on the list", function()
	local w = T.newWorld()
	local a = T.rider(w, T.BOB, { spot = "Orgrimmar", class = "MAGE" })
	w:addBot(T.CAL)
	T.settle(w)
	local bell = a.W.db.drive.bell
	local own = { key(T.CAL), "one ash", "two ash", "three ash" }
	bell.team, bell.mine = {}, {}
	for i, k in ipairs(own) do bell.team[i], bell.mine[k] = k, true end
	a:fire("CHAT_MSG_ADDON", "WUBERT", "BH~1~Rides~" .. key(T.CAL) .. ",bea ash,bea ash,bea ash,bea ash,bea ash~Cal~3.0.0", "WHISPER", T.CAL)
	w:advance(1)
	local n = 0
	for _, k in ipairs(bell.team) do if k == "bea ash" then n = n + 1 end end
	eq(n, 1, "the new one, once")
	for _, k in ipairs(own) do ok(bell.mine[k], k .. " is still mine") end
	T.clean(w)
end)

test("v300 heard limits: a ride's kind on the channel is counted as a word on the channel, in a whisper as a ride", function()
	local w = T.newWorld()
	local c = R.driver(w, T.ANITA, { netOnly = true })
	local G = c.W.Mod("Net.RingGuard")
	eq(G.drop("ash one", "U", "CHANNEL"), false, "control: the first is heard")
	G.ignore("ash one", 300)
	eq(G.drop("ash one", "U", "CHANNEL"), true, "left out: on the channel too")
	eq(G.drop("ash one", "A", "WHISPER"), false, "a ride between the two goes on")
	T.clean(w)
end)

test("v300 heard limits: many place names looked up are not kept for ever", function()
	local w = T.newWorld()
	local c = T.driver(w, T.ANA, { spot = "Orgrimmar", class = "WARLOCK" })
	T.settle(w)
	local zoneOf, kept = c.W.BusyZones.ZoneOf, nil
	for i = 1, 600 do zoneOf("Nowhere " .. i) end
	for i = 1, 20 do
		local name, v = debug.getupvalue(zoneOf, i)
		if name == "zoneCache" then kept = v end
	end
	local n = 0
	for _ in pairs(kept) do n = n + 1 end
	ok(n <= 256, "kept: " .. n)
	eq(zoneOf("Ratchet"), "The Barrens", "and a place is still found")
	T.clean(w)
end)
