local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- 20261220-022405-H-Wuber-Drive-Places-lua.lua
test("v292 pi Drive.Places: PublicWant ignores players asking to learn a portal or teleport spell", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Undercity", class = "WARLOCK", faction = "Horde" })
	w:advance(15)
	local DR = c.W.Drive
	DR.SetDest("Undercity")

	eq(DR.PublicWant("where can i learn portal to undercity?"), nil, "learn portal to dest is not a buyer")
	eq(DR.PublicWant("need to learn teleport undercity"), nil, "learn teleport at dest is not a buyer")
	eq(DR.PublicWant("where do i learn portals in undercity?"), nil, "learn portals in dest is not a buyer")
	eq(DR.PublicWant("wtb summon to undercity to learn portal"), "match", "summon request to learn portal still matches")

	T.clean(w)
end)
