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

test("lab 265 probe: a join notes member count and owner flags, never a name", function()
	local w, c, done = setup()
	local owner = "Somebody Else"
	answers(c, function() return owner end, 41)
	w:advance(40)
	ok(#lines(c, "cap WuberNet joined") >= 1, "a join line: " .. all(c))
	ok(#lines(c, "cap WuberNet members=41 (channel list) owner-is-mine=no owner-changed=first look") == 1, "count and owner: " .. all(c))
	owner = "Anita Lift"
	c:fire("CHAT_MSG_CHANNEL_NOTICE_USER", "OWNER_CHANGED", "Anita Lift", "", "WuberNet", "", "", 0, 0, "WuberNet")
	w:advance(10)
	ok(#lines(c, "cap WuberNet members=41 (channel list) owner-is-mine=yes owner-changed=yes") == 1, "the change: " .. all(c))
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
	local w, c, done = setup()
	answers(c, function() return "Anita Lift" end, 1)
	w:advance(100)
	ok(#lines(c, "cap fresh name joined") == 1, "joined: " .. all(c))
	ok(#lines(c, "cap fresh name members=1 (channel list) owner-is-mine=yes") == 1, "noted: " .. all(c))
	w:advance(60)
	for _, ch in ipairs(c.player.channels) do ok(not ch.name:find("^WLabF"), "left again") end
	ok(not all(c):find("WLabF", 1, true), "the name itself is not logged")
	done()
end)

test("lab 265 probe: a join that does nothing and says nothing is a refusal", function()
	local w, c, done = setup()
	w:advance(40)
	c.env.JoinTemporaryChannel = function() end
	w:advance(70)
	eq(#lines(c, "cap fresh name refused: no notice, not joined"), 1, all(c))
	done()
end)
