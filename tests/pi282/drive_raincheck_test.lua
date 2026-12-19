local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local ANA, BEA, TESTCHAR = "Ana Smith", "Bea Jones", "Wuber TestCharacter"
local function key(n) return (n:lower():gsub("[%s%-]+", " ")) end
local function crewSaved(me, names, captain)
	local crew = {}
	for _, n in ipairs(names) do if n ~= me then crew[#crew + 1] = { name = n, role = "lock", app = true } end end
	return { chars = { [key(me)] = { crew = crew, captain = (me == captain) and "" or captain, wizard = true } } }
end
local function count(c) local d = c.W.db.drive.iouDay; return d and d.n or 0 end

local function scene()
	local w = H.NewWorld({})
	local names = { BEA, ANA }
	local cs = {}
	for i, name in ipairs(names) do
		cs[i] = w:addClient(name, { spot = "Undercity", class = "WARLOCK", saved = { Wuber = crewSaved(name, names, BEA) } })
	end
	w:group(names)
	w:advance(15)
	return w, cs[2]
end

test("pi282 lapsed offer revived as used still counts toward daily cap", function()
	local w, ana = scene()
	local exp = ana.env.time() + 7 * 86400
	ana.W.Drive.Do("IOU", "i", "Offer004", key(TESTCHAR), 5000, exp, "")
	eq(count(ana), 1, "open offer counts")
	for i = 1, 31 do w:advance(60) end
	eq(ana.W.db.drive.iou.Offer004.why, "lapsed", "lapsed locally")
	eq(count(ana), 0, "lapsed offer gave its place back")
	-- This window missed the acceptance ("a") and only hears "u" (used) from the crew
	ana.W.Drive.RaincheckFact(key(BEA), false, "u", "Offer004", key(TESTCHAR), 5000, exp, "")
	eq(ana.W.db.drive.iou.Offer004.state, "used", "revived as used")
	eq(count(ana), 1, "used raincheck issued today must count toward the day cap")
	T.clean(w)
end)
