-- Module: Net.Inbox
-- Purpose: Hearing messages: the CHAT_MSG_ADDON / CHAT_MSG_WHISPER dispatchers (over GUILD, PARTY and RAID only a Q and a K
--   are heard, W.db.groupShare), channel notices, club events, the 1 s net tick and Net start-up at login.
-- API: W.NetTick
-- Internals: (none)
-- Uses: Net.Base, Net.Community, Net.Beacons, Net.Requests, Net.Rides, Net.Favourites, Net.Discovery
-- Later: Net.Transport (ORDER: the clock of the order numbers), Net.Bounty (tick), Net.GroupRoute (tick), FX.Moments (markRestored), FX.Emblem (W.EmblemHeard: the Q ping's
--   field 2), Net.BusyZones (W.BusyZones.Heard: a Q from a rider), Net.Channels (heard: a message on one of our names;
--   letIn, through Net.Base joinAnswered: the game's answer to a join; notice: a kick or a ban of this character, or a password set on a name she is in, is a lock), Net.ChannelSpread (heard, echo: a
--   message on one of its stops; asked: a new rider's question), Net.Vig (asked: a question that asks for my proof)
-- Events: listens On CHAT_MSG_ADDON, On CHAT_MSG_WHISPER, On CHAT_MSG_CHANNEL_NOTICE, On
--   CHAT_MSG_CHANNEL_NOTICE_USER (a password on the channel), On CHANNEL_UI_UPDATE, On ZONE_CHANGED_NEW_AREA, On (loop over several events), login; fires COMMUNITY, DRIVERS
-- Standalone: no
-- Test: tests/net/inbox_test.lua
-- From: Net.lua 4479-4664 (Wuber 2.2.1)
--
---------------------------------------------------------------------------
-- Hearing messages
---------------------------------------------------------------------------

local _, W = ...
local Mod = W.Module("Net.Inbox", { "Net.Base", "Net.Community", "Net.Beacons", "Net.Requests", "Net.Rides", "Net.Favourites", "Net.Discovery" })
local BaseMod = W.Mod("Net.Base")
local CommunityMod = W.Mod("Net.Community")
local BeaconsMod = W.Mod("Net.Beacons")
local RequestsMod = W.Mod("Net.Requests")
local RidesMod = W.Mod("Net.Rides")
local FavouritesMod = W.Mod("Net.Favourites")
local DiscoveryMod = W.Mod("Net.Discovery")
local CHANNEL_KINDS, WHISPER_TOO, addFilters, address, fb = BaseMod.CHANNEL_KINDS, BaseMod.WHISPER_TOO, BaseMod.addFilters, BaseMod.address, BaseMod.fb
local joinReady, hideChannel, isOurChannel, myKey, now = BaseMod.joinReady, BaseMod.hideChannel, BaseMod.isOurChannel, BaseMod.myKey, BaseMod.now
local netHandler = BaseMod.netHandler
local CX, comm = CommunityMod.CX, CommunityMod.comm
local heardBeacon, heardPing, heardWhisperPing, impl, tickBeacon = BeaconsMod.heardBeacon, BeaconsMod.heardPing, BeaconsMod.heardWhisperPing, BeaconsMod.impl, BeaconsMod.tickBeacon
local heardCancel, heardRating, heardRequest, tickIncoming = RequestsMod.heardCancel, RequestsMod.heardRating, RequestsMod.heardRequest, RequestsMod.tickIncoming
local heardAccept, heardDecline, heardQueue, heardStage, restoreRide = RidesMod.heardAccept, RidesMod.heardDecline, RidesMod.heardQueue, RidesMod.heardStage, RidesMod.restoreRide
local db = FavouritesMod.db
local goodName, heardGossip, maybeGossip, rememberPeer, round = DiscoveryMod.goodName, DiscoveryMod.heardGossip, DiscoveryMod.maybeGossip, DiscoveryMod.rememberPeer, DiscoveryMod.round
local tickWhisper = DiscoveryMod.tickWhisper
-- (2.9.9) loads later; missing until the game is started again after the update (a /reload keeps the old file list)
local function spreadMod() return W.modules["Net.ChannelSpread"] and W.Mod("Net.ChannelSpread") or nil end
local lastR = RequestsMod.lastR
local str = W.Str

-- (2.6.5) Whispers arrive out of order, and a channel message races the whispers. A 2.6.5 driver numbers every D and X
-- (field 26, Net.Transport; one counter for whispers and channel alike, from the server's clock: the network spec v3, A6):
-- one with a lower number than the newest one read from her is older and changes nothing; a D with the SAME number as her
-- X is older too (the X wins a tie). Her newest number is kept while her row is held, ORDER_KEEP s in any case, and
-- ORDER_GONE_KEEP s after her X or after her row went (taken as her last word plus the longest row life). One without a
-- number (an older client: a 2.6.5 driver numbers every one, the note giving way) is read as it arrives.
-- (2.9.21) So is one whose number is more than ORDER_AHEAD s ahead of the server's clock: that number says nothing of the
-- others and is never kept among them. Wuber's own run a few seconds ahead at most (NETK.BURST at once, then NETK.RATE a second);
-- only one saved by a clock that was wrong for a while is further ahead, by up to a day (Net.Transport ORDER.AHEAD). Such a
-- driver is read as she speaks, and her words of the same ORDER_KEEP s are still put in their order (aheadOrder).
local ORDER_KEEP = 6          -- seconds
local ORDER_GONE_KEEP = 300   -- seconds her number is kept after her X, or after her row went
local ORDER_ROW_MAX = 660     -- seconds a row lives at most after her last word (a whisper's or a channel's life)
local ORDER_AHEAD = 120       -- seconds a number may be ahead of the server's clock (two servers' clocks need not agree)
local heardOrder = {}         -- key -> { n, at, x }: only drivers whose last D or X was numbered
local aheadOrder = {}         -- the same of the numbers further ahead, for ORDER_KEEP s

local function isHeld(key)
	return W.drivers[key] ~= nil or (W.hiddenDrivers ~= nil and W.hiddenDrivers[key] ~= nil)
end

local function isOlder(o, n, kind) return o and n > 0 and (n < o.n or (n == o.n and o.x and kind ~= "X")) end

-- (the clock the senders number by; one that stands before their first day is no clock, and every number counts)
local function tooFarAhead(n)
	local O = W.Mod("Net.Transport").ORDER
	local today = O.clock() - O.DAY0
	return today > 0 and n > today + ORDER_AHEAD
end

local function overtaken(key, text, f, kind)
	local n, t, o = W.Int(f[26]) or 0, now(), heardOrder[key]
	if tooFarAhead(n) then
		local a = aheadOrder[key]
		if a and t - a.at >= ORDER_KEEP then a = nil end
		if isOlder(a, n, kind) then return true end
		aheadOrder[key] = { n = n, at = t, x = kind == "X" }
		return false
	end
	local older = isOlder(o, n, kind)
	if older then
		local held = isHeld(key)
		local keep = o.x and ORDER_GONE_KEEP or (ORDER_ROW_MAX + ORDER_GONE_KEEP)
		if held or t - o.at < math.max(ORDER_KEEP, keep) then return true end
	end
	if n > 0 then
		-- (an older number let through once her old one had lapsed is her newest now: kept, the lapsed one forgotten, or
		-- the row it makes would hold every later D and X of hers against that lapsed number)
		if not o or older or n > o.n or (n == o.n and kind == "X") then heardOrder[key] = { n = n, at = t, x = kind == "X" } end
	else
		heardOrder[key] = nil
	end
	return false
end

local function pruneHeardOrder()
	local t = now()
	for key, a in pairs(aheadOrder) do
		if t - a.at >= ORDER_KEEP then aheadOrder[key] = nil end
	end
	if next(heardOrder) == nil then return end
	for key, o in pairs(heardOrder) do
		if not isHeld(key) then
			local keep = o.x and ORDER_GONE_KEEP or (ORDER_ROW_MAX + ORDER_GONE_KEEP)
			if t - o.at >= math.max(ORDER_KEEP, keep) then
				heardOrder[key] = nil
			end
		end
	end
end

local function callMod() return W.Mod("Net.Call") end -- (empty after a /reload on top of an older file list)

W.On("CHAT_MSG_ADDON", function(prefix, text, chan, sender, _, _, localID, chanName)
	if str(prefix) ~= W.PREFIX then return end
	local addr = address(sender)
	local name = W.CleanName(addr)
	local key = W.Key(addr)
	chan = str(chan)
	chanName = str(chanName) -- (a channel name the client keeps secret: the number names it, Net.ChannelSlots)
	if not (addr and name and key) then return end
	-- (TEST BUILDS ONLY) a private test driver's channel message (W.TEST_WRAP): a published build reads no such kind
	local wire = chan == "CHANNEL" and str(text)
	if wire and wire:sub(1, #W.TEST_WRAP) == W.TEST_WRAP and W.IsTestBuild() then text = wire:sub(#W.TEST_WRAP + 1) end
	-- over the Wuber community's channel rather than WuberNet (counted apart: WuberNet's
	-- echo and "others heard" figures drive the whisper fallback's rejoin check)
	local viaComm = chan == "CHANNEL" and W.IsCommunityChannel(localID, chanName)
	if key == myKey() and chan == "CHANNEL" and not viaComm then -- (3.0.0: a namesake's on another server is no echo of ours)
		local kind, _, f = W.Decode(text)
		local O = W.Mod("Net.Transport").ORDER
		if (kind == "D" or kind == "X") and O.foreign(W.Int(f[26]) or 0, O.clock() - O.DAY0 + ORDER_AHEAD) then
			BeaconsMod.heardOther(kind, f)
			return
		end
	end
	if key == myKey() then -- our own echo
		if viaComm then
			comm.echoAt = now()
		elseif chan == "CHANNEL" and spreadMod() and spreadMod().echo(chanName, localID) then
			return -- (on a stop: it says nothing about the names of the walk)
		elseif chan == "CHANNEL" then
			local C = W.Mod("Net.Channels")
			-- (2.9.11: a copy's echo says nothing of the name I speak on; a reload on top of an old file list may lack the module)
			local what = W.Decode(text)
			if not (C.isCopy and C.isCopy(chanName, what)) then fb.echoAt = now() end
			if W.CHANNEL_CYCLE_ON then C.echoed(chanName, what) end -- (her own came back: alive for me)
			local slots = W.Mod("Net.ChannelSlots") -- (2.6.5: the LIVE rate and the echo time)
			-- (2.9.19: with its kind: her own VIG proof is no driver's row in the count that spaces her D)
			if slots.echo then slots.echo(chanName, localID, what) end
		end
		local kind, _, f = W.Decode(text)
		if kind == "D" and chan == "CHANNEL" and not viaComm then BeaconsMod.OwnEcho(f) end -- (2.9.9: what the others read of us now)
		if kind == "VG" and chan == "CHANNEL" and not viaComm then -- (2.9.19 Net.Vig: my proof is out for all who wait)
			local vig = W.Mod("Net.Vig")
			if vig.echo then W.Safe("vig", vig.echo) end
		end
		return
	end
	local kind, proto, f = W.Decode(text)
	if not kind then return end
	-- (W.LabStranger) a private test driver still hears others' beacons (her channels stay judged alive), nothing that
	-- asks her for anything
	if kind ~= "D" and kind ~= "X" and W.LabStranger(addr) then return end
	local word = W.Mod("Net.Transport").WORDS[kind]
	if word then W.Log("msg.heard", word, key, kind == "S" and (f[2] == "invited" or f[2] == "summoning" or f[2] == "portal" or f[2] == "arrived" or f[2] == "paid" or f[2] == "failed" or f[2] == "gift") and f[2] or nil) end
	W.NetCount("r", kind)
	do -- (2.6.5, faction first: a 2.6.4 client heard by any route keeps an open driver's bridge on WuberNet)
		local slots = W.Mod("Net.ChannelSlots")
		if slots.noteVersion then W.Safe("old client", slots.noteVersion, key, kind, f) end
	end
	BaseMod.backOnline(key, chan ~= "WHISPER") -- over any route: she is on, whatever "No player named" said before (channel does not clear whisper-bounce rejection)
	if chan == "WHISPER" then BeaconsMod.reached(key) end -- (2.9.14: whispers go both ways between us)
	if chan == "GUILD" or chan == "PARTY" or chan == "RAID" then
		-- the guild and group route (Net.GroupRoute): only a Q (answered by whisper, the asker never pushed to), a K
		-- (names to ask, never shown) and Wuber Eats' ask (E, Eats.Mage). Everything else here is dropped: no D or X counted, no contact, no K back, no
		-- channel mark, nothing printed. Old Wuber drops both, as it drops anything over these chats.
		if (kind == "Q" or kind == "K" or kind == "E") and db().groupShare ~= false then
			if W.RINGS_ON and W.Mod("Net.RingGuard").drop(key, kind, chan) then return end -- rings
			if kind == "E" then -- (Wuber Eats' "any Mages?": a Delivering Mage answers it by whisper)
				local h = netHandler(kind)
				if h then h(addr, name, key, f, chan, viaComm, proto) end
			elseif kind == "Q" then
				heardWhisperPing(addr, key, true)
			else
				heardGossip(key, f, true, chan == "GUILD" and "guild" or "group")
			end
		end
		return
	end
	if CHANNEL_KINDS[kind] then
		-- D, X, Q: over the channel, or by whisper from that driver / rider itself
		if chan ~= "CHANNEL" and not (chan == "WHISPER" and WHISPER_TOO[kind]) then return end
	elseif chan ~= "WHISPER" then
		return
	end
	if W.RINGS_ON and W.Mod("Net.RingGuard").drop(key, kind, chan) then W.Log("msg.dropped", "not-shown-here") return end -- rings
	local spread = chan == "CHANNEL" and not viaComm and spreadMod() or nil
	if spread and spread.heard(kind, addr, key, f, chanName, localID) then return end
	if (kind == "D" or kind == "X") and W.VigOther and W.VigOther(key, addr) then return end -- (2.9.6 Net.Vig: a second sender under a proven name)
	if chan == "CHANNEL" and kind == "D" and BeaconsMod.namesake(key, f) then return end -- (3.0.0: another server's player of that name)
	local before = heardOrder[key]
	if (chan == "WHISPER" or (chan == "CHANNEL" and not viaComm)) and (kind == "D" or kind == "X")
		and overtaken(key, str(text), f, kind) then W.Log("msg.dropped", "older-than-what-i-heard-from-them", key, "kind-" .. kind) return end
	-- (2.9.0) another player's realm claim (D field 32, Q field 9): never over the community channel, which crosses worlds.
	-- Never D field 30, which is GLOW UP's; a list question's field 9 is a driver's name, which is no claim (letters only)
	if (kind == "D" or kind == "Q") and not viaComm and W.HeardRealmClaim then
		local tag = f[kind == "D" and 32 or 9]
		if tag and tag ~= "" then W.Safe("realm claim", W.HeardRealmClaim, key, tag, addr) end
	end
	if chan == "CHANNEL" and not viaComm then -- (2.6.5 Net.ChannelSlots: names heard, NEXT's news, the scale guard's count)
		local slots = W.Mod("Net.ChannelSlots")
		if slots.heard then slots.heard(kind, key, f, chanName, localID) end
	end
	if chan == "CHANNEL" then
		fb.chanHeard[key] = now()
		if viaComm then
			comm.othersAt = now()
			comm.heard = comm.heard + 1
		else
			fb.chanOthersAt = now()
			if W.CHANNEL_CYCLE_ON then W.Mod("Net.Channels").heard(chanName) end -- (somebody is heard there)
		end
	end
	W.net.heard = W.net.heard + 1
	if kind == "D" then
		heardBeacon(addr, name, key, f, proto, chan, viaComm)
		if not isHeld(key) then heardOrder[key] = before end -- (3.0.0: a D that was turned away puts no later one aside)
		if chan == "WHISPER" and callMod().callsNow and callMod().callsNow() then callMod().offer(key) end -- (the caller of a test build)
	elseif kind == "X" then
		if W.drivers[key] then
			W.drivers[key] = nil
			W.Log("driver.off", "says-closed", key)
			W.Fire("DRIVERS")
		end
		-- AUD-42: a hidden driver who signs off is gone too (Show all hidden drivers must not bring her back)
		if W.hiddenDrivers and W.hiddenDrivers[key] then W.hiddenDrivers[key] = nil end
		if fb.direct then fb.direct[key] = nil end -- she closed: her name is in no K of ours until her next D
		if fb.unreached[key] then fb.unreached[key].word = nil end -- ... and what she said before counts no more
		BeaconsMod.takenBack(key) -- ... nor what others said of her
		if DiscoveryMod.directoryGone then DiscoveryMod.directoryGone(key) end -- ... nor in a founder's
		if W.RINGS_ON then W.Mod("Net.RingList").saidX(key) end -- rings
	elseif kind == "Q" then
		-- (UI.Driver.Reach: a rider asked, by whisper or on a faction channel; heard on WuberNet or the community's channel it is no
		-- proof that riders on the driver's channel see them. Our own echo returned above)
		if chan == "WHISPER" then
			W.net.riderAskAt = now()
		elseif not viaComm then
			local slots = W.Mod("Net.ChannelSlots")
			local on = slots.nameOf and slots.nameOf(chanName, localID)
			if on and on ~= "wubernet" then W.net.riderAskAt = now() end
		end
		-- 2.3.2: field 2 "0" hides a listed Pioneer's emblem (FX.Emblem; it can never give one)
		if W.EmblemHeard then W.Safe("emblem", W.EmblemHeard, key, f[2]) end
		-- 2.6.3: field 3 "1" claims the VIG mark; 2.9.6: field 11 "1" asks for my proof of it (Net.Vig)
		if W.VigHeard and not viaComm then W.Safe("vig", W.VigHeard, addr, f[3]) end
		-- 2.6.0: a rider asking for a driver (Net.BusyZones: the Drive page's busy-zone line; a Q names no place)
		if W.BusyZones then W.Safe("busy zones", W.BusyZones.Heard, key) end
		if W.HourLog then W.Safe("hour log", W.HourLog.HeardAsk) end
		if chan == "CHANNEL" then
			-- (2.6.5) a rider's cold ask (a version and a request id): a few drivers answer it by whisper (Net.ChannelSlots
			-- coldHeard); any other Q gets the old public answer
			local slots = not viaComm and W.Mod("Net.ChannelSlots")
			if spread then W.Safe("pass on", spread.asked, addr, key, f) end
			-- (3.0.0 Net.Call) a question that names a place: who can take them there answers by whisper, and nothing else does
			local called, how = false, nil
			if slots and f[5] == "w" and callMod().heard then called, how = callMod().heard(addr, key, f, slots.nameOf and slots.nameOf(chanName, localID) or (W.CHANNEL or ""):lower()) end
			if called then
				if how == "public" then heardPing(viaComm, chanName, localID) end
			elseif not (slots and slots.coldHeard and slots.coldHeard(addr, key, f, chanName, localID)) then heardPing(viaComm, chanName, localID) end
		else
			if f[1] == "1" then fb.peerOnChanAt = now() end -- they hear others on the channel
			if f[5] == "w" and callMod().heard and callMod().heard(addr, key, f) then return end -- (3.0.0 Net.Call: a call by whisper, or one passed on)
			local turnF -- (2.6.5: a table question is owed my table, with my D only when she lacks it: Net.Beacons turnAnswer)
			if W.RINGS_ON and W.Mod("Net.RingList").turnQ(f) then turnF = f end -- rings
			local vig = W.Mod("Net.Vig")
			-- (2.9.15) A question for my VIG proof may name the row they hold of me. "same": it says what I say now, so the proof is the
			-- whole answer; "old": it does not. Anything else is answered as ever.
			local fine, row
			if vig.asked then fine, row = W.Safe("vig", vig.asked, addr, key, f) end
			if not (fine and row == "same") then heardWhisperPing(addr, key, nil, turnF, fine and row == "old" or nil) end
			if W.RINGS_ON then W.Mod("Net.RingList").asked(addr, name, key, f) end -- rings
		end
	elseif kind == "K" then
		heardGossip(key, f)
	elseif kind == "R" then
		W.net.riderAskAt = now() -- (UI.Driver.Reach)
		heardRequest(addr, name, key, f)
	elseif kind == "C" then
		heardCancel(key, f)
	elseif kind == "T" then
		heardRating(addr, name, key, f)
	elseif kind == "A" then
		heardAccept(addr, key, f)
	elseif kind == "N" then
		heardDecline(key, f)
	elseif kind == "S" then
		heardStage(key, f)
	elseif kind == "P" then
		heardQueue(key, f)
	elseif kind == "B" then
		-- a rider booked with another driver: no more pushes to them. 2.6.5: a question she asks after it is answered (her ride
		-- elsewhere has ended or she looks again: Net.Beacons askerBooked reads fb.ended as for a ride with us that ended)
		fb.booked[key], fb.riders[key] = now(), nil
		fb.ended = fb.ended or {}
		fb.ended[key] = fb.booked[key]
		W.Fire("RIDER_ASKED", key) -- (3.0.0 Drive.Service: never taken for a helper)
	elseif kind == "F" then
		CX.flyHeard(addr, key, f) -- shared flight prices (2.2.1)
	else
		-- a kind added by W.NetKind (2.3.0: G, V, W)
		local h = netHandler(kind)
		if h then h(addr, name, key, f, chan, viaComm, proto) end
	end
	if chan == "WHISPER" then
		-- a Wuber user who whispers us: a contact (asked now and then, for their K), and
		-- our K to them (at most once per 10 min)
		local good = goodName(name)
		if good then rememberPeer(key, good, addr) end
		if kind ~= "F" then maybeGossip(addr, key, kind, f) end -- (f: a question's version decides whether names go)
	end
	-- shared flight prices ride on the same exchanges (and on a 2.2.1 driver's beacon, spread out)
	if chan == "WHISPER" then
		W.Safe("flight share", CX.flyMaybe, addr, key)
	elseif kind == "D" and W.drivers[key] then
		W.Safe("flight share", CX.flyLater, addr, key)
	end
end)

-- A request by chat only ("WTB summon to Ratchet for 50s"): a rider whose account can't
-- send addon messages (trial or veteran accounts on Forever). Wuber's own driver mode lists
-- it like an R that came 2 s later; Ritual Rides takes chat requests itself. Not while a
-- provider is set, nor when an R from them came (it is the same request).
W.On("CHAT_MSG_WHISPER", function(text, sender)
	text, sender = str(text), address(sender)
	if sender then BaseMod.backOnline(W.Key(sender)) end
	if not (text and sender) or impl() then return end
	local dest, price = text:match("^WTB summon to (.-) for (.+)$")
	if not dest then return end
	local key, name = W.Key(sender), W.CleanName(sender)
	if not key or not name or key == myKey() then return end
	W.After(2, function()
		local t = lastR[key]
		if t and now() - t < 30 then return end
		for _, r in ipairs(W.incoming) do
			if r.buyerKey == key then return end
		end
		local copper = W.ParseMoney(price)
		if not copper then return end
		heardRequest(sender, name, key, { W.NewRideId(), dest, tostring(math.floor(copper)), "0", "" }, true)
	end)
end)

-- The game's last word on our channel, as it named it, and when (this session only, never saved). Its answers to our
-- own joins and leaves and the owner's roles say nothing about why a channel fails, so they do not replace it.
local ROUTINE = { YOU_JOINED = true, YOU_CHANGED = true, YOU_LEFT = true, JOINED = true, LEFT = true,
	OWNER_CHANGED = true, SET_MODERATOR = true, UNSET_MODERATOR = true, MODE_CHANGE = true }
local function keepNotice(kind, name)
	local k = str(kind)
	if k and not ROUTINE[k] then
		W.Log("channel.notice", k, nil, BaseMod.ownName(name))
		W.net.chanNotice = { name = k, at = now() }
	elseif k == "YOU_CHANGED" or k == "YOU_JOINED" then
		W.Log("channel.notice", "let-in", nil, BaseMod.ownName(name))
	end
end

-- A password on the hidden channel (not proven in game; the notice names are the documented ones). The owner clears it;
-- a refused join (WRONG_PASSWORD) makes the failed-join line the password one.
-- The game also tells the owner about its own change (clearing counts as one): a notice that names this character is
-- never answered, or clearing would answer itself for ever.
W.On("CHAT_MSG_CHANNEL_NOTICE_USER", function(kind, target, _, chanString, who, _, _, _, chanBase)
	if not (isOurChannel(chanString) or isOurChannel(chanBase)) then return end
	keepNotice(kind, (str(chanBase) and chanBase ~= "") and chanBase or chanString)
	if W.FindLog then W.FindLog.NameNotice(kind, (str(chanBase) and chanBase ~= "") and chanBase or chanString) end
	-- (Net.Channels, B8 v3) a kick or a ban that names this character is a lock: the name is skipped 30 minutes (in game
	-- 13 Dec 2026 the victim is never told: only the owner sees these; the missing echo is her only sign)
	if W.CHANNEL_CYCLE_ON then
		W.Mod("Net.Channels").notice(str(kind), (str(chanBase) and chanBase ~= "") and chanBase or chanString, true, str(target),
			str(who))
	end
	if str(kind) == "PASSWORD_CHANGED" then
		local by = str(who)
		if by and by ~= "" and W.Key(by) == W.Key(W.Me()) then return end
		-- (B8 v4) with the walk on, a password on any other name of ours is a lock (above); the owner's clear stays for
		-- WuberNet as released
		local about = ((str(chanBase) and chanBase ~= "") and chanBase or str(chanString) or ""):gsub("^%d+%.%s*", "")
		if W.CHANNEL_CYCLE_ON and about:lower() ~= "wubernet" then return end
		BaseMod.channelPassword(false)
	end
end)

W.On("CHAT_MSG_CHANNEL_NOTICE", function(kind, _, _, chanString, _, _, _, chanIndex, chanBase)
	if isOurChannel(chanString) or isOurChannel(chanBase) then
		local about = (str(chanBase) and chanBase ~= "") and chanBase or chanString
		keepNotice(kind, about)
		if W.FindLog then W.FindLog.NameNotice(kind, about) end
		if W.FindLog and str(kind) == "YOU_CHANGED" and (W.Num(chanIndex) or 0) > 0 then W.FindLog.NameIn(about) end
		-- (2.9.17) the game's answer to a join of ours: it counts from now on (W.CheckChannel below), or it never does
		if str(kind) == "YOU_CHANGED" or str(kind) == "YOU_JOINED" then
			if tonumber(W.Plain(chanIndex)) ~= 0 then BaseMod.joinAnswered(about) end -- (number 0: a join that did not take)
		elseif str(kind) == "NOT_ALLOWED_IN_CHANNEL" or str(kind) == "BANNED" then
			BaseMod.joinAnswered(about, true)
		end
		-- (a mute: this client has no ChannelMute, in game 13 Dec 2026; no mute notice is read. A password and a ban go
		-- through Net.Base below.)
		if str(kind) == "WRONG_PASSWORD" then -- (the name it is about: the walk may be testing one beside W.CHANNEL)
			BaseMod.channelPassword(true, ((str(chanBase) and chanBase ~= "") and chanBase or chanString))
		end
		-- (Net.Base joinRefused: the channel is given up)
		if str(kind) == "NOT_ALLOWED_IN_CHANNEL" or str(kind) == "BANNED" then
			BaseMod.joinRefused((str(chanBase) and chanBase ~= "") and chanBase or chanString, str(kind))
		end
		hideChannel((about:gsub("^%d+%.%s*", ""))) -- (3.0.0: the name it is about, not only the one I speak on)
		if W.loggedIn then W.CheckChannel(false) end
	end
end)

W.On("CHANNEL_UI_UPDATE", function()
	if W.loggedIn then W.CheckChannel(false) end
	if comm.state == "member" and comm.startAt and now() >= comm.startAt then W.CommunityCheck() end
end)
-- (Trade comes in on entering a city: keep ours after it)
W.On("ZONE_CHANGED_NEW_AREA", function()
	if W.loggedIn then W.CheckChannel(false) end
end)

-- The community's own events (each skipped by a client that doesn't know it).
for _, event in ipairs({ "CLUB_ADDED", "CLUB_REMOVED", "CLUB_STREAMS_LOADED", "CLUB_STREAM_ADDED", "CLUB_STREAM_REMOVED",
	"INITIAL_CLUBS_LOADED", "CLUB_MEMBER_ROLE_UPDATED", "CLUB_INVITATION_ADDED_FOR_SELF", "CLUB_INVITATION_REMOVED_FOR_SELF" }) do
	W.On(event, function()
		if not W.loggedIn then return end
		if comm.startAt and now() >= comm.startAt then W.CommunityCheck() end
		W.Fire("COMMUNITY", comm.state) -- an invitation changes the Drive tab, not the state
	end)
end

---------------------------------------------------------------------------
-- Start-up and the clock
---------------------------------------------------------------------------

local ticks = 0
local function tick()
	ticks = ticks + 1
	-- (2.9.1) WUBER_HOUR_CHANGED when the window moves; before the beacon, so the driver's listener sends the one D
	-- for it and the beacon tick below finds nothing new (after it, a second D would follow 5 s later)
	if W.CheckWuberHour then W.Safe("wuber hour", W.CheckWuberHour) end
	W.Safe("beacon", tickBeacon)
	W.Safe("report", W.NetSample)
	W.Safe("ride", W.CheckRide)
	W.Safe("requests", tickIncoming)
	W.Safe("whisper", tickWhisper)
	W.Safe("club invites", CX.tickInvites)
	local bounty = W.Mod("Net.Bounty") -- (2.3.0: the rider's re-sends and expiry, the demand's TTL)
	if bounty and bounty.tick then W.Safe("bounty", bounty.tick) end
	local vig = W.Mod("Net.Vig")
	if vig.tick then W.Safe("vig", vig.tick) end
	local route = W.Mod("Net.GroupRoute") -- (the guild and group question, once a slot is due)
	if route and route.tick then W.Safe("group route", route.tick) end
	if ticks % 5 == 0 then
		pruneHeardOrder()
		W.Safe("drivers", W.ExpireDrivers)
	end
	if comm.startAt and now() >= comm.startAt and (comm.checkedAt == nil or now() - comm.checkedAt >= 30) then
		comm.checkedAt = now()
		W.Safe("clubs", W.CommunityCheck)
	end
end
W.NetTick = tick

W.OnLogin(function()
	local CI = C_ChatInfo
	if type(CI) == "table" and type(CI.RegisterAddonMessagePrefix) == "function" then
		pcall(CI.RegisterAddonMessagePrefix, W.PREFIX)
	end
	addFilters()
	round.loginAt = now()
	db().ruleset = W.RulesetSure() -- for tools/build-seeds.js and the Wuber Helper (2.8.2: never a guess)
	W.Safe("restore finished", W.RestoreFinished)
	W.Safe("restore reach", BeaconsMod.restoreReach)
	local fxm = W.Mod("FX.Moments") -- (it loads later: its moments for the saved ride are marked seen first)
	if fxm and fxm.markRestored then W.Safe("restore moments", fxm.markRestored) end
	W.Safe("restore ride", restoreRide)
	if W.OnNetwork() then
		W.CheckChannel(false) -- after a /reload: still in it, beacon at once
	else
		-- join once the game's own channels are in (so they keep /1 and /2), or after a minute without
		-- any (Net.Base joinReady)
		local waited, started = 0, false
		local ticker
		ticker = W.Every(1, function()
			if started then return end
			waited = waited + 1
			-- (6 s matches the timing proven in game; joining earlier can fail silently)
			if W.OnNetwork() or (waited >= 6 and joinReady()) then
				started = true
				if ticker and ticker.Cancel then pcall(ticker.Cancel, ticker) end
				W.CheckChannel(true)
			end
		end)
	end
	W.Every(10, function() W.CheckChannel(true) end) -- joins are still at most one per 10 s
	comm.startAt = now() + CX.START -- the community after WuberNet (see "The Wuber community")
	if W.CheckWuberHour then W.Safe("wuber hour", W.CheckWuberHour) end
	W.Every(1, tick)
end)
