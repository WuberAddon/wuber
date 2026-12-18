-- The 17 Dec 2026 stream night, replayed in the fake game so it cannot happen again unnoticed.
-- What happened live (2.7.2): a Horde Warlock drove from Thunder Bluff with two clickers in the group. The character's saved
-- chat channel list had lost General, Trade and Services (only two old test channels were left, at /7 and /8), so Wuber's
-- names took /1 and /2. After a /reload Wuber spoke on the old WuberNet instead of the faction's WuberRideH, and riders saw
-- the driver as "Group full" and not under "Open now".
-- This file checks what each PLAYER sees after that night's /reload, with a rider and a second driver in other zones:
--   1. from the moment the rider opens Wuber nothing on her list says "Group full", and with "Open now" on the driver is
--      under it whenever her list has the driver open;
--   2. the rider can book the driver (Request on the driver's card) and the driver takes the ride;
--   3. the driver's Wuber speaks on the faction channel (WuberRideH), never on WuberNet;
--   4. Wuber gives /1 and /2 back after the /reload, and General, Trade and Services hold /1, /2 and /3 once the game
--      offers them;
--   5. no Wuber window leaves a channel that is not Wuber's own.
-- Each check is its own test on the same scene, so a failure names the check. Older versions: run this file in a worktree
-- of the tag (it must fail there; the PR says which checks do).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local DRIVER, RIDER, DRIVER2 = T.ANITA, T.TESTCHAR, T.BOB
local CLICK1, CLICK2 = "Kip Click", "Lou Click"
local GAME = { "General", "Trade", "Services" }

-- (the scene's seed; WUBER_REPLAY_SEED=n runs another, for a sweep of seeds 1 to 12 with this PC's and the hosted runners'
-- random numbers before a push)
local SEED = tonumber(os.getenv("WUBER_REPLAY_SEED")) or 17

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function describe(c)
	local parts = {}
	for _, ch in ipairs(c.player.channels) do parts[#parts + 1] = ch.index .. "." .. ch.name end
	return table.concat(parts, " ")
end

local function indexIn(c, name)
	for _, ch in ipairs(c.player.channels) do
		if ch.name:lower() == name:lower() then return ch.index end
	end
	return nil
end

-- Wuber's own channel names: WuberNet and the names of either faction's walk (Net.Channels.isName).
local function wuberOwns(c, name)
	local s = tostring(name or ""):lower():gsub("^%d+%.%s*", "")
	if s == "wubernet" then return true end
	local C = c.W.Mod("Net.Channels")
	return type(C.isName) == "function" and C.isName(s) == true
end

-- Every LeaveChannelByName a window makes, by name (into one list for the whole scene).
local function spyLeaves(c, into)
	local orig = c.env.LeaveChannelByName
	c.env.LeaveChannelByName = function(n, ...)
		into[#into + 1] = { who = c.player.name, name = tostring(n), owned = wuberOwns(c, n), at = c.world.time }
		return orig(n, ...)
	end
end

local function faction(c) return c.W.Mod("Net.Channels").Name(1) end

-- The scene, up to a minute and a half after the driver's /reload. Returns a table with the world and every window.
local function scene()
	local s = { leaves = {} }
	local w = T.newWorld({ seed = SEED })
	-- (the channels as on WoW Forever: the walk of faction names, the bridge's slots, the game's limit of 20)
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	s.w = w
	-- the driver: a Horde Warlock in Thunder Bluff with two clickers saved as crew; a fresh login whose saved channel
	-- list lost General, Trade and Services (only two old test channels left, at /7 and /8)
	local chars = { [key(DRIVER)] = { captain = "", wizard = true,
		crew = { { name = CLICK1, role = "lock", app = false }, { name = CLICK2, role = "lock", app = false } } } }
	local d = w:addClient(DRIVER, { spot = "Thunder Bluff", class = "WARLOCK", faction = "Horde", channels = 0, crewRule = true,
		allowMissing = not T.HAVE_UI, saved = { Wuber = { chars = chars } } })
	if d.W.Char then d.W.Char().frontDoor = true end
	d.player.channels = { { index = 7, name = "WuberSlotA" }, { index = 8, name = "WuberProbe8" } }
	spyLeaves(d, s.leaves)
	for _, n in ipairs({ CLICK1, CLICK2 }) do w:addBot(n, { spot = "Thunder Bluff", class = "WARLOCK", faction = "Horde" }) end
	w:group({ DRIVER, CLICK1, CLICK2 })
	-- the rider in Orgrimmar and a second driver in Undercity: ordinary logins (General and Trade in their lists)
	local r = T.rider(w, RIDER, { spot = "Orgrimmar", faction = "Horde" })
	spyLeaves(r, s.leaves)
	local d2 = T.driver(w, DRIVER2, { spot = "Undercity", faction = "Horde" })
	spyLeaves(d2, s.leaves)
	T.settle(w, 20)
	T.goOnline(d)
	T.goOnline(d2)
	-- the evening before the /reload
	w:advance(120)
	s.before = describe(d)
	-- the list as the game kept it through that night's /reload (the maintainer's window): Wuber's faction name at /1, the
	-- bridge's WuberNet at /2, the two old test channels; no General, no Trade, no Services
	d.player.channels = { { index = 1, name = faction(d) }, { index = 2, name = "WuberNet" }, { index = 7, name = "WuberSlotA" },
		{ index = 8, name = "WuberProbe8" } }
	for _, n in ipairs({ faction(d), "WuberNet" }) do w:setChannelOwner(n, nil) end
	-- (as in the game: a leave shows a moment later)
	w.leaveLag = 0.5
	-- the /reload
	local dr = w:reload(d)
	spyLeaves(dr, s.leaves)
	s.reloadAt = w.time
	s.d, s.r, s.d2 = dr, r, d2
	-- the speaker after the /reload, every half second for the first 40 s; and what holds /1 and /2 while General and
	-- Trade are not back (from 10 s on: the game's numbers are theirs)
	s.channelSeen, s.heldLow = {}, nil
	local function look()
		if w.time - s.reloadAt >= 10 and not s.heldLow then
			for _, ch in ipairs(dr.player.channels) do
				if ch.index <= 2 and wuberOwns(dr, ch.name) then
					s.heldLow = string.format("%.1f s after the /reload: %s holds /%d (%s)", w.time - s.reloadAt, ch.name, ch.index, describe(dr))
				end
			end
		end
		local name = dr.W.CHANNEL
		s.channelSeen[#s.channelSeen + 1] = string.format("%.1f %s (%s)", w.time - s.reloadAt, tostring(name), describe(dr))
		if tostring(name):lower() == "wubernet" and not s.onOld then s.onOld = s.channelSeen[#s.channelSeen] end
	end
	look()
	for _ = 1, 80 do
		w:advance(0.5)
		look()
	end
	-- (a /reload keeps the driver open as before it; if it did not, the streamer opened again, as a player would)
	if not (dr.W.Drive.IsOpen and dr.W.Drive.IsOpen()) then
		s.reopened = true
		T.goOnline(dr)
	end
	-- the game offers General, Trade and Services again (the player enters the city's channels again)
	s.offered = {}
	for i, g in ipairs(GAME) do s.offered[g] = w:gameChannelArrives(dr, g, i) end
	dr:fire("ZONE_CHANGED_NEW_AREA")
	for _ = 1, 10 do
		w:advance(5)
		local name = dr.W.CHANNEL
		if tostring(name):lower() == "wubernet" and not s.onOld then
			s.onOld = string.format("%.1f WuberNet (%s)", w.time - s.reloadAt, describe(dr))
		end
	end
	return s
end

local function rows(r)
	local out = {}
	for k, c in pairs(r.W.UI.state.cards or {}) do
		if c.IsShown and c:IsShown() and not c.off then out[#out + 1] = k end
	end
	table.sort(out)
	return out
end

local function shownWith(c, word)
	local out = {}
	for _, t in ipairs(c:visibleTexts()) do
		if type(t) == "string" and t:find(word, 1, true) then out[#out + 1] = t end
	end
	return out
end

-- The rider's window on Home, the tip card closed.
local function riderHome(s)
	local w, r = s.w, s.r
	r.W.UI.Toggle(true)
	w:advance(3)
	if r.W.UI.EndCoach then r.W.UI.EndCoach() end
	w:advance(1)
	r.W.UI.Show("home")
	w:advance(3)
	if r.W.UI.Refresh then r.W.UI.Refresh(true) end
	w:advance(2)
end

-- The rider opens Wuber after the driver's /reload and looks at her list every half second for 20 s: from the first
-- moment, a row that says "Group full" is a driver she is told not to book (that night: every row she was told of).
test("stream night replay: from the moment the rider opens Wuber, nothing on her list says Group full", function()
	local s = scene()
	local w, r = s.w, s.r
	local dk = key(DRIVER)
	r.W.UI.Toggle(true)
	local first, listed
	for i = 1, 40 do
		w:advance(0.5)
		if r.W.drivers[dk] then listed = true end
		local gf = shownWith(r, "roup full")
		if #gf > 0 and not first then
			local x = r.W.drivers[dk]
			first = string.format("%.1f s after opening: %s (the driver's row: told=%s seats=%s)", i * 0.5, table.concat(gf, " | "),
				tostring(x and x.told), tostring(x and x.seats))
		end
	end
	ok(listed, "the reloaded driver is on the rider's list (driver's channels: " .. describe(s.d) .. ")")
	ok(first == nil, "something on the rider's screen said Group full: " .. tostring(first))
	T.clean(w)
end)

-- The rider turns Open now on as soon as the chip shows: from then on, the driver is under it whenever her list has her open.
test("stream night replay: with Open now on, the reloaded Thunder Bluff driver is under it whenever the list has her open", function()
	local s = scene()
	local w, r = s.w, s.r
	local dk = key(DRIVER)
	r.W.db.listButtons = true -- (2.8.1) the Sort and Open now chips are off by default: Settings, Riding turns them on
	r.W.UI.Toggle(true)
	w:advance(0.5)
	if r.W.UI.EndCoach then r.W.UI.EndCoach() end
	local on, missing, before = false, nil, false
	for i = 1, 60 do
		w:advance(0.5)
		if not on and #r:findText("Open now", false, true) > 0 then
			r:clickText("Open now")
			on = true
		elseif on then
			local x = r.W.drivers[dk]
			local open = x ~= nil and x.state == "open"
			-- (a row listed open since the last look must be drawn: one half second for the list to redraw)
			if open and before and not missing then
				local shown = table.concat(rows(r), ",")
				if not shown:find(dk, 1, true) then
					missing = string.format("%.1f s after opening: not under Open now (told=%s seats=%s; shown: %s)", i * 0.5,
						tostring(x.told), tostring(x.seats), shown)
				end
			end
			before = open
		end
	end
	ok(on, "control: the Open now chip showed and was clicked (" .. T.list(r:visibleTexts()):sub(1, 300) .. ")")
	ok(missing == nil, "the driver was left out of Open now: " .. tostring(missing))
	local shown = table.concat(rows(r), ",")
	ok(shown:find(dk, 1, true) ~= nil, "the driver is under Open now at the end (shown: " .. shown .. ")")
	ok(shown:find(key(DRIVER2), 1, true) ~= nil, "control: the second driver is under Open now too (" .. shown .. ")")
	eq(table.concat(shownWith(r, "roup full"), " | "), "", "nothing says Group full under Open now")
	T.clean(w)
end)

test("stream night replay: the rider books the reloaded driver with Request and the driver takes the ride", function()
	local s = scene()
	local w, r, d = s.w, s.r, s.d
	riderHome(s)
	T.requestVia(r, key(DRIVER))
	w:advance(10)
	ok(r.W.ride ~= nil, "the rider has a ride going (" .. T.list(r:visibleTexts()):sub(1, 300) .. ")")
	eq(r.W.ride and key(r.W.ride.driver or r.W.ride.key or r.W.ride.driverKey or ""), key(DRIVER), "with the Thunder Bluff driver")
	local c = d.W.Drive.customers and d.W.Drive.customers[key(RIDER)]
	ok(c ~= nil, "the driver's Wuber has the rider")
	ok(c and c.state ~= "lead" and c.state ~= "done", "and took the ride (state " .. tostring(c and c.state) .. ")")
	T.clean(w)
end)

test("stream night replay: after the /reload the driver's Wuber speaks on WuberRideH, never on WuberNet", function()
	local s = scene()
	local w, d = s.w, s.d
	-- (a driver's D goes on the channel every NETK.BEACON_EVERY s, about a minute, and 2.7.3 on waits up to 75 s after a
	-- login or /reload for General and Trade before it joins: three more minutes give her adverts room to go out)
	for _ = 1, 36 do
		w:advance(5)
		if tostring(d.W.CHANNEL):lower() == "wubernet" and not s.onOld then
			s.onOld = string.format("%.1f WuberNet (%s)", w.time - s.reloadAt, describe(d))
		end
	end
	eq(faction(d), "WuberRideH", "control: the Horde faction's first name")
	ok(s.onOld == nil, "Wuber's channel was WuberNet after the /reload: " .. tostring(s.onOld) .. " (before: " .. s.before .. ")")
	eq(d.W.CHANNEL, "WuberRideH", "Wuber's channel at the end (" .. describe(d) .. ")")
	eq(d.W.ChannelIndex(), indexIn(d, "WuberRideH"), "the number Wuber speaks on is WuberRideH's (" .. describe(d) .. ")")
	local onFaction, onOld, sends = 0, {}, {}
	for _, e in ipairs(w.addonLog) do
		if e.from == DRIVER and e.chatType == "CHANNEL" and e.at >= s.reloadAt then
			sends[#sends + 1] = string.format("%.0f %s %s r=%s", e.at - s.reloadAt, tostring(e.channel or e.target), e.text:sub(1, 2), tostring(e.result))
		end
		if e.from == DRIVER and e.chatType == "CHANNEL" and e.at >= s.reloadAt and e.result == 0 then
			local ch = tostring(e.channel or ""):lower()
			if ch == "wuberrideh" then onFaction = onFaction + 1 end
			if ch == "wubernet" then onOld[#onOld + 1] = string.format("%.1f %s", e.at - s.reloadAt, e.text:sub(1, 20)) end
		end
	end
	eq(table.concat(onOld, " | "), "", "nothing sent on WuberNet after the /reload")
	ok(onFaction > 0, "the open driver's adverts went out on WuberRideH in the 4.5 minutes after the /reload (" .. onFaction .. "; her channel sends: "
		.. table.concat(sends, ", ") .. "; list: " .. describe(d) .. "; open: " .. tostring(d.W.Drive.IsOpen and d.W.Drive.IsOpen()) .. ")")
	T.clean(w)
end)

test("stream night replay: General, Trade and Services get /1, /2 and /3 back once the game offers them", function()
	local s = scene()
	local d = s.d
	ok(s.heldLow == nil, "/1 and /2 are kept free for General and Trade: " .. tostring(s.heldLow))
	for i, g in ipairs(GAME) do
		eq(indexIn(d, g), i, g .. " holds /" .. i .. " (offered at /" .. tostring(s.offered[g]) .. "; list: " .. describe(d) .. ")")
	end
	ok((d.W.ChannelIndex() or 0) > 3, "Wuber's channel is after them (" .. describe(d) .. ")")
	ok(d.W.OnNetwork(), "the driver is on the network (" .. describe(d) .. ")")
	T.clean(s.w)
end)

test("stream night replay: no Wuber window leaves a channel that is not Wuber's own", function()
	local s = scene()
	local bad = {}
	for _, l in ipairs(s.leaves) do
		if not l.owned then bad[#bad + 1] = l.who .. " left " .. l.name end
	end
	eq(table.concat(bad, " | "), "", "leaves of channels Wuber does not own")
	-- the player's own old channels are still there
	for _, n in ipairs({ "WuberSlotA", "WuberProbe8" }) do
		ok(indexIn(s.d, n) ~= nil, n .. " (the player's own old channel) is still in the list (" .. describe(s.d) .. ")")
	end
	for _, c in ipairs({ s.r, s.d2 }) do
		for _, g in ipairs({ "General", "Trade" }) do
			ok(indexIn(c, g) ~= nil, c.player.name .. ": " .. g .. " is still in the list (" .. describe(c) .. ")")
		end
	end
	T.clean(s.w)
end)
