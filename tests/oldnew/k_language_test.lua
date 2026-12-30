-- The same messages as main: players of other languages. The words on the screen are other words there, so code that compares
-- a tab, a page or a button with its English name works in English only. A whole paid ride with the driver's window on the Drive
-- tab, and a cancelled one, in German and in Russian. Side by side: tests/lib/twin.lua. Loaded by tests/run.lua with its table T.
local T = ...
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local ok, eq = T.ok, T.eq

-- greet: a greeting of the driver's own (nil: Wuber's)
local function script(w, greet)
	local d, r = P.driver(w), P.rider(w)
	T.settle(w)
	P.noEats(d, r)
	ok(r.W.L["Cancel request"] ~= "Cancel request", "the window speaks the player's language")
	if greet then d.W.Drive.Command("msg greet " .. greet) end
	P.open(w, d, true)
	eq(d.W.Drive.Button.Docked(), true, "the button is in the Drive tab")
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	P.cast(w, d, P.RIDER)
	P.portal(w, P.CLICK1, P.CLICK2)
	P.takeSummon(w, r, true)
	P.pay(w, d, r, 10000)
	P.stars(w, r, 5)
	eq(r.player.money, 490000, "1g")
	P.over(w, d, r)
	w:move(P.RIDER, "Orgrimmar")
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	r.W.db.autoLeave = false -- (after the cancel they stay in the group, as with a Wuber before 2.9.31; tests/v2931/cancel_test.lua has the others)
	P.cancel(w, r)
	P.idle(w, 20)
end
local WANT = "R 2, A 2, S:invited 2, S:arrived, S:paid, C"

X.same("a paid ride and a cancelled one in German", function(w) script(w) end, WANT, { locale = "deDE" }, {
	{ "the Request button only where the tab is called Ride", "UI/Secure.lua", '	if ui.tab ~= "Ride" then return nil end\n	local scr =', '	if ui.tab ~= W.L["Ride"] then return nil end\n	local scr =' },
	{ "the big button docks only where the tab is called Drive", "UI/Driver/Console.lua", 'st.tab ~= "Drive"', 'st.tab ~= W.L["Drive"]' },
})
-- (Wuber's Russian greeting has no room beside the cast. From 3.0.0 on the cast goes first and the greeting follows while the portal
-- opens, tests/v300/next_first_test.lua; so this ride has a short one, and every message stays comparable)
X.same("a paid ride and a cancelled one in Russian", function(w) script(w, "{name}, призываю в {dest}. Цена {price}.") end, WANT, { locale = "ruRU" })
