-- Cases taken out of tests/round6_ui.lua when version 3 was split up: they look at the screens of the part "moments" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok, list = T.H, T.test, T.eq, T.ok, T.list
local newWorld, clean = T.newWorld, T.clean

local MIA, BEA, DAN, GUS, SLY = "Mia Runner", "Bea Jones", "Dan Rider", "Gus Hill", "Sly Fox"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

---------------------------------------------------------------------------
-- coinfx (#20): the coin effect on DRIVE_PAID
---------------------------------------------------------------------------

test("r6 ui: coinfx - DRIVE_PAID (a trade this window took) bursts coins, once; tips get the bigger shower", function()
	local w = newWorld()
	local a = w:addClient(T.ANA, { spot = "Undercity", class = "WARLOCK" })
	w:advance(15)
	local FX = a.W.FX
	local played = {}
	local orig = FX.Fullscreen
	FX.Fullscreen = function(name, ...) played[#played + 1] = name return orig(name, ...) end
	a.W.Fire("DRIVE_PAID", DAN, 5000, 0, key(T.ANA), true, "t", 5000)
	eq(played[#played], "paid", "a plain fare: the paid burst")
	local n = #played
	-- the same payment's W.SendStage("paid") burst right after: not a second one
	FX.OnPaid("ride-1")
	eq(#played, n, "no double burst")
	w:advance(6)
	a.W.Fire("DRIVE_PAID", GUS, 6000, 1000, key(T.ANA), true, "t", 5000)
	eq(played[#played], "coins", "with a tip: the coin shower")
	n = #played
	w:advance(6)
	a.W.Fire("DRIVE_PAID", GUS, 5000, 0, key(T.ANA), true, "m", 5000)
	a.W.Fire("DRIVE_PAID", GUS, 5000, 0, key(BEA), false, "t", 5000)
	eq(#played, n, "marked by hand, or a crew mate's payment: nothing")
	FX.Fullscreen = orig
	clean(w)
end)
