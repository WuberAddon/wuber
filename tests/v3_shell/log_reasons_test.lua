-- 3.0.0, Core.Log: the reason words that no older test comes past, each reached the way it happens in play. (Which word is reached where:
-- log_words.txt.) Loaded by tests/run.lua with its helper table T. lua5.1 tests/run.lua "log reason"
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA, DEE, DAN, EVE = "Ana Smith", "Bea Jones", "Dee Ward", "Dan Miller", "Eve Moss"
local HOME, FAR = "Undercity", "Orgrimmar"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- has the log of this window a row "event reason"; which: the last of them
local function said(c, pair)
	for _, r in ipairs(c.W.Mod("Core.Log").rows()) do
		if r.ev .. " " .. r.why == pair then return r end
	end
end
local function has(c, pair, what)
	if said(c, pair) then return ok(true) end
	local all = {}
	for i, r in ipairs(c.W.Mod("Core.Log").rows()) do if i <= 25 then all[i] = r.ev .. " " .. r.why end end
	ok(false, (what or "the log says") .. " \"" .. pair .. "\"; it says: " .. table.concat(all, "; "))
end

-- Ana is the captain, Bea a Warlock of her crew, Dee clicks. o.own: every window is marked as one player's own
local function crew(o)
	o = o or {}
	local s = { w = H.NewWorld({}), cl = {}, D = {} }
	local class = { [ANA] = "WARLOCK", [BEA] = "WARLOCK", [DEE] = "MAGE" }
	for _, n in ipairs({ ANA, BEA, DEE }) do
		local mates, own = {}, {}
		for _, m in ipairs({ ANA, BEA, DEE }) do
			if m ~= n then
				mates[#mates + 1] = { name = m, role = class[m] == "WARLOCK" and "lock" or "helper", app = true }
				own[key(m)] = true
			end
		end
		local alone = o.alone and o.alone ~= n
		s.cl[n] = s.w:addClient(n, { spot = HOME, class = class[n], shards = o.shards or 10, money = 100000, saved = { Wuber = { chars = { [key(n)] = {
			crew = alone and {} or mates, captain = (n == ANA or o.alone) and "" or ANA, wizard = true, price = 10000, bookOwn = o.own and own or nil } } } } })
		s.D[n] = s.cl[n].W.Drive
	end
	for _, n in ipairs({ DAN, EVE }) do s.w:addBot(n, { spot = FAR, class = "ROGUE", acceptsInvites = true, money = 1000000 }) end
	if o.lead ~= false then
		local all = { o.lead or ANA }
		for _, n in ipairs({ ANA, BEA, DEE }) do if n ~= all[1] then all[#all + 1] = n end end
		s.w:group(all)
	end
	s.w:advance(o.wait or 20)
	-- a crew message as if it came from that window
	function s.tell(to, from, text, how) s.D[to].OnTeamAddon(s.D[to].TPREFIX, text, how or "PARTY", from) end
	return s
end

test("log reason: a crew message that is not read: too long, of a later kind of Wuber, driving off, another summoning addon", function()
	local s = crew()
	s.tell(ANA, BEA, "HI~1~" .. ("x"):rep(300))
	has(s.cl[ANA], "crew.drop too-long")
	s.tell(ANA, BEA, "HI~99~x")
	has(s.cl[ANA], "crew.drop not-this-protocol")
	s.D[ANA].on = false
	s.tell(ANA, BEA, "HI~1~3.0.0")
	s.D[ANA].on = true
	has(s.cl[ANA], "crew.drop driving-is-off")
	local lock = s.D[ANA].Lock
	-- stub: another summoning addon is loaded and holds the wheel
	s.D[ANA].Lock = function() return "rr" end
	s.tell(ANA, BEA, "HI~1~3.0.0")
	s.D[ANA].Whisper(BEA, "TPL")
	s.D[ANA].OfferCrew(DAN)
	s.D[ANA].Lock = lock
	has(s.cl[ANA], "crew.unsent other-addon-drives")
	has(s.cl[ANA], "crew.drop other-addon-drives")
	has(s.cl[ANA], "offer.unsent other-addon-drives")
end)

test("log reason: a crew message the game does not take: it waits (chat lock, throttle), it fails, there is no group", function()
	local s = crew()
	local c, D = s.cl[ANA], s.D[ANA]
	local chat = c.env.C_ChatInfo
	local send = chat.SendAddonMessage
	local function with(answer, text)
		-- stub: the game's answer to every addon message of this window
		chat.SendAddonMessage = function() if answer == "error" then error("no") end return answer end
		D.Whisper(BEA, text)
		s.w:advance(3)
		chat.SendAddonMessage = send
		s.w:advance(3)
	end
	with(3, "TPL") has(c, "crew.wait game-throttle")
	with(11, "TPL") has(c, "crew.wait game-chat-lock")
	with("error", "TPL") has(c, "crew.unsent call-failed")
	chat.SendAddonMessage = function() return 11 end
	D.Send("TPL", "x") s.w:advance(1)
	s.w:leave(ANA)
	chat.SendAddonMessage = send
	s.w:advance(6)
	has(c, "crew.unsent no-group")
end)

test("log reason: a request that is not taken, or only put on the list, and why", function()
	local s = crew()
	local c, D = s.cl[ANA], s.D[ANA]
	local function ask(who, source, words) return D.Request(who, source or "public", words or "summon to Undercity pls") end
	D.SetOpen(true) s.w:advance(2)
	eq(ask(BEA), nil) has(c, "ask.refused my-crew-or-marked-not-a-rider")
	D.leftEarly[key(DAN)] = { key = key(DAN), name = DAN, at = s.w.time, why = "joined" }
	eq(ask(DAN), nil) has(c, "ask.only-listed left-early-in-the-last-half-hour")
	D.leftEarly[key(DAN)] = nil
	eq(ask(EVE, "public", "summon orgrimmar undercity pls"), nil) has(c, "ask.only-listed names-two-places")
	local l = D.Find(EVE)
	l.lowOffer, l.price = 2000, 10000
	eq(ask(EVE, "manual"), nil) has(c, "ask.only-listed offers-less-than-my-price")
	eq(D.Invite(l), nil) has(c, "invite.held click-but-the-request-was-not-taken")
	-- a crew window that only clicks heard somebody; my invites by themselves are off
	c.W.db.drive.opts.autoInvite = false
	D.Apply("ASK", key(DEE), "Gus Fox", "relay") has(c, "ask.only-listed inviting-by-itself-is-off")
end)

test("log reason: an invite that does not go out, or is turned away, and what comes after", function()
	local s = crew()
	local c, D = s.cl[ANA], s.D[ANA]
	D.SetOpen(true) s.w:advance(2)
	local party, group = c.env.C_PartyInfo, c.env
	local invite = party.InviteUnit
	-- stub: the game's invite call breaks
	party.InviteUnit = function() error("no such call") end
	D.Request(DAN, "whisper", "summon to Undercity pls") s.w:advance(3)
	has(c, "invite.failed call-failed")
	-- stub: the game refuses the call while it runs, and names it
	party.InviteUnit = function() c:fire("ADDON_ACTION_FORBIDDEN", "Wuber", "InviteUnit()") end
	c.W.RetryBlocked() s.w:advance(3)
	has(c, "invite.failed switched-off-after-a-refusal")
	c.W.RetryBlocked()
	party.InviteUnit = function() end
	s.w:advance(4)
	local r = D.Find(DAN)
	eq(r and r.state, "invited", "the invite is out")
	c:fire("CHAT_MSG_SYSTEM", group.ERR_GROUP_FULL)
	has(c, "invite.failed game-says-group-full")
	-- a rider with Wuber whom the game calls "already in a group"
	r.wuberVer, r.state = "3.0.0", "invited"
	ok(D.TurnedAway(r)) has(c, "invite.failed game-says-already-in-a-group")
	D.inviteHold = nil
	eq(D.InviteAgain(r.key), true) has(c, "invite.again turned-away-before")
	D.TurnedAway(r) D.SetPaused(true) D.InviteAgain(r.key) has(c, "invite.held second-try-waits")
	D.SetPaused(false) r.state = "invited" r.turned = 1
	ok(D.TurnedAway(r)) D.SetOpen(false, nil, true) D.InviteAgain(r.key) has(c, "invite.held no-second-try-any-more")
	has(c, "invite.failed in-another-group")
	party.InviteUnit = invite
end)

test("log reason: what a crew window that only clicks, or is not marked as my own, says and what of it counts", function()
	local s = crew()
	local c, D = s.cl[ANA], s.D[ANA]
	D.SetOpen(true) s.w:advance(2)
	D.Request(DAN, "whisper", "summon to Undercity pls") s.w:advance(12)
	local k = key(DAN)
	eq(D.Find(DAN) and D.Find(DAN).state, "joined", "Dan is in the group")
	D.Apply("CAST", key(DEE), DAN) has(c, "crew.ignored a-cast-said-by-no-warlock")
	D.Apply("DROP", key(DEE), DAN) has(c, "crew.ignored takes-a-rider-off-but-only-clicks")
	D.Apply("PAID", key(DEE), DAN, "0", "m") has(c, "pay.ignored crew-window-that-only-clicks-says-settled")
	D.Apply("BLK", key(DEE), EVE, "x") has(c, "blocked.ignored not-marked-as-my-own-window")
	-- two Warlocks pressed in the same moment, and Bea's gave way
	D.Apply("CAST", key(BEA), DAN, BEA) D.Apply("END", key(BEA), DAN, nil, BEA, "y")
	has(c, "summon.failed two-warlocks-at-once")
	local r = D.Find(DAN)
	r.state = "waiting"
	ok(D.SummonFailed(r)) has(c, "summon.failed not-seen-to-arrive")
	D.Remove(r, "Some Words Of A Window") has(c, "ride.gone other")
	eq(said(c, "ride.gone other").who, k)
end)

-- a window's CFG as it says it now, with some fields changed: { [number] = value } (Drive.Team SendConfig)
local function config(s, from, change)
	local D, text = s.D[from], nil
	local chat = s.cl[from].env.C_ChatInfo
	local send = chat.SendAddonMessage
	-- stub: listens to what this window sends
	chat.SendAddonMessage = function(prefix, line, ...) if line:find("^CFG~") then text = line end return send(prefix, line, ...) end
	D.SendConfig(true) s.w:advance(3)
	chat.SendAddonMessage = send
	ok(text ~= nil, "the settings were said")
	local f, n = {}, 0
	for v in ((text or "") .. "~"):gmatch("(.-)~") do n = n + 1 f[n] = v end
	for i = n + 1, 22 do f[i] = "" end
	for i, v in pairs(change or {}) do f[i] = tostring(v) end
	return table.concat(f, "~")
end

test("log reason: prices and places typed here or in another window", function()
	local s = crew()
	local c, D = s.cl[ANA], s.D[ANA]
	D.SetPrice(100) has(c, "price.changed typed-here-raised-to-the-lowest")
	D.SetDest(FAR) D.SetDest("") has(c, "place.changed where-i-stand")
	D.SetPrice(30000) s.w:advance(5)
	eq(D.SetService("www.gold.com 123"), false) has(c, "setting.refused service-name")
	-- Bea's window is not marked as Ana's own: a price typed there later does not count here
	s.tell(ANA, BEA, config(s, BEA, { [4] = 20000, [21] = 0, [22] = D.PriceClickAt() + 4 }))
	has(c, "price.ignored not-marked-as-my-own-window")
	s = crew({ own = true })
	c, D = s.cl[ANA], s.D[ANA]
	D.SetPrice(30000) s.w:advance(5)
	s.tell(ANA, BEA, config(s, BEA, { [4] = 20000, [21] = 0, [22] = D.PriceClickAt() - 4 }))
	has(c, "price.ignored mine-was-typed-later")
	s.tell(ANA, BEA, config(s, BEA, { [4] = 20000, [21] = 0, [22] = D.PriceClickAt() + 4 }))
	has(c, "price.changed crew-window-typed-it")
	eq(D.char().price, 20000)
end)

test("log reason: opened, closed and hidden by another window of the group", function()
	local s = crew({ alone = ANA, lead = BEA })
	local c, D = s.cl[ANA], s.D[ANA]
	eq(D.LeadOpen(key(BEA), true), true) has(c, "drive.open group-leader-clicked")
	eq(D.LeadOpen(key(BEA), false), true) has(c, "drive.closed group-leader-clicked")
	D.SetOpen(true) eq(D.LeadOpen(key(BEA), false), false) has(c, "drive.sign-ignored i-opened-myself")
	s.w:advance(5)
	s.tell(ANA, BEA, config(s, BEA, { [3] = 0, [21] = D.OpenClickAt() + 4, [20] = 1 }))
	s.w:advance(3)
	has(c, "drive.hidden group-leader-is-closed")
	s = crew()
	c, D = s.cl[ANA], s.D[ANA]
	D.SetOpen(true) s.w:advance(5)
	s.tell(ANA, DEE, config(s, DEE, { [3] = 0, [21] = D.OpenClickAt() + 4, [20] = 0 }))
	has(c, "drive.sign-ignored not-a-warlock-window-of-my-crew")
	-- another summoning addon takes over
	c.env.WuberAPI.SetDriver({ name = "Another" })
	has(c, "drive.closed another-addon-drives")
	eq(s.D[DEE].SetPaused(true), false) has(s.cl[DEE], "drive.pause-refused a-helper-window-never-pauses")
	s.D[BEA].LastRideHeard(key(ANA), "1") has(s.cl[BEA], "drive.last-ride captain")
end)

test("log reason: a rider waits four minutes and nobody summons: paused by itself", function()
	local s = crew()
	local c, D = s.cl[ANA], s.D[ANA]
	c.W.db.drive.opts.awayGuard = true
	D.SetOpen(true) s.w:advance(2)
	D.Request(DAN, "whisper", "summon to Undercity pls") s.w:advance(260)
	has(c, "drive.paused a-rider-waited-4-minutes")
end)

test("log reason: offers and lists that come to nothing", function()
	local s = crew()
	local c, D = s.cl[ANA], s.D[ANA]
	eq(D.OfferCrew("x9 !"), false) has(c, "offer.unsent not-a-name")
	local known = D.KnownOffline
	-- stub: the game said a minute ago that they are not there
	D.KnownOffline = function() return true end
	D.OfferCrew(DAN)
	D.KnownOffline = known
	has(c, "offer.unsent known-offline")
	-- stub: a player this account knows
	c.W.Contacts = function() return { { key = key(EVE), name = EVE } } end
	D.OfferCrew(EVE)
	s.w:advance(320)
	has(c, "offer.answer none-in-5-minutes")
	s.tell(BEA, DEE, "CRW~1~x", "WHISPER") has(s.cl[BEA], "crew.list not-from-my-captain")
	s.D[BEA].RemoveCrew(DEE) has(s.cl[BEA], "crew.out i-took-them-off-my-copy")
	-- an offer from somebody I have hidden
	local w = T.newWorld()
	local d = T.driver(w, ANA) local e = T.driver(w, BEA)
	T.settle(w)
	d.W.HideDriver(key(BEA), BEA)
	d.W.Drive.OnTeamAddon(d.W.Drive.TPREFIX, "TO~1~" .. BEA, "WHISPER", BEA)
	has(d, "offer.heard on-my-hidden-list")
	ok(e ~= nil)
	-- so many facts at once that the oldest goes
	for i = 1, 400 do D.SendBulk("IOU", "n" .. i) end
	has(c, "crew.unsent sync-queue-full")
end)

test("log reason: gold in a trade that is no fare", function()
	local s = crew()
	local c, D = s.cl[ANA], s.D[ANA]
	local function trade(o) o.money, o.complete, o.closedAt = 5000, true, s.w.time D.TradeDone(o) end
	trade({ key = key(BEA), name = BEA }) has(c, "pay.ignored gold-inside-the-crew")
	trade({ key = key(DAN), name = DAN }) has(c, "pay.ignored i-am-closed")
	D.SetOpen(true)
	trade({ key = key(DAN), name = DAN, giving = true }) has(c, "pay.ignored i-gave-something-too")
end)

test("log reason: Skip and block; a whisper of the button that never showed; a summon at nobody of mine", function()
	local s = crew()
	local c, D = s.cl[ANA], s.D[ANA]
	D.SetOpen(true) s.w:advance(2)
	D.Request(DAN, "whisper", "summon to Undercity pls") s.w:advance(12)
	local r = D.Find(DAN)
	for i = 1, 3 do D.WatchEcho({ r }) s.w:advance(7) if i == 1 then has(c, "whisper.failed own-line-never-showed-up") end end
	has(c, "whisper.failed from-now-on-through-the-chat-box")
	ok(D.Skip(true) ~= nil, "Skip took him") has(c, "ride.skipped by-me-and-blocked")
	D.Blacklist(EVE, "x", true) D.Apply("UBL", s.D[ANA].char() and key(ANA), EVE)
	D.Unblacklist(EVE, true) has(c, "blocked.taken-off crew-window")
end)

test("log reason: the last ride is over, so the window closes by itself", function()
	local s = crew()
	local c, D = s.cl[ANA], s.D[ANA]
	D.SetOpen(true) s.w:advance(2)
	D.Request(DAN, "whisper", "summon to Undercity pls") s.w:advance(12)
	D.SetLastRide(true) s.w:advance(2)
	D.Remove(D.Find(DAN), "done") s.w:leave(DAN) s.w:advance(5)
	eq(D.IsOpen(), false)
	has(c, "drive.last-ride all-riders-done-so-closing") has(c, "drive.closed by-itself")
end)

-- one driver and one rider, both with Wuber
local function pair(o)
	o = o or {}
	local w = T.newWorld(o.world)
	local d = T.driver(w, ANA, { spot = HOME, shards = 10 })
	local r = T.rider(w, DAN, { spot = o.spot or FAR, money = 1000000 })
	T.settle(w)
	if o.open ~= false then d.W.Drive.SetOpen(true) w:advance(20) end
	return w, d, r
end
-- the game answers every addon message of this window like this (a number; "error"; nil: as before)
local function answers(c, answer)
	local chat = c.env.C_ChatInfo
	c.realSend = c.realSend or chat.SendAddonMessage
	-- stub: the game's answer
	chat.SendAddonMessage = answer == nil and c.realSend or function() if answer == "error" then error("no") end return answer end
end

test("log reason: a message the game does not take: chat lock, throttle, an error, an account that can send none", function()
	local w, d, r = pair()
	local W = r.W
	answers(r, 11) W.SendTo(ANA, "Q", "x") w:advance(2) has(r, "msg.wait game-chat-lock")
	answers(r, 3) w:advance(6) has(r, "msg.wait game-throttle")
	w:advance(60) has(r, "msg.unsent game-throttle-ten-times")
	answers(r, "error") W.SendTo(ANA, "W", "x") w:advance(3) has(r, "msg.unsent call-failed")
	W.net.sent, W.net.hardFails, W.net.cantSend = 0, 0, false
	for i = 1, 3 do W.SendTo(ANA, "C", "x" .. i) w:advance(3) end
	has(r, "msg.unsent this-account-can-not-send-addon-messages")
	-- such an account asks by chat alone
	W.RequestRide(key(ANA)) has(r, "myride.place by-chat-only")
	answers(r, nil)
	ok(d ~= nil)
end)

test("log reason: a ride that is not asked for, asked for twice, and answers that come for no ride", function()
	local w, d, r = pair()
	local W = r.W
	answers(r, 0) -- (the request is lost on its way)
	W.RequestRide(key(ANA)) has(r, "myride.asked heard-myself")
	W.drivers["somebody else"] = { key = "somebody else", name = "Somebody Else", dest = HOME, price = 10000, state = "open" }
	eq(W.RequestRide("somebody else"), nil) has(r, "myride.not-asked another-ride-is-under-way")
	w:advance(20) has(r, "myride.asked no-answer-yet-once-more")
	w:inject(ANA, W.Encode("A", W.NewRideId(), 10000, 5), "WHISPER", r) has(r, "myride.late yes-for-a-ride-i-do-not-wait-for")
	w:inject(ANA, W.Encode("N", W.ride.id, "x9"), "WHISPER", r) has(r, "myride.no other")
	W.ride = nil
	W.drivers["here"] = { key = "here", name = "Here", dest = FAR, price = 10000, state = "open" }
	eq(W.RequestRide("here"), nil) has(r, "myride.not-asked i-am-there-already")
	W.drivers["somebody else"] = { key = "somebody else", name = "Somebody Else", dest = HOME, price = 10000, state = "open", told = true }
	W.RequestRide("somebody else") has(r, "myride.asked told-of-by-others")
end)

test("log reason: the ride's clock stands still in a fight and in an instance", function()
	for i, where in ipairs({ "a-fight", "an-instance" }) do
		local w, _, r = pair()
		r.W.db.autoAccept = false
		r.W.RequestRide(key(ANA)) w:advance(8)
		ok(r.W.ride.state == "accepted" or r.W.ride.state == "invited", "the driver said yes")
		if i == 1 then w:enterCombat(r) else r.env.IsInInstance = function() return true, "party" end end -- stub: inside a dungeon
		w:advance(3)
		has(r, "myride.clock stands-still-in-" .. where)
	end
end)

test("log reason: group invites that stand in the way, and those that are not taken", function()
	local w, _, r = pair()
	local W, Rides = r.W, r.W.Mod("Net.Rides")
	w:addBot(EVE, { spot = FAR })
	W.db.autoAccept = false
	answers(r, 0) -- (the request is lost on its way: no invite of the driver's)
	W.RequestRide(key(ANA)) w:advance(1)
	w:player(DAN).pendingInvite = w:player(EVE)
	w:showInvite(w:player(DAN)) w:advance(8)
	has(r, "group.invite from-somebody-else") has(r, "group.other-invite stands-in-the-way-of-my-driver")
	eq(W.AcceptInvite(), false) has(r, "group.not-accepted the-open-invite-is-somebody-elses")
	-- the game refused "accept" on this build
	W.db.blockedBuild[W.Build()] = { accept = true }
	Rides.acceptInvite(W.ride) has(r, "group.not-accepted switched-off-after-a-refusal")
	W.RetryBlocked()
	-- a Warlock of the driver's crew invites
	W.ride.inviter = key(BEA)
	W.ride.summoners = { [key(BEA)] = true }
	-- in a group with somebody else, so that nobody can invite
	w:group({ EVE, DAN }) w:advance(1)
	Rides.acceptInvite(W.ride) has(r, "group.not-accepted i-am-in-a-group")
	W.ride.state, W.ride.changed = "accepted", w.time -- (the driver's yes came meanwhile)
	w:advance(30) has(r, "group.other-group nobody-can-invite-me")
end)

test("log reason: the summon's box: of somebody else, without a name, gone again, said but never seen", function()
	local w, _, r = pair()
	local W = r.W
	W.RequestRide(key(ANA)) w:advance(12)
	eq(W.ride.state, "ingroup", "in the driver's group")
	local info = r.env.C_SummonInfo
	local who = nil
	info.GetSummonConfirmSummoner = function() return who end -- stub: the game has no name yet
	r:fire("CONFIRM_SUMMON") has(r, "myride.summon box-is-up-no-name-yet")
	r:fire("CANCEL_SUMMON") has(r, "myride.summon box-went-away")
	W.ride.state = "summoning"
	w:inject(ANA, W.Encode("S", W.ride.id, "portal"), "WHISPER", r) w:advance(60)
	has(r, "myride.summon said-to-come-but-no-box")
	w:enterCombat(r)
	W.AcceptSummon() has(r, "summon.my-click i-am-in-a-fight")
	w:leaveCombat(r)
	who = EVE
	w:leave(DAN) w:advance(1) w:addBot(EVE, { spot = FAR }) w:group({ EVE, DAN }) w:advance(1)
	W.ride.state, W.ride.summonUp = "accepted", false
	r:fire("CONFIRM_SUMMON") has(r, "myride.summon box-is-not-of-my-ride")
end)

test("log reason: after the ride the rider stays, because a friend from before is in the group", function()
	local w, _, r = pair()
	local W = r.W
	W.db.autoLeave = true
	W.RequestRide(key(ANA)) w:advance(12)
	W.ride.origGroup = { [key(ANA)] = true }
	W.AutoLeave(W.ride) w:advance(5)
	has(r, "group.stay a-friend-from-before-is-here")
end)

test("log reason: a driver who is left out of the list, and why", function()
	local w, d, r = pair()
	local W = r.W
	local plain = d.W.Encode
	local text
	-- stub: keeps the driver's own beacon
	d.W.Encode = function(kind, ...) local s = plain(kind, ...) if kind == "D" then text = s end return s end
	d.W.SendBeacon(true) w:advance(40)
	d.W.Encode = plain
	ok(text ~= nil, "a beacon was made")
	local f = {}
	for v in (text .. "~"):gmatch("(.-)~") do f[#f + 1] = v end
	local function hear(change)
		local g = {}
		for i, v in ipairs(f) do g[i] = v end
		for i, v in pairs(change) do g[i] = v end
		w:advance(35)
		w:inject(ANA, table.concat(g, "~"), "WHISPER", r)
	end
	local at = {}
	for i, v in ipairs(f) do if v == "H" and not at.faction then at.faction = i elseif v == "10000" and not at.price then at.price = i end end
	hear({ [at.price] = "100" }) has(r, "driver.left-out price-below-the-lowest")
	hear({ [at.faction] = "A" }) has(r, "driver.left-out other-faction")
	W.HideDriver(key(ANA), true) hear({}) has(r, "driver.left-out on-my-hidden-list")
	eq(said(r, "driver.left-out on-my-hidden-list").who, key(ANA))
end)

test("log reason: a request a driver turns down at once: closed, too many, too often", function()
	local w, d, r = pair({ open = false })
	local W = r.W
	w:inject(DAN, W.Encode("R", W.NewRideId(), HOME, 10000, 0, 0, "3.0.0"), "WHISPER", d)
	has(d, "ask.refused i-am-closed")
	d.W.Drive.SetOpen(true) w:advance(2)
	local mine = d.W.incoming
	for i = 1, 60 do mine[i] = { id = "x" .. i, buyerKey = "r" .. i, buyer = "R" .. i } end
	w:inject(DAN, W.Encode("R", W.NewRideId(), HOME, 10000, 0, 0, "3.0.0"), "WHISPER", d)
	has(d, "ask.refused too-many-requests-at-once")
	for i = #mine, 1, -1 do mine[i] = nil end
	for i = 1, 30 do w:inject(DAN, W.Encode("R", W.NewRideId(), HOME, 10000, 0, 0, "3.0.0"), "WHISPER", d) end
	has(d, "ask.refused asked-too-often")
end)

test("log reason: the ring of the alert character has nobody to go to", function()
	local s = crew()
	local c, D = s.cl[ANA], s.D[ANA]
	local function ring(want)
		D.Ring("a rider asks", true) s.w:advance(3)
		has(c, "bell.dropped " .. want)
	end
	D.SetOpen(true)
	D.BellForget() c.W.db.drive.bell.name = ANA ring("nobody-to-ring") -- (this very window)
	D.BellSet("Gus Fox") s.w:advance(2)
	c.W.db.blockedBuild[c.W.Build()] = { bell = true } ring("game-refuses-its-whispers")
	c.W.RetryBlocked()
	c.W.Try("comm", function() c:fire("ADDON_ACTION_BLOCKED", "Wuber", "UNKNOWN()") end) ring("game-refuses-crew-messages")
	c.W.RetryBlocked()
	c:fire("CHAT_MSG_SYSTEM", (c.env.ERR_CHAT_PLAYER_NOT_FOUND_S or "No player named '%s' is currently playing."):format("Gus Fox"))
	ring("alert-character-is-offline")
end)

test("log reason: what only the crew heard, and who is asked twice in vain", function()
	local s = crew()
	local c, D = s.cl[ANA], s.D[ANA]
	D.SetOpen(true) s.w:advance(2)
	D.CREW_ASKS = 0
	D.Apply("ASK", key(DEE), "Gus Fox", "relay") has(c, "ask.only-listed heard-by-a-crew-window-only")
	D.CREW_ASKS, D.CREW_INVITES = 8, 1
	D.Apply("ASK", key(DEE), "Pia Lund", "relay") s.w:advance(4)
	D.Remove(D.Find("Pia Lund"), "drop") s.w:advance(2)
	D.Apply("ASK", key(DEE), "Pia Lund", "relay") has(c, "ask.only-listed invited-twice-in-5-minutes")
	c.env.IsInInstance = function() return true, "party" end -- stub: inside a dungeon
	s.w:advance(12)
	D.Apply("ASK", key(DEE), "Leo Hart", "public") has(c, "ask.refused waits-instance")
	-- a crew window that is not marked as mine invites me into its group
	s = crew({ lead = false })
	s.cl[ANA]:fire("PARTY_INVITE_REQUEST", BEA) has(s.cl[ANA], "crew.invite waits-for-a-click")
end)

test("log reason: the lead is handed over, or the game does not do it", function()
	local s = crew()
	local c, D = s.cl[ANA], s.D[ANA]
	local info = c.env.C_PartyInfo
	local to = D.LeadTarget
	D.LeadTarget = function() return "party1", BEA end -- stub: Bea's window should lead
	info.PromoteToLeader = function() end
	eq(D.HandLead(true), BEA) has(c, "crew.lead handed-over")
	info.PromoteToLeader = function() error("no") end
	eq(D.HandLead(true), nil) has(c, "crew.lead could-not-be-handed-over")
	D.LeadTarget = to
end)

test("log reason: gold that came before they left counts when they are back; and who left owing had paid after all", function()
	local s = crew()
	local c, D = s.cl[ANA], s.D[ANA]
	D.SetOpen(true) s.w:advance(2)
	D.Request(DAN, "whisper", "summon to Undercity pls") s.w:advance(12)
	local r = D.Find(DAN)
	r.paid, r.price = 10000, 10000
	D.owing[key(DAN)] = { c = r, at = 0, grace = 0 }
	D.OwingTick(s.w.time) has(c, "pay.owing paid-after-all")
end)

test("log reason: a rider calls off while the summon is under way; an old request of theirs", function()
	local w, d, r = pair()
	r.W.RequestRide(key(ANA)) w:advance(12)
	local row = d.W.Drive.Find(DAN)
	eq(row and row.state, "joined")
	row.state = "summoning" row.castAt = w.time
	w:inject(DAN, r.W.Encode("C", r.W.ride.id), "WHISPER", d) has(d, "ride.cancelled but-the-summon-has-begun")
	-- closed now: their request comes once more
	d.W.Drive.SetOpen(false)
	w:inject(DAN, r.W.Encode("R", r.W.NewRideId(), HOME, 10000, 0, 0, "3.0.0"), "WHISPER", d)
	has(d, "ask.kept invited-before-i-closed")
end)

test("log reason: a whisper that is not sent, because their name bounced a moment ago", function()
	local w, _, r = pair()
	local W = r.W
	W.SendTo("Zed Quill", "Q", "x") w:advance(5)
	r:fire("CHAT_MSG_SYSTEM", "No player named 'Zed Quill' is currently playing.") w:advance(1)
	eq(W.SendTo("Zed Quill", "Q", "x"), false)
	has(r, "msg.unsent their-name-bounced-a-moment-ago")
end)

test("log reason: a click on the button that had just changed does nothing", function()
	local w, d = pair()
	local D = d.W.Drive
	local plan, who = D.Plan, DAN
	D.Plan = function() -- stub: a rider is up
		return { marks = { { kind = "cast", c = { name = who, key = key(who) } } }, color = "blue", title = "Summon " .. who, type = "macro", macrotext = "/say x" }
	end
	d.W.Fire("DRIVE") w:advance(2)
	who = EVE -- (the first one left in this very moment)
	d:click(D.button) D.Plan = plan -- direct-click: the plan is a stub, the button may stand anywhere
	has(d, "button.clicked it-had-just-changed-so-nothing")
end)

test("log reason: an offer's card goes in a fight and comes back after it", function()
	local s = crew({ alone = ANA })
	s.D[ANA].OfferCrew(BEA) s.w:advance(6)
	local b = s.cl[BEA]
	has(b, "offer.card on-the-screen")
	s.w:enterCombat(b) s.w:advance(2) has(b, "offer.card put-away-by-a-fight-or-film")
	s.w:leaveCombat(b) s.w:advance(6) has(b, "offer.card back-on-the-screen")
end)

test("log reason: their next line right after they called off; a place none of my Warlocks stands at", function()
	local w, d, r = pair()
	r.W.RequestRide(key(ANA)) w:advance(3)
	local D = d.W.Drive
	w:inject(DAN, r.W.Encode("C", r.W.ride.id), "WHISPER", d) w:advance(2)
	eq(D.Request(DAN, "whisper", "summon to Undercity pls"), nil) has(d, "ask.refused cancelled-or-declined-a-moment-ago")
	local route = D.Route
	D.Route = function(c) c.dest = "Ratchet" return "elsewhere" end -- stub: two places open, neither is theirs
	eq(D.Request(EVE, "whisper", "summon to Undercity pls"), nil) has(d, "ask.only-listed no-station-of-mine-goes-there")
	D.Route = route
end)

test("log reason: a card that waited its whole time for a free screen", function()
	local w, d = pair({ open = false })
	local UI = d.W.UI
	local may = UI.MayOpen
	UI.MayOpen = function() return false, "map" end -- stub: the map stays open
	UI.WhenMayOpen("recap", function() end, { max = 3 }) w:advance(6)
	UI.MayOpen = may
	has(d, "card.waits recap-because-map") has(d, "card.given-up recap")
end)

test("log reason: raid summons: who may ask, who takes whom, and how it ends", function()
	local s = crew()
	local c, D = s.cl[ANA], s.D[ANA]
	for i = 1, 3 do s.w:addBot("Raider N" .. ("abc"):sub(i, i), { spot = FAR, class = "ROGUE" }) end
	s.w:group({ ANA, BEA, DEE, "Raider Na", "Raider Nb", "Raider Nc" }) s.w:advance(3)
	D.SetMode("raid") D.SetRaidRun(true) s.w:advance(3)
	D.RaidApply("RA", key(ANA), true, "Nobody Here", nil, nil, s.w.time) has(c, "raid.asked not-in-the-group")
	D.RaidApply("RA", key(ANA), true, DEE, nil, nil, s.w.time) has(c, "raid.asked is-crew-so-no-rider")
	for _, n in ipairs({ "Raider Na", "Raider Nb" }) do D.RaidApply("RA", key(ANA), true, n, nil, nil, s.w.time) end
	D.RaidApply("CAST", key(BEA), false, "Raider Na", nil, nil, s.w.time)
	D.RaidApply("CAST", key(ANA), true, "Raider Na", nil, nil, s.w.time) has(c, "raid.claim two-took-the-same-rider")
	D.RaidApply("RD", key(ANA), true, "Raider Na", "here", nil, s.w.time) has(c, "raid.off is-here")
	D.RaidApply("RD", key(ANA), true, "Raider Nb", "gaveup", nil, s.w.time) has(c, "raid.off too-many-tries")
	-- the captain goes: his crew's window keeps no queue for nobody
	local b = s.cl[BEA]
	s.w:leave(ANA)
	s.w:player(BEA).group.leader = "Raider Na" s.w:advance(1)
	for _ = 1, 9 do s.D[BEA].RaidTick(s.w.time) s.w:advance(1) end
	has(b, "raid.run off-because-the-captain-left")
end)

test("log reason: a request that nobody answers runs out", function()
	local w, d, r = pair()
	d.W.Drive.ENGINE.onRequest = function() end -- stub: their Wuber never answers
	ok(r.W.RequestRide(key(ANA))) w:advance(120)
	has(r, "myride.timeout no-reason-given")
end)

test("log reason: a whisper to a seller that may not go yet, and an invite with that switch off", function()
	local w, _, r = pair()
	local Heard = r.W.Heard
	eq(Heard.Whisper("nobody known"), nil) has(r, "seller.whisper not-now-gone")
	r.W.db.acceptSeller = true
	w:chatFrom(EVE, "WTS summon to Undercity 1g", "CHANNEL", "Trade") w:advance(1)
	Heard.Whispered(key(EVE))
	r.W.db.acceptSeller = false -- (as another window of the account may have left it)
	r:fire("PARTY_INVITE_REQUEST", EVE) has(r, "seller.invite accepting-by-itself-is-off")
end)

test("log reason: my cast at somebody who is on no list; a second portal the game does not allow", function()
	local s = crew()
	local c, D = s.cl[ANA], s.D[ANA]
	D.SetOpen(true) s.w:advance(2)
	s.w:addBot("Raider Na", { spot = FAR }) s.w:group({ ANA, BEA, DEE, "Raider Na" }) s.w:advance(2)
	if D.Find("Raider Na") then D.Remove(D.Find("Raider Na"), "drop") end
	s.w:player(ANA).target = s.w:player("Raider Na")
	s.w:cast(c, "Ritual of Summoning") s.w:advance(1)
	has(c, "summon.cast at-nobody-on-my-list")
	-- Bea's portal is up as mine is pressed, and the game says no
	s = crew()
	c, D = s.cl[ANA], s.D[ANA]
	D.SetOpen(true) s.w:advance(2)
	s.w:addBot("Raider Na", { spot = FAR }) s.w:group({ ANA, BEA, DEE, "Raider Na" }) s.w:advance(2)
	D.Request(DAN, "whisper", "summon to Undercity pls") s.w:advance(1)
	local row = D.Find(DAN)
	row.state, row.caster, row.castAt = "summoning", key(BEA), s.w.time
	D.castIntent = { name = "Raider Na", at = c.env.GetTime() }
	c:fire("UNIT_SPELLCAST_FAILED", "player", "Cast-77", s.w:spellId())
	has(c, "summon.failed game-refused-while-another-portal-is-up")
end)

test("log reason: a message overtaken by a newer one of the same driver", function()
	local w, d, r = pair()
	-- a beacon that carries the outbox's order number n (field 26)
	local function beacon(n)
		local s, fields = d.W.Encode("D", "Undercity", 1458, 500, 500, 10000, ANA, "open", 1, 4, "H", "2.9.13", "", 0, 1, "", 1), 0
		for _ in s:gmatch("~") do fields = fields + 1 end
		return s .. ("~"):rep(27 - fields) .. n
	end
	w:inject(ANA, beacon(9), "CHANNEL") w:advance(1)
	w:inject(ANA, beacon(8), "CHANNEL") has(r, "msg.dropped older-than-what-i-heard-from-them")
end)

local E = dofile(T.dir .. "/eats/lib.lua")(T)
test("log reason: food: an order that can't be taken, comes too late, or a Mage who is paused", function()
	local w = T.newWorld()
	local m = E.mage(w, ANA, { level = 60 })
	local b = T.rider(w, DAN, { spot = "Orgrimmar", money = 1000000, class = "WARRIOR" })
	T.settle(w)
	m:setBag(5350, 60) m:setBag(5349, 40)
	local Em, Eb = m.W.Eats, b.W.Eats
	eq(Em.AcceptOrder("nosuch"), false) has(m, "eats.not-accepted no-such-order")
	w:enterCombat(m) eq(Em.AcceptOrder("nosuch"), false) w:leaveCombat(m) has(m, "eats.not-accepted in-a-fight")
	Em.SignUp() Em.SetDelivering(true) w:advance(3)
	-- the answer finds no way out; then it does, but the buyer had given up meanwhile
	local rows = { { item = "w", stacks = 1 } }
	local id = Eb.PlaceOrder(key(ANA), rows) w:advance(2)
	ok(type(id) == "string", "the order went out")
	local send = Em.Send
	Em.Send = function(to, sub, ...) if sub == "a" then return false end return send(to, sub, ...) end -- stub: the line is down
	eq(Em.AcceptOrder(id), false) has(m, "eats.not-accepted the-answer-could-not-be-sent")
	Em.Send = send
	Eb.CancelOrder(id) -- (its x is still under way as she accepts)
	send(DAN, "a", { id = id }) w:advance(2) has(b, "eats.order-accepted too-late-it-was-cancelled")
	-- asked again: her row goes at once, to come back with her answer
	ok(Eb.ForgetCourier(key(ANA), 0)) has(b, "eats.mage-off asked-again")
	-- the buyer is in somebody else's group as the invite comes
	w:advance(90)
	id = Eb.PlaceOrder(key(ANA), rows)
	w:addBot(EVE, { spot = "Orgrimmar" }) w:group({ EVE, DAN }) w:advance(2)
	if id then Em.AcceptOrder(id) w:advance(1) end
	b:fire("PARTY_INVITE_REQUEST", ANA) has(b, "eats.invite-not-taken i-am-in-a-group")
	-- paused: asked by somebody new
	Em.PauseReason = function() return "combat" end -- stub: she is busy
	w:inject(DAN, b.W.Encode("E", b.W.Eats.PROTO, "a", "H"), "WHISPER", m) w:advance(1)
	has(m, "eats.asked-me but-i-am-paused")
	-- a trade window that is closed again
	w, m, b, id = E.accepted({ world = {}, rows = rows })
	ok(id ~= nil)
	w:openTrade(m, b) w:advance(0.5) w:tradeAccept(m) w:advance(0.1) w:tradeCancel(m) w:advance(8)
	has(m, "eats.trade-not-proven cancelled")
end)

test("log reason: a guild ride on the house: no guild list yet, known only after they left, and a yes that names a fare", function()
	local G = dofile(T.dir .. "/v3_guild_rides/lib.lua")(T)
	-- the driver's game has no guild list: "for 0g" waits, and the report's verdict says for what
	local s = G.scene({ roster = "late" })
	s.w:botWhisper(G.DAN, s.d, "WTB summon to Undercity for 0g")
	s.w:advance(2)
	has(s.d, "ask.held for-0g-and-no-guild-list-yet")
	local verdict = s.d.W.UI.Bug.Report():match("Verdict:\n(.-)\n\n") or s.d.W.UI.Bug.Report()
	ok(verdict:find("rider1 asked for a ride at 0g and gets no answer: the game has not given Wuber the guild list yet", 1, true), verdict:sub(1, 600))
	T.clean(s.w)
	-- the list comes just after they left owing
	s = G.scene({ roster = "late", wuber = true })
	G.ride(s)
	G.leave(s, G.DAN, 0.5)
	s.load()
	s.w:advance(5)
	has(s.d, "pay.owing a-guild-ride-on-the-house-after-all")
	T.clean(s.w)
	-- why a ride is not on the house: no list yet, and somebody of another guild
	s = G.scene({ roster = "late", wuber = true })
	G.join(s)
	has(s.d, "pay.guild-ride no-the-game-has-no-guild-list-yet")
	T.clean(s.w)
	s = G.scene({ guild = G.OTHER, wuber = true })
	G.join(s)
	has(s.d, "pay.guild-ride no-not-in-my-guild")
	T.clean(s.w)
	-- the rider's side: a yes at a fare, after a click that promised none, and one dearer than the click said
	s = G.scene({ wuber = true })
	local W = s.r.W
	s.d.W.Drive.SetOpt("autoInvite", false)
	s.d.W.AcceptRequest, s.d.W.SendGift = function() end, function() end -- stub: the driver is not at the keyboard
	local function yes(copper, house)
		ok(W.Booking.Start(G.HOME, G.FARE, house), "asked")
		s.w:advance(1)
		if house then W.drivers[key(G.LOCK)].guildHouse = nil end -- (their newest sign says so)
		s.d.W.SendTo(G.DAN, "A", W.ride.id, copper, G.HOME)
		s.w:advance(1)
		ok(not (W.ride and W.ride.state == "accepted"), "not taken")
		if W.Booking.Cancel then W.Booking.Cancel() end
		s.w:advance(70)
	end
	yes(G.FARE, key(G.LOCK))
	has(s.r, "myride.no yes-but-not-on-the-house-any-more")
	yes(G.FARE + 10000)
	has(s.r, "myride.no yes-but-dearer-than-i-asked-for")
	T.clean(s.w)
end)

test("log reason: another Warlock of my driver's crew invites me", function()
	local w, _, r = pair()
	local W = r.W
	answers(r, 0)
	W.RequestRide(key(ANA)) w:advance(1)
	W.ride.crew = { key(EVE) }
	w:addBot(EVE, { spot = FAR })
	w:player(DAN).pendingInvite = w:player(EVE)
	w:showInvite(w:player(DAN)) has(r, "group.invite from-their-crew")
end)

test("log reason: a driver who is kept off the list: the log says no more than that", function()
	local w, d, r = pair()
	local W = r.W
	W.IsHidden, W.HiddenByMe = function(k) return k == key(ANA) end, function() return false end -- stub: kept aside, not by me
	d.W.SendBeacon(true) w:advance(40)
	has(r, "driver.left-out not-shown-here")
	eq((said(r, "driver.left-out not-shown-here") or {}).who or "", "", "and the log names nobody")
end)

test("log reason: a driver I hide, and show again", function()
	local w, _, r = pair()
	r.W.HideDriver(key(ANA)) has(r, "driver.hidden by-my-click")
	r.W.HideDriver(key(ANA), false) has(r, "driver.hidden shown-again")
	T.clean(w)
end)

test("log reason: a driver of the other faction, and their next word within the half hour", function()
	local w, d, r = pair()
	local beacon = d.W.Encode("D", "Ironforge", 1455, 500, 500, 10000, EVE, "open", 1, 4, "A", "2.9.13", "", 0, 1, "", 1)
	w:inject(EVE, beacon, "CHANNEL") w:advance(1) has(r, "driver.left-out other-faction")
	w:inject(EVE, beacon, "CHANNEL") w:advance(1) has(r, "driver.left-out turned-away-in-the-last-half-hour")
	T.clean(w)
end)
