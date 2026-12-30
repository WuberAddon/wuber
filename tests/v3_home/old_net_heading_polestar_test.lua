-- Cases taken out of tests/net/heading_polestar_test.lua when version 3 was split up: they look at the screens of the part "home" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local FORBIDDEN_NAV = { "Follow", "Unfollow", "Estimate", "Navigate", "Cancel", "Dismiss" }

local function setPlayerPos(c, mapID, x, y)
	c.env.C_Map.GetBestMapForUnit = function(unit)
		if unit == "player" then return mapID end
		return nil
	end
	c.env.C_Map.GetPlayerMapPosition = function(m, unit)
		if unit == "player" and m == mapID and x and y then
			return { GetXY = function() return x, y end }
		end
		return nil
	end
end

local function setPolestarAddonLoaded(c, loaded)
	local kept = {}
	for _, a in ipairs(c.addons) do
		if a ~= "Polestar" then kept[#kept + 1] = a end
	end
	if loaded then kept[#kept + 1] = "Polestar" end
	c.addons = kept
end

local function makeNavApi(cfg)
	local calls = { target = 0, forbidden = 0, forbiddenNames = {} }
	local navApi = {
		version = cfg.navVersion ~= nil and cfg.navVersion or 1,
		minor = cfg.navMinor ~= nil and cfg.navMinor or 1,
	}
	if cfg.targetField ~= nil then
		navApi.Target = cfg.targetField
	else
		navApi.Target = function()
			calls.target = calls.target + 1
			if cfg.throwTarget then error("polestar target boom") end
			if type(cfg.getTarget) == "function" then return cfg.getTarget() end
			return cfg.target
		end
	end
	for _, name in ipairs(FORBIDDEN_NAV) do
		navApi[name] = function()
			calls.forbidden = calls.forbidden + 1
			calls.forbiddenNames[#calls.forbiddenNames + 1] = name
			error("forbidden Polestar.Nav.API." .. name .. " called")
		end
	end
	return navApi, calls
end

local function installFakePolestar(c, cfg)
	setPolestarAddonLoaded(c, cfg.loaded ~= false)
	local navApi, calls = makeNavApi(cfg)
	calls.on = 0
	calls.onEvents = {}
	calls.onFns = {}
	calls.getRoute = 0
	calls.worldToMap = 0
	calls.zoneOf = 0
	calls.getWaypoint = 0
	local nav = nil
	if not cfg.noNav then
		nav = { API = cfg.noNavApi and nil or navApi }
		if cfg.getRoute ~= nil then
			if type(cfg.getRoute) == "function" then
				nav.GetRoute = function()
					calls.getRoute = calls.getRoute + 1
					return cfg.getRoute()
				end
			else
				nav.GetRoute = cfg.getRoute
			end
		end
		if cfg.zoneOf ~= nil then
			nav.travel = {
				ZoneOf = type(cfg.zoneOf) == "function" and function(...)
					calls.zoneOf = calls.zoneOf + 1
					return cfg.zoneOf(...)
				end or cfg.zoneOf,
			}
		end
		if cfg.navExtra then
			for k, v in pairs(cfg.navExtra) do nav[k] = v end
		end
	end
	local p = {
		API = cfg.api ~= nil and cfg.api or { version = cfg.apiVersion ~= nil and cfg.apiVersion or 1 },
		Nav = nav,
		On = cfg.onField ~= nil and cfg.onField or function(ev, fn)
			calls.on = calls.on + 1
			calls.onEvents[#calls.onEvents + 1] = ev
			calls.onFns[#calls.onFns + 1] = fn
		end,
	}
	if cfg.worldToMap ~= nil then
		p.Compat = {
			WorldToMap = type(cfg.worldToMap) == "function" and function(...)
				calls.worldToMap = calls.worldToMap + 1
				return cfg.worldToMap(...)
			end or cfg.worldToMap,
		}
	end
	if cfg.getWaypoint ~= nil then
		p.Engine = {
			GetWaypoint = type(cfg.getWaypoint) == "function" and function()
				calls.getWaypoint = calls.getWaypoint + 1
				return cfg.getWaypoint()
			end or cfg.getWaypoint,
		}
	end
	c.env.Polestar = p
	return p, calls
end

local function installRealEkWorld(c)
	-- Map a few real Eastern Kingdoms positions so W.PlaceWorld/W.WorldPos match W.TAXI.nodes[10] (The Sepulcher).
	c.env.C_Map.GetWorldPosFromMapPos = function(mapID, vec)
		if type(vec) ~= "table" then return nil end
		local x, y = vec.x, vec.y
		if mapID == 1458 then return 0, { x = 1568.6, y = 268.0, GetXY = function() return 1568.6, 268.0 end } end -- Undercity
		if mapID == 1424 and y > 0.4 then return 0, { x = -711.5, y = -515.5, GetXY = function() return -711.5, -515.5 end } end -- Southshore
		if mapID == 1424 and y <= 0.4 then return 0, { x = -0.1, y = -859.9, GetXY = function() return -0.1, -859.9 end } end -- Tarren Mill
		if mapID == 1454 then return 1, { x = 1677.6, y = -4315.7, GetXY = function() return 1677.6, -4315.7 end } end -- Orgrimmar
		if mapID == 1411 then return 1, { x = 1350.0, y = -4350.0, GetXY = function() return 1350.0, -4350.0 end } end -- Durotar
		if mapID == 1421 and x and y then return 0, { x = 600.0, y = 1400.0, GetXY = function() return 600.0, 1400.0 end } end -- Silverpine open country
		return nil
	end
end

test("net.heading.polestar: Case 6 — Ride tab quick places surface Undercity for Orgrimmar->Silverpine Polestar route", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", faction = "Horde" })
	T.settle(w)
	local W = r.W

	r.player.faction = "Horde"
	setPlayerPos(r, 1411, 0.508, 0.138) -- Orgrimmar zeppelin tower in Durotar
	installRealEkWorld(r)
	W.TravelSaved = function() return 60 end

	-- Open driver in Undercity plus competing drivers elsewhere so Undercity only leads via ForYou
	local now = r.env.GetTime()
	W.drivers = {
		["bb1"] = { name = "Bob One", key = "bb1", dest = "Booty Bay", price = 5000, state = "open", team = 3, heard = now },
		["bb2"] = { name = "Bob Two", key = "bb2", dest = "Booty Bay", price = 5000, state = "open", team = 3, heard = now },
		["gz1"] = { name = "Gaz One", key = "gz1", dest = "Gadgetzan", price = 5000, state = "open", team = 3, heard = now },
		["gz2"] = { name = "Gaz Two", key = "gz2", dest = "Gadgetzan", price = 5000, state = "open", team = 3, heard = now },
		["kg1"] = { name = "Kar One", key = "kg1", dest = "Kargath", price = 5000, state = "open", team = 3, heard = now },
		["kg2"] = { name = "Kar Two", key = "kg2", dest = "Kargath", price = 5000, state = "open", team = 3, heard = now },
		["uc1"] = { name = "Mia Runner", key = "uc1", dest = "Undercity", price = 10000, state = "open", team = 3, heard = now },
	}

	local route = {
		{ from = { c = 1, wx = 1320, wy = -4380, map = 1411 }, to = { c = 0, wx = 2060, wy = 290, map = 1420 }, mode = "zeppelin" },
		{ from = { c = 0, wx = 2060, wy = 290, map = 1420 }, to = { c = 0, wx = 1350.0, wy = 650.0, map = 1421 }, mode = "walk" },
	}
	installFakePolestar(r, {
		target = { map = 1411, x = 0.508, y = 0.138, kind = "zeppelin", next = { map = 1420, x = 0.61, y = 0.59 } },
		getRoute = function() return route, 1 end,
		worldToMap = function(cont, wx, wy, mapID)
			if cont == 0 and mapID == 1421 then return 38.0, 18.0 end
			return nil
		end,
	})
	W.ForYouInvalidate()

	local fy = W.ForYou()
	local hasUC = false
	for _, it in ipairs(fy or {}) do
		if it.place == "Undercity" and it.kind == "next" then hasUC = true end
	end
	ok(hasUC, "W.ForYou includes Undercity next-stop suggestion")

	local CardsMod = W.Mod("UI.Rider.Cards")
	local vis = CardsMod.forYouVisible()
	local visUC = false
	for _, it in ipairs(vis or {}) do
		if it.place == "Undercity" then visUC = true end
	end
	ok(visUC, "CardsMod.forYouVisible includes Undercity")

	-- Open Simple mode Ride tab ("Where to?") and verify Undercity appears in quick-place tiles
	W.db.coach = true
	W.db.advanced = false
	W.UI.state.homeList = false
	W.UI.Show("home")
	if W.UI.state.splashing then W.UI.EndSplash() end
	W.UI.RefreshNow()
	local home = W.UI.state.screens.home
	ok(home and home.where and home.where:IsShown(), "Ride tab Where to? quick places shown")
	local tileUC = false
	for i = 1, 3 do
		local t = home.where.tiles[i]
		if t and t.place == "Undercity" then tileUC = true end
	end
	ok(tileUC, "Undercity appears among Ride tab quick-place tiles")

	T.clean(w)
end)
