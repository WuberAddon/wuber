-- May-I-open, group g: the shared check never touches a protected frame (P14).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local L = assert(loadfile(T.dir .. "/mayopen/lib.lua"))(T)


-- guard: the secure-rule fence. In a fight every self-opening thing is held; the fake game raises on a secure frame changed in combat and T.clean fails on any violation, so this passes before the change and keeps passing after.
test("mayopen g: P14 the shared check never touches a protected frame in a fight", function()
	local w, c = L.settled()
	local UI = c.W.UI
	w:enterCombat(c)
	c.W.Fire("MILESTONE", "first", { "first" })
	L.rankDue(c, 2)
	UI.RankCard()
	L.offerRaincheck(c)
	UI.Toast("Mia is online · 5g to Undercity", "fav")
	for _, what in ipairs({ "bird", "inflight", "splash", "tip", "coach", "milestone", "rank", "raincheck", "news", "toast", "pay" }) do
		local okNow, why = UI.MayOpen(what)
		eq(okNow, false, what .. " is held in a fight")
		eq(why, "combat", what .. ": combat")
	end
	w:advance(3)
	w:leaveCombat(c)
	w:advance(5)
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end)
