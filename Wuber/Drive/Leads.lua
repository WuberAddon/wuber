-- Module: Drive.Leads
-- Purpose: Lead whisper-back notes, reason codes, and relayed public-request reply (Wuber 2.6.3).
-- API: W.Drive, DR.REPLY_CODES, DR.HEARD_GAP, DR.LEAD_TTL_WHISPER, DR.LEAD_TTL_BUSY, DR.LEAD_AGAIN, DR.LEAD_SOUND_GAP, DR.RELAY_RING_HOLD, DR.ReplyNote, DR.ReplyStatus, DR.ReplyTip, DR.RelayReply, DR.ManualReplyState, DR.Forward, DR.Heard, DR.LeadLife, DR.LeadAgain, DR.WhisperRing, DR.AskHeard (3.0.0)
-- Internals: RaidJoinSound
-- Uses: Drive.AutoReply, Drive.Queue (DR.TryReply, DR.Find, DR.AgreedPrice, DR.IsLeader, DR.Role, DR.apps at run time)
-- Events: listens Listen DRIVE_STATE
-- Standalone: no
-- Test: tests/drive/leads_test.lua
-- From: (new, Wuber 2.6.3)

local _, W = ...
local Mod = W.Module("Drive.Leads", { "Drive.AutoReply", "Drive.Queue" })

W.Drive = W.Drive or {}
local DR = W.Drive

local MAX_NOTES = 200
local notes = {}

DR.REPLY_CODES = {
	-- N1: not a clear request for one place you serve
	["not a clear request"] = "N1",
	["no text"] = "N1",
	["no place named"] = "N1",
	["more than one place"] = "N1",
	["place not served"] = "N1",
	["no served place"] = "N1",
	["elsewhere"] = "N1",
	["no portal word"] = "N1",
	["no asking shape"] = "N1",
	-- N2: link, price or advert
	["game link"] = "N2",
	["price"] = "N2",
	["seller word"] = "N2",
	["advert phrase"] = "N2",
	["wuber tag"] = "N2",
	-- N3: mid-ride
	["a ride is in progress"] = "N3",
	-- N4: combat or instance
	["in combat"] = "N4",
	["in an instance"] = "N4",
	-- N5: paused, away, between places or last ride
	["not open"] = "N5",
	["last ride"] = "N5",
	["paused"] = "N5",
	["paused (away or on a flight)"] = "N5",
	["travelling"] = "N5",
	-- N6: no room to invite
	["cannot invite"] = "N6",
	["clickers offline"] = "N6",
	["invites paused"] = "N6",
	["group is full"] = "N6",
	-- N7: off in Settings
	["Whisper back to public requests is off"] = "N7",
	["Also answer portal requests is off"] = "N7",
	["Inviting riders who whisper you or ask in the app is off"] = "N7",
	["Listing people who ask for a summon in public chat is off"] = "N7",
	-- N8: whispers set to chat box or off
	["whispers are not set to go by themselves"] = "N8",
	-- N10: hourly or 8-second limit
	["too soon after the last whisper back"] = "N10",
	["whisper back limit for the hour reached"] = "N10",
	["portal whisper back limit for the hour reached"] = "N10",
	-- N11: in group, already a rider, yourself, or another driver
	["yourself"] = "N11",
	["in your group"] = "N11",
	["another driver"] = "N11",
	["already a rider"] = "N11",
	-- N12: blocked or held
	["blocked"] = "N12",
	["never a rider"] = "N12",
	["not served again yet"] = "N12",
	-- N13: another driver's turn
	["another driver's turn"] = "N13",
	-- N14: game or safety check refused
	["the game refuses addon chat"] = "N14",
	["the game refuses addon invites"] = "N14",
	["could not send"] = "N14",
	["nowhere to remember the whisper"] = "N14",
	["not a full name"] = "N14",
	["reply too long"] = "N14",
	["whisper back would not invite"] = "N14",
	["whisper back is not a request"] = "N14",
	["whisper back place check failed"] = "N14",
	["whisper back would not route here"] = "N14",
	-- S2: already whispered within the hour
	["already whispered within the hour"] = "S2",
	-- M1: asked again inside the 10-second floor (manual Reply only)
	["asked again: wait a few seconds"] = "M1",
	-- Manual Reply hide codes
	["no single place"] = "N1",
	["not a lead"] = "N11",
	["not a chat lead"] = "N11",
	-- A2: clicker window
	["not a driver"] = "A2",
	-- A4: older clicker did not pass on the place
	["older clicker"] = "A4",
}

-- (4.2.1) Words that stand in the middle of a line elsewhere (Drive.LineTest), with their first letter made large: Latin and Cyrillic; Chinese and
-- Korean have none.
local function capital(words)
	local a, b = words:byte(1, 2)
	if a == 208 and b and b >= 176 and b <= 191 then return "\208" .. string.char(b - 32) .. words:sub(3) end
	if a == 209 and b and b >= 128 and b <= 143 then return "\208" .. string.char(b + 32) .. words:sub(3) end
	return words:sub(1, 1):upper() .. words:sub(2)
end

-- Approved simpler tooltip sentences (8 Dec 23:55 maintainer override).
local REPLY_TIPS = W.LWords(function()
	local busyTip = W.L["You were busy: mid-ride, paused or in combat"]
	local unclearTip = W.L["Not a clear request for a place you serve"]
	local s2Tip = W.L["Already whispered them this hour"]
	local n10Tip = W.L["Hourly limit reached"]
	return {
		S2 = s2Tip,
		N3 = busyTip,
		N4 = busyTip,
		N5 = busyTip,
		N6 = busyTip,
		N1 = unclearTip,
		N2 = unclearTip,
		A4 = unclearTip,
		N10 = n10Tip,
		-- (4.2.1) Whose turn it was, and that the asker drives themselves. Until 4.2.0 both said "Another Wuber driver answered them", but no Wuber hears
		-- another driver's whisper, so it cannot know that.
		N13 = capital(W.L["another driver's turn"]),
		driver = capital(W.L["another driver"]),
	}
end)

local function nowMono()
	return (W.Now and W.Now()) or 0
end

local function noteKey(nameOrKey)
	local k = W.Key and W.Key(nameOrKey) or W.Str(nameOrKey)
	if not k or k == "" then return nil end
	return k
end

function DR.ReplyNote(nameOrKey, sent, why, how)
	local key = noteKey(nameOrKey)
	if not key then return nil end
	-- (its reasons are fixed words; a hidden check on who asks says nothing here)
	W.Log(sent and "whisperback.sent" or "whisperback.not", (tostring(why or how or "auto"):gsub("[^%w]+", "-"):lower()), key, how)
	local now = nowMono()
	local ttl = DR.REPLY_EVERY or 3600
	local count = 0
	for k, v in pairs(notes) do
		if now - v.at >= ttl then
			notes[k] = nil
		else
			count = count + 1
		end
	end
	local prev = notes[key]
	if prev and prev.sent and not sent then
		return prev
	end
	if prev == nil then
		while count >= MAX_NOTES do
			local oldK, oldT
			for k, v in pairs(notes) do
				if not oldK or v.at < oldT or (v.at == oldT and tostring(k) < tostring(oldK)) then
					oldK, oldT = k, v.at
				end
			end
			if not oldK then break end
			notes[oldK] = nil
			count = count - 1
		end
	end
	local code = (sent == true) and "S1" or (DR.REPLY_CODES[why] or "N14")
	local entry = {
		sent = (sent == true),
		why = why,
		code = code,
		how = how or "auto",
		at = now,
	}
	notes[key] = entry
	return entry
end

function DR.ReplyStatus(c)
	if type(c) ~= "table" or c.state ~= "lead" then return nil end
	if c.helperOf or c.cameWith or c.busy or c.wantsPrice or c.elsewhere or c.askWhere then return nil end
	local key = W.Str(c.key) or noteKey(c.name)
	local n = key and notes[key] or nil
	if n then
		local ttl = DR.REPLY_EVERY or 3600
		if nowMono() - n.at < ttl then
			return n.sent and "sent" or "not", n.code, n.why
		end
	end
	if c.source == "whisper" then
		return "none", "A1"
	end
	return nil
end

function DR.ReplyTip(c)
	local state, code, why = DR.ReplyStatus(c)
	if state ~= "not" then return nil end
	if code == "N11" and why == "another driver" then
		return REPLY_TIPS.driver -- (4.2.1: the asker drives themselves)
	end
	return REPLY_TIPS[code]
end

-- Hide the Reply button (do not grey it) when there is nothing to explain (8 Dec 23:55 override).
local MANUAL_HIDE_CODES = { N1 = true, N11 = true, N12 = true, A2 = true }

-- Returns state ("live" | "grey" | nil to hide), tooltip body (string or nil), place (when live).
function DR.ManualReplyState(c)
	if not DR.CanManualReply then return nil end
	local can, placeOrWhy = DR.CanManualReply(c)
	if can then
		local line = DR.ReplyLine and DR.ReplyLine(placeOrWhy, DR.AgreedPrice and DR.AgreedPrice(c) or nil, c) or ""
		local head = W.L["Whispers them Wuber's reply, once."]
		local tip = line ~= "" and (head .. "\n" .. line) or head
		return "live", tip, placeOrWhy
	end
	local code = DR.REPLY_CODES[placeOrWhy] or "N14"
	if MANUAL_HIDE_CODES[code] then return nil end
	if code == "M1" or code == "N14" then return "grey", nil end
	return "grey", REPLY_TIPS[code]
end

function DR.RelayReply(name, place, fromKey)
	if not (DR.IsLeader and DR.IsLeader()) or not DR.Role or DR.Role() ~= "driver" then return end
	local rec = DR.Find and DR.Find(name) or nil
	if rec and rec.state == "lead" then
		DR.LeadAgain(rec, "relay")
	end
	local p = W.Str(place)
	if not p or p == "" then
		local app = fromKey and type(DR.apps) == "table" and DR.apps[fromKey] or nil
		local ver = app and tostring(app.version or ""):match("^%d+%.%d+%.%d+")
		local cmp = ver and W.CompareVersions and W.CompareVersions(ver, "2.6.3") or nil
		if cmp == 0 or cmp == 1 then
			DR.ReplyNote(name, false, "not a clear request", "auto")
		else
			DR.ReplyNote(name, false, "older clicker", "auto")
		end
		return
	end
	local dealPrice = rec and DR.AgreedPrice and DR.AgreedPrice(rec) or nil
	if DR.TryReply then
		DR.TryReply(name, nil, "invite", false, false, p, dealPrice)
	end
end

-- 2.6.3 step 14c: what my clicker heard in chat (between my own windows only, info only).
DR.HEARD_GAP = 5
local MAX_LEADS = 6
local lastForwardAt = nil

local function isVer263Plus(key)
	local app = key and type(DR.apps) == "table" and DR.apps[key] or nil
	local ver = app and tostring(app.version or ""):match("^%d+%.%d+%.%d+")
	local cmp = ver and W.CompareVersions and W.CompareVersions(ver, "2.6.3") or nil
	return cmp == 0 or cmp == 1
end

function DR.Forward(sender, text, verdict, portalPlace)
	sender, text = W.Str(sender), W.Str(text)
	if not sender or not text then return false end
	if not (W.InGroup and W.InGroup()) or (DR.IsLeader and DR.IsLeader()) then return false end
	local leaderKey = DR.LeaderOf and DR.LeaderOf() or nil
	if not leaderKey then return false end
	if not (DR.TrustKey and DR.TrustKey(leaderKey)) then return false end
	if not isVer263Plus(leaderKey) then return false end
	if not (DR.BookShareOn and DR.BookShareOn()) then return false end
	if not (DR.BookOwn and DR.BookOwn(leaderKey)) then return false end
	local now = nowMono()
	if lastForwardAt and now - lastForwardAt < DR.HEARD_GAP then return false end
	local kind = "l"
	if portalPlace then
		kind = "p"
	elseif verdict == "invite" then
		kind = "i"
	end
	if not DR.SendBulk then return false end
	lastForwardAt = now
	DR.SendBulk("HRD", sender, kind, text)
	return true
end

function DR.Heard(fromKey, name, kind, text)
	if not DR.on then return false end
	if not (W.InGroup and W.InGroup()) or not (DR.IsLeader and DR.IsLeader()) then return false end
	if not (DR.Role and DR.Role() == "driver") then return false end
	if not (DR.IsOpen and DR.IsOpen()) then return false end
	if DR.AutoPauseReason and DR.AutoPauseReason() then return false end
	if not (fromKey and DR.TrustKey and DR.TrustKey(fromKey)) then return false end
	if not (DR.BookShareOn and DR.BookShareOn()) then return false end
	if not (DR.BookOwn and DR.BookOwn(fromKey)) then return false end
	if kind ~= "i" and kind ~= "l" and kind ~= "p" then return false end
	name, text = W.Str(name), W.Str(text)
	if not name or not text then return false end
	local k = W.Key and W.Key(name) or nil
	if not k or k == "" or k == W.myKey then return false end
	if type(DR.units) == "table" and DR.units[k] then return false end
	if type(DR.db) == "table" and type(DR.db.blocklist) == "table" and DR.db.blocklist[k] then return false end
	if DR.NeverRider and DR.NeverRider(k) then return false end
	if DR.ServeHold and DR.ServeHold(k) then return false end
	if W.HeardDriver and W.HeardDriver(k) then return false end
	if DR.FalseLead and DR.FalseLead(name, text) then return false end -- (#1131) marked a false lead in this window

	local c = type(DR.customers) == "table" and DR.customers[k] or nil
	if c then
		if c.state == "done" or c.state == "paid" then
			return false
		end
		if c.state == "lead" and not c.heardVia and W.Str(c.msg) ~= nil then
			if DR.ReplyAsked then DR.ReplyAsked(k) end
			return false
		end
		if c.state == "lead" then
			c.msg = text
			DR.LeadAgain(c, "relay")
		elseif (c.state == "queued" or c.state == "invited") and c.auto == "public" and not c.autoMsg and not c.oops then
			c.msg, c.autoMsg = text, text
		end
		c.heardVia = fromKey
		if not c.heardKind or c.heardKind == "l" then
			c.heardKind = kind
		end
		if DR.Changed then DR.Changed() end
	else
		local leadCount = 0
		local oldestFwd = nil
		if type(DR.customers) == "table" then
			for _, other in pairs(DR.customers) do
				if other.state == "lead" and not other.cameWith then
					leadCount = leadCount + 1
					if other.heardVia and other.heardKind == "l" then
						if not oldestFwd or (other.order or 0) < (oldestFwd.order or 0) then
							oldestFwd = other
						end
					end
				end
			end
		end
		if leadCount >= MAX_LEADS then
			if not oldestFwd then return false end
			if DR.Remove then DR.Remove(oldestFwd, "expired") end
		end
		if not DR.Lead then return false end
		c = DR.Lead(name, text, "relay")
		if not c then return false end
		c.heardVia = fromKey
		c.heardKind = kind
		if DR.Changed then DR.Changed() end
	end

	if kind == "l" then
		local prev = notes[k]
		local ttl = DR.REPLY_EVERY or 3600
		if not prev or nowMono() - prev.at >= ttl then
			DR.ReplyNote(k, false, "not a clear request", "auto")
		end
	end
	if DR.ReplyAsked then DR.ReplyAsked(k) end
	return true
end

-- 2.6.3 step 17c: a lead's life (sound when new, fresh on re-ask, 60s/180s/30s TTL).
DR.LEAD_TTL_WHISPER = 180
DR.LEAD_TTL_BUSY = 30
DR.LEAD_AGAIN = 20
DR.LEAD_SOUND_GAP = 3
DR.RELAY_RING_HOLD = 2

local lastLeadSoundAt = nil

-- May the sound for a possible buyer not come now (W.QuietWhy)? For an open driver who is not paused only a fight or an
-- instance holds it back; for anyone else it is news like any other.
local function buyerWaits()
	local driving = DR.IsOpen() and not DR.IsPaused() and DR.AutoPauseReason() == nil
	return W.QuietWhy(driving) ~= nil
end

local function ringLead()
	if not W.Sound then return false end
	if not (DR.Role and DR.Role() == "driver") then return false end
	if W.db and W.db.leadSound == false then return false end
	if W.db and (W.db.driverSounds == "fares" or W.db.driverSounds == "off") then return false end
	if buyerWaits() then return false end
	local now = GetTime()
	if lastLeadSoundAt and now - lastLeadSoundAt < (DR.LEAD_SOUND_GAP or 3) then return false end
	lastLeadSoundAt = now
	W.Sound("lead")
	return true
end

-- (3.0.0) [key] = when that player was last heard asking, in public chat, by whisper or by the request sound: memory only,
-- rows older than DR.LEAD_AGAIN go when the next one is written
local askedAt = {}
function DR.AskHeard(c)
	if type(c) ~= "table" or not c.key then return end
	local now = GetTime()
	for key, at in pairs(askedAt) do
		if now - at >= DR.LEAD_AGAIN then askedAt[key] = nil end
	end
	askedAt[c.key] = now
end

local function holdRelayRing(c)
	if type(c) ~= "table" or c.busy then return end
	local key = c.key
	if not key or not W.After then return end
	W.After(DR.RELAY_RING_HOLD or 2, function()
		local cur = type(DR.customers) == "table" and DR.customers[key] or nil
		if cur ~= c or cur.state ~= "lead" or cur.busy then return end
		ringLead()
	end)
end

function DR.LeadLife(c)
	if type(c) == "table" then
		if c.busy then return c.busyLife or DR.LEAD_TTL_BUSY end
		if c.source == "whisper" or c.source == "relay" and c.relayFrom == "whisper" then return DR.LEAD_TTL_WHISPER end
	end
	return DR.LEAD_TTL or 60
end

function DR.LeadAgain(c, source)
	if type(c) ~= "table" or c.state ~= "lead" then return false end
	local now = GetTime()
	if now - (c.at or 0) < (DR.LEAD_AGAIN or 20) then return false end
	c.at = now
	if source == "relay" then
		if not c.busy then
			holdRelayRing(c)
		end
	else
		c.busy = nil
		c.busyTold = nil
		if source ~= "whisper" then -- (a whisper: DR.WhisperRing, which knows what it says)
			DR.AskHeard(c)
			ringLead()
		end
	end
	if DR.Changed then DR.Changed() end
	return true
end

W.Listen("DRIVE_STATE", function(c, was)
	if was ~= nil or type(c) ~= "table" or c.state ~= "lead" then return end
	if c.source == "public" then
		DR.AskHeard(c)
		ringLead()
	elseif c.source == "relay" then
		DR.AskHeard(c)
		holdRelayRing(c)
	end
end)

-- (3.0.0) A whisper that asks for a summon, or what one costs, rings like a line in public chat, whether they now wait for a click
-- or Wuber invites them by itself. Drive.Queue calls it once it has dealt with the whisper: was is the row's state before it (nil:
-- a new row). Once per request: a rider on the list who chats on is silent, and so is everyone else's whisper.
local AFTER_RIDE = 300 -- seconds after a ride in which their words count as chat, unless they clearly ask (as in Drive.Queue)
function DR.WhisperRing(c, was, text)
	if was ~= nil and was ~= "lead" and was ~= "done" or c.state == "done" then return false end
	if c.msg ~= text or not DR.Selling() then return false end -- (a whisper that was not taken leaves the row as it was)
	local asks, clear = DR.WhisperAsks(text)
	if not asks or c.state == "lead" and DR.PlaceIsChat(text, c.name, c) then return false end
	local now = GetTime()
	local done = DR.finished[c.key]
	if done and not clear and now - done < AFTER_RIDE then return false end
	if askedAt[c.key] and now - askedAt[c.key] < DR.LEAD_AGAIN then return false end
	DR.AskHeard(c)
	return ringLead()
end

local inviteRoster
local lastJoinSoundAt = -100
local JOIN_SOUND_CD = 1.5

function Mod.RaidJoinSound(roster, isOpen, now)
	if not DR.InRaid() then
		inviteRoster = nil
		return
	end
	if not W.InGroup() or #roster >= DR.GroupSize() - 1 then
		local current = {}
		local play = inviteRoster and isOpen
			and DR.Role() == "driver"
			and not (W.db and (W.db.driverSounds == "fares" or W.db.driverSounds == "off"))
		local played = false
		for _, m in ipairs(roster) do
			if play and not played and not inviteRoster[m.key]
				and not (m.guid and inviteRoster[m.guid])
				and not (DR.NeverRider and DR.NeverRider(m.key))
				and now - lastJoinSoundAt >= JOIN_SOUND_CD
				and (DR.customers[m.key] or not buyerWaits()) then -- (a rider on the list asked this driver: always heard)
				W.Sound("invite")
				lastJoinSoundAt = now
				played = true
			end
			current[m.key] = true
			if m.guid then current[m.guid] = true end
		end
		inviteRoster = current
	end
end
