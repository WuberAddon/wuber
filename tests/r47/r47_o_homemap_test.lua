local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

-- (3.0.0) the zone map stands beside the drivers in the wide window: no strip over them any more
local function widen(w, r)
	r.wide = true
	r.W.UI.Fold.Apply()
	if not r.W.UI.Fold.IsUnfolded() then r.W.UI.Fold.Toggle() end
	w:advance(1)
	r.W.Mod("UI.Rider.WorldMap").Show("here")
	w:advance(1)
	r.W.UI.RefreshNow()
	w:advance(0.5)
	return r.W.UI.state.screens.home.map
end

-- C24r-1: on Home's folded map the route line is drawn from y * 252 (frame height) but the fractions were made
-- with 212 (m.mapH), so it starts below the rider's dot.
test("r47 o: AUD-165 peeking at Home during a ride, the route line starts at the rider's dot", function()
	local w = T.newWorld()
	local d = T.driver(w, "Anita Lift", { spot = "Ratchet" })
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	T.goOnline(d)
	local W = r.W
	local ends = {}
	local route = W.Map.RouteOnPanel
	W.Map.RouteOnPanel = function(m, a, b, o)
		if a then ends.m, ends.from, ends.to = m, a, b end
		return route(m, a, b, o)
	end
	W.RequestRide("anita lift")
	w:advance(1)
	T.take(d)
	w:advance(0.5)
	W.ride.state = "accepted"
	W.ride.dest = "Ratchet"
	W.UI.Toggle(true)
	w:advance(2)
	W.UI.RefreshNow()
	W.UI.Show("home") -- a peek at Home during the ride
	w:advance(1)
	local m = widen(w, r)
	ok(m, "home map")
	ok(H.visible(m.me), "control: the rider's dot shows on Home's map")
	ok(ends.from, "control: a route is drawn on Home's map")
	local mt = H.rect(m)
	local dr = H.rect(m.me)
	local mh = m:GetHeight()
	local dotY = ((mt.b + mt.h) - (dr.b + dr.h / 2)) / mt.h * mh
	local lineY = ends.from[2] * mh
	ok(math.abs(lineY - dotY) < 2, string.format("the route line starts %.0f px below the rider's dot (dot at y %.0f, line at y %.0f, panel %d high, mapH %d)", lineY - dotY, dotY, lineY, mh, m.mapH))
	T.clean(w)
end)


-- C24r-2: Home's hero picture (shown when the place has no map art) was cropped once for the folded 360x252 panel; docked as a tall
-- side pane the picture was stretched. (3.0.0: the pane is the only place it stands.)
-- (3.0.0: the picture is laid in pieces, so that its edges melt: each piece must keep the shape)
local function stretch(hero)
	local worst = 1
	for _, piece in ipairs(hero.pieces) do
		if piece:IsShown() then
			local l, r, t, b = piece:GetTexCoord()
			local srcAspect = ((r - l) * 1024) / ((b - t) * 512) -- the header picture is 1024x512
			local f = srcAspect / (piece:GetWidth() / piece:GetHeight()) -- 1 = true to shape; 2 = stretched 2x tall
			if math.abs(f - 1) > math.abs(worst - 1) then worst = f end
		end
	end
	return worst
end

test("r47 o: AUD-170 in a dungeon with the ride page unfolded, the side-pane backdrop is not stretched tall", function()
	local w = T.newWorld()
	local d = T.driver(w, "Anita Lift", { spot = "Ratchet" })
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	T.goOnline(d)
	local W = r.W
	W.RequestRide("anita lift")
	w:advance(1)
	T.take(d)
	w:advance(0.5)
	W.ride.state = "accepted"
	W.ride.dest = "Ratchet"
	r.env.C_Map.GetBestMapForUnit = function() return nil end -- an instance: no map art
	W.UI.Toggle(true)
	w:advance(3)
	W.UI.RefreshNow()
	w:advance(0.5)
	W.UI.Show("home") -- a peek at Home
	w:advance(1)
	local m = widen(w, r) -- (an instance has no art: the backdrop)
	ok(m and m.hero, "home map hero")
	ok(W.UI.Fold.IsUnfolded(), "control: unfolded (page " .. tostring(W.UI.Fold.Page()) .. ")")
	ok(m.docked, "control: the map is docked in the side pane")
	do local p, chain = m, ""
		while p do chain = chain .. (p:GetName() or "?") .. ":" .. tostring(p:IsShown()) .. "/" .. tostring(p.GetAlpha and p:GetAlpha()) .. " " p = p:GetParent() end
		ok(m.hero.pieces[1], "control: the picture has pieces")
		ok(H.visible(m.hero), "control: the backdrop shows in the side pane; hero shown " .. tostring(m.hero:IsShown()) .. " chain " .. chain) end
	local g = stretch(m.hero)
	ok(math.abs(g - 1) < 0.05, string.format("unfolded, the %dx%d side-pane backdrop is stretched %.1fx taller than its picture", m:GetWidth(), m:GetHeight(), g))
	T.clean(w)
end)
