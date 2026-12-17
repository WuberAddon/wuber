-- Wuber Lab Bar, "Network test": the two-account channel check by itself (developer only, never ship).
-- B (second account) presses "Auto check (B)" once. A (driver) presses "Auto check (A)", then "Next" each time it
-- lights up. A drives: it tells B what to do by addon whisper, B does it, records what it saw and answers.
-- Everything is saved in the SavedVariables table WuberLabNetLog (both accounts), read after /reload by a script.
--
-- Clicks: ChannelBan, ChannelUnban, ChannelKick, ChannelMute, ChannelUnmute, SetChannelPassword and
-- JoinChannelByName are not proven safe from a timer in this client, so each one runs only inside a real click
-- (A's "Next"; for JoinChannelByName, B's button once). JoinTemporaryChannel, LeaveChannelByName and addon messages
-- are what Wuber already does from timers.
--
-- "Auto check 2" (same pattern, three Next presses) measures what the first run could not: what B's own client sees
-- after a kick and after a ban (GetChannelName and a sent line every 3 s for 15 s, then leave and join), and whether
-- an unban lets B back. It keeps every system, error and channel event in run.log for the whole run.
--
-- "Auto check 3" (ban) has no kick before the ban, so B is surely inside when banned: B joins until a sent line comes
-- back (leave and join every 10 s, up to 90 s); Ban; B watches for 20 s; B leaves and joins while banned (3 tries,
-- 5 s apart); Unban; B gets back in; Kick; B leaves and joins every 10 s until a line comes back or 120 s pass (the
-- time it took is how long a kicked client is stuck).

local T = WuberLabNetTest
if not T then return end
local CH = T.CH
local TALK, ECHO, PW = "WCKA", "WCK", "wuber1"
local KEEP_RUNS = 20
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
local two             -- this run is "Auto check 2" or 3 (timeline kept, B leaves even when the client says "not in")
local num             -- 1, 2 or 3
local t0              -- when the run started (GetTime)
local lastEcho        -- A: did B's last sent line come back
local LOG_KEEP, WATCH_EVERY, WATCH_FOR, WATCH_FOR_3 = 2000, 3, 15, 20
-- B's "leave and join until a line comes back": seconds between tries, most tries
local CYCLE = { insist = { every = 10, tries = 10 }, banned = { every = 5, tries = 3 }, stuck = { every = 10, tries = 13 } }
local CHECK_AT = 5    -- seconds into a try when its echo is judged
local function watchFor() return num == 3 and WATCH_FOR_3 or WATCH_FOR end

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
local function offset() return math.floor((clock() - (t0 or 0)) * 10 + 0.5) / 10 end

-- the whole-run timeline of Auto check 2
local function logLine(text)
	if not (two and run and run.log) or #run.log >= LOG_KEEP then return end
	run.log[#run.log + 1] = stamp() .. " +" .. offset() .. " step " .. (rec and rec.n or "-") .. " " .. text
end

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

local function newRun(role, which)
	gen = gen + 1
	num = which or 1
	two, t0, lastEcho = num > 1, clock(), nil
	side, partner, plan, at, waiting, pending, asked, rec = role, nil, nil, 0, nil, nil, nil, nil
	WuberLabNetLog = type(WuberLabNetLog) == "table" and WuberLabNetLog or {}
	local runs = WuberLabNetLog.runs or {}
	WuberLabNetLog.runs = runs
	run = {
		role = role, me = me(), realm = type(GetRealmName) == "function" and GetRealmName() or "?",
		started = type(date) == "function" and date("%Y-%m-%d %H:%M:%S") or "?", steps = {},
	}
	if two then run.check, run.log, run.registered = num, {}, {} end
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
		if side then logLine("POPUP " .. tostring(which)) end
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
	if two and r.sendResult then out[#out + 1] = "result=" .. r.sendResult end
	if r.tries then
		out[#out + 1] = "tries=" .. r.tries .. (r.worked and (" echo at +" .. r.worked .. "s") or " no try echoed")
	elseif r.samples then
		local w = {}
		for _, s in ipairs(r.samples) do w[#w + 1] = s.id .. "/" .. s.result .. "/" .. (s.echo and "y" or "n") end
		out[#out + 1] = "id/result/echo " .. table.concat(w, " ")
	end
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
	button("Auto check 2 (A)", "Auto check 2 (A)")
	button("Auto check 2 (B)", "Auto check 2 (B)")
	button("Auto check 3 (A)", "Auto check 3 (A)")
	button("Auto check 3 (B)", "Auto check 3 (B)")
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

-- (17 Dec 2026) every channel call goes through the Lab's guard (lab/WuberLab/ChanGuard.lua): never on a streaming
-- character, on the live game only with /lab chantests on, never a name of the game's or the player's
-- (looked up at each use: a test loads the bar without the Lab; no guard = every channel call refused)
local NO_GUARD = { allowed = function() return false end, mayTouch = function() return false end,
	join = function() return false end, leave = function() return false end }
local G = setmetatable({}, { __index = function(_, k) return (rawget(_G, "WuberLabChanGuard") or NO_GUARD)[k] end })
local function gjoin(name) return G ~= nil and G.join(name) end
local function gleave(name) return G ~= nil and G.leave(name) end

local function try(fname, ...)
	local name = ...
	if not (G and G.allowed(fname)) or (type(name) == "string" and not G.mayTouch(name)) then
		rec.err = "not done: channel tests are off, or not a test channel"
		return
	end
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
	watch = "B watches: state and a sent line every 3 s",
	insist = "B leaves and joins until a sent line comes back (10 s apart, up to 90 s)",
	banned = "B leaves and joins while banned (3 tries, 5 s apart)",
	stuck = "B after the kick: leaves and joins until a sent line comes back (10 s apart, up to 120 s)",
	send = "B sends a line to the channel", state = "B looks at its state", leave = "B leaves", ["end"] = "B leaves (end)",
}

-- one line about channel "name" now, with a sent line whose echo onEvent marks
local function sample(r, n, what)
	local s = { t = stamp(), at = offset(), id = T.idOf(CH), sent = what .. " " .. n .. "." .. (#r.samples + 1) .. " " .. stamp(), echo = false }
	if type(GetChannelName) == "function" then
		local res = { pcall(GetChannelName, CH) }
		for i = 2, 5 do res[i] = tostring(res[i]) end
		s.name = table.concat(res, " / ", 2, 5)
	end
	r.samples[#r.samples + 1] = s
	local ok, res = send(ECHO, s.sent, "CHANNEL", s.id)
	s.result = ok and res or ("failed: " .. res)
	return s
end

-- leave, join 1 s later, send 2 s after that, judge at CHECK_AT; again until a line echoes or the tries are used
local function cycle(r, n, verb)
	local c, began, k = CYCLE[verb], clock(), 0
	r.samples = {}
	local function since() return math.floor((clock() - began) * 10 + 0.5) / 10 end
	local function attempt()
		if rec ~= r then return end
		k = k + 1
		r.tries = k
		local after = since()
		logLine("TRY " .. k .. " (" .. verb .. ") leave, then join")
		try("LeaveChannelByName", CH)
		later(1, function() if rec == r then try("JoinTemporaryChannel", CH) end end)
		later(3, function()
			if rec ~= r then return end
			local s = sample(r, n, verb)
			s.try, s.after = k, after
		end)
		later(CHECK_AT, function()
			if rec ~= r then return end
			local s = r.samples[#r.samples]
			local good = s and s.echo
			local line = "try " .. k .. " at +" .. after .. "s: id=" .. T.idOf(CH) .. " result=" .. tostring(s and s.result) .. " echo=" .. (good and "yes" or "no")
			logLine(line)
			say("B " .. line)
			if good then
				r.worked, r.echo = after, true
				answer()
			elseif k >= c.tries then
				r.echo = false
				answer()
			else
				later(c.every - CHECK_AT, attempt)
			end
		end)
	end
	attempt()
end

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
	elseif verb == "watch" then
		r.samples = {}
		local dur = watchFor()
		sample(r, n, "watch")
		for sec = WATCH_EVERY, dur, WATCH_EVERY do later(sec, function() sample(r, n, "watch") end) end
		later(dur + 3, answer)
	elseif CYCLE[verb] then
		cycle(r, n, verb)
	elseif verb == "leave" then
		-- Auto check 2 calls it even when the client says "not in": after a kick that answer may be wrong
		if two or inChannel() then try("LeaveChannelByName", CH) end
		later(2, answer)
	elseif verb == "end" then
		if inChannel() then try("LeaveChannelByName", CH) end
		later(2, function() answer(); finish() end)
	else
		answer()
	end
end

local function startB(which)
	if not (G and G.allowed("Auto check")) then return say("not started: channel tests are off (lab/WuberLab/ChanGuard.lua)") end
	local second = which and which > 1
	newRun("B", which)
	closeBefore = T.closeBoxOn()
	if second then
		-- a fresh join: the client may still believe it is in from before
		gleave(CH)
		later(1, function() gjoin(CH) end)
	elseif not inChannel() then
		gjoin(CH)
	end
	local label = second and ("Auto check " .. which .. " (B)") or "Auto check (B)"
	button(label, label .. ": ready")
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
-- Auto check 2. make = A leaves and joins again (empty channel, so A owns it); retry = only when B's last line
-- did not come back, so that the ban is measured with B really inside
local PLAN2 = {
	{ b = "leave" }, { make = true }, { b = "join" }, { b = "send" },
	{ a = "Kick", run = owner("ChannelKick", true) }, { b = "watch" },
	{ b = "leave" }, { b = "join" }, { b = "send" },
	{ b = "leave", retry = true }, { make = true, retry = true }, { b = "join", retry = true }, { b = "send", retry = true },
	{ a = "Ban", run = owner("ChannelBan", true) }, { b = "watch" },
	{ b = "leave" }, { b = "join" }, { b = "send" },
	{ a = "Unban", run = owner("ChannelUnban", true) },
	{ b = "leave" }, { b = "join" }, { b = "send" },
	{ b = "end" },
}

-- Auto check 3: no kick before the ban; the kick comes last and times how long the kicked client is stuck
local PLAN3 = {
	{ b = "leave" }, { make = true }, { b = "insist" },
	{ a = "Ban", run = owner("ChannelBan", true) }, { b = "watch" },
	{ b = "banned" },
	{ a = "Unban", run = owner("ChannelUnban", true) }, { b = "insist" },
	{ a = "Kick", run = owner("ChannelKick", true) }, { b = "stuck" },
	{ b = "end" },
}

local function endA()
	openStep(#plan + 1, "A leaves", "A")
	if inChannel() then gleave(CH) end
	later(2, function()
		closeStep()
		finish()
	end)
end

local function nextStep()
	at = at + 1
	local s = plan[at]
	while s and s.retry and lastEcho do
		at = at + 1
		s = plan[at]
	end
	if not s then return endA() end
	if s.make then
		waiting = "make"
		button("Next", "wait...", false)
		openStep(at, "A makes the channel again", "A")
		if inChannel() then gleave(CH) end
		later(2, function() gjoin(CH) end)
		later(5, function()
			closeStep()
			nextStep()
		end)
		return
	end
	if s.a then
		waiting = "click"
		local done = 0
		local all = 0
		for i, p in ipairs(plan) do
			if p.a then
				all = all + 1
				if i <= at then done = done + 1 end
			end
		end
		button("Next", "Next: " .. s.a .. " (" .. done .. "/" .. all .. ")")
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
	local c = CYCLE[s.b]
	local wait = s.b == "other" and PRESS_WAIT or s.b == "watch" and watchFor() + ANSWER_WAIT
		or c and c.every * c.tries + ANSWER_WAIT or ANSWER_WAIT
	later(wait, function()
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
	-- Auto check 2: B's watch starts at once
	later(two and 0.5 or 3, function()
		closeStep()
		nextStep()
	end)
end

local function startA(which)
	if not (G and G.allowed("Auto check")) then return say("not started: channel tests are off (lab/WuberLab/ChanGuard.lua)") end
	local second = which and which > 1
	newRun("A", which)
	plan = which == 3 and PLAN3 or second and PLAN2 or PLAN
	local label = second and ("Auto check " .. which .. " (A)") or "Auto check (A)"
	if not inChannel() then gjoin(CH) end
	button(label, label .. ": running")
	button("Next", "wait...", false)
	say("looking for B (B must have pressed Auto check (B))")
	local tries = 0
	local function find()
		if partner then return end
		if tries * FIND_EVERY >= FIND_WAIT then
			say("B did not answer. On B press " .. label:gsub("A%)", "B)") .. ", then press " .. label .. " again.")
			side = nil
			button(label, label)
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
				if plan[at] and plan[at].b == "send" then lastEcho = what:find("echo=yes", 1, true) ~= nil end
				say("step " .. n .. " B: " .. what)
				if plan[at] and plan[at].b == "insist" and not what:find("echo at", 1, true) then
					say("WARNING: B never got a line back; what follows may measure nothing")
				end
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

-- Auto check 2 keeps these for the whole run, whatever channel they name
local WHOLE = {
	CHAT_MSG_SYSTEM = true, UI_ERROR_MESSAGE = true, UI_INFO_MESSAGE = true, CHAT_MSG_CHANNEL_NOTICE = true,
	CHAT_MSG_CHANNEL_NOTICE_USER = true, CHAT_MSG_CHANNEL_JOIN = true, CHAT_MSG_CHANNEL_LEAVE = true,
	ADDON_ACTION_BLOCKED = true, ADDON_ACTION_FORBIDDEN = true,
}
local MORE_EVENTS = {
	"CHAT_MSG_SYSTEM", "UI_ERROR_MESSAGE", "UI_INFO_MESSAGE", "CHANNEL_UI_UPDATE", "CHANNEL_LEFT",
	"CHANNEL_FLAGS_UPDATED", "CHANNEL_COUNT_UPDATE", "CHANNEL_ROSTER_UPDATE", "CHANNEL_INVITE_REQUEST",
	"CHANNEL_PASSWORD_REQUEST",
}

local function onEvent(_, event, ...)
	if not side then return end
	local whole = two and (WHOLE[event] or event:find("^CHANNEL_") ~= nil)
	if whole then
		local parts = {}
		for i = 1, math.min(select("#", ...), 9) do parts[i] = tostring((select(i, ...))) end
		logLine(event .. " " .. table.concat(parts, " | "))
	end
	if event == "CHAT_MSG_ADDON" then
		local prefix, text, _, sender = ...
		if prefix == TALK then return onTalk(text, sender) end
		if prefix ~= ECHO or not rec then return end
		-- the line is unique to this step and only B sends it, so hearing it at all is the echo
		if rec.sent and text == rec.sent then rec.echo = true end
		for _, s in ipairs(rec.samples or {}) do
			if text == s.sent then s.echo = true end
		end
	elseif not whole and event ~= "ADDON_ACTION_BLOCKED" and event ~= "ADDON_ACTION_FORBIDDEN" and not ours(...) then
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

local function listenMore()
	listen()
	local got = {}
	for _, e in ipairs(MORE_EVENTS) do got[e] = (pcall(frame.RegisterEvent, frame, e)) end
	return got
end

T.actions["Auto check (A)"] = function() listen(); startA() end
T.actions["Auto check (B)"] = function()
	listen()
	if pending then return pending() end
	startB()
end
T.actions["Auto check 2 (A)"] = function()
	local got = listenMore()
	startA(2)
	run.registered = got
end
T.actions["Auto check 2 (B)"] = function()
	local got = listenMore()
	startB(2)
	run.registered = got
end
T.actions["Auto check 3 (A)"] = function()
	local got = listenMore()
	startA(3)
	run.registered = got
end
T.actions["Auto check 3 (B)"] = function()
	local got = listenMore()
	startB(3)
	run.registered = got
end
T.actions["Next"] = function() clickNext() end
