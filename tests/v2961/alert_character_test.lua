-- 2.9.8, the alert character: a window shows alerts only for the driver the player calls theirs. A hello says who sent it, not
-- whose they are, so a new sender is asked about once (the game's own Yes / No, the sender's name and none of their words); a
-- team saved by 2.9.6 is asked about once too. Whispers of riders ring at a limit, and players who are no riders yet never use
-- up a rider's ring.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "297 alert"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local WUB = "Wuber Rocks" -- the alert character

local function key(n) return (n:lower():gsub("[%s%-]+", " ")) end
local function bell(c) return c.W.db.drive.bell end
local function asks(c) return c.env.StaticPopup_FindVisible("WUBER_ALERT_WINDOW") ~= nil end
local function question(c)
	local dlg = c.env.StaticPopupDialogs["WUBER_ALERT_WINDOW"]
	return asks(c) and dlg and dlg.text or ""
end
-- the player presses Yes (true), No (false) or something else of the game puts the question away ("override")
local function press(c, how)
	ok(asks(c), "the question is on screen")
	local dlg = c.env.StaticPopupDialogs["WUBER_ALERT_WINDOW"]
	c.env.StaticPopup_Hide("WUBER_ALERT_WINDOW")
	if how == true then dlg.OnAccept() elseif how == false then dlg.OnCancel(nil, nil, "clicked") else dlg.OnCancel(nil, nil, how) end
end
local function banner(c)
	local f = c.env.WuberBell
	return f and f:IsShown() and f.lastText or nil
end
local function hello(c, from, names, service) c:fire("CHAT_MSG_ADDON", "WUBERT", "BH~1~" .. (service or "Taxi") .. "~" .. (names or key(from)) .. "~Swap Here~2.9.6", "WHISPER", from) end
local function alert(c, from, text) c:fire("CHAT_MSG_ADDON", "WUBERT", "BE~1~Swap Here~" .. text, "WHISPER", from) end

-- the alert character's window alone; bell: what the saved file holds
local function window(saved, opts)
	local w = T.newWorld()
	local c = T.rider(w, WUB, { spot = "Orgrimmar", class = "MAGE", locale = opts and opts.locale, languageOn = opts and opts.locale and true or nil,
		saved = saved and { Wuber = { drive = { bell = saved } } } or nil })
	c.answersAlert = false -- (these tests press Yes and No themselves)
	T.settle(w)
	return w, c
end

test("297 alert: a hello and an alert from a player nobody here knows draw no banner and ring nothing", function()
	local w, c = window()
	hello(c, T.CAL, nil, "Words of their own")
	alert(c, T.CAL, "more words of their own")
	w:advance(3)
	eq(banner(c), nil, "no banner")
	eq(bell(c).count, 0, "nothing counted")
	eq(#bell(c).team, 0, "nobody learned")
	ok(question(c):find(T.CAL, 1, true), "the player is asked, with the name the game gives: " .. question(c))
	ok(not question(c):find("their own", 1, true) and not question(c):find("Swap Here", 1, true), "none of the sender's words: " .. question(c))
	press(c, false)
	for i = 1, 3 do
		hello(c, T.CAL)
		alert(c, T.CAL, "again " .. i)
		w:advance(5)
	end
	eq(asks(c), false, "No is the answer for good")
	eq(banner(c), nil, "still no banner")
	T.clean(w)
end)

test("297 alert: the first pairing is the driver's own setting and one Yes; the alert that came with it shows", function()
	local w = T.newWorld()
	local ana = T.driver(w, T.ANA, { spot = "Undercity", class = "WARLOCK" })
	local c = T.rider(w, WUB, { spot = "Orgrimmar", class = "MAGE" })
	c.answersAlert = false
	T.settle(w)
	ana.W.Drive.BellSet(WUB)
	w:advance(1)
	ok(ana.W.Drive.BellTest(), "Test sent")
	w:advance(3)
	ok(question(c):find(T.ANA, 1, true), "asked about the driver: " .. question(c))
	press(c, true)
	eq(table.concat(bell(c).team, ","), key(T.ANA), "the driver is known")
	eq(banner(c), "Test from Ana Smith - the alert works", "the test alert shows with the Yes")
	eq(bell(c).count, 1, "counted")
	-- from then on without a question, over a /reload too
	c = w:reload(c)
	c.answersAlert = false
	T.settle(w)
	w:advance(6)
	ana.W.Drive.Ring("Ana Smith: something new", true)
	w:advance(3)
	eq(banner(c), "Ana Smith: something new", "rings after a reload")
	eq(asks(c), false, "asked once only")
	T.clean(w)
end)

test("297 alert: a team saved by 2.9.6 rings nothing until the player says Yes, and an honest pair is one click", function()
	for _, switch in ipairs({ false, true }) do
		local w, c = window({ name = "", team = { key(T.CAL) }, lead = "Cal Brown", service = "Words", count = 0 })
		c.W.Drive.SetAlertWindow(switch)
		alert(c, T.CAL, "words of their own")
		w:advance(3)
		eq(banner(c), nil, "no banner from a saved team by itself")
		eq(bell(c).count, 0, "nothing counted")
		ok(question(c):find(T.CAL, 1, true) and not question(c):find("words", 1, true), "asked: " .. question(c))
		press(c, false)
		alert(c, T.CAL, "words once more")
		w:advance(6)
		eq(banner(c), nil, "after a No nothing shows")
		c = w:reload(c)
		c.answersAlert = false
		T.settle(w)
		alert(c, T.CAL, "words after a reload")
		w:advance(3)
		eq(banner(c), nil, "nor after a reload")
		T.clean(w)

		w, c = window({ name = "", team = { key(T.ANA), key(T.BEA) }, lead = "Ana Smith", service = "Taxi", count = 0 })
		c.W.Drive.SetAlertWindow(switch)
		alert(c, T.ANA, "Ana Smith: whisper from Dan Miller: summon pls")
		w:advance(2)
		press(c, true)
		eq(banner(c), "Ana Smith: whisper from Dan Miller: summon pls", "the alert that asked is not lost")
		hello(c, T.ANA, key(T.ANA) .. "," .. key(T.BEA))
		w:advance(6)
		alert(c, T.BEA, "Bea Jones: click")
		w:advance(1)
		eq(banner(c), "Bea Jones: click", "the crew window the driver names rings too")
		eq(asks(c), false, "without a second question")
		T.clean(w)
	end
end)

test("297 alert: naming a window I know is no pass", function()
	local w, c = window()
	hello(c, T.ANA)
	w:advance(2)
	press(c, true)
	hello(c, T.CAL, key(T.CAL) .. "," .. key(T.ANA))
	alert(c, T.CAL, "words of their own")
	w:advance(2)
	eq(banner(c), nil, "no banner")
	eq(table.concat(bell(c).team, ","), key(T.ANA), "not learned")
	press(c, false)
	-- a window that is only named does not bring others along, and never pushes the player's own driver out
	hello(c, T.ANA, key(T.ANA) .. "," .. key(T.BEA))
	eq(#bell(c).team, 2, "the driver names Bea")
	for i = 1, 3 do hello(c, T.BEA, key(T.BEA) .. (",x%d a,x%d b,x%d c,x%d d"):gsub("%%d", tostring(i))) end
	eq(#bell(c).team, 2, "Bea names nobody")
	for i = 1, 3 do hello(c, T.ANA, key(T.ANA) .. (",y%d a,y%d b,y%d c,y%d d"):gsub("%%d", tostring(i))) end
	w:advance(1)
	ok(#bell(c).team <= 8, "8 at most")
	local has = {}
	for _, k in ipairs(bell(c).team) do has[k] = true end
	ok(has[key(T.ANA)] and has["y3 d"], "the driver and the crew of now are known")
	T.clean(w)
end)

test("297 alert: windows the player marked before need no question", function()
	local w, c = window({ name = "", team = { key(T.ANA) }, lead = "", service = "Taxi", count = 0 })
	c.W.Drive.SetBookOwn(key(T.ANA), true)
	alert(c, T.ANA, "Ana Smith: click")
	eq(banner(c), "Ana Smith: click", "my own window, saved by 2.9.6: rings at once")
	eq(asks(c), false, "no question")
	c.W.Drive.BellForget()
	c.W.Drive.SetAlertWindow(true)
	hello(c, T.CAL)
	eq(asks(c), false, "the switch asks about nobody new")
	eq(#bell(c).team, 0, "and takes nobody new")
	hello(c, T.ANA)
	eq(table.concat(bell(c).team, ","), key(T.ANA), "it takes my own window")
	T.clean(w)
end)

test("297 alert: few questions, one at a time, none about a player I hid; Forget starts afresh", function()
	local w, c = window()
	c.W.db.hidden[key(T.BEA)] = true
	hello(c, T.BEA)
	eq(asks(c), false, "a player I hid is never asked about")
	hello(c, "Sam One")
	ok(question(c):find("Sam One", 1, true), "the first")
	hello(c, "Sam Two")
	ok(question(c):find("Sam One", 1, true), "still the first")
	press(c, false)
	for _, n in ipairs({ "Sam Two", "Sam Three" }) do
		hello(c, n)
		press(c, false)
	end
	hello(c, "Sam Four")
	eq(asks(c), false, "no fourth question")
	hello(c, T.ANA)
	eq(asks(c), false, "nobody else either")
	c.W.Drive.BellForget()
	hello(c, T.ANA)
	press(c, true)
	eq(table.concat(bell(c).team, ","), key(T.ANA), "after Forget the driver pairs")
	T.clean(w)
end)

test("297 alert: a question the game put away is no No", function()
	local w, c = window()
	hello(c, T.ANA)
	press(c, "override")
	eq(#bell(c).team, 0, "not known yet")
	hello(c, T.ANA)
	press(c, true)
	eq(#bell(c).team, 1, "asked again, and known")
	c.W.Drive.BellForget()
	hello(c, T.ANA)
	c.env.StaticPopup_Hide("WUBER_ALERT_WINDOW") -- (gone without any answer)
	hello(c, T.ANA)
	press(c, true)
	eq(#bell(c).team, 1, "asked again, and known")
	c.W.Drive.BellForget()
	hello(c, T.ANA)
	c.W.Drive.BellForget()
	eq(asks(c), false, "Forget takes the question away")
	-- no popup of the game free: asked at the next message
	local show = c.env.StaticPopup_Show
	c.env.StaticPopup_Show = function() return nil end
	for _ = 1, 5 do hello(c, T.ANA) end
	c.env.StaticPopup_Show = show
	hello(c, T.ANA)
	press(c, true)
	eq(#bell(c).team, 1, "and known")
	T.clean(w)
end)

test("297 alert: the question waits for a fight to end, and speaks the player's language", function()
	local w, c = window(nil, { locale = "deDE" })
	w:enterCombat(c)
	hello(c, T.ANA)
	w:advance(5)
	eq(asks(c), false, "not in a fight")
	w:leaveCombat(c)
	w:advance(3)
	local dlg = c.env.StaticPopupDialogs["WUBER_ALERT_WINDOW"]
	ok(asks(c), "after it")
	ok(question(c):find("Das ist mein Alarmfenster", 1, true) and dlg.button1 == "Ja" and dlg.button2 == "Nein", question(c))
	T.clean(w)
end)

---------------------------------------------------------------------------
-- the crew's side: which whispers ring
---------------------------------------------------------------------------

-- Ana drives in Undercity with an alert character; heard = the alerts she sent
local function driving()
	local w = T.newWorld()
	local a = T.driver(w, T.ANA, { spot = "Undercity", class = "WARLOCK" })
	T.rider(w, WUB, { spot = "Orgrimmar", class = "MAGE" })
	w:addBot("Eve Stone", { spot = "Orgrimmar", class = "PRIEST" })
	T.settle(w)
	T.goOnline(a)
	a.W.Drive.BellSet(WUB)
	w:advance(3)
	local heard = {}
	a.W.Drive.Whisper = function(_, kind, _, text)
		if kind == "BE" and tostring(text):find("whisper from", 1, true) then heard[#heard + 1] = text end
		return true
	end
	local function says(from, text)
		a:fire("CHAT_MSG_WHISPER", text, from, "", "", "", "", 0, 0, "", 0, 1, "Player-1-" .. key(from):gsub(" ", ""))
		w:advance(1.5)
	end
	return w, a, heard, says
end

test("297 alert: a whisper about a summon rings with its words; other words of a player who is no rider do not", function()
	local w, a, heard, says = driving()
	says("Dan Miller", "how much to Undercity?")
	eq(heard[1], "Ana Smith: whisper from Dan Miller: how much to Undercity?", "a price question rings as before")
	eq(a.W.Drive.Find("Dan Miller").state, "lead", "setup: no rider yet")
	w:advance(12)
	says("Dan Miller", "anything at all they like to say")
	eq(heard[2], "Ana Smith: whisper from Dan Miller", "that they whispered, not what")
	says("Eve Stone", "summon pls")
	eq(heard[3], "Ana Smith: whisper from Eve Stone: summon pls", "a rider's words")
	w:advance(12)
	says("Eve Stone", "im at the bank")
	eq(heard[4], "Ana Smith: whisper from Eve Stone: im at the bank", "whatever a rider says")
	T.clean(w)
end)

test("297 alert: many whispers ring few times, and never use up a rider's ring", function()
	local w, a, heard, says = driving()
	for i = 1, 6 do says("Dan Miller", "how much is it, " .. i) end
	eq(#heard, 1, "the same player again within ten seconds: one ring")
	for i = 1, 8 do says("Lead " .. string.char(64 + i), "how much to Undercity?") end
	ok(#heard <= 5, "players who are no riders yet: a few a minute (" .. #heard .. ")")
	local n = #heard
	says("Eve Stone", "summon pls")
	eq(#heard, n + 1, "a rider still rings")
	T.clean(w)
end)
