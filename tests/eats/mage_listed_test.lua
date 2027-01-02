-- A Delivering Mage the buyers never list (a player's report on 2.9.5: "my mage did not appear in list ... now for days
-- not anymore. service is on"). Her courier beacon went by one hidden channel name only and nothing looked whether it
-- arrived: alone on another name (a refused join, a password), in another copy of the channel, kicked from it or with no
-- free channel slot, nobody listed her and her screen said "Delivering: on".
-- Now a buyer who opened Wuber Eats also asks by whisper the Mages she knows, and her guild and group; the Mage answers
-- that buyer by whisper; and the Mage's console says it when her beacon reaches nobody on the channel.
-- On the network the game runs since 2.6.5 (the channel walk and slots on). Loaded by tests/run.lua with its helper
-- table T; lua tests/run.lua "mage listed"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER, BUYER2 = T.ANA, T.BEA, T.CAL

local OFF = "Wuber isn't on its channel. It keeps trying; whispers still work."
local FULL = "Too many chat channels for Wuber. Leave one: type /leave and its number."
local ACCOUNT = "This account can't send addon messages: listening only."

local function until_(w, limit, fn)
	local start = w.time
	while w.time - start <= limit do
		if fn() then return w.time - start end
		w:advance(0.5)
	end
	return nil
end

local function first(c) return c.W.Mod("Net.Channels").Name(1) end

-- a Mage and two buyers, same faction, same server; o: channels (the Mage's game channels), known (the buyers heard her
-- before), guild, before(w, m, b) (runs before anybody opens a window), oldMage / oldBuyer (an addon folder)
local function scene(o)
	o = o or {}
	local w = T.newWorld({ seed = o.seed or 2 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	local m = o.oldMage and T.rider(w, MAGE, { class = "MAGE", addonDirs = { Wuber = o.oldMage } })
		or E.mage(w, MAGE, { level = 60, channels = o.channels })
	local b = { T.rider(w, BUYER, { class = "WARRIOR" }), T.rider(w, BUYER2, { class = "ROGUE" }) }
	T.settle(w, 30)
	for _, c in ipairs(w.clients) do if c.W and c.W.db then c.W.db.helperNudgeOff = true end end
	if o.known then
		for _, c in ipairs(b) do
			c.W.db.eatsMages = { [c.W.Key(MAGE)] = { name = MAGE, addr = MAGE, at = c.env.GetServerTime() - 3 * 86400,
				faction = c.W.Faction(), ruleset = c.W.Ruleset() } }
		end
	end
	if o.guild then for _, n in ipairs({ MAGE, BUYER, BUYER2 }) do w:setGuild(n, "Some Guild") end end
	if o.before then o.before(w, m, b) end
	m:setBag(5350, 40)
	m:setBag(5349, 20)
	return w, m, b
end

local function start(w, m)
	m.W.UI.Show("home")
	w:advance(3)
	m.W.Eats.SignUp()
	eq(m.W.Eats.SetDelivering(true), true, "Delivering: on")
end

local function lists(c) return #c.W.Eats.Couriers() end
local function bothList(b) return function() return lists(b[1]) == 1 and lists(b[2]) == 1 end end
local function open(b) for _, c in ipairs(b) do c.W.Eats.OpenOrder(nil) end end

-- the Mage alone is refused on the faction's first name (a ban there): she sits on the second, her buyers on the first
local function banned(w, m) w:disableChannel(first(m), function(c) return c == m end) end

-- most Wuber names a client holds during secs
local function mostNames(w, clients, secs)
	local most = 0
	for _ = 1, secs do
		w:advance(1)
		for _, c in ipairs(clients) do
			local _, _, ours = c.W.Mod("Net.ChannelSlots").listed()
			most = math.max(most, ours)
		end
	end
	return most
end

local WAYS = {
	{ "the Mage alone refused on the first name (a ban)", { before = banned } },
	{ "the Mage in a channel copy of her own", { before = function(w, m) w:splitChannel(m, "x") end } },
	{ "the Mage with no free channel slot", { channels = 20 } },
	{ "every Wuber channel name dead", { before = function(w) w.wuberNamesDead = true end } },
}
for _, way in ipairs(WAYS) do
	for _, by in ipairs({ "known", "guild" }) do
		test("mage listed: " .. way[1] .. ": buyers who " .. (by == "known" and "know her" or "share her guild") .. " list her within 20 s", function()
			local o = {}
			for k, v in pairs(way[2]) do o[k] = v end
			o[by] = true
			local w, m, b = scene(o)
			start(w, m)
			w:advance(30)
			open(b)
			local t = until_(w, 20, bothList(b))
			ok(t ~= nil, "both buyers list the Mage (" .. m.W.CHANNEL .. " / " .. b[1].W.CHANNEL .. ")")
			ok(mostNames(w, w.clients, 60) <= 2, "never a third Wuber channel")
			ok(bothList(b)(), "and still list her a minute later")
			T.clean(w)
		end)
	end
end

test("mage listed: a buyer in her group lists her when the channel does not carry her", function()
	local w, m, b = scene({ before = banned })
	w:group({ BUYER, MAGE })
	start(w, m)
	w:advance(30)
	b[1].W.Eats.OpenOrder(nil)
	ok(until_(w, 20, function() return lists(b[1]) == 1 end) ~= nil, "the group mate lists the Mage")
	T.clean(w)
end)

test("mage listed: by whisper she stays listed while the window is open, goes when she stops and comes back when she starts", function()
	local w, m, b = scene({ known = true, before = banned })
	start(w, m)
	w:advance(20)
	b[1].W.Eats.OpenOrder(nil)
	ok(until_(w, 20, function() return lists(b[1]) == 1 end) ~= nil, "setup: listed")
	local gone = 0
	for _ = 1, 400 do
		w:advance(1)
		if lists(b[1]) ~= 1 then gone = gone + 1 end
	end
	eq(gone, 0, "listed for every one of 400 s")
	m.W.Eats.SetDelivering(false)
	ok(until_(w, 5, function() return lists(b[1]) == 0 end) ~= nil, "she stops: gone within 5 s")
	w:advance(200)
	m.W.Eats.SetDelivering(true)
	ok(until_(w, 5, function() return lists(b[1]) == 1 end) ~= nil, "she starts: back within 5 s, the window never closed")
	m.env.UnitIsAFK = function() return true end
	ok(until_(w, 5, function() return lists(b[1]) == 0 end) ~= nil, "Away: gone")
	T.clean(w)
end)

test("mage listed: a Mage once heard is remembered over a new login and asked", function()
	local w, m, b = scene()
	start(w, m)
	b[1].W.Eats.OpenOrder(nil)
	ok(until_(w, 60, function() return lists(b[1]) == 1 end) ~= nil, "setup: heard on the channel")
	local saved = w:logout(b[1])
	w:splitChannel(m, "x")
	w:advance(10)
	local c = T.rider(w, BUYER, { class = "WARRIOR", saved = saved })
	w.clients[#w.clients].W.db.helperNudgeOff = true
	w:advance(40)
	c.W.Eats.OpenOrder(nil)
	ok(until_(w, 20, function() return lists(c) == 1 end) ~= nil, "listed again, by whisper")
	T.clean(w)
end)

test("mage listed: on a healthy channel nothing is whispered and the console says nothing", function()
	local w, m, b = scene({ known = true })
	start(w, m)
	w:advance(20) -- (3.0.0: a Mage who spoke less than 15 s ago answers the asker alone)
	open(b)
	local said
	for _ = 1, 200 do
		w:advance(1)
		said = said or m.W.Eats.Unheard()
	end
	ok(bothList(b)(), "setup: listed over the channel")
	eq(#w:messages("E", nil, "WHISPER"), 0, "no Wuber Eats ask or beacon by whisper")
	eq(said, nil, "no line on the Mage's console")
	T.clean(w)
end)

test("mage listed: the asks are polite: one a five minutes to a silent Mage, the guild and the group; none with the setting off", function()
	local w, m, b = scene({ known = true, guild = true }) -- (she never starts delivering)
	b[1].W.Eats.OpenOrder(nil)
	w:advance(290)
	eq(#w:messages("E", BUYER, "WHISPER"), 1, "one whispered ask in 290 s")
	eq(#w:messages("E", BUYER, "GUILD"), 1, "one ask to the guild")
	eq(#w:messages("E", MAGE), 0, "a Mage who is not delivering answers nobody")
	b[2].W.db.groupShare = false
	b[2].W.Eats.OpenOrder(nil)
	w:advance(60)
	eq(#w:messages("E", BUYER2, "GUILD"), 0, "the guild and group setting off: no ask there")
	b[1].W.UI.Toggle(false)
	w:advance(5)
	local n = #w:messages("E", BUYER, "WHISPER")
	w:advance(400)
	eq(#w:messages("E", BUYER, "WHISPER"), n, "the window shut: nothing more")
	T.clean(w)
end)

-- (CODE-RULES: a wait survives a /reload, or every /reload sends the hidden asks once more)
test("mage listed: a /reload or a new login does not ask again before the wait is over", function()
	local w, m, b = scene({ known = true, guild = true }) -- (she never starts delivering)
	b[1].W.Eats.OpenOrder(nil)
	w:advance(30)
	eq(#w:messages("E", BUYER, "WHISPER"), 1, "setup: one whispered ask")
	eq(#w:messages("E", BUYER, "GUILD"), 1, "setup: one ask to the guild")
	local c = b[1]
	for i = 1, 3 do
		local saved = w:logout(c)
		c = T.rider(w, BUYER, { class = "WARRIOR", saved = saved, keepChannels = i < 3 })
		w:setGuild(BUYER, "Some Guild")
		c.W.db.helperNudgeOff = true
		w:advance(5)
		c.W.Eats.OpenOrder(nil)
		w:advance(40)
		eq(#w:messages("E", BUYER, "WHISPER"), 1, "whispered asks after window " .. i)
		eq(#w:messages("E", BUYER, "GUILD"), 1, "asks to the guild after window " .. i)
	end
	w:advance(260)
	eq(#w:messages("E", BUYER, "WHISPER"), 2, "control: five minutes after the first one she asks again")
	eq(#w:messages("E", BUYER, "GUILD"), 2, "control: and the guild")
	T.clean(w)
end)

test("mage listed: a saved time that is ahead of the clock, or broken, does not stop the asks", function()
	for _, bad in ipairs({ "ahead", "words", "no table" }) do
		local w, m, b = scene({ known = true, guild = true })
		local W = b[1].W
		local at = bad == "ahead" and b[1].env.GetServerTime() + 86400 or "soon"
		W.Char().eatsAsked = bad == "no table" and 5 or { at = at, GUILD = at, GROUP = at, mages = { [W.Key(MAGE)] = at } }
		W.Eats.OpenOrder(nil)
		w:advance(30)
		eq(#w:messages("E", BUYER, "WHISPER"), 1, bad .. ": the Mage is asked once")
		eq(#w:messages("E", BUYER, "GUILD"), 1, bad .. ": the guild is asked once")
		T.clean(w)
	end
end)

-- (the community's channel spans the worlds: a name heard there may be another world's, and a whisper would reach a stranger)
test("mage listed: a Mage heard only through the community's channel is listed, but not remembered and never whispered to", function()
	for _, comm in ipairs({ true, false }) do
		local w, m, b = scene()
		local W = b[1].W
		if comm then for _, c in ipairs({ m, b[1] }) do c.W.IsCommunityChannel = function() return true end end end -- (each client knows it)
		start(w, m)
		W.Eats.OpenOrder(nil)
		ok(until_(w, 70, function() return lists(b[1]) == 1 end) ~= nil, "listed")
		eq((W.db.eatsMages or {})[W.Key(MAGE)] ~= nil, not comm, comm and "not remembered" or "control: heard on Wuber's channel she is remembered")
		T.clean(w)
	end
end)

local function says(w, m, text, secs)
	local con = E.console(m)
	return until_(w, secs, function() return E.says(con, text) end)
end

test("mage listed: the Mage is told when nobody hears her: no free slot, kicked, an account that cannot send", function()
	if not T.HAVE_UI then return end
	do
		local w, m = scene({ channels = 20 })
		start(w, m)
		ok(says(w, m, FULL, 40) ~= nil, "no free slot: the console says so")
		m.W.Eats.SetDelivering(false)
		w:advance(2)
		ok(not E.says(E.console(m), FULL), "Delivering off: the line goes")
		T.clean(w)
	end
	do
		local w, m = scene()
		start(w, m)
		w:advance(30)
		eq(m.W.Eats.Unheard(), nil, "setup: heard")
		w:kickFromChannel(first(m), m, { stuck = 100 })
		ok(says(w, m, OFF, 90) ~= nil, "kicked (the game says nothing): the console says so")
		eq(m.W.Eats.Delivering(), true, "she is still Delivering")
		T.clean(w)
	end
	do
		local w, m = scene()
		start(w, m)
		m.W.net.cantSend = true
		ok(says(w, m, ACCOUNT, 30) ~= nil, "an account that cannot send: the console says so")
		T.clean(w)
	end
end)

test("mage listed: the line goes once her beacon comes back", function()
	local w, m = scene({ channels = 20 })
	start(w, m)
	ok(until_(w, 40, function() return m.W.Eats.Unheard() ~= nil end) ~= nil, "setup: no free slot, told")
	table.remove(m.player.channels) -- (she leaves a channel)
	ok(until_(w, 120, function() return m.W.OnNetwork() and m.W.Eats.Unheard() == nil end) ~= nil, "a slot free: heard again, the line is gone")
	T.clean(w)
end)

-- (3.0.0) The game keeps every name that refused her in its list until she logs out, so no further one is tried. (3.0.4) Up to 3.0.3 the console
-- told her to log out; now it says nothing, as with drivers and riders (Net.Slots, tests/v304/no_red_box_test.lua), and the bug report all of it.
local REFUSED = "The game won't let you into Wuber's channels. Log out to the character screen and back in."
local function refusedBy(names)
	local w = T.newWorld({ seed = 1, frameStep = 0.5 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	w.numberEarly, w.refusedStays, w.refusedAgain = true, true, false
	local m = E.mage(w, MAGE, { level = 60 })
	for i = 1, names do w:disableChannel(m.W.Mod("Net.Channels").Name(i), function(c) return c.player.name == MAGE end) end
	w:advance(40)
	m:setBag(5350, 40)
	m:setBag(5349, 20)
	start(w, m)
	return w, m
end

test("mage listed: a Mage whom every channel name refuses is not told to log out; the bug report has the facts", function()
	if not T.HAVE_UI then return end
	local w, m = refusedBy(12)
	eq(says(w, m, REFUSED, 240), nil, "the console does not send her away")
	eq(m.W.OnNetwork(), false, "the scene: in no name")
	ok(not E.says(E.console(m), OFF), "and says nothing else of it")
	local line, why = m.W.Eats.Unheard()
	eq(line, nil, "no line")
	eq(why, "refused", "the second value")
	w:advance(120) -- (drivers and riders are told nothing in the first 90 s after a login)
	eq((m.W.ChannelNote()), nil, "a driver and a rider read nothing either")
	eq((m.W.Eats.Unheard()), nil, "nor the Mage later on")
	local text = m.W.Mod("UI.BugText").text()
	ok(text:find("this Mage delivers for Wuber Eats, but as far as Wuber can tell no buyer hears it on the channel: the game did not let this player into", 1, true) ~= nil,
		"the bug report's verdict")
	ok(text:find("eats.riders-hear-me no-the-game-lets-me-into-no-channel", 1, true) ~= nil, "the bug report's log")
	m.W.Eats.SetDelivering(false)
	w:advance(2)
	ok(not E.says(E.console(m), REFUSED), "Delivering off: nothing")
	ok(not text:lower():find("log out", 1, true), "and the bug report sends her nowhere")
	T.clean(w)
end)

test("mage listed: a Mage whom some channel names refuse is on the next one, and never told to log out", function()
	if not T.HAVE_UI then return end
	local w, m = refusedBy(5)
	local told
	for _ = 1, 240 do
		w:advance(1)
		told = told or m.W.Eats.Unheard() == REFUSED
	end
	eq(m.W.OnNetwork(), true, "the scene: on a name that works")
	eq(told, false, "never told")
	eq(m.W.Eats.Unheard(), nil, "and heard")
	T.clean(w)
end)

-- the whole Wuber folder of a release (git archive of the tag), as tests/eats/listen_ask_283_test.lua; nil and why
local function releaseDir(tag)
	local repo = (T.dir .. "/.."):gsub("\\", "/")
	local p = io.popen('git -C "' .. repo .. '" rev-parse --verify --quiet "' .. tag .. '^{commit}" 2>&1')
	local rev = p and p:read("*a") or ""
	if p then p:close() end
	rev = rev:match("^(%x%x%x%x%x%x%x+)%s*$")
	if not rev then return nil, "no " .. tag .. " in this clone" end
	local tmp = os.getenv("WUBER_RELEASE_CACHE") or os.getenv("TMPDIR") or os.getenv("TEMP") or os.getenv("TMP") or "/tmp"
	tmp = tmp:gsub("\\", "/"):gsub("/+$", "")
	local dir = tmp .. "/wuber-full-" .. tag:gsub("[^%w%.%-]", "_") .. "-" .. rev:sub(1, 10)
	local function exists(f) local h = io.open(f, "rb") if h then h:close() return true end return false end
	if not exists(dir .. "/complete") then
		if package.config:sub(1, 1) == "\\" then os.execute('mkdir "' .. dir:gsub("/", "\\") .. '" 2>nul') else os.execute('mkdir -p "' .. dir .. '"') end
		os.execute('git -C "' .. repo .. '" archive ' .. rev .. ' Wuber | tar -x -C "' .. dir .. '"')
		if not exists(dir .. "/Wuber/Wuber.toc") then return nil, "could not extract " .. tag end
		local h = io.open(dir .. "/complete", "wb")
		if h then h:write(rev, "\n") h:close() end
	end
	return dir .. "/Wuber"
end

test("mage listed: a 2.9.0 Mage and guild mate drop the direct asks without an error, and are listed over the channel as before", function()
	local dir, why = releaseDir("v2.9.0")
	if not dir then
		print("SKIP mage listed (2.9.0): " .. tostring(why))
		return
	end
	local w, m, b = scene({ known = true, guild = true, oldMage = dir })
	eq(m.W.VERSION, "2.9.0", "the old Mage runs the released 2.9.0 code")
	b[1].W.Eats.OpenOrder(nil)
	ok(until_(w, 30, function() return #w:messages("E", BUYER, "GUILD") == 1 and #w:messages("E", BUYER, "WHISPER") == 1 end) ~= nil,
		"setup: asked by whisper and in the guild")
	start(w, m)
	ok(until_(w, 90, function() return lists(b[1]) == 1 end) ~= nil, "the old Mage is listed over the channel")
	eq(#w:messages("E", MAGE, "WHISPER"), 0, "she whispers no beacon")
	T.clean(w)
end)
