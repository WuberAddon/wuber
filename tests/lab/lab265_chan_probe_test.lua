-- Tests for 2.6.5 J4: lab/WuberLab/ChanProbe.lua (why a channel is refused: counts and flags only)
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle, clean = T.newWorld, T.settle, T.clean

H.ADDONS.WuberLab = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")

local function setup(prepare)
	local w = newWorld({})
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK", level = 60, money = 100000,
		faction = "Horde", addons = { "Wuber", "WuberLab" }, prepare = prepare })
	settle(w)
	return w, c, function() clean(w) end
end

local function lines(c, part)
	local db = c.env.WuberLabDB
	local ch = db and db.chars and db.chars[c.player.name]
	local out = {}
	for _, l in ipairs(ch and ch.lines or {}) do
		local rest = l:match("^[%d%.]+|[^|]*|chan|(cap .*)$")
		if rest and (not part or rest:find(part, 1, true)) then out[#out + 1] = rest end
	end
	return out
end

-- the game answers "who owns it?" and lists the channel with a member count
local function answers(c, owner, count)
	c.env.DisplayChannelOwner = function(name)
		c.env.C_Timer.After(0.2, function() c:fire("CHAT_MSG_CHANNEL_NOTICE_USER", "CHANNEL_OWNER", owner(), "", name, "", "", 0, 0, name) end)
	end
	c.env.GetChannelDisplayInfo = function(i)
		local list = { c.env.GetChannelList() }
		return "x", false, false, list[(i - 1) * 3 + 1], count, true
	end
end

local function all(c) return table.concat(lines(c), "\n") end

-- (17 Dec 2026, lab/WuberLab/ChanGuard.lua) the fresh name is a channel test: on the live game only with /lab chantests on
local function switchOn(env) env.WuberLabDB = { chanTests = true } end

test("lab 265 probe: a join notes member count and owner flags, never a name", function()
	local w, c, done = setup(switchOn)
	local owner = "Somebody Else"
	answers(c, function() return owner end, 41)
	w:advance(40)
	ok(#lines(c, "cap WuberNet joined") >= 1, "a join line: " .. all(c))
	ok(#lines(c, "cap WuberNet count=41 (channel list) owner-is-mine=no owner-changed=first look") == 1, "count and owner: " .. all(c))
	owner = "Anita Lift"
	c:fire("CHAT_MSG_CHANNEL_NOTICE_USER", "OWNER_CHANGED", "Anita Lift", "", "WuberNet", "", "", 0, 0, "WuberNet")
	w:advance(10)
	ok(#lines(c, "cap WuberNet count=41 (channel list) owner-is-mine=yes owner-changed=yes") == 1, "the change: " .. all(c))
	ok(not all(c):find("Somebody", 1, true) and not all(c):find("Anita", 1, true), "no names: " .. all(c))
	done()
end)

test("lab 265 probe: a refusal keeps the game's exact word", function()
	local w, c, done = setup()
	w:advance(6)
	c:fire("CHAT_MSG_CHANNEL_NOTICE", "NOT_ALLOWED_IN_CHANNEL", "", "", "6. WuberNet", "", "", 0, 6, "WuberNet")
	eq(#lines(c, "cap WuberNet refused: NOT_ALLOWED_IN_CHANNEL"), 1, all(c))
	c:fire("CHAT_MSG_CHANNEL_NOTICE", "BANNED", "", "", "WuberNet", "", "", 0, 0, "WuberNet")
	eq(#lines(c, "cap WuberNet refused: BANNED"), 1, all(c))
	c:fire("CHAT_MSG_CHANNEL_NOTICE", "BANNED", "", "", "1. General", "", "", 0, 1, "General")
	eq(#lines(c, "refused: BANNED"), 1, "another channel's notice is not noted")
	done()
end)

test("lab 265 probe: a brand-new name is joined once a login, noted and left", function()
	local w, c, done = setup(switchOn)
	answers(c, function() return "Anita Lift" end, 1)
	w:advance(100)
	ok(#lines(c, "cap fresh name joined") == 1, "joined: " .. all(c))
	ok(#lines(c, "cap fresh name count=1 (channel list) owner-is-mine=yes") == 1, "noted: " .. all(c))
	w:advance(60)
	for _, ch in ipairs(c.player.channels) do ok(not ch.name:find("^WLabF"), "left again") end
	ok(not all(c):find("WLabF", 1, true), "the name itself is not logged")
	done()
end)

test("lab 265 probe: a join that does nothing and says nothing is a refusal", function()
	local w, c, done = setup(switchOn)
	w:advance(40)
	c.env.JoinTemporaryChannel = function() end
	w:advance(70)
	eq(#lines(c, "cap fresh name refused: no notice, not joined"), 1, all(c))
	done()
end)

-- 17 Dec 2026 (the maintainer's main window): every time the probe noted "working channel is a game channel" it asked the
-- game who owns "General - Thunder Bluff" (DisplayChannelOwner, then ListChannelByName) by its full name; the game
-- answered INVALID_NAME and dropped that channel from the character's saved list (General, LocalDefense,
-- LookingForGroup, Trade (Local) one after another), so it never came back at login. The probe asks about Wuber's and
-- its own channels only.
test("lab 265 probe: never asks the game about one of the player's channels (General, Trade, a custom one)", function()
	local asked = {}
	local w, c, done = setup(function(env)
		switchOn(env)
		env.DisplayChannelOwner = function(name) asked[#asked + 1] = "owner " .. tostring(name) end
		env.ListChannelByName = function(name) asked[#asked + 1] = "list " .. tostring(name) end
	end)
	c.env.DisplayChannelOwner = function(name) asked[#asked + 1] = "owner " .. tostring(name) end
	c.env.ListChannelByName = function(name) asked[#asked + 1] = "list " .. tostring(name) end
	c.env.JoinTemporaryChannel("MyGuildChat")
	w:advance(5)
	c:fire("CHAT_MSG_CHANNEL_NOTICE", "NOT_ALLOWED_IN_CHANNEL", "", "", "6. WuberNet", "", "", 0, 6, "WuberNet")
	w:advance(130)
	for _, a in ipairs(asked) do
		local name = a:match("^%a+ (.*)$") or ""
		local low = name:lower()
		ok(low:find("^wuber") or low:find("^wlab"), "asked the game only about Wuber's or the Lab's own channels: " .. a)
	end
	ok(all(c):find("cap working channel is a game channel", 1, true) ~= nil, "the working channel is still named by kind: " .. all(c))
	done()
end)

test("lab 265 probe: old test channels left in the saved list (WuberSlot*, WuberProbe*) are left once at login", function()
	local left = {}
	local w, c, done = setup(function(env, client)
		local real = env.LeaveChannelByName
		env.LeaveChannelByName = function(name) left[#left + 1] = name; return real(name) end
		client.player.channels[#client.player.channels + 1] = { index = 7, name = "WuberSlotA" }
		client.player.channels[#client.player.channels + 1] = { index = 8, name = "WuberProbe8" }
	end)
	w:advance(60)
	local seen = {}
	for _, n in ipairs(left) do seen[n] = (seen[n] or 0) + 1 end
	eq(seen.WuberSlotA, 1, "WuberSlotA left once")
	eq(seen.WuberProbe8, 1, "WuberProbe8 left once")
	eq(seen.General, nil, "General never left")
	eq(seen.Trade, nil, "Trade never left")
	done()
end)
