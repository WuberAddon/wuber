-- May-I-open, group e: a background toast is held (not dropped), a ride toast is not, a toast of the kind "update" waits for the map (P10, P11; since 2.9.19 the newer version is told in the chat, not with one).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local L = assert(loadfile(T.dir .. "/mayopen/lib.lua"))(T)


test("mayopen e: P10 a background toast is held through a cinematic and a ride toast is not", function()
	local w, c = L.settled()
	L.noNews(w, c)
	local UI = c.W.UI
	L.cinematic(c, true)
	UI.Toast("Mia is online · 5g to Undercity", "fav")
	w:advance(1)
	eq(UI.ToastShowing(), false, "no background toast during a cinematic")
	L.cinematic(c, false)
	w:advance(2)
	eq(UI.ToastShowing(), true, "the favourite toast shows after it (held, not dropped)")
	T.clean(w)
end)

test("mayopen e: P10b a ride toast shows at once with the world map open, a background toast waits for the map", function()
	local w, c = L.settled()
	L.noNews(w, c)
	local UI = c.W.UI
	L.playerMap(w, c, true)
	UI.Toast("Accept the summon", "summon")
	w:advance(0.5)
	eq(UI.ToastShowing(), true, "the ride toast shows over the map")
	w:advance(10)
	UI.Toast("Mia is online · 5g to Undercity", "fav")
	w:advance(1)
	eq(UI.ToastShowing(), false, "the favourite toast waits for the map")
	L.playerMap(w, c, false)
	w:advance(2)
	eq(UI.ToastShowing(), true, "and shows when it is shut")
	T.clean(w)
end)

test("mayopen e: P10c a favourite toast that comes in a fight is kept and shows after it", function()
	local w, c = L.settled()
	L.noNews(w, c)
	local UI = c.W.UI
	w:enterCombat(c)
	UI.Toast("Mia is online · 5g to Undercity", "fav")
	w:advance(1)
	eq(UI.ToastShowing(), false, "no background toast in a fight")
	w:leaveCombat(c)
	w:advance(3)
	eq(UI.ToastShowing(), true, "kept and shown after the fight")
	T.clean(w)
end)

test("mayopen e: P11 a toast of the kind update waits for the map", function()
	local w, c = L.settled()
	L.noNews(w, c)
	local UI = c.W.UI
	L.playerMap(w, c, true)
	local t = UI.Toast("Wuber 9.9.9 is out. Get it on CurseForge.", "update")
	eq(t, nil, "held: nil, so the caller may try again later")
	w:advance(1)
	eq(UI.ToastShowing(), false, "no update toast over the map")
	L.playerMap(w, c, false)
	t = UI.Toast("Wuber 9.9.9 is out. Get it on CurseForge.", "update") -- asked again
	ok(type(t) == "table", "it shows when the map is shut")
	eq(UI.ToastShowing(), true, "and is up")
	T.clean(w)
end)
