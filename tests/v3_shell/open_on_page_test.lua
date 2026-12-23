-- Wuber opens on a page: every picture on it is as strong as Wuber asked for, once the window has faded in. (The game takes no new strength for a
-- picture while its window fades: one painted then stays solid, over the words or under them.) Loaded by tests/run.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local PLACES = { "Undercity", "Ratchet", "Booty Bay", "Thunder Bluff" }

-- where a picture is, by the names its owners have for it
local function path(f)
	local out = {}
	for _ = 1, 5 do
		if not f then break end
		local p, name = f:GetParent(), "?"
		if p then for k, v in pairs(p) do if v == f and type(k) == "string" then name = k end end end
		out[#out + 1] = name
		f = p
	end
	return table.concat(out, " in ")
end
-- the visible pictures of the window, and those that are not as they were asked to be
local function scan(W)
	local bad, seen = {}, 0
	local function walk(f)
		for _, r in ipairs({ f:GetRegions() }) do
			if r:GetObjectType() == "Texture" and r:IsVisible() then
				seen = seen + 1
				local ink, inkNow = select(4, H.vertexAsked(r)) or 1, select(4, r:GetVertexColor()) or 1
				local asked, now = H.alphaAsked(r) or 1, r:GetAlpha()
				if math.abs(ink - inkNow) > 0.05 or math.abs(asked - now) > 0.05 then
					bad[#bad + 1] = ("%s: colour %.2f, asked %.2f; strength %.2f, asked %.2f"):format(path(f), inkNow, ink, now, asked)
				end
			end
		end
		for _, c in ipairs({ f:GetChildren() }) do if c:IsVisible() then walk(c) end end
	end
	walk(W.UI.state.win)
	return bad, seen
end

local function case(name, o, go)
	test("v3 open on a page: every picture is as strong as asked once the window has faded in: " .. name, function()
		local w = T.newWorld()
		local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
		T.settle(w)
		w:advance(20)
		local W = r.W
		W.SetAdvanced(o.simple ~= true)
		W.db.coach = true
		for i = 1, o.nobody and 0 or 6 do
			W.drivers["drv" .. i] = { name = "Drv" .. i, key = "drv" .. i, dest = PLACES[i % 4 + 1], price = 10000 + i * 100, state = i > 4 and "busy" or "open", queue = 0,
				team = 3, crew = 3, service = "Rides " .. i, heard = r.env.GetTime() }
		end
		for i = 1, 6 do
			W.db.rides[#W.db.rides + 1] = { at = r.env.GetServerTime() - i * 7200, driver = "Anita", dest = "Ratchet", price = 12000, saved = 60 }
		end
		go(W)
		w:advance(5)
		eq(o.tab and W.UI.state.tab or W.UI.state.screen, o.tab or o.screen, "control: the page")
		local bad, seen = scan(W)
		ok(seen > 30, "control: pictures " .. seen)
		eq(#bad, 0, table.concat(bad, "\n  "))
		eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
		T.clean(w)
	end)
end
case("the list of drivers", { screen = "home" }, function(W) W.UI.HomeView("list") W.UI.Toggle(true) end)
case("Where to?", { screen = "home", simple = true }, function(W) W.UI.HomeView("where") W.UI.Toggle(true) end)
case("nobody drives", { screen = "home", nobody = true }, function(W) W.UI.HomeView("list") W.UI.Toggle(true) end)
case("Trips", { tab = "Trips" }, function(W) W.UI.Show("trips") end)
case("a driver's page", { screen = "confirm" }, function(W) W.UI.Show("confirm", "drv1") end)
case("Explore", { screen = "flightmap" }, function(W) W.UI.Show("flightmap") end)
