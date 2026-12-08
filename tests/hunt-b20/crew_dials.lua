-- Crew-rule dials and situations for tests/hunt-b20 (loaded by tests/hunt-b20/init.lua).
-- Covers the five crew-rule flows:
--   (a) driver pauses (manual Pause/Resume, crew Warlock pause, AFK, flight, instance)
--   (b) crew leaves and returns (leaving the group, disconnecting offline in the group, rejoining, reconnecting, closed short)
--   (c) group full (party capped at MaxGroup=5 with 0 seats, 5-player party converting to a 10-player raid)
--   (d) rider booked while paused (whisper, public chat, Wuber app request)
--   (e) /reload mid-state (after reaching the crew/pause/full/booked state)
-- When crew_setup = "off" (the default), nothing in the world is altered so upstream promises behave unchanged.

return function(Hunt)
	local MATE_POOL = { "Tess Ward", "Bram Holt", "Cora Dean" }
	local FILLER_POOL = { "Zoe Grant", "Leo Vance", "Mila Ross", "Owen Hart" }
	local BOOKER_NAME = "Nora Bell"

	local function key(n) return (tostring(n):lower():gsub("[%s%-]+", " ")) end

	local function waitFor(ctx, pred, max, step)
		step = step or 0.25
		local t = 0
		while not pred() do
			if t >= max then return false end
			ctx:advance(step)
			t = t + step
		end
		return true
	end

	local function freeFrom(ctx, pool)
		for _, n in ipairs(pool) do
			if key(n) ~= key(ctx.name) and not (ctx.w and ctx.w:player(n)) then return n end
		end
		error("crew_dials: no free character name left in pool")
	end

	local function spotOf(p)
		if p and p.mapID then
			return { mapID = p.mapID, x = p.x, y = p.y, zone = p.zone, sub = p.subZone }
		end
		return "Ratchet"
	end

	local function shopClient(ctx)
		local tm = ctx.facts and ctx.facts.team
		if tm and tm.service and ctx.w then
			local c = ctx.w:clientOf(tm.service)
			if c then return c end
		end
		if ctx.peers and ctx.peers.captain then return ctx.peers.captain end
		return ctx.me
	end

	local function casterClient(ctx)
		local tm = ctx.facts and ctx.facts.team
		if tm and tm.caster and ctx.w then
			local c = ctx.w:clientOf(tm.caster)
			if c then return c end
		end
		return shopClient(ctx)
	end

	-- Installs reload-persistent crewRule and AFK/taxi hooks on a client (and on ctx.loginOpts for ctx.me).
	local function installHooks(ctx, c)
		if not c then return end
		c.crewRule = true
		local st = ctx.facts.crewHooks
		if not st then
			st = { afk = {}, taxi = {} }
			ctx.facts.crewHooks = st
		end
		local ck = key(c.player.name)
		c.env.UnitIsAFK = function(unit)
			if (unit == nil or unit == "player") and st.afk[ck] == true then return true end
			return false
		end
		c.env.UnitOnTaxi = function(unit)
			if (unit == nil or unit == "player") and st.taxi[ck] == true then return true end
			return false
		end
	end

	local function ensureReloadHooks(ctx)
		if ctx.facts._b20LoginHooked or not ctx.loginOpts then return end
		ctx.facts._b20LoginHooked = true
		ctx.loginOpts.crewRule = true
		local prev = ctx.loginOpts.prepare
		ctx.loginOpts.prepare = function(env, client)
			if prev then prev(env, client) end
			local st = ctx.facts and ctx.facts.crewHooks
			local ck = key(client.player and client.player.name or ctx.name)
			env.UnitIsAFK = function(unit)
				if (unit == nil or unit == "player") and st and st.afk[ck] == true then return true end
				return false
			end
			env.UnitOnTaxi = function(unit)
				if (unit == nil or unit == "player") and st and st.taxi[ck] == true then return true end
				return false
			end
		end
	end

	local function joinWuberCrew(ctx, cap, mem)
		local capName, memName = cap.player.name, mem.player.name
		if key(mem.W.Drive.char().captain or "") == key(capName) and cap.W.Drive.CrewEntry(key(memName)) then return end
		local okO, why = cap.W.Drive.OfferCrew(memName)
		if not okO then ctx:cannot("crew_setup: crew offer to " .. memName .. " refused (" .. tostring(why) .. ")") end
		if not waitFor(ctx, function() local p = mem.W.Drive.pendingOffers return p and p[key(capName)] ~= nil end, 5) then
			ctx:cannot("crew_setup: crew offer card never reached " .. memName)
		end
		mem.W.Drive.AnswerOffer(capName, true)
		if not waitFor(ctx, function() return cap.W.Drive.CrewEntry(key(memName)) ~= nil and mem.W.Drive.char().captain ~= "" end, 5) then
			ctx:cannot("crew_setup: " .. memName .. " did not enter " .. capName .. "'s crew")
		end
	end

	-- Builds a complete 3-person crew in the shop's group and switches crewRule on.
	local function setupCrew(ctx, withWuber)
		local shop = shopClient(ctx)
		local caster = casterClient(ctx)
		if not (shop and caster and shop.W and shop.W.Drive) then
			ctx:cannot("crew_setup: no driver shop client")
		end
		local spot = spotOf(caster.player)
		local existing = {}
		if ctx.sit.role == "friend" and ctx.peers.summoner then
			existing[#existing + 1] = ctx.peers.summoner.player.name
			ctx.w:placePlayer(ctx.peers.summoner.player, spot)
			installHooks(ctx, ctx.peers.summoner)
		elseif ctx.sit.role == "crew" then
			existing[#existing + 1] = ctx.name
			ctx.w:placePlayer(ctx.me.player, spot)
		end

		local need = 2 - #existing
		local added = {}
		for i = 1, need do
			local n = freeFrom(ctx, MATE_POOL)
			if withWuber then
				local cls = (i == 1) and "WARLOCK" or "PRIEST"
				local mc = ctx.w:addClient(n, { spot = spot, class = cls, shards = 10, money = 100000, crewRule = true })
				installHooks(ctx, mc)
				ctx.peers.crewClients = ctx.peers.crewClients or {}
				ctx.peers.crewClients[#ctx.peers.crewClients + 1] = mc
			else
				local cls = (i == 1) and "MAGE" or "PRIEST"
				ctx.w:addBot(n, { spot = spot, class = cls })
			end
			added[#added + 1] = n
		end
		ctx:advance(1.5)

		local ch = shop.W.Char and shop.W.Char()
		if ch then ch.wizard = true ch.welcomed = true end
		for _, n in ipairs(added) do
			if withWuber then
				joinWuberCrew(ctx, shop, ctx.w:clientOf(n))
			else
				shop.W.Drive.AddPlainHelper(n)
			end
		end

		local groupNames = { shop.player.name }
		for _, n in ipairs(existing) do groupNames[#groupNames + 1] = n end
		for _, n in ipairs(added) do groupNames[#groupNames + 1] = n end
		ctx.w:group(groupNames)
		ctx:advance(2)

		installHooks(ctx, shop)
		installHooks(ctx, ctx.me)
		ensureReloadHooks(ctx)

		local DR = shop.W.Drive
		if DR.SyncRoster then DR.SyncRoster() end
		if DR.AutoPauseCheck then DR.AutoPauseCheck() end
		if DR.NetCheck then DR.NetCheck() end
		ctx:advance(1)

		if DR.CrewHere() < 3 or DR.CrewShort() then
			ctx:cannot("crew_setup: crew still short after grouping (" .. tostring(DR.CrewHere()) .. ")")
		end

		-- All non-caster crew members in the group click the portal during ride.lua's summon()
		local clickers = {}
		for _, n in ipairs(groupNames) do
			if key(n) ~= key(caster.player.name) and #clickers < 2 then
				clickers[#clickers + 1] = n
			end
		end
		if ctx.facts.team then ctx.facts.team.clickers = clickers end
		ctx.facts.crewMates = {}
		for _, n in ipairs(groupNames) do
			if key(n) ~= key(shop.player.name) then ctx.facts.crewMates[#ctx.facts.crewMates + 1] = n end
		end
		ctx.facts.removableMate = added[1] or ctx.facts.crewMates[#ctx.facts.crewMates]
		ctx.facts.secondMate = added[2] or ctx.facts.crewMates[1]
		ctx.facts.shopName = shop.player.name
		ctx.peers.shop = shop
		ctx:note("crew_setup: " .. (withWuber and "wuber_crew" or "plain_helpers") .. " (" .. table.concat(groupNames, ", ") .. ")")
	end

	local function closeShopCleanly(ctx, shop)
		local env = shop.env
		shop.W.Driver.SetOnline(false)
		local shown = env.StaticPopup_FindVisible and env.StaticPopup_FindVisible("WUBER_CLOSE_RIDERS")
		local dlg = env.StaticPopupDialogs and env.StaticPopupDialogs.WUBER_CLOSE_RIDERS
		if shown and dlg and (dlg.OnAlt or dlg.OnAccept) then
			env.StaticPopup_Hide("WUBER_CLOSE_RIDERS")
			;(dlg.OnAlt or dlg.OnAccept)()
		end
		ctx:advance(1)
	end

	local function addFillersToSize(ctx, shop, wantSize)
		local caster = casterClient(ctx)
		-- Place filler riders away from the summon spot so SyncRoster treats them as waiting riders, not walked-in
		local away = tostring(caster.player.zone or "") == "Orgrimmar" and "Undercity" or "Orgrimmar"
		ctx.facts.fillerRiders = {}
		while shop.W.Drive.GroupSize() < wantSize do
			local fn = freeFrom(ctx, FILLER_POOL)
			local p = ctx.w:addBot(fn, { spot = away, class = "ROGUE" })
			ctx.w:join(shop.player, p)
			ctx.facts.fillerRiders[#ctx.facts.fillerRiders + 1] = fn
			ctx:advance(0.5)
		end
		ctx:advance(1.5)
	end

	---------------------------------------------------------------------------
	-- Dial 1: crew_setup (phase 62: after role/net/place, before ride at 70)
	---------------------------------------------------------------------------
	Hunt.dial{
		name = "crew_setup",
		about = "whether the three-person crew rule is active, with plain helpers or Wuber crew mates",
		phase = 62,
		default = "off",
		excludes = {},
		valid = function(sit)
			local cs = sit.crew_setup or "off"
			local cf = sit.crew_flow or "none"
			local ce = sit.crew_event or "none"
			if cs == "off" then
				if cf ~= "none" or ce ~= "none" then
					return false, "crew_flow and crew_event require crew_setup ~= off"
				end
				return true
			end
			if sit.role == "rider" then
				return false, "crew_setup drives a summon shop (warlock, friend, or crew)"
			end
			if sit.group ~= "solo" then
				return false, "crew_setup manages the driver's party itself (group=solo)"
			end
			-- closed_* flows represent a closed shop before riders join
			if (cf == "closed_solo" or cf == "closed_one_here" or cf == "closed_one_offline") and (sit.ride or "none") ~= "none" then
				return false, "closed crew-short flows start with no active ride"
			end
			if (cf == "closed_solo" or cf == "closed_one_here" or cf == "closed_one_offline") and ce == "whisper_then_reload" then
				return false, "a closed shop ignores whispers, so whisper_then_reload does not apply"
			end
			-- group_full_party and group_raid_edge build an exact party size of 5 from ride=none
			if (cf == "group_full_party" or cf == "group_raid_edge") and (sit.ride or "none") ~= "none" then
				return false, "group_full_party and group_raid_edge control exact party occupancy from ride=none"
			end
			return true
		end,
		values = {
			{ id = "off", about = "crew rule off (upstream solo-capable test mode)" },
			{ id = "plain_helpers", about = "crew rule on: two plain helpers (no Wuber) in the driver's group",
				excludes = { role = { "rider" }, group = { "party", "raid" } },
				apply = function(ctx) setupCrew(ctx, false) end },
			{ id = "wuber_crew", about = "crew rule on: crew mates run Wuber in the driver's group",
				excludes = { role = { "rider" }, group = { "party", "raid" } },
				apply = function(ctx) setupCrew(ctx, true) end },
		},
	}

	---------------------------------------------------------------------------
	-- Dial 2: crew_flow (phase 75: after ride at 70, before crew_event at 76 and phone at 80)
	---------------------------------------------------------------------------
	Hunt.dial{
		name = "crew_flow",
		about = "the crew-rule or pause state reached before the check starts",
		phase = 75,
		default = "none",
		values = {
			{ id = "none", about = "steady state: open with all three crew members online in the group (when crew_setup is on)",
				apply = function(ctx)
					if (ctx.sit.crew_setup or "off") == "off" then return end
					local shop = shopClient(ctx)
					ctx.facts.crewFlow = "ready"
					if not shop.W.Drive.IsOpen() or shop.W.Drive.CrewShort() then
						ctx:cannot("crew_flow=none: shop is not open with full crew")
					end
				end },
			{ id = "paused_manual", about = "open with full crew, paused by hand (SetPaused(true))",
				apply = function(ctx)
					local shop = shopClient(ctx)
					shop.W.Drive.SetPaused(true)
					ctx:advance(1.5)
					ctx.facts.crewFlow = "paused_manual"
					ctx:note("driver pauses manually")
				end },
			{ id = "paused_resumed", about = "driver paused by hand, then resumed",
				apply = function(ctx)
					local shop = shopClient(ctx)
					shop.W.Drive.SetPaused(true)
					ctx:advance(1)
					shop.W.Drive.SetPaused(false)
					ctx:advance(1.5)
					ctx.facts.crewFlow = "paused_resumed"
					ctx:note("driver pauses then resumes")
				end },
			{ id = "paused_afk", about = "open with full crew, auto-paused because the driver went AFK",
				apply = function(ctx)
					local shop = shopClient(ctx)
					shop.W.Drive.SetOpt("autoPause", true)
					ctx.facts.crewHooks.afk[key(shop.player.name)] = true
					shop:fire("PLAYER_FLAGS_CHANGED", "player")
					ctx:advance(1.5)
					ctx.facts.crewFlow = "paused_afk"
					ctx:note("driver becomes AFK")
				end },
			{ id = "paused_flight", about = "open with full crew, auto-paused because the driver is on a flight path",
				apply = function(ctx)
					local shop = shopClient(ctx)
					shop.W.Drive.SetOpt("autoPause", true)
					ctx.facts.crewHooks.taxi[key(shop.player.name)] = true
					ctx:advance(1.5)
					ctx.facts.crewFlow = "paused_flight"
					ctx:note("driver boards a flight path")
				end },
			{ id = "paused_instance", about = "open with full crew, auto-paused because the driver entered an instance",
				apply = function(ctx)
					local shop = shopClient(ctx)
					shop.W.Drive.SetOpt("autoPause", true)
					shop.player.instance = "party"
					shop:fire("PLAYER_ENTERING_WORLD", false, false)
					ctx:advance(1.5)
					ctx.facts.crewFlow = "paused_instance"
					ctx:note("driver enters a party instance")
				end },
			{ id = "member_left", about = "open with full crew, then one crew member leaves the group (auto-paused: crew)",
				apply = function(ctx)
					local mate = ctx.facts.removableMate
					ctx.w:leave(mate)
					ctx:advance(2)
					ctx.facts.leftMate = mate
					ctx.facts.crewFlow = "member_left"
					ctx:note(mate .. " leaves the group")
				end },
			{ id = "member_offline", about = "open with full crew, then one crew member disconnects while staying in the party",
				apply = function(ctx)
					local shop = shopClient(ctx)
					local mate = ctx.facts.removableMate
					local g = shop.player.group
					ctx.w:player(mate).online = false
					if g then ctx.w:rosterChanged(g) end
					ctx:advance(2)
					ctx.facts.offlineMate = mate
					ctx.facts.crewFlow = "member_offline"
					ctx:note(mate .. " disconnects in the party")
				end },
			{ id = "member_returned", about = "one crew member left while open (pausing driving), then rejoined the group",
				apply = function(ctx)
					local shop = shopClient(ctx)
					local mate = ctx.facts.removableMate
					ctx.w:leave(mate)
					ctx:advance(1.5)
					ctx.w:join(shop.player, ctx.w:player(mate))
					ctx:advance(2)
					ctx.facts.returnedMate = mate
					ctx.facts.crewFlow = "member_returned"
					ctx:note(mate .. " leaves and rejoins the group")
				end },
			{ id = "member_reconnected", about = "one crew member disconnected while open, then reconnected in the party",
				apply = function(ctx)
					local shop = shopClient(ctx)
					local mate = ctx.facts.removableMate
					local g = shop.player.group
					ctx.w:player(mate).online = false
					if g then ctx.w:rosterChanged(g) end
					ctx:advance(1.5)
					ctx.w:player(mate).online = true
					if g then ctx.w:rosterChanged(g) end
					ctx:advance(2)
					ctx.facts.reconnectedMate = mate
					ctx.facts.crewFlow = "member_reconnected"
					ctx:note(mate .. " disconnects and reconnects")
				end },
			{ id = "closed_solo", about = "shop closed and both crew members out of the group (CrewHere=1)",
				excludes = { ride = { "requested", "invited", "summoning", "arrived", "paid", "ended", "timedout", "raincheck" } },
				apply = function(ctx)
					local shop = shopClient(ctx)
					closeShopCleanly(ctx, shop)
					for _, m in ipairs(ctx.facts.crewMates or {}) do
						if ctx.w:player(m) and ctx.w:player(m).group then ctx.w:leave(m) end
					end
					ctx:advance(1.5)
					ctx.facts.crewFlow = "closed_solo"
					ctx:note("close shop and leave crew ungrouped")
				end },
			{ id = "closed_one_here", about = "shop closed with only one of the two crew members in the group (CrewHere=2)",
				excludes = { ride = { "requested", "invited", "summoning", "arrived", "paid", "ended", "timedout", "raincheck" } },
				apply = function(ctx)
					local shop = shopClient(ctx)
					closeShopCleanly(ctx, shop)
					local mate = ctx.facts.removableMate
					if mate and ctx.w:player(mate) and ctx.w:player(mate).group then ctx.w:leave(mate) end
					ctx:advance(1.5)
					ctx.facts.leftMate = mate
					ctx.facts.crewFlow = "closed_one_here"
					ctx:note("close shop with one crew mate missing")
				end },
			{ id = "closed_one_offline", about = "shop closed with both crew members in the group, one disconnected (CrewHere=2)",
				excludes = { ride = { "requested", "invited", "summoning", "arrived", "paid", "ended", "timedout", "raincheck" } },
				apply = function(ctx)
					local shop = shopClient(ctx)
					closeShopCleanly(ctx, shop)
					local mate = ctx.facts.removableMate
					local g = shop.player.group
					ctx.w:player(mate).online = false
					if g then ctx.w:rosterChanged(g) end
					ctx:advance(1.5)
					ctx.facts.offlineMate = mate
					ctx.facts.crewFlow = "closed_one_offline"
					ctx:note("close shop with one crew mate offline")
				end },
			{ id = "group_full_party", about = "party capped at maxGroup=5 with 3 crew + 2 riders (5/5 full, 0 free seats)",
				excludes = { ride = { "requested", "invited", "summoning", "arrived", "paid", "ended", "timedout", "raincheck" } },
				apply = function(ctx)
					local shop = shopClient(ctx)
					shop.W.Drive.SetOpt("maxGroup", 5)
					addFillersToSize(ctx, shop, 5)
					ctx.facts.crewFlow = "group_full_party"
					ctx:note("party full at 5/5 (maxGroup=5)")
				end },
			{ id = "group_raid_edge", about = "party of 5 (3 crew + 2 riders) with default maxGroup=10: next invite converts to raid",
				excludes = { ride = { "requested", "invited", "summoning", "arrived", "paid", "ended", "timedout", "raincheck" } },
				apply = function(ctx)
					local shop = shopClient(ctx)
					shop.W.Drive.SetOpt("maxGroup", 10)
					addFillersToSize(ctx, shop, 5)
					ctx.facts.crewFlow = "group_raid_edge"
					ctx:note("party at 5/10 raid-conversion edge")
				end },
		},
	}

	---------------------------------------------------------------------------
	-- Dial 3: crew_event (phase 76: mid-state booking / reload before phone opens at 80)
	---------------------------------------------------------------------------
	local function ensureBooker(ctx, shop)
		if ctx.peers.extraRider then return ctx.peers.extraRider end
		local away = tostring(shop.player.zone or "") == "Orgrimmar" and "Undercity" or "Orgrimmar"
		local r = ctx.w:addClient(BOOKER_NAME, {
			spot = away,
			class = "MAGE",
			money = 1000000,
			saved = { Wuber = { autoAccept = false, coach = true, newsSeen = Hunt.version() } },
		})
		r.player.acceptsInvites = false
		ctx.peers.extraRider = r
		ctx.facts.bookerName = BOOKER_NAME
		ctx:advance(2.5)
		return r
	end

	local function doWhisperAsk(ctx)
		local shop = shopClient(ctx)
		local r = ensureBooker(ctx, shop)
		ctx.w:whisper(r, shop.player.name, "summon pls", "macro")
		ctx:advance(2)
		ctx:note(BOOKER_NAME .. " whispers 'summon pls' to " .. shop.player.name)
	end

	local function doPublicAsk(ctx)
		local shop = shopClient(ctx)
		ensureBooker(ctx, shop)
		local dest = shop.W.Drive.Dest and shop.W.Drive.Dest() or "Ratchet"
		local faction = (shop.player and shop.player.faction) or "Horde"
		ctx.w:chatFrom(BOOKER_NAME, "lf summon " .. dest, "CHANNEL", "Trade", faction)
		ctx:advance(2)
		ctx:note(BOOKER_NAME .. " asks in Trade for a summon to " .. dest)
	end

	local function doAppAsk(ctx)
		local shop = shopClient(ctx)
		local r = ensureBooker(ctx, shop)
		local sk = key(shop.player.name)
		-- Give beacon propagation a moment when the driver is listed
		if shop.W.Drive.NetBeacon() ~= nil then
			waitFor(ctx, function() return r.W.drivers[sk] ~= nil end, 8, 0.25)
		end
		local ride, why = r.W.RequestRide(sk)
		local sentDirect = false
		-- Also test direct wire R if the rider had a cached open driver entry right before the pause
		if not ride and why == "gone" then
			local dest = shop.W.Drive.Dest and shop.W.Drive.Dest() or "Ratchet"
			local price = shop.W.Drive.char().price or 5000
			r.W.drivers[sk] = {
				key = sk, name = shop.player.name, addr = shop.player.name,
				dest = dest, destWire = dest, destOk = true, price = price,
				state = "open", team = 3, seats = 2, ver = Hunt.version(), heard = ctx.w.time,
			}
			ride, why = r.W.RequestRide(sk)
			sentDirect = true
		end
		ctx:advance(2.5)
		ctx.facts.appAsk = { ride = ride, why = why, staleCache = sentDirect, stateAfter = r.W.ride and r.W.ride.state or nil }
		ctx:note(BOOKER_NAME .. " requests via Wuber (" .. tostring(r.W.ride and r.W.ride.state or why) .. ")")
	end

	Hunt.dial{
		name = "crew_event",
		about = "what happens in the middle of the crew state before the screen opens: a booking attempt or a /reload",
		phase = 76,
		default = "none",
		values = {
			{ id = "none", about = "nothing extra happens" },
			{ id = "whisper_booked", about = "a rider whispers 'summon pls' in this state",
				apply = doWhisperAsk },
			{ id = "public_asked", about = "a buyer asks 'lf summon <dest>' in Trade chat in this state",
				apply = doPublicAsk },
			{ id = "app_asked", about = "a Wuber rider clicks Request for this driver in this state",
				apply = doAppAsk },
			{ id = "reload_mid", about = "the player runs /reload right in the middle of this state",
				apply = function(ctx)
					ctx:reload()
					ctx:advance(3)
					ctx.peers.shop = shopClient(ctx)
					ctx.facts.reloadedMid = true
					ctx:note("/reload mid-state")
				end },
			{ id = "whisper_then_reload", about = "a rider whispers 'summon pls' in this state and then the player runs /reload",
				apply = function(ctx)
					doWhisperAsk(ctx)
					ctx:reload()
					ctx:advance(3)
					ctx.peers.shop = shopClient(ctx)
					ctx.facts.reloadedMid = true
					ctx:note("/reload after whisper request")
				end },
		},
	}
end
