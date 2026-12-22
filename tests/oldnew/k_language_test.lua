-- The same messages as main: players of other languages. The words on the screen are other words there, so code that compares
-- a tab, a page or a button with its English name works in English only. A whole paid ride with the driver's window on the Drive
-- tab, and a cancelled one, in German and in Russian. Side by side: tests/lib/twin.lua. Loaded by tests/run.lua with its table T.
local T = ...
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local ok, eq = T.ok, T.eq

local function script(w)
	local d, r = P.driver(w), P.rider(w)
	T.settle(w)
	ok(r.W.L["Request summon · %s"] ~= "Request summon · %s", "the window speaks the player's language")
	P.open(w, d, true)
	eq(d.W.Drive.Button.Docked(), true, "the button is in the Drive tab")
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	P.cast(w, d, P.RIDER)
	P.portal(w, P.CLICK1, P.CLICK2)
	P.takeSummon(w, r, true)
	P.pay(w, d, r, 5000)
	P.stars(w, r, 5)
	eq(r.player.money, 495000, "50s")
	P.over(w, d, r)
	w:move(P.RIDER, "Orgrimmar")
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	P.cancel(w, r)
	P.idle(w, 20)
end
local WANT = "R 2, A 2, S:invited 2, S:arrived, S:paid, T, C"

X.same("a paid ride and a cancelled one in German", script, WANT, { locale = "deDE" }, {
	{ "the Request button only where the tab is called Ride", "UI/Secure.lua", '	if ui.tab ~= "Ride" then return nil end\n	local scr =', '	if ui.tab ~= W.L["Ride"] then return nil end\n	local scr =' },
	{ "the big button docks only where the tab is called Drive", "UI/Driver/Console.lua", 'st.tab ~= "Drive"', 'st.tab ~= W.L["Drive"]' },
})
X.same("a paid ride and a cancelled one in Russian", script, WANT, { locale = "ruRU" })
