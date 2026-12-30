local T = ...
local test, ok, eq, H = T.test, T.ok, T.eq, T.H

local function cardUp(Mod)
	local c = Mod.Card()
	return c and H.visible(c) and c or nil
end

-- a game /reload: PLAYER_ENTERING_WORLD(false, true), as the hunt's ctx:reload does
local function asReload(client)
	local orig = client.fire
	client.fire = function(self, ev, ...)
		if ev == "PLAYER_ENTERING_WORLD" then return orig(self, ev, false, true) end
		return orig(self, ev, ...)
	end
end

-- log in with the coach marks done, spend a minute, then /reload (the saved data kept)
local function reloaded(w)
	local r = T.rider(w, T.TESTCHAR, { saved = { Wuber = { coach = true } } })
	w:advance(60)
	if r.alive then r:fire("PLAYER_LOGOUT") end
	local saved = { Wuber = rawget(r.env, "WuberDB") }
	w:closeClient(r, false)
	r.player.online = true
	local r2 = w:addClient(T.TESTCHAR, { saved = saved, prepare = function(_, client) asReload(client) end })
	w:advance(2)
	return r2.W, r2.W.Mod("UI.Tips")
end

-- a fake "Skip the bird" card that the common gate (UI.MayOpen) sees
local function fakeBird(W)
	local up = { v = true }
	local fb = { IsShown = function() return up.v end }
	W.Mod("UI.Bird").Card = function() return fb end
	return up
end

-- (3.0.0) no tip comes with the window: whatever page it opens on after a login and a /reload, it stays there, also when a card goes away
for _, page in ipairs({ { "trips", "Trips" }, { "drive", "Drive" }, { "home", "Ride" } }) do
	test("r3a tips: a first open on " .. page[2] .. " after login + /reload stays there and brings no tip, with the bird card up and after it", function()
		local w = T.newWorld()
		local W, Mod = reloaded(w)
		local up = fakeBird(W)
		W.UI.Show(page[1])
		w:advance(8)
		ok(not cardUp(Mod), "no tip")
		up.v = false
		w:advance(6)
		ok(not cardUp(Mod), "nor after the bird card went")
		eq(W.UI.state.tab, page[2], "the window stays on its tab")
		eq(next(W.db.tipsSeen), nil, "none counts as seen")
		T.clean(w)
	end)
end

-- guard: a tab the player picks while the gate is shut is kept (no jump back to Home)
test("r3a tips guard: a tab picked while the bird card is up is not moved to Home afterwards", function()
	local w = T.newWorld()
	local W = reloaded(w)
	local up = fakeBird(W)
	W.UI.Show("trips")
	w:advance(3)
	local K = W.Mod("UI.Kit")
	for _, tab in ipairs(K.ui.tabs) do
		if tab.name == "Trips" and tab.button and tab.button.Click then tab.button:Click() end
	end
	w:advance(1)
	up.v = false
	w:advance(5)
	eq(K.ui.tab, "Trips", "the player's tab stays")
	T.clean(w)
end)
