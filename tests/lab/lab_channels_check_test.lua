-- Lab bar "Channels check" (lab/WuberLabBar/ChanCheck.lua): one read-only look at the joined channels. It tells in plain lines
-- whether General, Trade and Services (or Local Defense) hold the lowest numbers, Wuber's own channel is joined after them,
-- Wuber is off WuberNet and no test channel is joined. It asks the game only for its channel list: no join, leave, swap,
-- probe, name lookup or send, and nothing in chat (Streaming settings on or off).
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle = T.newWorld, T.settle

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
local BAR_DIR = H.root .. "/lab/WuberLabBar"
if not H.exists(LAB_DIR .. "/WuberLab.toc") or not H.exists(BAR_DIR .. "/ChanCheck.lua") then
	test("lab channels check: WuberLab or ChanCheck.lua not found (skipped)", function() end)
	return
end
H.ADDONS.WuberLab = LAB_DIR
H.ADDONS.WuberLabBar = BAR_DIR

local function loadFile(c, name)
	local chunk = assert(loadfile(BAR_DIR .. "/" .. name))
	setfenv(chunk, c.env)
	chunk("WuberLabBar", {})
end

local function client(withBar)
	H.KNOWN_EVENTS.SCREENSHOT_FAILED = true
	local w = newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK", level = 60, money = 100000, faction = "Horde",
		addons = { "Wuber", "WuberLab" }, allowMissing = not T.HAVE_UI, screenW = 1920, screenH = 1080 })
	settle(w)
	loadFile(c, "ChanCheck.lua")
	if withBar then
		c.env.Screenshot = function() end -- (the bar hooks Screenshot: the fake's hooksecurefunc has to know it)
		local origHook = c.env.hooksecurefunc
		c.env.hooksecurefunc = function(a, b, fn)
			if a == "Screenshot" and type(b) == "function" then return end
			return origHook(a, b, fn)
		end
		loadFile(c, "StepsData.lua")
		loadFile(c, "Bar.lua")
		c:fire("PLAYER_LOGIN")
		settle(w)
	end
	return w, c
end

-- the fake game's own channel list, exactly as GetChannelList reads it
local function setChannels(c, spec)
	local list = {}
	for _, s in ipairs(spec) do list[#list + 1] = { index = s[1], name = s[2] } end
	c.player.channels = list
end

-- run the check and count everything it could do to the game besides reading the list
local WATCHED = { "JoinTemporaryChannel", "JoinChannelByName", "JoinPermanentChannel", "LeaveChannelByName", "SendChatMessage",
	"GetChannelName", "GetChannelRosterInfo", "GetNumChannelMembers", "DisplayChannelOwner", "ListChannelByName",
	"ChatFrame_RemoveChannel", "ChatFrame_AddChannel", "SetChannelOwner", "SetChannelPassword", "EnumerateServerChannels" }
local function press(c)
	local calls, chat = {}, 0
	for _, n in ipairs(WATCHED) do
		local orig = c.env[n]
		if orig then c.env[n] = function(...) calls[#calls + 1] = n; return orig(...) end end
	end
	local origPrint = c.env.print
	c.env.print = function(...) chat = chat + 1; if origPrint then return origPrint(...) end end
	local frame = c.env.DEFAULT_CHAT_FRAME
	local origAdd = frame and frame.AddMessage
	if frame then frame.AddMessage = function(...) chat = chat + 1; if origAdd then return origAdd(...) end end end
	local res = c.env.WuberLabChanCheck.run()
	return res, calls, chat
end

local function lineWith(res, part)
	for _, l in ipairs(res.lines) do if l.text:find(part, 1, true) then return l end end
end
local function all(res)
	local out = {}
	for _, l in ipairs(res.lines) do out[#out + 1] = (l.ok and "OK " or "CHECK ") .. l.text end
	return table.concat(out, " | ")
end

local GOOD = { { 1, "General - Orgrimmar" }, { 2, "Trade - City" }, { 3, "LocalDefense - Durotar" }, { 4, "WuberRideH" } }

test("lab channels check: everything in order gives four green lines, and only reads", function()
	local w, c = client()
	setChannels(c, GOOD)
	eq(select(2, c.env.GetChannelList()), "General - Orgrimmar", "the fake's list is the one set")
	local res, calls, chat = press(c)
	ok(res.ok, "all green: " .. all(res))
	eq(#res.lines, 4, "one line per finding: " .. all(res))
	ok(lineWith(res, "General 1, Trade 2, Local Defense 3 hold the lowest numbers"), all(res))
	ok(lineWith(res, "WuberRideH 4"), all(res))
	ok(lineWith(res, "not on WuberNet"), all(res))
	ok(lineWith(res, "No test channel"), all(res))
	eq(#calls, 0, "no join, leave, lookup or send: " .. table.concat(calls, ","))
	eq(chat, 0, "nothing printed to chat")
	local names = { c.env.GetChannelList() }
	eq(#names, 12, "the channel list is untouched")
	eq(#(c.errors or {}), 0, "no errors")
end)

test("lab channels check: Streaming settings on, still reads only and prints to the Lab box, not to chat", function()
	local w, c = client(true)
	local W = c.env.WuberLab.W()
	W.db.streamHide = true
	W.db.streamMark = true
	setChannels(c, GOOD)
	local res, calls, chat = press(c)
	ok(res.ok, all(res))
	eq(chat, 0, "nothing in chat with Streaming on")
	eq(#calls, 0, "no calls: " .. table.concat(calls, ","))
	local box = c.env.WuberLabChanCheckBox
	ok(box and box:IsShown(), "the Lab box is shown")
	ok(box.text:GetText():find("hold the lowest numbers", 1, true), "the box says it")
	c.env.WuberLabChanCheck.run()
	ok(not box:IsShown(), "pressing again closes the box")
end)

test("lab channels check: Wuber's channel before the game's own is a warning with the one thing to do", function()
	local w, c = client()
	setChannels(c, { { 1, "General - Orgrimmar" }, { 2, "WuberRideH" }, { 3, "Trade - City" }, { 4, "LocalDefense - Durotar" } })
	local res = press(c)
	ok(not res.ok, "not green")
	local l = lineWith(res, "Wuber's channel WuberRideH is number 2")
	ok(l and not l.ok, "names the channel and its number: " .. all(res))
	ok(l.text:find("tell Claude", 1, true), "says what to do")
end)

test("lab channels check: a channel of the player's own before General and Trade is named", function()
	local w, c = client()
	setChannels(c, { { 1, "Guildchat" }, { 2, "General - Orgrimmar" }, { 3, "Trade - City" }, { 4, "WuberRideH" } })
	local res = press(c)
	local l = lineWith(res, "Your channel Guildchat is number 1")
	ok(l and not l.ok, all(res))
end)

test("lab channels check: no channel of Wuber's own joined is a warning", function()
	local w, c = client()
	setChannels(c, { { 1, "General - Orgrimmar" }, { 2, "Trade - City" } })
	local res = press(c)
	local l = lineWith(res, "no channel of its own")
	ok(l and not l.ok, all(res))
	ok(l.text:find("press this again", 1, true), "says what to do")
	ok(lineWith(res, "Services and Local Defense are not joined"), "an absent Services is only a note: " .. all(res))
	ok(lineWith(res, "hold the lowest numbers").ok, "and not a warning")
end)

test("lab channels check: WuberNet joined is a warning", function()
	local w, c = client()
	setChannels(c, { { 1, "General - Orgrimmar" }, { 2, "Trade - City" }, { 3, "LocalDefense - Durotar" }, { 4, "WuberRideH" }, { 5, "WuberNet" } })
	local res = press(c)
	local l = lineWith(res, "Wuber is on WuberNet (number 5)")
	ok(l and not l.ok, all(res))
	ok(lineWith(res, "WuberRideH 4").ok, "WuberNet is not counted as Wuber's own channel: " .. all(res))
	setChannels(c, { { 1, "General - Orgrimmar" }, { 2, "Trade - City" }, { 3, "LocalDefense - Durotar" }, { 4, "WuberNet" } })
	c.env.WuberLabChanCheckBox:Hide()
	local res2 = press(c)
	ok(lineWith(res2, "no channel of its own"), "WuberNet alone is no own channel: " .. all(res2))
end)

test("lab channels check: every kind of test channel is named", function()
	local w, c = client()
	setChannels(c, { { 1, "General - Orgrimmar" }, { 2, "Trade - City" }, { 3, "LocalDefense - Durotar" }, { 4, "WuberRideH" },
		{ 5, "WuberSlotA" }, { 6, "WuberProbe8" }, { 7, "wuberlabnet" }, { 8, "zzSlot1" } })
	local res = press(c)
	local l = lineWith(res, "A test channel is still joined")
	ok(l and not l.ok, all(res))
	for _, n in ipairs({ "WuberSlotA (5)", "WuberProbe8 (6)", "wuberlabnet (7)", "zzSlot1 (8)" }) do
		ok(l.text:find(n, 1, true), n .. " named: " .. l.text)
	end
	ok(lineWith(res, "WuberRideH 4").ok, "test channels are not Wuber's own: " .. all(res))
end)

test("lab channels check: the game's channels by their names in another language count", function()
	local w, c = client()
	setChannels(c, { { 1, "Allgemein - Orgrimmar" }, { 2, "Handel - Stadt" }, { 3, "LokaleVerteidigung - Durotar" }, { 4, "WuberRideH" } })
	local res = press(c)
	ok(res.ok, "a German client reads green: " .. all(res))
end)

test("lab channels check: the bar has the button, and a press shows the box", function()
	local w, c = client(true)
	local found
	for _, ch in ipairs({ c.env.WuberLabBarFrame:GetChildren() }) do
		if ch.GetText and ch:GetText() == "Channels check" then found = ch end
	end
	ok(found, "a Channels check button on the bar")
	setChannels(c, GOOD)
	found:GetScript("OnClick")(found, "LeftButton")
	ok(c.env.WuberLabChanCheckBox and c.env.WuberLabChanCheckBox:IsShown(), "the box is up")
	eq(#(c.errors or {}), 0, "no errors")
end)

test("lab channels check: ChanCheck.lua holds no call that joins, leaves, probes or sends", function()
	local f = assert(io.open(BAR_DIR .. "/ChanCheck.lua", "r"))
	local src = f:read("*a"); f:close()
	local code = src:gsub("%-%-[^\n]*", "")
	for _, n in ipairs(WATCHED) do
		ok(not code:find(n, 1, true), n .. " must not appear in the check's code")
	end
	ok(code:find("GetChannelList", 1, true), "it reads the list")
end)
