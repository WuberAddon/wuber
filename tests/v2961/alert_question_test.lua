-- 2.9.9, the question about a saved alert pair ("Alert character: Ana Smith. This is my alert window"): only Yes and No answer it.
-- Escape is no answer, nothing else of Wuber on screen holds it back, a new sender's question never stands in its way, and
-- further alerts are heard while it waits.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "298 alert question"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local WUB, POPUP = "Wuber Rocks", "WUBER_ALERT_WINDOW"

local function key(n) return (n:lower():gsub("[%s%-]+", " ")) end
local function asks(c) return c.env.StaticPopup_FindVisible(POPUP) ~= nil end
local function question(c) return asks(c) and c.env.StaticPopupDialogs[POPUP].text or "" end
local function banner(c) local f = c.env.WuberBell return f and f:IsShown() and f.lastText or nil end
local function hello(c, from) c:fire("CHAT_MSG_ADDON", "WUBERT", "BH~1~Taxi~" .. key(from) .. "~Swap Here~2.9.6", "WHISPER", from) end
local function alert(c, from, text) c:fire("CHAT_MSG_ADDON", "WUBERT", "BE~1~Swap Here~" .. text, "WHISPER", from) end
local function yes(c)
	c.env.StaticPopup_Hide(POPUP)
	c.env.StaticPopupDialogs[POPUP].OnAccept()
end
-- the game's Escape: it closes a popup that allows it, and tells the popup it was cancelled
local function escape(c)
	local d = c.env.StaticPopupDialogs[POPUP]
	if not d.hideOnEscape then return end
	c.env.StaticPopup_Hide(POPUP)
	d.OnCancel(nil, nil, "clicked")
end

-- the alert character's window, paired by 2.9.6 with Ana's
local function paired()
	local w = T.newWorld()
	local c = T.rider(w, WUB, { spot = "Orgrimmar", class = "MAGE",
		saved = { Wuber = { drive = { bell = { name = "", team = { key(T.ANA) }, lead = "Ana Smith", service = "Taxi", count = 0 } } } } })
	c.answersAlert = false
	T.settle(w)
	return w, c
end

test("298 alert question: Escape does not end a saved pair, with the alert window switch on or off", function()
	for _, switch in ipairs({ false, true }) do
		local w, c = paired()
		c.W.Drive.SetAlertWindow(switch)
		alert(c, T.ANA, "Ana Smith: one")
		w:advance(2)
		ok(asks(c), "asked")
		escape(c)
		alert(c, T.ANA, "Ana Smith: two")
		w:advance(2)
		ok(asks(c), "still asked after Escape")
		yes(c)
		eq(banner(c), "Ana Smith: two", "and Yes shows the alert")
		T.clean(w)
	end
end)

test("298 alert question: a card of Wuber's or the map left open does not hold it back", function()
	for _, name in ipairs({ "WuberTipCard", "WuberRealmAskCard", "WorldMapFrame" }) do
		local w, c = paired()
		local f = c.env[name] or c.env.CreateFrame("Frame", name, c.env.UIParent)
		f:Show()
		alert(c, T.ANA, "Ana Smith: one")
		w:advance(2)
		ok(asks(c), name .. ": asked")
		T.clean(w)
	end
end)

test("298 alert question: the saved pair goes before a new sender", function()
	local w, c = paired()
	hello(c, T.CAL)
	w:advance(2)
	ok(question(c):find(T.CAL, 1, true), "setup: asked about the new sender")
	alert(c, T.ANA, "Ana Smith: one")
	w:advance(2)
	ok(question(c):find(T.ANA, 1, true), "now about the saved pair: " .. question(c))
	hello(c, T.CAL)
	w:advance(2)
	ok(question(c):find(T.ANA, 1, true), "and it stays")
	yes(c)
	eq(banner(c), "Ana Smith: one", "the alert shows")
	eq(table.concat(c.W.db.drive.bell.team, ","), key(T.ANA), "only the saved pair is known")
	T.clean(w)
end)

test("298 alert question: alerts of the saved pair are heard while it waits, a new sender's are not", function()
	local w, c = paired()
	local n, sound = 0, c.W.Sound
	c.W.Sound = function(which, ...) if which == "alert" then n = n + 1 end return sound(which, ...) end
	for i = 1, 3 do
		alert(c, T.ANA, "Ana Smith: " .. i)
		w:advance(12)
	end
	eq(n, 3, "each one is heard")
	for i = 1, 5 do alert(c, T.ANA, "Ana Smith: more " .. i) w:advance(1) end
	ok(n <= 4, "at most once in ten seconds (" .. n .. ")")
	c.W.Drive.BellForget()
	n = 0
	hello(c, T.CAL)
	for i = 1, 3 do alert(c, T.CAL, "words " .. i) w:advance(12) end
	ok(asks(c), "setup: asked about the new sender")
	eq(n, 0, "no sound for somebody nobody here knows")
	T.clean(w)
end)

test("298 alert question: with hidden names the line after Yes says no character's name", function()
	-- (an alert before any hello, and a hello of a crew without a service name: both say the character's name for the service)
	for _, way in ipairs({ "alert", "hello" }) do
		for _, hidden in ipairs({ false, true }) do
			local w, c = paired()
			c.W.db.streamHide = hidden
			if way == "alert" then alert(c, T.ANA, "Ana Smith: one")
			else c:fire("CHAT_MSG_ADDON", "WUBERT", "BH~1~" .. T.ANA .. "~" .. key(T.ANA) .. "~Swap Here~2.9.6", "WHISPER", T.ANA) end
			w:advance(2)
			yes(c)
			ok(c:said("this window flashes for "), way .. ": the line is in the chat")
			eq(c:said("this window flashes for " .. T.ANA .. " %(" .. T.ANA .. "%)") and true or false, not hidden, way .. ": the name in it, names hidden " .. tostring(hidden))
			eq(c:said("this window flashes for Driver 1 %(Driver 1%)") and true or false, hidden, way .. ": the alias in it, names hidden " .. tostring(hidden))
			T.clean(w)
		end
	end
end)
