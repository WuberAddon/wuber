-- Tests for 2.6.3 step 14c: What my clicker heard (HRD group fact between own windows only).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function dumpVal(v)
	local tp = type(v)
	if tp ~= "table" then return tostring(v) end
	local keys = {}
	for k in pairs(v) do keys[#keys + 1] = k end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	local parts = {}
	for _, k in ipairs(keys) do
		parts[#parts + 1] = tostring(k) .. "=" .. dumpVal(v[k])
	end
	return "{" .. table.concat(parts, ",") .. "}"
end

-- Check UTF-8 validity (no truncated multi-byte sequence at the end)
local function isValidUtf8(s)
	local i, n = 1, #s
	while i <= n do
		local b = s:byte(i)
		if b < 128 then
			i = i + 1
		elseif b >= 194 and b <= 223 then
			if i + 1 > n then return false end
			local b2 = s:byte(i + 1)
			if b2 < 128 or b2 > 191 then return false end
			i = i + 2
		elseif b >= 224 and b <= 239 then
			if i + 2 > n then return false end
			local b2, b3 = s:byte(i + 1, i + 2)
			if b2 < 128 or b2 > 191 or b3 < 128 or b3 > 191 then return false end
			i = i + 3
		elseif b >= 240 and b <= 244 then
			if i + 3 > n then return false end
			local b2, b3, b4 = s:byte(i + 1, i + 3)
			if b2 < 128 or b2 > 191 or b3 < 128 or b3 > 191 or b4 < 128 or b4 > 191 then return false end
			i = i + 4
		else
			return false
		end
	end
	return true
end

local function clickerHear(clicker, sender, text, seq)
	clicker:fire("CHAT_MSG_CHANNEL", text, sender, "", "Trade - City", "", "", 0, 2, "Trade", 0, seq or 1, "Player-1-00" .. tostring(seq or 1))
end

local function makeRow(a)
	local D = a.W.Driver
	local parent = a.env.CreateFrame("Frame", nil, a.env.UIParent)
	parent:SetSize(340, 120)
	parent:SetPoint("CENTER")
	parent:SetFrameStrata("FULLSCREEN_DIALOG") -- (over the small console, which may stand at the same place)
	parent:Show()
	local r = D.Row(parent, 340)
	r:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
	r:Show()
	return r
end

-- Sets up a Warlock leader in Orgrimmar and a clicker ("Mia Click") in Undercity,
-- both marked as each other's own window (unless markLeader/markClicker are false),
-- with leader version 2.6.3 (unless leaderVer is given).
local function openOwnCrew(opts)
	opts = opts or {}
	local w = T.newWorld()
	local clickerName = opts.clickerName or "Mia"
	local leader = T.driver(w, T.ANITA, { spot = opts.leaderSpot or "Orgrimmar", saved = { Wuber = { chars = {
		[key(T.ANITA)] = { crew = { { name = clickerName, role = "helper", app = true } }, captain = "", wizard = true },
	} } } })
	leader.W.VERSION = opts.leaderVer or "2.6.3"
	local clicker = w:addClient(clickerName, { spot = opts.clickerSpot or "Undercity", class = "WARRIOR", faction = "Horde", allowMissing = not T.HAVE_UI, saved = { Wuber = { chars = {
		[key(clickerName)] = { crew = { { name = T.ANITA, role = "lock", app = true } }, captain = T.ANITA, wizard = true },
	} } } })
	clicker.W.VERSION = opts.clickerVer or "2.6.3"
	if clicker.W and clicker.W.Char then clicker.W.Char().frontDoor = true end
	w:group({ T.ANITA, clickerName })
	T.settle(w)
	leader.W.Drive.opts().autoInvite = true
	leader.W.Drive.opts().watchPublic = true
	leader.W.Drive.opts().autoPublic = false
	leader.W.Drive.SetDest(opts.leaderSpot or "Orgrimmar")
	clicker.W.Drive.opts().autoInvite = true
	clicker.W.Drive.opts().watchPublic = true
	clicker.W.Drive.opts().autoPublic = false
	ok(leader.W.Drive.SetOpen(true), "leader open")
	T.settle(w)
	w:advance(5)
	-- Ensure version seen by clicker matches opts.leaderVer
	local lKey = leader.W.myKey
	local cKey = clicker.W.myKey
	clicker.W.Drive.apps[lKey] = clicker.W.Drive.apps[lKey] or {}
	clicker.W.Drive.apps[lKey].version = opts.leaderVer or "2.6.3"
	leader.W.Drive.apps[cKey] = leader.W.Drive.apps[cKey] or {}
	leader.W.Drive.apps[cKey].version = opts.clickerVer or "2.6.3"
	if opts.markLeader ~= false then
		leader.W.Drive.SetBookOwn(cKey, true)
	end
	if opts.markClicker ~= false then
		clicker.W.Drive.SetBookOwn(lKey, true)
	end
	w:advance(5)
	return w, leader, clicker, leader.W.Drive, clicker.W.Drive
end

test("14c: it arrives — unclear line heard by own clicker appears on leader with quote and heard by tag", function()
	local w, leader, clicker, LDR = openOwnCrew()
	local line = "anyone doing summons today? need to get to Orgrimmar soon pls"
	w:addBot("Tom Wander", { spot = "Undercity", acceptsInvites = false, faction = "Horde" })
	clickerHear(clicker, "Tom Wander", line, 1)
	w:advance(2)

	local c = LDR.customers[key("Tom Wander")]
	ok(c ~= nil, "leader has a row for Tom Wander")
	if not c then T.clean(w); return end
	eq(c.state, "lead", "row is a lead")
	eq(c.msg, line, "quote matches what clicker heard")
	eq(c.heardVia, clicker.W.myKey, "heardVia records the clicker's key")
	ok(c.heardBy ~= clicker.W.myKey, "heardBy is not reused for clicker key")

	-- Row display uses 'heard by <clicker>' (and no hover sentence per 8 Dec maintainer override)
	local r = makeRow(leader)
	leader.W.Driver.PaintRow(r, c, leader.env.GetTime())
	local shown = r.what:GetText() or ""
	ok(shown:find("heard by Mia", 1, true) ~= nil, "row shows 'heard by Mia': " .. shown)
	local tip = leader.W.Driver.RowTip(c)
	ok(tip:find(line, 1, true) ~= nil, "tooltip shows the quote")
	ok(tip:find("your own window", 1, true) == nil, "no extra hover sentence (8 Dec override)")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("14c: clear request — ASK whispers once, HRD adds quote and heard by tag to same row", function()
	local w, leader, clicker, LDR = openOwnCrew()
	local line = "WTB summon to Orgrimmar"
	w:addBot("Clear Asker", { spot = "Undercity", acceptsInvites = false, faction = "Horde" })
	clickerHear(clicker, "Clear Asker", line, 1)
	w:advance(2)

	local replies = w:whispersTo("Clear Asker", "reply")
	eq(#replies, 1, "exactly one whisper sent")
	local c = LDR.customers[key("Clear Asker")]
	ok(c ~= nil, "row exists")
	if c then
		eq(c.state, "lead", "still a lead")
		eq(c.msg, line, "HRD added the quote to the ASK row")
		eq(c.heardVia, clicker.W.myKey, "HRD added heardVia")
		local st, code = LDR.ReplyStatus(c)
		eq(st, "sent", "whispered status kept")
		eq(code, "S1", "S1 kept")
	end

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("14c: information only — unclear HRD sends nothing, invites nobody, does not touch W.db", function()
	local w, leader, clicker, LDR = openOwnCrew()
	local tryCalls, reqCalls, logCalls = 0, 0, 0
	local origTry, origReq, origLog = LDR.TryReply, LDR.Request, LDR.LogAsk
	LDR.TryReply = function(...) tryCalls = tryCalls + 1; return origTry(...) end
	LDR.Request = function(...) reqCalls = reqCalls + 1; return origReq(...) end
	LDR.LogAsk = function(...) logCalls = logCalls + 1; return origLog(...) end

	local function dumpAllButLog(db) -- (3.0.0: the log of the bug report has a row for each message; everything else has to stay as it was)
		local log = db.log
		db.log = nil
		local s = dumpVal(db)
		db.log = log
		return s
	end
	local function dumpDbNoShiftSeen(db)
		local saved = db.drive and db.drive.log and db.drive.log.shift and db.drive.log.shift.seen
		if saved then db.drive.log.shift.seen = 0 end
		local s = dumpAllButLog(db)
		if saved then db.drive.log.shift.seen = saved end
		return s
	end
	local leaderDbBefore = dumpDbNoShiftSeen(leader.env.WuberDB)
	local clickerDbBefore = dumpDbNoShiftSeen(clicker.env.WuberDB)
	local leaderSent = {}
	local origLeaderSend = leader.env.C_ChatInfo.SendAddonMessage
	leader.env.C_ChatInfo.SendAddonMessage = function(prefix, text, ch, target)
		if prefix == LDR.TPREFIX and type(text) == "string" and not text:find("^HI~") then
			leaderSent[#leaderSent + 1] = text
		end
		return origLeaderSend(prefix, text, ch, target)
	end

	w:addBot("Info Only", { spot = "Undercity", acceptsInvites = false, faction = "Horde" })
	clickerHear(clicker, "Info Only", "anyone doing summons today? need to get to Orgrimmar soon pls", 1)
	w:advance(2)

	local c = LDR.customers[key("Info Only")]
	ok(c ~= nil and c.state == "lead", "row is a lead")
	eq(#w:whispersTo("Info Only", "reply"), 0, "no whisper from any window")
	eq(tryCalls, 0, "DR.TryReply not called on leader")
	eq(reqCalls, 0, "DR.Request not called on leader")
	eq(logCalls, 0, "DR.LogAsk not called on leader")
	eq(#leaderSent, 0, "leader sent no crew fact in response to HRD: " .. table.concat(leaderSent, "; "))
	if c then
		eq(c.autoMsg, nil, "c.autoMsg not written")
		local st, code = LDR.ReplyStatus(c)
		eq(st, "not", "unclear HRD sets N1 reply note")
		eq(code, "N1", "code is N1")
	end
	eq(dumpDbNoShiftSeen(leader.env.WuberDB), leaderDbBefore, "leader WuberDB unchanged by HRD")
	-- Direct DR.Forward and DR.Heard calls with zero clock advance: WuberDB is strictly byte-identical on both windows
	local exactLeaderBefore = dumpAllButLog(leader.env.WuberDB)
	ok(LDR.Heard(clicker.W.myKey, "Info Exact", "l", "anyone doing summons to Orgrimmar?"), "direct Heard ok")
	eq(dumpAllButLog(leader.env.WuberDB), exactLeaderBefore, "direct DR.Heard leaves leader WuberDB byte-identical")
	w:advance(6)
	local exactClickerBefore = dumpAllButLog(clicker.env.WuberDB)
	ok(clicker.W.Drive.Forward("Info Exact 2", "anyone doing summons to Orgrimmar?", "lead", nil), "direct Forward ok")
	eq(dumpAllButLog(clicker.env.WuberDB), exactClickerBefore, "direct DR.Forward leaves clicker WuberDB byte-identical")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("14c: own windows only, each side both ways, friend unmarked, rider, and BookShareOn off", function()
	-- 1) Not marked on clicker -> nothing sent (outbox and bulk stay empty)
	do
		local w, leader, clicker, LDR, CDR = openOwnCrew({ markClicker = false, markLeader = true })
		local sentBefore = CDR.comm.sent
		clickerHear(clicker, "Unmarked One", "anyone doing summons today? need to get to Orgrimmar soon pls", 1)
		local oq, bq = CDR.CommBacklog()
		eq(oq, 0, "unmarked clicker: outbox empty")
		eq(bq, 0, "unmarked clicker: bulk empty")
		w:advance(2)
		eq(CDR.comm.sent, sentBefore, "unmarked clicker: sent nothing")
		eq(LDR.customers[key("Unmarked One")], nil, "unmarked clicker: no row on leader")
		T.clean(w)
	end

	-- 2) Marked on clicker, NOT marked on leader -> sent by clicker, dropped on leader
	do
		local w, leader, clicker, LDR, CDR = openOwnCrew({ markClicker = true, markLeader = false })
		local hrdSent = 0
		local origSend = clicker.env.C_ChatInfo.SendAddonMessage
		clicker.env.C_ChatInfo.SendAddonMessage = function(prefix, text, ch, target)
			if prefix == CDR.TPREFIX and type(text) == "string" and text:find("^HRD~") then hrdSent = hrdSent + 1 end
			return origSend(prefix, text, ch, target)
		end
		clickerHear(clicker, "One Sided", "anyone doing summons today? need to get to Orgrimmar soon pls", 1)
		w:advance(2)
		eq(hrdSent, 1, "marked clicker sent HRD")
		eq(LDR.customers[key("One Sided")], nil, "unmarked leader dropped HRD")
		T.clean(w)
	end

	-- 3) Trusted friend's clicker (unmarked on both) -> nothing sent, nothing listed
	do
		local w, leader, clicker, LDR, CDR = openOwnCrew({ markClicker = false, markLeader = false })
		local hrdSent = 0
		local origSend = clicker.env.C_ChatInfo.SendAddonMessage
		clicker.env.C_ChatInfo.SendAddonMessage = function(prefix, text, ch, target)
			if prefix == CDR.TPREFIX and type(text) == "string" and text:find("^HRD~") then hrdSent = hrdSent + 1 end
			return origSend(prefix, text, ch, target)
		end
		clickerHear(clicker, "Friend Hear", "anyone doing summons today? need to get to Orgrimmar soon pls", 1)
		w:advance(2)
		eq(hrdSent, 0, "friend clicker sent nothing")
		eq(LDR.customers[key("Friend Hear")], nil, "leader listed nothing")
		T.clean(w)
	end

	-- 4) BookShareOn off on clicker -> nothing sent; off on leader -> dropped
	do
		local w, leader, clicker, LDR, CDR = openOwnCrew()
		local hrdSent = 0
		local origSend = clicker.env.C_ChatInfo.SendAddonMessage
		clicker.env.C_ChatInfo.SendAddonMessage = function(prefix, text, ch, target)
			if prefix == CDR.TPREFIX and type(text) == "string" and text:find("^HRD~") then hrdSent = hrdSent + 1 end
			return origSend(prefix, text, ch, target)
		end
		CDR.opts().shareNotes = false
		clickerHear(clicker, "Share Off Clicker", "anyone doing summons today? need to get to Orgrimmar soon pls", 1)
		w:advance(2)
		eq(hrdSent, 0, "BookShareOn off on clicker: nothing sent")
		eq(LDR.customers[key("Share Off Clicker")], nil, "no row")

		CDR.opts().shareNotes = true
		LDR.opts().shareNotes = false
		clickerHear(clicker, "Share Off Leader", "anyone doing summons today? need to get to Orgrimmar soon pls", 2)
		w:advance(2)
		eq(LDR.customers[key("Share Off Leader")], nil, "BookShareOn off on leader: dropped")
		T.clean(w)
	end

	-- 5) A rider in the group with Wuber (not trusted crew) sends HRD -> dropped
	do
		local w, leader, clicker, LDR = openOwnCrew()
		local rider = w:addClient("Group Rider", { spot = "Orgrimmar", class = "MAGE", faction = "Horde", allowMissing = not T.HAVE_UI })
		w:group({ T.ANITA, "Mia", "Group Rider" })
		T.settle(w)
		LDR.OnTeamAddon(LDR.TPREFIX, "HRD~1~Stranger~l~anyone doing summons today?", "PARTY", "Group Rider")
		eq(LDR.customers[key("Stranger")], nil, "untrusted group rider's HRD dropped")
		T.clean(w)
	end
end)

test("14c: UTF-8 250-byte cut and tilde/colour/pipe sanitization", function()
	local w, leader, clicker, LDR, CDR = openOwnCrew()
	-- Capture the exact wire payload sent over PARTY
	local wire
	local origSend = clicker.env.C_ChatInfo.SendAddonMessage
	clicker.env.C_ChatInfo.SendAddonMessage = function(prefix, text, ch, target)
		if prefix == CDR.TPREFIX and type(text) == "string" and text:find("^HRD~") then
			wire = text
		end
		return origSend(prefix, text, ch, target)
	end

	-- 255+ byte line with multi-byte UTF-8 letters
	local longLine = "anyone doing summons today? need to get to Orgrimmar " .. string.rep("äöüéж中", 24)
	ok(#longLine >= 255, "test input is at least 255 bytes: " .. #longLine)
	ok(CDR.Forward("Utf Asker", longLine, "lead", nil), "Forward accepts 255+ byte UTF-8 line")
	w:advance(2)

	ok(wire ~= nil, "HRD wire captured")
	if wire then
		ok(#wire <= 250, "packed wire is at most 250 bytes: " .. #wire)
		ok(isValidUtf8(wire), "packed wire cut on a whole UTF-8 character")
	end
	local c = LDR.customers[key("Utf Asker")]
	ok(c ~= nil and type(c.msg) == "string" and #c.msg > 20, "UTF-8 lead arrived")
	if c then ok(isValidUtf8(c.msg), "received c.msg is valid UTF-8") end

	-- Tilde, colour code and pipe sanitization
	w:advance(6)
	local tricky = "anyone doing summons to Orgrimmar |cffff0000today|r~extra~fields|pipe?"
	clickerHear(clicker, "Pipe Asker", tricky, 2)
	w:advance(2)
	local c2 = LDR.customers[key("Pipe Asker")]
	ok(c2 ~= nil, "tricky line arrived")
	if c2 then
		ok(c2.msg:find("|", 1, true) == nil, "no pipes in received text: " .. tostring(c2.msg))
		ok(c2.msg:find("~", 1, true) == nil, "no tildes in received text: " .. tostring(c2.msg))
		ok(c2.msg:find("today", 1, true) ~= nil, "plain words survived: " .. tostring(c2.msg))
		eq(c2.heardVia, clicker.W.myKey, "fields did not shift")
	end

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("14c: old and new together — clicker skips <2.6.3 leader, sends to 2.6.3+", function()
	local w, leader, clicker, LDR, CDR = openOwnCrew({ leaderVer = "2.6.2" })
	local hrdSent = 0
	local origSend = clicker.env.C_ChatInfo.SendAddonMessage
	clicker.env.C_ChatInfo.SendAddonMessage = function(prefix, text, ch, target)
		if prefix == CDR.TPREFIX and type(text) == "string" and text:find("^HRD~") then hrdSent = hrdSent + 1 end
		return origSend(prefix, text, ch, target)
	end
	clickerHear(clicker, "Old Leader Ask", "anyone doing summons today? need to get to Orgrimmar soon pls", 1)
	w:advance(2)
	eq(hrdSent, 0, "clicker does not send HRD to 2.6.2 leader")
	eq(LDR.customers[key("Old Leader Ask")], nil, "no row on 2.6.2 leader")

	-- Upgrade leader version to 2.6.3 -> now sends
	leader.W.VERSION = "2.6.3"
	CDR.apps[leader.W.myKey].version = "2.6.3"
	clickerHear(clicker, "New Leader Ask", "anyone doing summons today? need to get to Orgrimmar soon pls", 2)
	w:advance(2)
	ok(LDR.customers[key("New Leader Ask")] ~= nil, "clicker sends HRD to 2.6.3 leader")

	-- Unknown kind on receiver is safely ignored with no error
	LDR.OnTeamAddon(LDR.TPREFIX, "FUTURE~1~foo~bar", "PARTY", "Mia")
	eq(#w.errors, 0, "no Lua errors on unknown kind")
	T.clean(w)
end)

test("14c: rate cap (1 per 5s, dropped not queued) and bulk lane priority behind CAST/PAID", function()
	local w, leader, clicker, LDR, CDR = openOwnCrew()
	eq(CDR.HEARD_GAP, 5, "DR.HEARD_GAP is 5")

	-- 10 lines within 5 seconds -> only 1 HRD sent
	local hrdCount = 0
	local origSend = clicker.env.C_ChatInfo.SendAddonMessage
	local order = {}
	clicker.env.C_ChatInfo.SendAddonMessage = function(prefix, text, ch, target)
		if prefix == CDR.TPREFIX and type(text) == "string" then
			local k = text:match("^([^~]+)")
			order[#order + 1] = k
			if k == "HRD" then hrdCount = hrdCount + 1 end
		end
		return origSend(prefix, text, ch, target)
	end

	for i = 1, 10 do
		clickerHear(clicker, "Spam" .. i, "anyone doing summons today? need to get to Orgrimmar #" .. i, i)
		w:advance(0.4)
	end
	w:advance(2)
	eq(hrdCount, 1, "10 lines in 4s produce only 1 HRD (others dropped, not queued)")

	-- After 5s gap passes, next one goes; and CAST/PAID queued at the same moment leave BEFORE HRD
	w:advance(6)
	-- Drain token bucket so both outbox and bulk wait for next flush tick
	for i = 1, 10 do CDR.Send("ST", "Dummy" .. i, "lead") end
	order = {}
	-- Queue HRD first (goes to bulk), then CAST and PAID (go to outbox)
	ok(CDR.Forward("Bulk Test", "anyone doing summons today?", "lead", nil), "Forward accepted after 5s gap")
	CDR.Send("CAST", "Priority Rider")
	CDR.Send("PAID", "Priority Rider", 5000, "trade")
	w:advance(15)

	local posCast, posPaid, posHrd
	for i, k in ipairs(order) do
		if k == "CAST" and not posCast then posCast = i end
		if k == "PAID" and not posPaid then posPaid = i end
		if k == "HRD" and not posHrd then posHrd = i end
	end
	ok(posCast ~= nil and posPaid ~= nil and posHrd ~= nil, "CAST, PAID and HRD all sent")
	if posCast and posPaid and posHrd then
		ok(posCast < posHrd, "CAST left before HRD")
		ok(posPaid < posHrd, "PAID left before HRD")
	end

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("14c: 6-lead cap — forwarded unclear never evicts own leads or clear requests, evicts oldest forwarded unclear", function()
	local w, leader, clicker, LDR = openOwnCrew()
	-- 6 own leads
	for i = 1, 6 do
		LDR.Lead("Own" .. i, "summon pls " .. i, "public")
	end
	LDR.Heard(clicker.W.myKey, "Fwd Blocked", "l", "anyone doing summons today?")
	eq(LDR.customers[key("Fwd Blocked")], nil, "forwarded unclear dropped when 6 own leads exist")
	for i = 1, 6 do
		ok(LDR.customers[key("Own" .. i)] ~= nil, "own lead " .. i .. " untouched")
	end

	-- Replace Own6 with a forwarded clear lead (kind == 'i') -> still protected
	LDR.Remove(LDR.customers[key("Own6")], "expired")
	LDR.Heard(clicker.W.myKey, "Fwd Clear", "i", "WTB summon to Orgrimmar")
	ok(LDR.customers[key("Fwd Clear")] ~= nil, "forwarded clear lead added")
	LDR.Heard(clicker.W.myKey, "Fwd Blocked2", "l", "anyone doing summons?")
	eq(LDR.customers[key("Fwd Blocked2")], nil, "forwarded unclear does not evict forwarded clear lead")
	ok(LDR.customers[key("Fwd Clear")] ~= nil, "forwarded clear lead still present")

	-- Replace Fwd Clear with a forwarded unclear lead -> next forwarded line evicts the older forwarded unclear one
	LDR.Remove(LDR.customers[key("Fwd Clear")], "expired")
	LDR.Heard(clicker.W.myKey, "Fwd Old", "l", "anyone doing summons 1?")
	ok(LDR.customers[key("Fwd Old")] ~= nil, "Fwd Old added")
	LDR.Heard(clicker.W.myKey, "Fwd New", "l", "anyone doing summons 2?")
	eq(LDR.customers[key("Fwd Old")], nil, "older forwarded unclear lead evicted")
	ok(LDR.customers[key("Fwd New")] ~= nil, "new forwarded lead listed")
	for i = 1, 5 do
		ok(LDR.customers[key("Own" .. i)] ~= nil, "own lead " .. i .. " still untouched")
	end

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("14c: clock — repeated forwarded line keeps age inside DR.LEAD_AGAIN and refreshes after; rider row keeps own text", function()
	local w, leader, clicker, LDR = openOwnCrew()
	LDR.Heard(clicker.W.myKey, "Repeat Guy", "l", "first unclear line")
	local c = LDR.customers[key("Repeat Guy")]
	ok(c ~= nil, "lead created")
	local firstAt = c.at
	w:advance(10)
	LDR.Heard(clicker.W.myKey, "Repeat Guy", "l", "mid unclear line")
	eq(c.msg, "mid unclear line", "quote updated inside DR.LEAD_AGAIN")
	eq(c.at, firstAt, "age/at not reset inside DR.LEAD_AGAIN")
	w:advance(20)
	local t30 = leader.env.GetTime()
	LDR.Heard(clicker.W.myKey, "Repeat Guy", "l", "second unclear line")
	eq(c.msg, "second unclear line", "quote updated")
	eq(c.at, t30, "age/at refreshed after DR.LEAD_AGAIN")

	-- Existing rider (not a lead): keeps own text, sets heardVia
	local r = LDR.Request("Active Rider", "whisper", "summon Orgrimmar")
	ok(r ~= nil and r.state ~= "lead", "active rider created")
	local origMsg = r.msg
	LDR.Heard(clicker.W.myKey, "Active Rider", "l", "different chat line")
	eq(r.msg, origMsg, "rider row keeps its own text")
	eq(r.heardVia, clicker.W.myKey, "heardVia still set")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("14c: Reply button (14b) becomes live again after HRD once 10s have passed", function()
	local w, leader, clicker, LDR = openOwnCrew()
	w:addBot("Again Rider", { spot = "Undercity", acceptsInvites = false, faction = "Horde" })

	-- First whisper 2 minutes ago (heard in Trade)
	w:chatFrom("Again Rider", "WTB summon to Orgrimmar", "CHANNEL", "Trade", "Horde")
	w:advance(1)
	eq(#w:whispersTo("Again Rider"), 1, "first whisper sent")

	-- Before lead expires (and > 10s after first whisper), still grey (already whispered this hour)
	w:advance(LDR.LEAD_TTL - 15)
	local c = LDR.customers[key("Again Rider")]
	ok(c ~= nil, "Again Rider lead exists")
	local stBefore = LDR.ManualReplyState(c)
	eq(stBefore, "grey", "Reply is grey before they ask again")

	-- Clicker hears them ask again in another city's Trade -> HRD -> ReplyAsked recorded -> live
	-- (leader is not watching that city's channel, so only clicker hears and forwards HRD)
	LDR.opts().watchPublic = false
	w:chatFrom("Again Rider", "anyone doing summons today? need to get to Orgrimmar soon pls", "CHANNEL", "Trade", "Horde")
	w:advance(2)
	LDR.opts().watchPublic = true
	local stNow = LDR.ManualReplyState(c)
	eq(stNow, "live", "Reply is live after HRD (more than 10s since first whisper)")

	-- Click the real Reply button on the row through topmost-frame click helper
	local row = makeRow(leader)
	leader.W.Driver.PaintRow(row, c, leader.W.Now())
	ok(row.replyBtn and row.replyBtn:IsShown(), "Reply button shown")
	ok(not row.replyBtn.inactive, "Reply button is live")
	leader:clickOn(row.replyBtn)
	w:advance(1)
	eq(#w:whispersTo("Again Rider"), 2, "fake game accepted Reply click's whisper")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("14c: leader guards — auto-paused, blocked, held, never-rider, Wuber driver, closed, self, in-group", function()
	local w, leader, clicker, LDR = openOwnCrew()

	-- Auto-paused (AFK)
	local origPause = LDR.AutoPauseReason
	LDR.AutoPauseReason = function() return "away" end
	LDR.Heard(clicker.W.myKey, "Paused Guy", "l", "anyone doing summons?")
	eq(LDR.customers[key("Paused Guy")], nil, "auto-paused leader lists nothing")
	LDR.AutoPauseReason = origPause

	-- Blocked
	LDR.db.blocklist[key("Blocked Guy")] = { name = "Blocked Guy", at = 1 }
	LDR.Heard(clicker.W.myKey, "Blocked Guy", "l", "anyone doing summons?")
	eq(LDR.customers[key("Blocked Guy")], nil, "blocked player not listed")

	-- Held (ServeHold)
	LDR.SetServeHold("Held Guy", true)
	LDR.Heard(clicker.W.myKey, "Held Guy", "l", "anyone doing summons?")
	eq(LDR.customers[key("Held Guy")], nil, "held player not listed")

	-- Another Wuber driver
	leader.W.drivers[key("Other Lock")] = { name = "Other Lock" }
	LDR.Heard(clicker.W.myKey, "Other Lock", "l", "anyone doing summons?")
	eq(LDR.customers[key("Other Lock")], nil, "Wuber driver not listed")

	-- In group (clicker itself)
	LDR.Heard(clicker.W.myKey, "Mia", "l", "anyone doing summons?")
	eq(LDR.customers[key("Mia")], nil, "group member not listed")

	-- Self
	LDR.Heard(clicker.W.myKey, T.ANITA, "l", "anyone doing summons?")
	eq(LDR.customers[key(T.ANITA)], nil, "self not listed")

	-- Closed leader
	LDR.SetOpen(false)
	LDR.Heard(clicker.W.myKey, "Closed Guy", "l", "anyone doing summons?")
	eq(LDR.customers[key("Closed Guy")], nil, "closed leader lists nothing")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("14c: existing own public/whisper lead is not converted to heard by clicker or evicted under 6-lead cap", function()
	local w, leader, clicker, LDR = openOwnCrew()

	-- 1) Existing own public lead (heard directly in LFG/World/Trade)
	local pub = LDR.Lead("Own Pub", "need summon to Orgrimmar", "public")
	ok(pub ~= nil, "own public lead created")
	local retPub = LDR.Heard(clicker.W.myKey, "Own Pub", "l", "anyone doing summons?")
	eq(retPub, false, "HRD does not overwrite own public lead")
	eq(pub.msg, "need summon to Orgrimmar", "own public lead keeps its quote")
	eq(pub.heardVia, nil, "own public lead has no heardVia")
	eq(pub.heardKind, nil, "own public lead has no heardKind")
	local rPub = makeRow(leader)
	leader.W.Driver.PaintRow(rPub, pub, leader.env.GetTime())
	local shownPub = rPub.what:GetText() or ""
	ok(shownPub:find("heard by Mia", 1, true) == nil, "own public lead does not show 'heard by Mia': " .. shownPub)

	-- 2) Existing own whisper lead (heard directly by whisper)
	local whisp = LDR.Lead("Own Whisp", "how much for org?", "whisper")
	ok(whisp ~= nil, "own whisper lead created")
	local retWhisp = LDR.Heard(clicker.W.myKey, "Own Whisp", "l", "anyone summoning?")
	eq(retWhisp, false, "HRD does not overwrite own whisper lead")
	eq(whisp.msg, "how much for org?", "own whisper lead keeps its quote")
	eq(whisp.heardVia, nil, "own whisper lead has no heardVia")
	eq(whisp.heardKind, nil, "own whisper lead has no heardKind")
	local stW, codeW = LDR.ReplyStatus(whisp)
	eq(stW, "none", "own whisper lead keeps whisper reply status")
	eq(codeW, "A1", "own whisper lead keeps A1 code (not overwritten by N1)")
	local rWhisp = makeRow(leader)
	leader.W.Driver.PaintRow(rWhisp, whisp, leader.env.GetTime())
	local shownWhisp = rWhisp.what:GetText() or ""
	ok(shownWhisp:find("heard by Mia", 1, true) == nil, "own whisper lead does not show 'heard by Mia': " .. shownWhisp)

	-- 3) Fill to 6 leads and send a 7th forwarded lead: neither Own Pub nor Own Whisp may be evicted
	for i = 3, 6 do
		LDR.Lead("Own" .. i, "summon pls " .. i, "public")
	end
	LDR.Heard(clicker.W.myKey, "Seventh Fwd", "l", "anyone doing summons?")
	eq(LDR.customers[key("Seventh Fwd")], nil, "7th forwarded lead dropped when 6 own leads exist")
	ok(LDR.customers[key("Own Pub")] ~= nil, "own public lead not evicted under 6-lead cap")
	ok(LDR.customers[key("Own Whisp")] ~= nil, "own whisper lead not evicted under 6-lead cap")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
