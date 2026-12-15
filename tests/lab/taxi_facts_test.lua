-- lab/WuberLab/TaxiFacts.lua: the flight map watchers save the right shape from the fake game's flight map, a_taxi_closed
-- survives every call being nil or erroring, and nothing is sent.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle, clean = T.newWorld, T.settle, T.clean

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
if not H.exists(LAB_DIR .. "/WuberLab.toc") then
	test("lab taxi facts: WuberLab not found (skipped)", function() end)
	return
end
H.ADDONS.WuberLab = LAB_DIR

local function setup()
	local w = newWorld({})
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK", level = 60, money = 100000, faction = "Horde",
		addons = { "Wuber", "WuberLab" }, allowMissing = not T.HAVE_UI })
	settle(w)
	return w, c, c.ns.WuberLab
end

local NODES = {
	{ name = "Orgrimmar, Durotar", type = "CURRENT", cost = 0 },
	{ name = "Thunder Bluff, Mulgore", type = "REACHABLE", cost = 50 },
	{ name = "Gadgetzan, Tanaris", type = "DISTANT", cost = 0 },
}

local function rows(c)
	c.env.GetTaxiMapID = function() return 1414 end
	c.env.C_TaxiMap = c.env.C_TaxiMap or {}
	c.env.C_TaxiMap.GetAllTaxiNodes = function()
		return {
			{ name = "Orgrimmar, Durotar", nodeID = 23, position = { x = 0.5, y = 0.25 } },
			{ name = "Thunder Bluff, Mulgore", nodeID = 22 },
		}
	end
end

local function saved(c)
	return (c.env.WuberLabDB.taxi or {})["Anita Lift"]
end

test("lab taxi facts: an open flight map saves its slots, its rows, the name join and the comparison; ten are kept", function()
	local w, c = setup()
	rows(c)
	c.W.Char().fly = { side = "H", known = { [23] = true, [9999] = true }, seen = {} }
	w:openTaxi(c, NODES)
	w:advance(2)
	eq(#saved(c).opens, 1, "one open")
	local o = saved(c).opens[1]
	eq(o.map, 1414, "the map id")
	eq(#o.nodes, 3, "every slot")
	eq(o.nodes[2].name, "Thunder Bluff, Mulgore") eq(o.nodes[2].type, "REACHABLE") eq(o.nodes[2].cost, 50) eq(o.nodes[2].slot, 2)
	eq(#o.rows, 2, "every C_TaxiMap row")
	eq(o.rows[1].position.y, 0.25, "with every key")
	eq(o.join.one, 2) eq(o.join.slots, 3)
	eq(o.nodes[1].id, 23) eq(o.nodes[3].rows, 0, "no row for Gadgetzan")
	-- (2.7.0) Wuber learns the flight paths from the open map itself, so by now it knows both
	eq(o.compare.can, 2) eq(o.compare.known, 2)
	eq(#o.compare.missing, 0)
	eq(o.compare.outside[1], "9999")
	for _ = 1, 12 do
		c:fire("TAXIMAP_CLOSED")
		w:advance(2)
		w:openTaxi(c, NODES)
		w:advance(2)
	end
	eq(#saved(c).opens, 10, "the last ten")
	clean(w)
end)

test("lab taxi facts: a new flight path message is saved with the nearest flight master and whether a map opened", function()
	local w, c = setup()
	c.env.ERR_NEWTAXIPATH = "New flight path discovered!"
	c:fire("UI_INFO_MESSAGE", 1, "Something else")
	eq(#(saved(c) and saved(c).paths or {}), 0, "another message is not saved")
	c:fire("UI_INFO_MESSAGE", 1, c.env.ERR_NEWTAXIPATH)
	w:advance(1)
	w:openTaxi(c, NODES)
	w:advance(5)
	c:fire("TAXIMAP_CLOSED")
	c:fire("UI_INFO_MESSAGE", 1, c.env.ERR_NEWTAXIPATH)
	w:advance(5)
	local p = saved(c).paths
	eq(#p, 2)
	eq(p[1].opened, true, "the map came within 2 s")
	eq(p[2].opened, false, "no map after the second")
	ok(p[1].name and p[1].yards, "the nearest flight master and its yards")
	clean(w)
end)

test("lab taxi facts: the fastest ground speed is kept, never from a taxi", function()
	local w, c = setup()
	local speed, taxi = 7, false
	c.env.GetUnitSpeed = function() return speed end
	c.env.UnitOnTaxi = function() return taxi end
	c.env.IsFlying = function() return false end
	w:advance(5)
	speed = 14
	w:advance(5)
	speed, taxi = 30, true
	w:advance(5)
	speed, taxi = 7, false
	w:advance(5)
	eq(saved(c).speed.v, 14)
	clean(w)
end)

test("lab taxi facts: a_taxi_closed survives every call being nil or erroring, and nothing is sent", function()
	local w, c, L = setup()
	local screen
	for _, s in ipairs(L.AUTO_SCREENS) do if s.id == "a_taxi_closed" then screen = s end end
	ok(screen, "the screen exists")
	local addon, chat = #w.addonLog, 0
	c.env.SendChatMessage = function() chat = chat + 1 end
	-- the fake game now answers these from login (NumTaxiNodes etc. exist before any map): "every call nil" means
	-- taking them out of the game's own function table too, or the fake's answer shows through the empty globals
	for _, name in ipairs({ "NumTaxiNodes", "GetTaxiMapID", "C_TaxiMap" }) do c.env[name], c.api[name] = nil, nil end
	local out = screen.verify()
	eq(#out, 6)
	for _, r in ipairs(out) do eq(r.detail, "no such call", r.name) end
	local function boom() error("boom") end
	c.env.NumTaxiNodes, c.env.GetTaxiMapID = boom, boom
	c.env.C_TaxiMap = { GetAllTaxiNodes = boom, GetTaxiNodesForMap = boom, ShouldMapShowTaxiNodes = boom }
	out = screen.verify()
	eq(#out, 6)
	for _, r in ipairs(out) do ok(r.detail:find("^error: "), r.name .. ": " .. r.detail) end
	rows(c)
	out = screen.verify()
	ok(out[3].detail:find("^2 rows; first row keys: name nodeID position"), out[3].detail)
	-- an open map with every call broken is still recorded, not raised
	c.env.NumTaxiNodes, c.env.GetTaxiMapID = boom, boom
	c:fire("TAXIMAP_OPENED", 1)
	eq(#saved(c).opens, 1)
	eq(#w.addonLog, addon, "no addon message")
	eq(chat, 0, "no chat")
	clean(w)
end)
