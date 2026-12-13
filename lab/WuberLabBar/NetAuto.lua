-- Wuber Lab Bar, "Network test": the two-account channel check by itself (developer only, never ship).
-- B (second account) presses "Auto check (B)" once. A (driver) presses "Auto check (A)", then "Next" each time it
-- lights up. A drives: it tells B what to do by addon whisper, B does it, records what it saw and answers.
-- Everything is saved in the SavedVariables table WuberLabNetLog (both accounts), read after /reload by a script.
--
-- Clicks: ChannelBan, ChannelUnban, ChannelKick, ChannelMute, ChannelUnmute, SetChannelPassword and
-- JoinChannelByName are not proven safe from a timer in this client, so each one runs only inside a real click
-- (A's "Next"; for JoinChannelByName, B's button once). JoinTemporaryChannel, LeaveChannelByName and addon messages
-- are what Wuber already does from timers.

local T = WuberLabNetTest
if not T then return end
local CH = T.CH
local TALK, ECHO, PW = "WCKA", "WCK", "wuber1"
local KEEP_RUNS = 8
local ANSWER_WAIT, PRESS_WAIT, FIND_WAIT, FIND_EVERY = 20, 180, 60, 3

local run, rec        -- this session's run (in WuberLabNetLog) and the step being recorded
local gen = 0         -- a new run makes the old run's timers do nothing
local side            -- "A" or "B" while a run is on
local partner         -- the other character, as the game named it in its message
local plan, at        -- A: the steps and where we are
local waiting         -- A: "click" or the step number B is to answer
local pending         -- B: what its button does on the next press
local asked           -- B: the step number it is working on
local closeBefore     -- B: the close-box switch as it was before the run
local frame

local function stamp() return type(date) == "function" and date("%H:%M:%S") or "?" end
local function clock() return type(GetTime) == "function" and GetTime() or 0 end
local function say(text) T.note("Auto: " .. text) end
local function later(sec, fn)
	local mine = gen
	C_Timer.After(sec, function() if mine == gen then fn() end end)
end
local function me() return type(UnitName) == "function" and UnitName("player") or "?" end
local function short(name) return (tostring(name):match("^[^-]+")) or tostring(name) end
local function inChannel() return T.idOf(CH) > 0 end

local function button(label, text, enabled)
	local b = T.buttons[label]
	if not b then return end
	b:SetText(text)
	if enabled == false then b:Disable() else b:Enable() end
end

local function send(prefix, text, how, target)
	if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return false, "no such call" end
	local ok, res = pcall(C_ChatInfo.SendAddonMessage, prefix, text, how, target)
	return ok, tostring(res)
end

local function newRun(role)
	gen = gen + 1
	side, partner, plan, at, waiting, pending, asked, rec = role, nil, nil, 0, nil, nil, nil, nil
	WuberLabNetLog = type(WuberLabNetLog) == "table" and WuberLabNetLog or {}
	local runs = WuberLabNetLog.runs or {}
	WuberLabNetLog.runs = runs
	run = {
		role = role, me = me(), realm = type(GetRealmName) == "function" and GetRealmName() or "?",
		started = type(date) == "function" and date("%Y-%m-%d %H:%M:%S") or "?", steps = {},
	}
	runs[#runs + 1] = run
	while #runs > KEEP_RUNS do table.remove(runs, 1) end
end

local function openStep(n, what, by)
	rec = { n = n, what = what, by = by, t = stamp(), idBefore = T.idOf(CH), closeBox = T.closeBoxOn(), events = {}, popups = {} }
	run.steps[#run.steps + 1] = rec
	return rec
end

local function popupGone(which)
	if not rec then return end
	for _, p in ipairs(rec.popups) do
		if p.which == which and not p.secs then p.secs = math.floor((clock() - p.at) * 100 + 0.5) / 100 end
	end
end

local function closeStep()
	local r = rec
	if not r then return end
	for _, p in ipairs(r.popups) do
		if not p.secs then
			p.secs, p.openAtEnd = math.floor((clock() - p.at) * 100 + 0.5) / 100, true
		end
		p.at = nil
	end
	r.id = T.idOf(CH)
	rec = nil
end

local hooked
local function hookPopups()
	if hooked or type(hooksecurefunc) ~= "function" or type(StaticPopup_Show) ~= "function" then return end
	hooked = true
	hooksecurefunc("StaticPopup_Show", function(which)
		if rec then rec.popups[#rec.popups + 1] = { which = tostring(which), t = stamp(), at = clock() } end
	end)
	if type(StaticPopup_Hide) == "function" then
		hooksecurefunc("StaticPopup_Hide", function(which) popupGone(which) end)
	end
end
local function watchPopups()
	if not rec or type(StaticPopup_Visible) ~= "function" then return end
	for _, p in ipairs(rec.popups) do
		if not p.secs and not StaticPopup_Visible(p.which) then popupGone(p.which) end
	end
end

-- B: what A is told (one addon message, so only the gist; B's own log has all of it)
local function gist(r)
	local out = { "id=" .. tostring(r.id) }
	if r.echo ~= nil then out[#out + 1] = "echo=" .. (r.echo and "yes" or "no") end
	for _, p in ipairs(r.popups) do
		out[#out + 1] = "popup=" .. p.which .. " " .. p.secs .. "s" .. (p.openAtEnd and " (still open)" or "")
	end
	if r.err then out[#out + 1] = "error=" .. r.err end
	for _, e in ipairs(r.events) do
		local ev, a = e:match("^%S+ (%S+) ?([^|]*)")
		if ev and ev ~= "CHAT_MSG_ADDON" then
			out[#out + 1] = ev:gsub("^CHAT_MSG_CHANNEL_", "") .. " " .. (a:gsub("%s+$", ""))
		end
	end
	return table.concat(out, "; ")
end

local function finish()
	run.done = true
	run.ended = stamp()
	local n = #run.steps
	if side == "B" then T.setCloseBox(closeBefore) end
	side, waiting, pending, asked = nil, nil, nil, nil
	button("Auto check (A)", "Auto check (A)")
	button("Auto check (B)", "Auto check (B)")
	button("Next", "Next", false)
	print("|cffcd7df5CK|r Auto check done: " .. n .. " steps, saved; type /reload then tell Claude")
end

-- B ------------------------------------------------------------------------------------------------------------

local function answer()
	local r, n = rec, asked
	if not r then return end
	closeStep()
	-- the box is left as the player would leave it after "Cancel", so the next step starts clean
	if type(StaticPopup_Hide) == "function" then pcall(StaticPopup_Hide, "CHAT_CHANNEL_PASSWORD") end
	asked = nil
	send(TALK, ("R|" .. n .. "|" .. gist(r)):sub(1, 250), "WHISPER", partner)
end

local function try(fname, ...)
	local f = rawget(_G, fname)
	if type(f) ~= "function" then
		rec.err = "this game has no " .. fname
		return
	end
	local ok, err = pcall(f, ...)
	if not ok then rec.err = tostring(err) end
end

local WHAT_B = {
	join = "B joins", wrong = "B joins with a wrong password", other = "B joins the other way (JoinChannelByName)",
	send = "B sends a line to the channel", state = "B looks at its state", leave = "B leaves", ["end"] = "B leaves (end)",
}

local function doAsB(n, verb, close)
	if rec then closeStep() end
	T.setCloseBox(close)
	asked = n
	local r = openStep(n, WHAT_B[verb] or verb, "B")
	if verb == "join" then
		try("JoinTemporaryChannel", CH)
		later(5, answer)
	elseif verb == "wrong" then
		try("JoinTemporaryChannel", CH, "x")
		later(5, answer)
	elseif verb == "other" then
		-- needs a real click: B's button does it on the next press
		pending = function()
			pending = nil
			button("Auto check (B)", "Auto check (B)", false)
			r.clicked = stamp()
			try("JoinChannelByName", CH)
			later(5, function() button("Auto check (B)", "Auto check (B)"); answer() end)
		end
		button("Auto check (B)", "PRESS: join other way")
		say("B: press the button that now reads PRESS: join other way (once)")
	elseif verb == "send" then
		r.echo, r.sent = false, "check " .. n .. " " .. stamp()
		local ok, res = send(ECHO, r.sent, "CHANNEL", T.idOf(CH))
		r.sendResult = ok and res or ("failed: " .. res)
		later(3, answer)
	elseif verb == "state" then
		later(2, answer)
	elseif verb == "leave" then
		if inChannel() then try("LeaveChannelByName", CH) end
		later(2, answer)
	elseif verb == "end" then
		if inChannel() then try("LeaveChannelByName", CH) end
		later(2, function() answer(); finish() end)
	else
		answer()
	end
end

local function startB()
	newRun("B")
	closeBefore = T.closeBoxOn()
	if not inChannel() and type(JoinTemporaryChannel) == "function" then pcall(JoinTemporaryChannel, CH) end
	button("Auto check (B)", "Auto check (B): ready")
	button("Next", "Next", false)
	say("B is ready. Keep this open; A does the rest.")
end

-- A ------------------------------------------------------------------------------------------------------------

local function owner(fname, needsName, pw)
	return function()
		local f = rawget(_G, fname)
		if type(f) ~= "function" then return false, "this game has no " .. fname end
		local arg = pw
		if needsName then arg = rec.target end
		local ok, err = pcall(f, CH, arg)
		return ok, not ok and tostring(err) or nil
	end
end

-- who, verb or button words, the call; close = B closes the password box itself during the step
local PLAN = {
	{ b = "leave" },
	{ a = "Set password", run = owner("SetChannelPassword", false, PW) },
	{ b = "join" }, { b = "leave" },
	{ b = "wrong" }, { b = "leave" },
	{ b = "other" }, { b = "leave" },
	{ b = "join", close = true }, { b = "leave" },
	{ a = "Clear password", run = owner("SetChannelPassword", false, "") },
	{ b = "join" }, { b = "send" },
	{ a = "Mute", run = owner("ChannelMute", true) }, { b = "send" },
	{ a = "Unmute", run = owner("ChannelUnmute", true) },
	{ a = "Set password (B inside)", run = owner("SetChannelPassword", false, PW) }, { b = "send" },
	{ a = "Clear password", run = owner("SetChannelPassword", false, "") },
	{ a = "Kick", run = owner("ChannelKick", true) }, { b = "state" }, { b = "join" },
	{ a = "Kick again", run = owner("ChannelKick", true) }, { b = "join" },
	{ a = "Ban", run = owner("ChannelBan", true) }, { b = "state" }, { b = "join" },
	{ a = "Unban", run = owner("ChannelUnban", true) },
	{ b = "end" },
}
local CLICKS = 0
for _, s in ipairs(PLAN) do if s.a then CLICKS = CLICKS + 1 end end

local function endA()
	openStep(#plan + 1, "A leaves", "A")
	if inChannel() then pcall(LeaveChannelByName, CH) end
	later(2, function()
		closeStep()
		finish()
	end)
end

local function nextStep()
	at = at + 1
	local s = plan[at]
	if not s then return endA() end
	if s.a then
		waiting = "click"
		local done = 0
		for i = 1, at do if plan[i].a then done = done + 1 end end
		button("Next", "Next: " .. s.a .. " (" .. done .. "/" .. CLICKS .. ")")
		say("A: press Next (" .. s.a .. ")")
		return
	end
	local n = at
	waiting = n
	button("Next", "wait...", false)
	openStep(n, WHAT_B[s.b], "B")
	local ok, res = send(TALK, "C|" .. n .. "|" .. s.b .. "|" .. (s.close and "1" or "0"), "WHISPER", partner)
	rec.closeBox = s.close and true or false
	if not ok then rec.err = res end
	if s.b == "other" then say("B has to press its button now (join other way)") end
	later(s.b == "other" and PRESS_WAIT or ANSWER_WAIT, function()
		if waiting ~= n then return end
		rec.b = "no answer from B"
		say("step " .. n .. ": no answer from B")
		closeStep()
		nextStep()
	end)
end

local function clickNext()
	if side ~= "A" or waiting ~= "click" then
		say("Next has nothing to do now")
		return
	end
	local s, n = plan[at], at
	waiting = nil
	button("Next", "wait...", false)
	openStep(n, "A: " .. s.a, "A")
	rec.target = short(partner)
	local ok, err = s.run() -- inside the click
	rec.ok, rec.err = ok, err
	say(s.a .. (ok and ": done" or (": " .. tostring(err))))
	later(3, function()
		closeStep()
		nextStep()
	end)
end

local function startA()
	newRun("A")
	plan = PLAN
	if not inChannel() and type(JoinTemporaryChannel) == "function" then pcall(JoinTemporaryChannel, CH) end
	button("Auto check (A)", "Auto check (A): running")
	button("Next", "wait...", false)
	say("looking for B (B must have pressed Auto check (B))")
	local tries = 0
	local function find()
		if partner then return end
		if tries * FIND_EVERY >= FIND_WAIT then
			say("B did not answer. On B press Auto check (B), then press Auto check (A) again.")
			side = nil
			button("Auto check (A)", "Auto check (A)")
			button("Next", "Next", false)
			return
		end
		tries = tries + 1
		if inChannel() then send(TALK, "HI", "CHANNEL", T.idOf(CH)) end
		later(FIND_EVERY, find)
	end
	later(2, find)
end

-- both ---------------------------------------------------------------------------------------------------------

local function onTalk(text, sender)
	if short(sender) == short(me()) then return end
	local verb, rest = tostring(text):match("^(%u+)|?(.*)$")
	if side == "B" then
		if verb == "HI" then
			partner = sender
			run.partner = sender
			send(TALK, "HERE", "WHISPER", sender)
		elseif verb == "C" and sender == partner then
			local n, what, close = rest:match("^(%d+)|(%a+)|(%d)")
			if n then doAsB(tonumber(n), what, close == "1") end
		end
	elseif side == "A" then
		if verb == "HERE" and not partner then
			partner = sender
			run.partner = sender
			say("found B: " .. short(sender))
			nextStep()
		elseif verb == "R" and sender == partner then
			local n, what = rest:match("^(%d+)|(.*)$")
			if tonumber(n) == waiting and rec then
				rec.b = what
				say("step " .. n .. " B: " .. what)
				closeStep()
				nextStep()
			end
		end
	end
end

-- channel events are kept only when they name the test channel
local function ours(...)
	for i = 1, select("#", ...) do
		local v = select(i, ...)
		if type(v) == "string" and v:lower():find(CH:lower(), 1, true) then return true end
	end
	return false
end

local function onEvent(_, event, ...)
	if not side then return end
	if event == "CHAT_MSG_ADDON" then
		local prefix, text, _, sender = ...
		if prefix == TALK then return onTalk(text, sender) end
		if prefix ~= ECHO or not rec then return end
		-- the line is unique to this step and only B sends it, so hearing it at all is the echo
		if rec.sent and text == rec.sent then rec.echo = true end
	elseif event ~= "ADDON_ACTION_BLOCKED" and event ~= "ADDON_ACTION_FORBIDDEN" and not ours(...) then
		return
	end
	local parts = {}
	for i = 1, math.min(select("#", ...), 9) do parts[i] = tostring((select(i, ...))) end
	local line = stamp() .. " " .. event .. " " .. table.concat(parts, " | ")
	if rec then
		rec.events[#rec.events + 1] = line
	else
		run.loose = run.loose or {}
		if #run.loose < 100 then run.loose[#run.loose + 1] = line end
	end
end

local function listen()
	T.listen()
	hookPopups()
	if frame then return end
	frame = CreateFrame("Frame")
	frame:SetScript("OnEvent", onEvent)
	frame:SetScript("OnUpdate", watchPopups)
	for _, e in ipairs({ "CHAT_MSG_CHANNEL_NOTICE", "CHAT_MSG_CHANNEL_NOTICE_USER", "CHAT_MSG_CHANNEL_JOIN",
		"CHAT_MSG_CHANNEL_LEAVE", "CHANNEL_PASSWORD_REQUEST", "CHAT_MSG_ADDON", "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
		pcall(frame.RegisterEvent, frame, e)
	end
	if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
		pcall(C_ChatInfo.RegisterAddonMessagePrefix, TALK)
		pcall(C_ChatInfo.RegisterAddonMessagePrefix, ECHO)
	end
end

T.actions["Auto check (A)"] = function() listen(); startA() end
T.actions["Auto check (B)"] = function()
	listen()
	if pending then return pending() end
	startB()
end
T.actions["Next"] = function() clickNext() end
