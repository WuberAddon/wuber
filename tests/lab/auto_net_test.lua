-- tests/lab/auto_net_test.lua: the Auto check's network rows (lab/WuberLab/AutoNet.lua) in the fake game.
-- On the current Wuber every step passes (NET-1 joined, NET-2 a lost join repaired, NET-3 counters, NET-4 bounce back-off,
-- NET-5 priorities under a burst), what one player cannot do is "skipped: alone" (NET-6), the only messages that leave are
-- the burst's whispers to the player's own name, and WuberDB, the stubbed names and the channel are as before.
-- On a Wuber copy with one 2.6.5 fix undone (the client's opts.rewrite changes the source it loads) the step says look.
-- Skipped with one passing note when the Lab isn't there. Wuber Lab is never shipped.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle, clean = T.newWorld, T.settle, T.clean

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
if not H.exists(LAB_DIR .. "/AutoNet.lua") then
	test("lab auto net: AutoNet.lua not found (skipped)", function() end)
	return
end
H.ADDONS.WuberLab = LAB_DIR

local ME = "Anita Lift"
local MADE_UP = "wuberlab nobodyzq"

local function serialize(v, out)
	local ty = type(v)
	if ty == "string" then out[#out + 1] = string.format("%q", v)
	elseif ty == "number" or ty == "boolean" or ty == "nil" then out[#out + 1] = tostring(v)
	elseif ty == "table" then
		local keys = {}
		for k in pairs(v) do keys[#keys + 1] = k end
		table.sort(keys, function(a, b)
			if type(a) == type(b) and (type(a) == "number" or type(a) == "string") then return a < b end
			return type(a) < type(b)
		end)
		out[#out + 1] = "{"
		for _, k in ipairs(keys) do
			out[#out + 1] = "["
			serialize(k, out)
			out[#out + 1] = "]="
			serialize(v[k], out)
			out[#out + 1] = ","
		end
		out[#out + 1] = "}"
	else
		out[#out + 1] = "<" .. ty .. ">"
	end
end
local function dbText(c)
	local out = {}
	serialize(c.env.WuberDB, out)
	return table.concat(out)
end

-- a Wuber with one fix undone: the exact text must be in the file (a changed file fails the test loudly, not silently)
local function undo(file, find, repl)
	local hit = false
	local function rewrite(addon, f, text)
		if addon ~= "Wuber" or not f:gsub("\\", "/"):find(file, 1, true) then return text end
		text = text:gsub("\r\n", "\n") -- a CRLF checkout must still find the text
		local s, e = text:find(find, 1, true)
		if not s then error("the broken copy's text is not in " .. file .. ": " .. find) end
		hit = true
		return text:sub(1, s - 1) .. repl .. text:sub(e + 1)
	end
	return rewrite, function() return hit end
end

local function client(w, rewrite)
	local c = w:addClient(ME, { spot = "Undercity", class = "WARLOCK", money = 100000, addons = { "Wuber", "WuberLab" },
		allowMissing = not T.HAVE_UI, screenW = 1920, screenH = 1080, rewrite = rewrite })
	settle(w)
	c.env.IsInGuild = function() return true end
	c.env.Screenshot = function() c.env.C_Timer.After(0.2, function() c:fire("SCREENSHOT_SUCCEEDED") end) end
	return c
end

-- an Auto check over the named screens: the saved result, the client, the world, and what was there before
local function autoRun(words, rewrite)
	local w = newWorld()
	w:addClient("Mia Runner", { spot = "Undercity", class = "WARLOCK" })
	local c = client(w, rewrite)
	local L, W = c.ns.WuberLab, c.W
	W.UI.Toggle(true)
	w:advance(2)
	local was = { db = dbText(c), addon = #w.addonLog, whisper = #(w.whispers or {}), chat = #(w.chatPosts or {}), invite = #(w.invites or {}),
		check = W.CheckChannel, flush = W.FlushQueue, sendTo = W.SendTo, rejoins = W.net.chanRejoins or 0 }
	local started, why = L.AutoStart({ words = words })
	ok(started, "the Auto check started: " .. tostring(why))
	for _ = 1, 2400 do
		if not L.AutoRunning() then break end
		w:advance(0.25)
	end
	ok(not L.AutoRunning(), "the Auto check reached its end")
	was.endAt = w.time
	return L.lastAuto or {}, c, w, was
end

local function rows(last, step)
	local out = {}
	for _, r in ipairs(last.results or {}) do
		if r.steps and (","  .. r.steps .. ","):find("," .. step .. ",", 1, true) then out[#out + 1] = r.status .. " " .. r.kind .. ": " .. tostring(r.detail) end
	end
	return table.concat(out, " | ")
end
local function problems(last)
	local out = {}
	for _, r in ipairs(last.results or {}) do
		local d = tostring(r.detail or "")
		if d:find("^error") or d:find("the check itself broke", 1, true) then out[#out + 1] = r.id .. " " .. r.kind .. ": " .. d:sub(1, 200) end
	end
	return table.concat(out, " | ")
end

---------------------------------------------------------------------------

test("lab auto net: on the current Wuber every network step passes, only whispers to the player's own name leave, everything is put back", function()
	local last, c, w, was = autoRun({ "a_net" })
	local W = c.W
	eq(last.reason, nil, "the Auto check ended by itself")
	eq(problems(last), "", "no check broke")
	if os.getenv("LABNET_SHOW") then
		for _, r in ipairs(last.results or {}) do print(r.id, r.status, r.kind, r.steps, r.detail) end
	end
	for _, step in ipairs({ "NET-1", "NET-2", "NET-3", "NET-4", "NET-5" }) do
		eq((last.steps or {})[step], "pass", step .. " passes: " .. rows(last, step))
	end
	-- what one player cannot do: a skip that says so
	eq((last.steps or {})["NET-6"], "skip", "NET-6 is a skip: " .. rows(last, "NET-6"))
	local alone = 0
	for _, r in ipairs(last.results or {}) do
		if r.steps == "NET-6" then
			alone = alone + 1
			eq(r.status, "skip", "a two-account check is a skip")
			ok(tostring(r.detail):find("^skipped: alone"), "it says skipped: alone: " .. tostring(r.detail))
		end
	end
	eq(alone, 3, "three checks need a second account")
	-- the repair was the real one, once, and timed
	ok(rows(last, "NET-2"):find("left the channel and was back in it", 1, true), "the drill's line: " .. rows(last, "NET-2"))
	eq((W.net.chanRejoins or 0) - was.rejoins, 1, "one repair")
	eq(W.net.joinFails or 0, 0, "no failed join")
	ok(W.OnNetwork(), "in the channel at the end")
	-- the bounce steps, and nothing of the made-up name stays
	ok(rows(last, "NET-4"):find("bounce 3: she is left alone for 3600 s", 1, true), "the third bounce's hour: " .. rows(last, "NET-4"))
	ok(rows(last, "NET-4"):find("a Q, K, D, X for her was not queued", 1, true), "the four kinds held back: " .. rows(last, "NET-4"))
	local fb = W.fallback
	eq(fb.bounced[MADE_UP], nil, "no bounce row left")
	eq(fb.offlineUntil[MADE_UP], nil, "no offline flag left")
	eq(fb.whispered[MADE_UP], nil, "no whisper mark left")
	-- the burst: its order, and what left the client
	ok(rows(last, "NET-5"):find("left S1 Q1 K1 K2 K3 K4 F1 F2 F3", 1, true), "the order: " .. rows(last, "NET-5"))
	local mine, other = 0, {}
	for i = was.addon + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == ME and (e.at or 0) < was.endAt - 0.25 then
			if e.chatType == "WHISPER" and e.target == ME and tostring(e.text):find("^LAB~net~") and e.result == 0 then
				mine = mine + 1
			else
				other[#other + 1] = tostring(e.chatType) .. " to " .. tostring(e.target) .. ": " .. tostring(e.text):sub(1, 40) .. " = " .. tostring(e.result)
			end
		end
	end
	eq(mine, 9, "the burst's nine whispers to the player's own name")
	eq(#other, 0, "nothing else left the client during the check: " .. table.concat(other, " | "))
	for _, k in ipairs({ "whispers", "chatPosts", "invites" }) do
		local n = 0
		for _, e in ipairs(w[k] or {}) do if e.from == ME then n = n + 1 end end
		eq(n, 0, k .. " by the player")
	end
	eq(dbText(c), was.db, "WuberDB after the Auto check")
	ok(W.CheckChannel == was.check and W.FlushQueue == was.flush and W.SendTo == was.sendTo, "W.CheckChannel, W.FlushQueue and W.SendTo are Wuber's own again")
	eq(#w.errors, 0, "Lua errors: " .. table.concat(w.errors, "; "))
	clean(w)
end)

-- one fix undone: the step says look and names what is wrong
local function lookTest(name, words, file, find, repl, step, says)
	test("lab auto net: " .. name, function()
		local rewrite, hit = undo(file, find, repl)
		local last, c, w = autoRun(words, rewrite)
		ok(hit(), "the broken copy was made")
		eq(problems(last), "", "no check broke")
		eq((last.steps or {})[step], "look", step .. " says look: " .. rows(last, step))
		ok(rows(last, step):find(says, 1, true), "it says what is wrong (" .. says .. "): " .. rows(last, step))
		clean(w)
	end)
end

lookTest("refused channel sends that start no repair: NET-2 says look", { "a_net_channel" },
	"Net/Base.lua", 'if not rejoin("lost", 0) then return end', "if true then return end", "NET-2", "started no repair")

lookTest("a bounced name whispered again: NET-4 says look", { "a_net_bounce" },
	"Net/Transport.lua", "local off = HELD_BACK[kind] and BaseMod.away(key, now())", "local off = false", "NET-4", "was queued all the same")

lookTest("names for a peer in line with the questions: NET-5 says look", { "a_net_burst" },
	"Net/Transport.lua", 'return prio + ((chan == "WHISPER" and kind == "K") and 0.5 or 0)', "return prio", "NET-5", "left after a message that should wait for it")

lookTest("flight prices at a ride message's priority: NET-5 says look", { "a_net_burst" },
	"Net/Transport.lua", 'if kind == "F" then return 4 end', 'if kind == "F" then return 1 end', "NET-5", "was taken")

lookTest("a give-up not counted by kind: NET-3 says look", { "a_net_burst", "a_net_counters" },
	"Net/Transport.lua", "by[kind] = (by[kind] or 0) + 1", "by[kind] = (by[kind] or 0) + 0", "NET-3", "they do not add up")

test("lab auto net: stopped in the middle of the repair, Wuber's own channel check is back and joins the channel again", function()
	local w = newWorld()
	local c = client(w)
	local L, W = c.ns.WuberLab, c.W
	W.UI.Toggle(true)
	w:advance(2)
	local check = W.CheckChannel
	ok(W.OnNetwork(), "control: in the channel")
	local started, why = L.AutoStart({ words = { "a_net_channel" } })
	ok(started, "the Auto check started: " .. tostring(why))
	local left = false
	for _ = 1, 40 do
		w:advance(0.25)
		if not W.OnNetwork() then left = true break end
	end
	ok(left, "the drill left the channel")
	L.AutoStop("test")
	ok(not L.AutoRunning(), "the Auto check stopped")
	ok(W.CheckChannel == check, "W.CheckChannel is Wuber's own again")
	w:advance(30)
	ok(W.OnNetwork(), "Wuber joined the channel again by itself")
	eq(W.net.joinFails or 0, 0, "no failed join")
	eq(#w.errors, 0, "Lua errors: " .. table.concat(w.errors, "; "))
	clean(w)
end)

test("lab auto net: the network watch counts Wuber's own bounces, and those of a name that had bounced in the 5 minutes before", function()
	local w = newWorld()
	local c = client(w)
	local L, W = c.ns.WuberLab, c.W
	eq(L.NetWatchFacts().wired, false, "control: the watch is off until Game facts starts it")
	L.GameFacts.StartPassive(true)
	local send = c.env.C_ChatInfo.SendAddonMessage
	local function bounce(prefix, who)
		send(prefix, "Q~1", "WHISPER", who) -- (nobody of that name plays: the fake game answers with its "No player named" line)
		w:advance(1)
	end
	bounce(W.PREFIX, "Nobody One")
	bounce(W.PREFIX, "Nobody Two")
	bounce("OTHER", "Nobody Three")
	w:advance(60)
	bounce(W.PREFIX, "Nobody One") -- the same name again, a minute later
	w:advance(400)
	bounce(W.PREFIX, "Nobody Two") -- and one after more than 5 minutes: not a repeat
	local f = L.NetWatchFacts()
	eq(f.wired, true, "the watch runs")
	eq(f.wuber, 4, "four bounces after Wuber's own whispers (another addon's is not counted)")
	eq(f.again, 1, "one of them a name that had bounced in the 5 minutes before")
	clean(w)
end)

test("lab auto net: the burst is never the first thing this login sends: with nothing sent yet the row is skipped and says why", function()
	local w = newWorld()
	local c = client(w)
	local L, W = c.ns.WuberLab, c.W
	W.UI.Toggle(true)
	w:advance(2)
	W.net.sent = 0
	local before = #w.addonLog
	local started, why = L.AutoStart({ words = { "a_net_burst" } })
	ok(started, "the Auto check started: " .. tostring(why))
	for _ = 1, 400 do
		if not L.AutoRunning() then break end
		w:advance(0.25)
	end
	ok(not L.AutoRunning(), "the Auto check reached its end")
	local last = L.lastAuto or {}
	eq((last.steps or {})["NET-5"], "skip", "NET-5 is a skip: " .. rows(last, "NET-5"))
	ok(rows(last, "NET-5"):find("has not sent a message of its own", 1, true), "it says why: " .. rows(last, "NET-5"))
	local mine = 0
	for i = before + 1, #w.addonLog do
		if w.addonLog[i].from == ME and tostring(w.addonLog[i].text):find("^LAB~net~") then mine = mine + 1 end
	end
	eq(mine, 0, "no burst whisper left")
	clean(w)
end)

test("lab auto net: the repair drill run twice in a row never reads look: the second is a pass, or a skip that names Wuber's wait", function()
	local w = newWorld()
	local c = client(w)
	local L, W = c.ns.WuberLab, c.W
	W.UI.Toggle(true)
	w:advance(2)
	local seen = {}
	for i = 1, 2 do
		local started, why = L.AutoStart({ words = { "a_net_channel" } })
		ok(started, "run " .. i .. " started: " .. tostring(why))
		for _ = 1, 400 do
			if not L.AutoRunning() then break end
			w:advance(0.25)
		end
		ok(not L.AutoRunning(), "run " .. i .. " reached its end")
		local last = L.lastAuto or {}
		seen[i] = (last.steps or {})["NET-2"]
		ok(seen[i] == "pass" or seen[i] == "skip", "run " .. i .. ": NET-2 is a pass or a skip, got " .. tostring(seen[i]) .. ": " .. rows(last, "NET-2"))
		if seen[i] == "skip" then
			ok(rows(last, "NET-2"):find("wait before the next repair still runs", 1, true), "the skip names the wait: " .. rows(last, "NET-2"))
		end
	end
	eq(seen[1], "pass", "the first drill repaired the channel")
	w:advance(20)
	ok(W.OnNetwork(), "in the channel at the end")
	eq(#w.errors, 0, "Lua errors: " .. table.concat(w.errors, "; "))
	clean(w)
end)

-- messages of Wuber's own waiting in the outbox when the run starts (held there by the tour), all to another player
local function hold(c, kind, n)
	local tr = c.W.Mod("Net.Transport")
	for i = 1, n do tr.enqueue("WHISPER", "Mia Runner", kind, "TEST~held~" .. kind .. i) end
end
-- what this client sent after w.addonLog[from]: the burst's own, the held ones, and whether a held one left after the burst began
local function sentSince(w, from)
	local mine, held, late = 0, 0, false
	for i = from + 1, #w.addonLog do
		local e = w.addonLog[i]
		local text = tostring(e.text)
		if e.from == ME and text:find("^LAB~net~") then mine = mine + 1
		elseif e.from == ME and text:find("^TEST~held~") then
			held = held + 1
			if mine > 0 then late = true end
		end
	end
	return mine, held, late
end
local function toEnd(w, L)
	for _ = 1, 400 do
		if not L.AutoRunning() then break end
		w:advance(0.25)
	end
	ok(not L.AutoRunning(), "the Auto check reached its end")
end
local function burstWorld()
	local w = newWorld()
	w:addClient("Mia Runner", { spot = "Undercity", class = "WARLOCK" })
	local c = client(w)
	c.W.UI.Toggle(true)
	w:advance(10)
	return w, c, c.ns.WuberLab, c.W
end

test("lab auto net: messages already waiting, a flight price among them, leave first and the burst then starts on an empty outbox", function()
	local w, c, L, W = burstWorld()
	local before = #w.addonLog
	hold(c, "S", 5)
	hold(c, "F", 1)
	ok(W.QueueLength() >= 2, "control: messages wait, the flight price among them: " .. W.QueueLength())
	local started, why = L.AutoStart({ words = { "a_net_burst" } })
	ok(started, "the Auto check started: " .. tostring(why))
	toEnd(w, L)
	local last = L.lastAuto or {}
	eq(problems(last), "", "no check broke")
	eq((last.steps or {})["NET-5"], "pass", "NET-5 passes: " .. rows(last, "NET-5"))
	local mine, held, late = sentSince(w, before)
	eq(mine, 9, "the burst's nine")
	eq(held, 6, "the waiting ones left")
	eq(late, false, "none of them during the burst")
	clean(w)
end)

test("lab auto net: an outbox that does not empty in time: the burst row is skipped as busy and offers nothing", function()
	local w, c, L = burstWorld()
	local before = #w.addonLog
	local sent0, dropped0 = L.netOwn.sent, L.netOwn.dropped
	hold(c, "S", 30)
	local started, why = L.AutoStart({ words = { "a_net_burst" } })
	ok(started, "the Auto check started: " .. tostring(why))
	toEnd(w, L)
	local last = L.lastAuto or {}
	eq((last.steps or {})["NET-5"], "skip", "NET-5 is a skip: " .. rows(last, "NET-5"))
	ok(rows(last, "NET-5"):find("outbox busy", 1, true), "it says why: " .. rows(last, "NET-5"))
	eq((sentSince(w, before)), 0, "no burst whisper left")
	eq(L.netOwn.sent, sent0, "nothing counted as the Lab's own sends")
	eq(L.netOwn.dropped, dropped0, "nothing counted as the Lab's own give-ups")
	clean(w)
end)

test("lab auto net: stopped in the middle of the burst: the burst is over and the Lab's own counts match what left", function()
	local w, _, L, W = burstWorld()
	local before = #w.addonLog
	local sent0, dropped0 = L.netOwn.sent, L.netOwn.dropped
	local started, why = L.AutoStart({ words = { "a_net_burst" } })
	ok(started, "the Auto check started: " .. tostring(why))
	for _ = 1, 100 do
		if L.AUTO_NET.burstLive() and sentSince(w, before) > 0 then break end
		w:advance(0.1)
	end
	ok(L.AUTO_NET.burstLive(), "the burst is under way")
	local mine = sentSince(w, before)
	ok(mine > 0 and mine < 9, "some of the burst has left, not all: " .. mine)
	L.AutoStop("test")
	ok(not L.AutoRunning(), "the Auto check stopped")
	eq(L.AUTO_NET.burstLive(), false, "no burst left running")
	eq(L.netOwn.sent - sent0, (sentSince(w, before)), "the Lab's sends at the stop")
	eq(L.netOwn.dropped - dropped0, 2, "the two refused flight prices")
	w:advance(30)
	eq(W.QueueLength(), 0, "the rest left by Wuber's own flush")
	eq((sentSince(w, before)), 9, "all nine left")
	eq(L.netOwn.sent - sent0, 9, "and all nine are counted as the Lab's own")
	eq(L.netOwn.dropped - dropped0, 2, "give-ups unchanged")
	eq(#w.errors, 0, "Lua errors: " .. table.concat(w.errors, "; "))
	clean(w)
end)
