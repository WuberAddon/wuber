-- The rider's pages: the page after a ride that did not come takes no click that was meant for the page before; a tap on another place counts
-- also when the driver there is asked by name; the route after the landing stays the ride's; the crossing's name keeps off the arrow; an
-- own amount reads the same in its box and on the button; the world map follows the player.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local G = dofile(T.dir .. "/v3_guild_rides/lib.lua")(T)
local LOCK = G.key(G.LOCK)
local inRealWords = dofile(T.dir .. "/v3_riderparts/realwords.lua")

local function rider(o)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, o or { spot = "Orgrimmar", screenW = 1365, screenH = 768 })
	w:advance(15)
	r.W.db.coach = true
	return w, r, r.W
end
local function done(w)
	eq(#w.errors, 0, tostring(w.errors[1]))
	T.clean(w)
end

test("v300 pages: the page after a cancelled ride takes no click in its first moment", function()
	local w, r, W = rider()
	local Mod = W.Mod("UI.Rider.Done")
	local n = 0
	for name, act in pairs(Mod.Acts) do Mod.Acts[name] = function(...) n = n + 1 return act(...) end end
	W.drivers["mia runner"] = { name = "Mia Runner", key = "mia runner", dest = "Undercity", price = 20000, state = "open", team = 3, queue = 0, service = "Mia's Rides", heard = r.env.GetTime() }
	W.UI.Toggle(true)
	w:advance(3)
	W.ride = { id = "r1", driver = "Mia Runner", driverKey = "mia runner", dest = "Undercity", price = 20000, state = "declined", reason = "busy", at = r.env.GetTime() }
	W.Fire("RIDE")
	W.UI.RefreshNow()
	w:advance(0.1)
	local s = W.UI.state.screens.sorry
	local b = s.again
	ok(b:IsVisible(), "control: Ask again")
	b:GetScript("OnClick")(b, "LeftButton") -- direct-click: what the script does is looked at, not where it lies
	eq(W.UI.state.screen, "sorry")
	eq(n, 0, "the second click of a double-click")
	w:advance(1)
	b:GetScript("OnClick")(b, "LeftButton") -- direct-click: what the script does is looked at, not where it lies
	eq(n, 1, "a second later it counts")
	done(w)
end)

test("v300 pages: from a place with a fare to one only the guild goes to: the click right after the tap asks", function()
	local s = G.scene({ wuber = true })
	local W = s.r.W
	W.db.coach, W.db.bookMaxGold = true, 10
	W.SetAdvanced(false)
	W.drivers["sam stone"] = { name = "Sam Stone", key = "sam stone", dest = "Ratchet", price = 50000, state = "open", team = 3, queue = 0, service = "Sam's Rides", heard = s.r.env.GetTime() }
	local said, toast = {}, W.UI.Toast
	W.UI.Toast = function(text, ...) said[#said + 1] = tostring(text) return toast(text, ...) end
	W.UI.Toggle(true)
	s.w:advance(3)
	W.UI.Show("home")
	s.w:advance(2)
	W.UI.RefreshNow()
	local wh = W.UI.state.screens.home.where
	local function tile(place)
		for i = 1, 3 do if wh.tiles[i].place == place then return wh.tiles[i] end end
		error("control: no tile for " .. place, 0)
	end
	s.r:clickOn(tile("Ratchet"))
	s.w:advance(3)
	s.r:clickOn(tile(G.HOME))
	s.w:advance(0.1)
	s.r:clickOn(wh.go)
	s.w:advance(0.5)
	eq(W.ride and W.ride.driverKey, LOCK, "asked by the click (" .. table.concat(said, " | ") .. ")")
	T.clean(s.w)
end)

test("v300 pages: the route of a ride that has landed stays when the player walks on", function()
	local w, r, W = rider()
	local h = W.Mod("UI.Rider.Booking").RouteHeader(r.env.UIParent, 324)
	h:SetPoint("CENTER")
	h:Update("Undercity")
	h:Set("Orgrimmar", "Undercity")
	w:advance(0.2)
	eq(h.from:GetText(), "Orgrimmar", "control")
	w:move(T.TESTCHAR, "Ratchet")
	r:fire("ZONE_CHANGED")
	r:fire("ZONE_CHANGED_NEW_AREA")
	w:advance(1)
	eq(h.from:GetText(), "Orgrimmar", "where the ride began")
	done(w)
end)

test("v300 pages: the crossing's name under the first place keeps off the arrow", function() inRealWords(T, function()
	local w, r, W = rider()
	local h = W.Mod("UI.Rider.Booking").RouteHeader(r.env.UIParent, 324)
	h:SetPoint("CENTER")
	local seen, name = 0, "Stonetalon Peak"
	for n = 3, #name do
		for wide = 110, 300, 5 do
			h:SetMaxWidth(wide)
			h:Set(name:sub(1, n), "Thunder Bluff", "zeppelin")
			local v, f, a, to = H.rect(h.via), H.rect(h.from), H.rect(h.arrow), H.rect(h.to)
			if h.viaBelow and to.l > a.l and to.h > f.h * 1.5 then
				seen = seen + 1
				local sign = a.l + a.w / 2 - 4.5 -- (the sign in the middle of its picture)
				ok(v.l + v.w <= sign or v.b >= a.b + a.h or v.b + v.h <= a.b, name:sub(1, n) .. " " .. wide .. ": over the arrow")
			end
		end
	end
	ok(seen > 0, "control: such widths are there")
	done(w)
end) end)

test("v300 pages: an own amount: the box says what the button says", function()
	local w, r, W = rider()
	W.UI.Toggle(true)
	w:advance(3)
	W.UI.Show("home")
	w:advance(1)
	W.UI.SetSearch("Gadgetzan")
	w:advance(1)
	local function box()
		for _, f in ipairs(r.widgets) do
			if H.state[f].otype == "EditBox" and H.visible(f) and f ~= W.UI.state.screens.home.search.edit then return f end
		end
	end
	r:clickText("Custom")
	w:advance(0.3)
	for typed, says in pairs({ ["50s"] = "1g", ["99999g"] = "9999g 99s 99c", ["1g 60s"] = "1g 60s" }) do
		r:type(box(), typed)
		w:advance(0.3)
		ok(r:button("Ask for a summon \194\183 " .. says), typed .. ": the button says " .. says)
		eq(box():GetText(), says, typed .. ": and so does the box")
	end
	done(w)
end)

test("v300 pages: the world map is drawn again when the player is somewhere else, and does not blink for it", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", screenW = 2560, screenH = 1440 })
	r.wide = true
	T.settle(w)
	local W = r.W
	W.db.coach = true
	W.UI.Toggle(true)
	w:advance(3)
	W.UI.SelectTab("Ride")
	w:advance(1)
	local Mod = W.Mod("UI.Rider.WorldMap")
	Mod.Show("world")
	w:advance(3)
	local wm = Mod.cache.last
	ok(wm and wm.view:IsVisible(), "control: World is open")
	local drawn, data = 0, Mod.Data
	Mod.Data = function(...) drawn = drawn + 1 return data(...) end
	w:advance(3)
	drawn = 0
	r:fire("ZONE_CHANGED_NEW_AREA")
	w:advance(2)
	ok(drawn > 0, "drawn again")
	local fades, fade = 0, W.Mod("Theme.Anim").FadeIn
	W.Mod("Theme.Anim").FadeIn = function(f, ...) if f == wm.view then fades = fades + 1 end return fade(f, ...) end
	Mod.Show("world")
	w:advance(1)
	eq(fades, 0, "it was there all the time")
	done(w)
end)
