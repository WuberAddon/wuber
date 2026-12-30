-- The scenes of the big button's click tests (tests/clicks/big_button_test.lua, big_button_fight_test.lua): dofile it with the test table T.
local T = ...
local H, ok, eq = T.H, T.ok, T.eq
local O = dofile(T.dir .. "/lib/overlays.lua")

-- the world map's layer when it opens; nil: shut
local MAPS = {
	{ "no map" },
	{ "the map at HIGH 3", "HIGH", 3 },
	{ "the map at DIALOG 900", "DIALOG", 900 },
	{ "the map at FULLSCREEN 100", "FULLSCREEN", 100 },
	{ "the map at FULLSCREEN_DIALOG 500", "FULLSCREEN_DIALOG", 500 },
	{ "the map at FULLSCREEN_DIALOG 9950", "FULLSCREEN_DIALOG", 9950 },
	{ "the map at FULLSCREEN_DIALOG 10000", "FULLSCREEN_DIALOG", 10000 }, -- (raised to the top: seen in the game, 2.9.5)
}

-- the map m, open; beside: a small map at the left edge, clear of Wuber's window (else it lies over the window, as large as the screen)
local function openMap(c, m, beside)
	local map, up = c.env.WorldMapFrame, c.env.UIParent
	if beside then
		map:ClearAllPoints()
		map:SetSize(500, 400)
		map:SetPoint("TOPLEFT", up, "TOPLEFT", 10, -10)
	end
	map:SetFrameStrata(m[2])
	map:SetFrameLevel(m[3])
	map:EnableMouse(true)
	map:Show()
end

-- a driver on the Drive tab, open for riders, the map m open; mapFirst: the window opened after it
local function setup(m, mapFirst, beside)
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	local W = d.W
	W.db.coach, W.db.sizeAsked = true, true
	W.Char().wizard = true
	W.Driver.SetOnline(true)
	w:advance(2)
	W.UI.Toggle(true)
	w:advance(1)
	W.UI.SelectTab("Drive")
	w:advance(1.5)
	if m[2] then
		openMap(d, m, beside)
		w:advance(2)
		if mapFirst then -- the window opens after the map, and an evening of raises has brought it to the last level there is
			W.UI.Toggle(false)
			w:advance(1)
			W.UI.Toggle(true)
			w:advance(1)
			W.UI.SelectTab("Drive")
			W.UI.state.win:SetFrameLevel(10000)
			w:advance(1.5)
		end
	end
	local big, slot = d.env.WuberDriveButton, W.Driver.ui.console.slot
	local S = { w = w, d = d, W = W, big = big, slot = slot }
	function S.tab(name) W.UI.SelectTab(name) w:advance(1.5) end
	-- the Drive tab shows: the button is the thing under the mouse all over its slot
	function S.front(when)
		ok(H.visible(slot), when .. ": the slot shows")
		local all, got = O.reach(d, slot, big)
		ok(all == O.ALL and got == O.ALL, m[1] .. ", " .. when .. ": the big button takes the click at " .. got .. " of " .. all .. " points of its slot (else "
			.. O.name(d:topAt(slot)) .. ")")
		local over, what = O.above(big, slot)
		ok(over, m[1] .. ", " .. when .. ": the big button is strictly above the window (" .. big:GetFrameStrata() .. "/" .. big:GetFrameLevel() .. " and " .. tostring(what) .. ")")
		eq(big:GetAlpha(), 1, m[1] .. ", " .. when .. ": and it is seen")
	end
	-- another page shows: the button takes no click over the window, whether it can be seen or not, and no other invisible one is in the way
	function S.gone(when)
		local f = O.faults(d)
		ok(#f == 0, m[1] .. ", " .. when .. ": " .. table.concat(f, "; "))
	end
	-- the player clicks the window's top bar: any click in the window raises it (SetToplevel)
	function S.clickWindow()
		local r = H.rect(W.UI.state.win)
		return d:clickAt(r.l + r.w / 2 + 40, r.b + r.h - 30)
	end
	function S.done()
		eq(#w.violations, 0, "nothing blocked")
		T.clean(w)
	end
	return S
end

return { MAPS = MAPS, setup = setup, openMap = openMap }
