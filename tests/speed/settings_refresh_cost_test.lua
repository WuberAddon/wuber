-- tests/speed/settings_refresh_cost_test.lua: the window's redraw while Settings is open stays cheap.
-- The second time Settings opens, the window's OnUpdate redraws it 0.10 s later (UI.RefreshNow). That one run made a view of
-- every driver heard four times (the minimap, the "riders are looking" question the minimap asks, the same question again for
-- the Drive tab's mark, and the signal bars asking only whether anyone was heard) and every view asked W.Str / W.Num about a
-- score of fields and W.Key about the driver twice: about 342,000 addon instructions in one go (a single run may use 200,000,
-- tests/speed/runs.lua). Now: W.Str / W.Num turn a value of the wrong type away at once, W.Key keeps its answer for a name with
-- no "-" in it, the signal bars ask UI.Drivers(1) (the first driver only), and the minimap hands its list on to the riders-looking question and its
-- answer on to the Drive tab's mark. The run is about 139,000 instructions.
--   1. The hidden OnUpdate run of the settings2 path counts well under the budget (170,000 here; the budget is 200,000).
--   2. Each short cut answers what the long way answered: W.Str / W.Num (also for a secret value), W.Key (also when the realm
--      the game names changes under a name with a "-"), UI.Drivers(1), riders-looking with the list handed on.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

test("settings refresh cost: the OnUpdate redraw after Settings opens (the second time) is far inside the 200,000 budget", function()
	local M = dofile(T.dir .. "/lib/runmeter.lua")(H)
	local Scenes = dofile(T.dir .. "/speed/scenes.lua")
	local w, c = Scenes.world(H, {})
	local sess = M.open(c)
	local redraw, click
	for _, st in ipairs(Scenes.STEPS) do
		sess:reset()
		sess:run(st[1] .. " (the call)", function() st[3](c, w) end)
		w:advance(st[4] or 1)
		if st[1] == "settings2" then
			for _, r in ipairs(sess.runs) do
				if tostring(r.where):find("OnUpdate", 1, true) and (not redraw or r.ops > redraw.ops) then redraw = r end
				if r.where == "settings2 (the call)" then click = r end
			end
			break
		end
	end
	sess:close()
	ok(redraw, "the window's OnUpdate ran after the click")
	ok(click, "the click was counted")
	if redraw then
		print(string.format("settings refresh cost: the OnUpdate redraw %d instructions, %d widget calls; the click %d", redraw.ops, redraw.api, click and click.ops or -1))
		ok(redraw.ops > 20000, "it is the redraw of the open page (" .. redraw.ops .. " instructions), not an empty run")
		ok(redraw.ops <= 170000, "the redraw ran " .. redraw.ops .. " addon instructions in one go, 170000 at most (the budget is 200000)")
	end
	T.clean(w)
end)

local function world()
	local w = T.newWorld()
	local c = w:addClient("Ana Smith", { spot = "Orgrimmar", class = "WARLOCK", addons = { "Wuber" } })
	T.settle(w)
	return w, c
end

test("settings refresh cost: W.Str and W.Num answer what W.Plain-then-type answered, a secret value and a wrong type included", function()
	local w, c = world()
	local W, env = c.W, c.env
	local foreign = env.CreateFrame("Frame", "SecretProbe270", env.UIParent)
	c:secretFrame(foreign)
	local secret = foreign:IsEventRegistered("X")
	ok(env.issecretvalue(secret), "control: the probe is a secret value")
	local function refStr(v) v = W.Plain(v) if type(v) == "string" and v ~= "" then return v end return nil end
	local function refNum(v) v = W.Plain(v) if type(v) == "number" and v == v then return v end return nil end
	local values = { "", "x", "Ana Smith", " ", 0, 5, -1.5, 1 / 0, -1 / 0, 0 / 0, true, false, {}, print, secret }
	for i = 1, 15 do
		local v = values[i]
		local good, s = pcall(W.Str, v)
		ok(good, "W.Str does not raise for value " .. i)
		eq(s, refStr(v), "W.Str of value " .. i)
		local good2, n = pcall(W.Num, v)
		ok(good2, "W.Num does not raise for value " .. i)
		if v ~= v then ok(n == nil, "W.Num of NaN is nil") else eq(n, refNum(v), "W.Num of value " .. i) end
	end
	eq(W.Str(nil), nil, "W.Str(nil)")
	eq(W.Num(nil), nil, "W.Num(nil)")
	eq(W.Str(secret), nil, "a secret string is nil")
	eq(W.Num(secret), nil, "a secret number is nil")
	T.clean(w)
end)

-- the key as it was worked out before the answer was kept (Core/Runtime.lua)
local function refKey(W, name)
	name = W.SplitName(name)
	if not name then return nil end
	local k = name:lower():gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
	k = k:gsub("%-+", "-"):gsub(" %-", " "):gsub("%- ", " "):gsub("^%-", ""):gsub("%-$", "")
	if k == "" then return nil end
	return k
end

test("settings refresh cost: W.Key gives the same key as the long way, the first time and every time after, and a realm named late still counts", function()
	local w, c = world()
	local W, env = c.W, c.env
	local names = { "Ana Smith", "ana smith", "ANA  SMITH ", " Ana Smith", "Ana", "Jean-Luc Picard", "Ana-Smith", "Jean-Luc-Picard",
		"Dan-CAMWOWEU4Realm7PvE", "Dan Rider-CAMWOW EU4 Realm 7", "-", "--", " ", "", "Zed Driver-", "-Zed", "Mia Runner-OurRealm", 5, true, {} }
	for round = 1, 3 do
		for i, n in ipairs(names) do
			eq(W.Key(n), refKey(W, n), "round " .. round .. ", name " .. i .. " (" .. tostring(n) .. ")")
		end
	end
	eq(W.Key(nil), nil, "nil")
	-- a name with a "-" that ends in our realm: the realm the game names decides, so it is never kept
	env.GetNormalizedRealmName = function() return "" end
	env.GetRealmName = function() return "" end
	local before = W.Key("Ana-Orgrim")
	eq(before, refKey(W, "Ana-Orgrim"), "realm not named yet")
	env.GetNormalizedRealmName = function() return "Orgrim" end
	local after = W.Key("Ana-Orgrim")
	eq(after, refKey(W, "Ana-Orgrim"), "realm named: the tail is dropped")
	ok(before ~= after, "the realm changed the key (" .. tostring(before) .. " then " .. tostring(after) .. ")")
	T.clean(w)
end)

test("settings refresh cost: UI.Drivers(1) lists someone exactly when UI.Drivers() does, and never more than one", function()
	local w, c = world()
	local W, UI = c.W, c.W.UI
	local function same(what)
		local all, one = UI.Drivers(), UI.Drivers(1)
		eq(#one > 0, #all > 0, what .. ": someone in both or in neither")
		ok(#one <= 1, what .. ": at most one")
		if #one == 1 then
			local found = false
			for _, d in ipairs(all) do if d.key == one[1].key then found = true end end
			ok(found, what .. ": the one is a driver of the full list")
		end
	end
	W.drivers = {}
	same("no drivers")
	W.drivers = { bad = { dest = "Undercity" }, worse = "x", nameless = { key = "k", state = "open" } }
	same("only entries that make no view")
	eq(#UI.Drivers(1), 0, "none of them makes a view: nobody")
	W.drivers.good = { name = "Zed Driver", key = "zed driver", dest = "Undercity", price = 5000, state = "open", heard = 1 }
	W.drivers.other = { name = "Yan Driver", key = "yan driver", dest = "Ratchet", price = 4000, state = "busy", heard = 1 }
	same("two good drivers among the bad")
	eq(#UI.Drivers(), 2, "the full list has both")
	W.drivers = { ["zed driver"] = { name = "Zed Driver", state = "paused" } }
	same("a paused driver without a key")
	eq(#UI.Drivers(1), 1, "a paused one still counts")
	T.clean(w)
end)

test("settings refresh cost: riders-looking with the list handed on answers what it answers reading the list itself", function()
	local w, c = world()
	local W, UI = c.W, c.W.UI
	local dm = W.Mod("UI.Driver.Demand")
	ok(type(dm) == "table" and type(dm.ridersLooking) == "function", "the Demand module has ridersLooking")
	local function same(what)
		local a, b = dm.ridersLooking(), dm.ridersLooking(UI.Drivers())
		eq(type(a), type(b), what .. ": the same kind of answer")
		if type(a) == "table" and type(b) == "table" then
			eq(a.riders, b.riders, what .. ": riders")
			eq(#(a.places or {}), #(b.places or {}), what .. ": places")
		end
	end
	same("nobody heard")
	W.drivers = { ["zed driver"] = { name = "Zed Driver", key = "zed driver", dest = "Undercity", price = 5000, state = "open", heard = c.env.GetTime() } }
	same("one driver open")
	T.clean(w)
end)
