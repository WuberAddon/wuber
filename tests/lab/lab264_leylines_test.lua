-- 2.6.4 Lab Leylines check: /lab leylines on lowers Net.Rings K.MIN_VER to this build's version when the build is still
-- below it (before the release's version bump), so rings really form; off puts it back. /lab leylines nochannel leaves
-- the Wuber channel and Wuber does not join it again until a /reload.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle, clean = T.newWorld, T.settle, T.clean

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
if not H.exists(LAB_DIR .. "/WuberLab.toc") then
	test("lab leylines: WuberLab not found (skipped)", function() end)
	return
end
H.ADDONS.WuberLab = LAB_DIR

local function makeClient()
	local w = newWorld({})
	local c = w:addClient("Anita Lift", {
		spot = "Orgrimmar", class = "WARLOCK", level = 60, money = 100000, faction = "Horde",
		addons = { "Wuber", "WuberLab" }, allowMissing = not T.HAVE_UI,
	})
	settle(w)
	return w, c, c.ns.WuberLab
end

test("lab leylines: on a build below the first Leylines version, on lets rings form in this window and off puts the floor back", function()
	local w, c, L = makeClient()
	local W = c.W
	ok(L and type(L.LeylinesSet) == "function", "the Lab has the Leylines switch")
	local K = W.Mod("Net.Rings").K
	local oldVer, oldMin = W.VERSION, K.MIN_VER
	W.VERSION, K.MIN_VER = "2.6.3", "2.6.4" -- the build before the bump
	ok(L.LeylinesSet(true), "switched on")
	ok(W.RINGS_ON == true and W.RINGS_LISTS_ON == true, "both switches on")
	ok(W.VerAtLeast(W.VERSION, K.MIN_VER), "this build counts as ring-capable: " .. tostring(K.MIN_VER))
	ok(W.VerAtLeast("2.6.3", K.MIN_VER), "and so does another window of this build")
	ok(L.LeylinesSet(false), "switched off")
	eq(K.MIN_VER, "2.6.4", "the floor is back")
	ok(W.RINGS_ON == false and W.RINGS_LISTS_ON == false, "both switches off")
	-- a build already at the floor keeps it
	W.VERSION = "2.6.4"
	L.LeylinesSet(true)
	eq(K.MIN_VER, "2.6.4", "a 2.6.4 build keeps the floor")
	L.LeylinesSet(false)
	W.VERSION, K.MIN_VER = oldVer, oldMin
	clean(w)
end)

test("lab leylines: nochannel leaves the Wuber channel and Wuber does not join it again", function()
	local w, c, L = makeClient()
	local W = c.W
	c.env.WuberLabChanGuard.setSwitch(true) -- (17 Dec 2026, ChanGuard.lua) the leave is a channel test: on the live game only after /lab chantests on
	w:advance(30)
	ok(W.OnNetwork(), "on the network first")
	ok(L.LeylinesNoChannel(), "nochannel done")
	w:advance(5)
	ok(not W.OnNetwork(), "off the channel")
	w:advance(120)
	ok(not W.OnNetwork(), "still off two minutes later")
	clean(w)
end)
