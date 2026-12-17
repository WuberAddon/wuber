-- 17 Dec 2026: lab/WuberLab/ChanGuard.lua. The maintainer's main window lost General, Trade and Services while the test
-- addons ran beside Wuber. Every channel join or leave of a Lab or Lab Bar test now goes through the guard: never on a
-- streaming character, on the live game only with /lab chantests on, never a name of the game's or the player's, and the
-- test channels a test left behind are left once a login.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle, clean = T.newWorld, T.settle, T.clean

H.ADDONS.WuberLab = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")

local GAME = { "General", "Trade", "Services", "LocalDefense", "LookingForGroup" }

-- A window with Wuber and the Lab. prepare(env, client) runs before the addons load.
local function setup(prepare, opts)
	local w = newWorld({})
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK", level = 60, money = 100000,
		faction = "Horde", addons = { "Wuber", "WuberLab" }, prepare = prepare, channels = opts and opts.channels })
	settle(w)
	return w, c, function() clean(w) end
end

local function spy(env, calls)
	for _, fn in ipairs({ "JoinTemporaryChannel", "JoinChannelByName", "LeaveChannelByName" }) do
		local real = env[fn]
		env[fn] = function(name, ...)
			calls[#calls + 1] = fn .. " " .. tostring(name)
			if real then return real(name, ...) end
		end
	end
end

local function names(c)
	local s = {}
	for _, ch in ipairs(c.player.channels) do s[ch.name] = ch.index end
	return s
end

local function has(calls, prefix)
	for _, x in ipairs(calls) do if x:find(prefix, 1, true) == 1 then return true end end
	return false
end

test("lab chan guard 273: on the live game without /lab chantests on, the Lab joins no test channel", function()
	local calls = {}
	local w, c, done = setup(function(env) spy(env, calls) end)
	w:advance(150)
	ok(not has(calls, "JoinTemporaryChannel WLabF") and not has(calls, "JoinChannelByName WLabF"), "no fresh-name join: " .. table.concat(calls, ", "))
	local G = c.env.WuberLabChanGuard
	eq(G.allowed("x"), false, "not allowed")
	eq(G.join("zzSlot1"), false, "a filler join is refused")
	done()
end)

test("lab chan guard 273: /lab chantests on allows them; Wuber's Streaming settings refuse them on that character", function()
	local w, c, done = setup()
	local G = c.env.WuberLabChanGuard
	c.env.SlashCmdList.WUBERLAB("chantests on")
	eq(c.env.WuberLabDB.chanTests, true, "the switch is saved")
	eq(G.allowed("x"), true, "allowed with the switch")
	c.env.Wuber.db.streamHide = true
	eq(G.allowed("x"), false, "Streaming: hide names on: refused")
	c.env.Wuber.db.streamHide, c.env.Wuber.db.streamMark = nil, true
	eq(G.allowed("x"), false, "Streaming: login cover marker on: refused")
	c.env.Wuber.db.streamMark = nil
	eq(G.allowed("x"), true, "both off: allowed again")
	c.env.SlashCmdList.WUBERLAB("chantests off")
	eq(G.allowed("x"), false, "the switch off: refused")
	done()
end)

test("lab chan guard 273: a test or beta client needs no switch; streaming still refuses", function()
	local w, c, done = setup()
	local G = c.env.WuberLabChanGuard
	c.cvars.portal = "test"
	eq(G.allowed("x"), true, "a test client: allowed")
	c.env.Wuber.db.streamHide = true
	eq(G.allowed("x"), false, "streaming: refused")
	done()
end)

test("lab chan guard 273: never joins or leaves a name of the game's or the player's, even with tests allowed", function()
	local calls = {}
	local w, c, done = setup(function(env) spy(env, calls) env.WuberLabDB = { chanTests = true } end)
	w:advance(150)
	local G = c.env.WuberLabChanGuard
	local n0 = #calls
	for _, n in ipairs({ "General", "General - Orgrimmar", "Trade - City", "Trade (Services) - City", "Services",
		"Services - City", "LocalDefense - Orgrimmar", "LookingForGroup", "1. General", "world", "MyGuildChat" }) do
		eq(G.join(n), false, "join refused: " .. n)
		eq(G.leave(n), false, "leave refused: " .. n)
	end
	eq(#calls, n0, "no game call for any of them: " .. table.concat(calls, ", ", n0 + 1))
	for _, x in ipairs(calls) do
		local name = x:match("^%a+ (.*)$") or ""
		local low = name:lower()
		ok(low:find("^wuber") or low:find("^wlab") or low:find("^zz"), "the Lab only ever touched its own or Wuber's: " .. x)
	end
	done()
end)

test("lab chan guard 273: test channels left behind are left once a login; General, Trade, Services and the rest stay", function()
	local left = {}
	local w, c, done = setup(function(env, client)
		local real = env.LeaveChannelByName
		env.LeaveChannelByName = function(name) left[#left + 1] = name; return real(name) end
		local list = {}
		for i, g in ipairs(GAME) do list[i] = { index = i, name = g } end
		for _, n in ipairs({ "MyGuildChat", "zzSlot1", "zzSlot2", "zzAutoTest", "WuberCheckA", "WLabF12345678", "WuberLabNet",
			"WuberSlotA", "WuberSlotA2", "WuberProbe8" }) do list[#list + 1] = { index = #list + 1, name = n } end
		client.player.channels = list
	end, { channels = 0 })
	w:advance(60)
	local seen = {}
	for _, n in ipairs(left) do seen[n] = (seen[n] or 0) + 1 end
	for _, n in ipairs({ "zzSlot1", "zzSlot2", "zzAutoTest", "WuberCheckA", "WLabF12345678", "WuberLabNet", "WuberSlotA",
		"WuberSlotA2", "WuberProbe8" }) do
		eq(seen[n], 1, n .. " left once")
	end
	local s = names(c)
	for i, g in ipairs(GAME) do
		eq(seen[g], nil, g .. " never left")
		eq(s[g], i, g .. " still /" .. i)
	end
	eq(seen.MyGuildChat, nil, "the player's own channel never left")
	ok(s.MyGuildChat ~= nil, "the player's own channel still listed")
	done()
end)

test("lab chan guard 273: the Lab Bar's Network test buttons do nothing while channel tests are off", function()
	local BAR_DIR = H.root .. "/lab/WuberLabBar"
	if not H.exists(BAR_DIR .. "/NetTest.lua") then return end
	H.ADDONS.WuberLabBar = BAR_DIR
	H.KNOWN_EVENTS.SCREENSHOT_FAILED = true -- (the bar listens to it; the fake does not know it: labbar_fixes_test)
	local calls = {}
	local w = newWorld({})
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK", level = 60, faction = "Horde",
		addons = { "Wuber", "WuberLab", "WuberLabBar" }, allowMissing = true, prepare = function(env) spy(env, calls) end })
	settle(w)
	w:advance(10)
	local n0 = #calls
	local NT = c.env.WuberLabNetTest
	for _, a in ipairs({ "Fill my slots", "Make channel", "Join", "Join WuberNet", "Leave" }) do NT.actions[a]() end
	w:advance(15)
	eq(#calls, n0, "no join or leave: " .. table.concat(calls, ", ", n0 + 1))
	c.env.SlashCmdList.WUBERLAB("chantests on")
	NT.actions["Fill my slots"]()
	w:advance(15)
	ok(has(calls, "JoinTemporaryChannel zzSlot1"), "with the switch on the fillers are joined")
	NT.actions["Free my slots"]()
	w:advance(2)
	for _, ch in ipairs(c.player.channels) do ok(not ch.name:find("^zzSlot"), "filler left: " .. ch.name) end
	clean(w)
end)

test("lab chan guard 273: without channel tests the Lab reads no roster and asks no owner (they dropped Services on 14 Dec)", function()
	local asked = {}
	local function note(what) return function(...) asked[#asked + 1] = what .. " " .. table.concat({ tostring((...)) }, ",") end end
	local w, c, done = setup(function(env)
		env.GetChannelRosterInfo = note("roster")
		env.C_ChatInfo = env.C_ChatInfo or {}
		env.C_ChatInfo.GetChannelRosterInfo = note("C roster")
		env.GetNumChannelMembers = note("members")
		env.DisplayChannelOwner = note("owner")
		env.ListChannelByName = note("list")
	end)
	c.env.GetChannelRosterInfo, c.env.GetNumChannelMembers = note("roster"), note("members")
	c.env.C_ChatInfo.GetChannelRosterInfo = note("C roster")
	c.env.DisplayChannelOwner, c.env.ListChannelByName = note("owner"), note("list")
	w:advance(200)
	eq(#asked, 0, "nothing asked: " .. table.concat(asked, ", "))
	done()
end)
