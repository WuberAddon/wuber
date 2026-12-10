-- Module: Drive.Leads
-- Purpose: Lead whisper-back notes, reason codes, and relayed public-request reply (Wuber 2.6.3).
-- API: W.Drive, DR.REPLY_CODES, DR.ReplyNote, DR.ReplyStatus, DR.ReplyTip, DR.RelayReply, DR.ManualReplyState
-- Internals: (none)
-- Uses: Drive.AutoReply, Drive.Queue (DR.TryReply, DR.Find, DR.AgreedPrice, DR.IsLeader, DR.Role, DR.apps at run time)
-- Events: (none)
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
	-- N4: combat, raid or instance
	["in combat"] = "N4",
	["in a raid"] = "N4",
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

-- Approved simpler tooltip sentences (8 Dec 23:55 maintainer override).
local REPLY_TIPS = W.LWords(function()
	local busyTip = W.L["You were busy: mid-ride, paused or in combat"]
	local unclearTip = W.L["Not a clear request for a place you serve"]
	local s2Tip = W.L["Already whispered them this hour"]
	local n10Tip = W.L["Hourly limit reached"]
	local n13Tip = W.L["Another Wuber driver answered them"]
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
		N13 = n13Tip,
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
		return REPLY_TIPS.N13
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
		local dealPrice = DR.AgreedPrice and DR.AgreedPrice(c) or nil
		local line = (dealPrice and DR.DealText and DR.DealText(placeOrWhy, dealPrice))
			or (DR.ReplyText and DR.ReplyText(placeOrWhy)) or ""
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
	local rec = DR.Find and DR.Find(name) or nil
	local dealPrice = rec and DR.AgreedPrice and DR.AgreedPrice(rec) or nil
	if DR.TryReply then
		DR.TryReply(name, nil, "invite", false, false, p, dealPrice)
	end
end
