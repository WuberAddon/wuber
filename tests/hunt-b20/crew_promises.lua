-- Crew-rule promises for tests/hunt-b20 (loaded by tests/hunt-b20/init.lua).
-- Area: CrewRule (ids: crew20.*). Covers all five crew-rule flows:
--   (a) driver pauses
--   (b) crew leaves and returns (including disconnected/offline)
--   (c) group full
--   (d) rider booked while paused
--   (e) /reload mid-state
-- Every UI interaction uses hit-tested clicks (c:clickOn / c:click), never OnClick directly.

return function(Hunt)
	local CREW_ON = { "plain_helpers", "wuber_crew" }

	local function key(n) return (tostring(n or ""):lower():gsub("[%s%-]+", " ")) end
	local function strip(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1")) end

	local function dr(ctx) return ctx.W and ctx.W.Drive end

	local function shopOf(ctx)
		local n = (ctx.facts and ctx.facts.shopName) or (ctx.facts and ctx.facts.team and ctx.facts.team.service)
		if n and ctx.w then
			local c = ctx.w:clientOf(n)
			if c then return c end
		end
		return ctx.me
	end

	local function consoleOf(c)
		local D = c and c.W and c.W.Driver
		return D and D.ui and D.ui.console or nil
	end

	local function findText(ctx, pat)
		for _, t in ipairs(ctx:texts()) do
			local p = strip(t)
			if p:find(pat) then return p, t end
		end
		return nil
	end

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

	local function invitesTo(ctx, name)
		local n, k = 0, key(name)
		for _, inv in ipairs(ctx.w.invites or {}) do
			if key(inv.to) == k then n = n + 1 end
		end
		return n
	end

	local function whispersFrom(ctx, fromName, toName, kind)
		local out, fk, tk = {}, key(fromName), key(toName)
		for _, x in ipairs(ctx.w.whispers or {}) do
			if key(x.from) == fk and key(x.to) == tk and (not kind or x.kind == kind) then
				out[#out + 1] = x
			end
		end
		return out
	end

	local function crewKeys(c)
		local out = {}
		for _, m in ipairs(c.W.Drive.Crew() or {}) do out[#out + 1] = key(m.name or m.key or "?") end
		table.sort(out)
		return table.concat(out, ",")
	end

	local function tipText(b)
		local tip = b and b.wuberTip
		if not tip then return nil end
		if type(tip.text) == "function" then
			local ok, v = pcall(tip.text)
			return ok and v or nil
		end
		return tip.text
	end

	---------------------------------------------------------------------------
	-- (a) Driver pauses
	---------------------------------------------------------------------------

	Hunt.promise{
		id = "crew20.pause_status_agrees",
		area = "CrewRule",
		text = "When your summoning service is paused — whether you clicked Pause or Wuber paused it automatically because your crew is incomplete, you are away, on a flight, or in an instance — the console status strip and minimap summary say Paused rather than Open.",
		source = "UI.Driver.Draw (PaintFuel comment: the automatic pause is a pause too; drawStatus); UI.Driver.Mini (DriveSummary); Drive.Service AutoPauseLine",
		kind = "always",
		when = function(sit) return (sit.crew_setup or "off") ~= "off" and (sit.role == "warlock" or sit.role == "friend") end,
		check = function(ctx)
			local d = dr(ctx)
			if not (d and d.IsCaptain and d.IsCaptain() and d.Selling and d.Selling()) then return end
			if ctx.me.player.combat then return end
			local manual = d.IsPaused and d.IsPaused() == true
			local autoWhy = d.AutoPauseReason and d.AutoPauseReason() or nil
			if not manual and not autoWhy then return end

			local UI = ctx.W and ctx.W.UI
			local sum = UI and UI.DriveSummary and UI.DriveSummary() or nil
			if type(sum) == "string" and sum:find("^Driving: Open") then
				ctx:fail("Your service is paused (" .. tostring(autoWhy or "manual") .. ") and the minimap summary still says \"" .. sum .. "\".")
			end

			local v = consoleOf(ctx.me)
			if v and v.status and v.status.word and ctx:visible(v.status.word) and d.Mode() == "sell" then
				local word = strip(v.status.word:GetText() or "")
				if word == "Open" then
					local slotLine = d.AutoPauseLine and d.AutoPauseLine() or "Paused"
					ctx:fail("Your console card says \"" .. tostring(slotLine) .. "\" (" .. tostring(autoWhy or "manual") .. "), yet the status strip at the top still says \"Open\".")
				end
			end
		end,
	}

	Hunt.promise{
		id = "crew20.slash_status_agrees_with_pause",
		area = "CrewRule",
		text = "Typing /wuber drive status while your service is paused — manually or automatically for an incomplete crew, AFK, flight or an instance — reports that driving is paused rather than plain open.",
		source = "Drive.Commands C.status (Driving open: ... , paused.); Drive.Service AutoPauseLine",
		kind = "scenario",
		needs = {
			role = "warlock",
			crew_setup = CREW_ON,
			crew_flow = { "paused_manual", "member_left", "member_offline", "paused_afk", "paused_flight", "paused_instance" },
			ride = "none",
		},
		check = function(ctx)
			local d = dr(ctx)
			if not (d and d.Selling and d.Selling()) then ctx:na("not open in sell mode") end
			local before = #(ctx.me.chatLines or {})
			ctx.me:slash("/wuber drive status")
			ctx:advance(0.5)
			local headLine
			for i = before + 1, #(ctx.me.chatLines or {}) do
				local p = strip(ctx.me.chatLines[i])
				if p:find("Driving open:", 1, true) or p:find("Driving closed", 1, true) then
					headLine = p
					break
				end
			end
			if not headLine then ctx:cannot("no Driving status line printed") end
			if not headLine:lower():find("paused", 1, true) then
				local why = (d.IsPaused() and "manual") or tostring(d.AutoPauseReason())
				ctx:fail("While paused (" .. why .. "), /wuber drive status prints \"" .. headLine .. "\" without saying paused.")
			end
		end,
	}

	Hunt.promise{
		id = "crew20.pause_manual_toggle",
		area = "CrewRule",
		text = "Clicking Pause on the Drive console pauses your service, broadcasts a paused beacon, holds new rider invites, and clicking Resume invites waiting riders again.",
		source = "tooltip (Pause: no new invites, riders in your group are still summoned. Resume: invite again); Drive.Service SetPaused",
		kind = "scenario",
		needs = {
			role = "warlock",
			crew_setup = CREW_ON,
			crew_flow = "none",
			crew_event = "none",
			ride = "none",
			phone = "drive",
			opt_autoInvite = { "default", "on" },
			combat = "no",
		},
		check = function(ctx)
			local d = dr(ctx)
			local v = consoleOf(ctx.me)
			if not (v and v.pause and ctx:visible(v.pause)) then ctx:cannot("the Pause pill is not visible on the Drive console") end
			ctx.me:clickOn(v.pause)
			ctx:advance(1.5)
			if not d.IsPaused() then ctx:fail("You click Pause on the Drive console and your service is still not paused.") end
			if strip(v.pause.label:GetText()) ~= "Resume" then
				ctx:fail("You click Pause on the Drive console and the button label reads \"" .. tostring(v.pause.label:GetText()) .. "\" instead of \"Resume\".")
			end
			local b = d.NetBeacon()
			if not b or b.state ~= "paused" then
				ctx:fail("You click Pause and your network beacon state is \"" .. tostring(b and b.state) .. "\" instead of \"paused\".")
			end

			-- A rider whispers while paused: queued, not invited
			local askName = "Nora Bell"
			if not ctx.w:player(askName) then
				local rc = ctx.w:addClient(askName, { spot = "Orgrimmar", class = "MAGE", money = 500000, saved = { Wuber = { autoAccept = false, coach = true } } })
				rc.player.acceptsInvites = false
				ctx:advance(1)
				ctx.w:whisper(rc, ctx.name, "summon pls", "macro")
			end
			ctx:advance(2.5)
			local row = d.customers[key(askName)]
			if not row or row.state ~= "queued" then
				ctx:fail("A rider whispers you while paused and their row state is \"" .. tostring(row and row.state) .. "\" instead of \"queued\".")
			end
			if invitesTo(ctx, askName) > 0 then
				ctx:fail("You paused your service and Wuber still sent a party invite to a rider who whispered.")
			end

			-- Click Resume: invite goes out automatically and beacon leaves "paused"
			ctx.me:clickOn(v.pause)
			ctx:advance(2.5)
			if d.IsPaused() then ctx:fail("You click Resume on the Drive console and your service stays paused.") end
			local b2 = d.NetBeacon()
			if not b2 or (b2.state ~= "open" and b2.state ~= "busy") then
				ctx:fail("You click Resume and your beacon state is \"" .. tostring(b2 and b2.state) .. "\" instead of \"open\" or \"busy\".")
			end
			if invitesTo(ctx, askName) < 1 then
				ctx:fail("You click Resume with a queued whisper rider waiting and Wuber does not invite them.")
			end
		end,
	}

	Hunt.promise{
		id = "crew20.pause_helper_cannot_pause",
		area = "CrewRule",
		text = "A non-Warlock helper in your crew cannot pause the captain's summoning service from their own window.",
		source = "Drive.Service SetPaused (returns false, helper); UI.Driver.Mini (Warlocks pause)",
		kind = "scenario",
		needs = {
			role = "crew",
			crew_setup = CREW_ON,
			crew_flow = "none",
			crew_event = "none",
		},
		check = function(ctx)
			if ctx.me.player.class == "WARLOCK" then ctx:na("this crew member is a Warlock") end
			local cap = ctx.peers.captain
			if not cap then ctx:cannot("no captain client") end
			local d = dr(ctx)
			local okP, why = d.SetPaused(true)
			if okP ~= false or why ~= "helper" then
				ctx:fail("A non-Warlock crew helper called SetPaused(true) and got (" .. tostring(okP) .. ", " .. tostring(why) .. ") instead of (false, \"helper\").")
			end
			ctx.me:slash("/wuber drive pause")
			ctx:advance(2)
			if d.IsPaused() or cap.W.Drive.IsPaused() then
				ctx:fail("A non-Warlock crew helper typed /wuber drive pause and paused the summoning service.")
			end
		end,
	}

	Hunt.promise{
		id = "crew20.pause_crew_warlock_syncs",
		area = "CrewRule",
		text = "When the captain pauses or resumes driving, every crew Warlock's window updates to match.",
		source = "Drive.Team (PAU 0/1 shared across crew windows); Drive.Service SetPaused",
		kind = "scenario",
		needs = {
			role = "warlock",
			crew_setup = "wuber_crew",
			crew_flow = "none",
			crew_event = "none",
			ride = "none",
		},
		check = function(ctx)
			local mate
			for _, mc in ipairs(ctx.peers.crewClients or {}) do
				if mc.player.class == "WARLOCK" then mate = mc break end
			end
			if not mate then ctx:cannot("no crew Warlock client") end
			local d = dr(ctx)
			d.SetPaused(true)
			if not waitFor(ctx, function() return mate.W.Drive.IsPaused() == true end, 6) then
				ctx:fail("You pause your service as captain and your crew Warlock's window still says unpaused.")
			end
			d.SetPaused(false)
			if not waitFor(ctx, function() return mate.W.Drive.IsPaused() == false end, 6) then
				ctx:fail("You resume your service as captain and your crew Warlock's window stays paused.")
			end
		end,
	}

	Hunt.promise{
		id = "crew20.pause_in_group_ride_finishes",
		area = "CrewRule",
		text = "Pausing while a rider already holds your invite still lets them join, get summoned by your three-person crew, pay by trade, and be thanked.",
		source = "tooltip (Pause: no new invites, riders in your group are still summoned)",
		kind = "scenario",
		needs = {
			role = "warlock",
			crew_setup = CREW_ON,
			crew_flow = "paused_manual",
			crew_event = "none",
			ride = "invited",
			opt_needShards = { "default", "off" },
			combat = "no",
		},
		check = function(ctx)
			local rider = ctx.peers.rider
			if not rider then ctx:cannot("no rider client") end
			local d = dr(ctx)
			if not d.IsPaused() then ctx:cannot("service is not paused") end

			-- Rider accepts the pending group invite while driver is paused
			if rider.player.pendingInvite and not rider.player.group then
				ctx.w.hardware = rider
				rider.env.AcceptGroup()
				ctx.w.hardware = nil
				rider.popups.PARTY_INVITE = nil
			end
			if not waitFor(ctx, function()
				local c = d.customers[key(rider.player.name)]
				return c and (c.state == "joined" or c.state == "waiting")
			end, 6) then
				ctx:fail("A rider accepted your invite while you were paused and never appeared as joined on your queue.")
			end

			-- Cast summon via the big button (docked or floating)
			local b = ctx.me.env.WuberDriveButton
			if not (b and ctx.H.visible(b)) then
				pcall(ctx.W.UI.ShowDrive)
				ctx:advance(1)
				b = ctx.me.env.WuberDriveButton
			end
			if not (b and ctx.H.visible(b)) then ctx:cannot("big summon button not visible") end
			local cast = false
			for _ = 1, 4 do
				ctx.me:clickOn(b)
				if waitFor(ctx, function()
					local r = ctx.w.rituals and ctx.w.rituals[ctx.name]
					return r and r.stage == "channel"
				end, 3) then cast = true break end
			end
			if not cast then
				ctx:fail("You paused your service with a rider already in your group and your big button refuses to cast Ritual of Summoning.")
			end
			ctx:advance(2.5)
			for _, m in ipairs(ctx.facts.crewMates or {}) do
				local cl = ctx.w:clientOf(m)
				ctx.w:clickPortal(cl or m)
			end
			if not waitFor(ctx, function() return rider.W.ride and rider.W.ride.state == "portal" end, 6) then
				ctx:fail("Your crew clicked the portal while paused and the rider never got the summon box.")
			end
			ctx.w.hardware = rider
			rider.W.AcceptSummon()
			ctx.w.hardware = nil
			if not waitFor(ctx, function()
				local c = d.customers[key(rider.player.name)]
				return c and c.state == "arrived"
			end, 8) then
				ctx:fail("The rider accepted your summon while paused and never reached arrived.")
			end
			local fare = rider.W.ride.price
			if not rider.player.trade then ctx.w:openTrade(ctx.me.player, rider.player) end
			ctx.w:tradeMoney(rider.player, fare)
			ctx.w:tradeAccept(ctx.me.player)
			ctx.w:tradeAccept(rider.player)
			if not waitFor(ctx, function()
				local c = d.customers[key(rider.player.name)]
				return c and (c.state == "paid" or c.state == "done")
			end, 5) then
				ctx:fail("The rider paid the fare while you were paused and your queue did not mark them paid.")
			end
		end,
	}

	---------------------------------------------------------------------------
	-- (b) Crew leaves and returns (including disconnected/offline)
	---------------------------------------------------------------------------

	Hunt.promise{
		id = "crew20.short_closed_blocks_open",
		area = "CrewRule",
		text = "While closed in sell mode with fewer than two online crew members in your group, Ready to drive explains that Open needs 2 others in your group, and the Open button is disabled on both the Drive console and the floating mini console.",
		source = "Drive.Service CREW_LINE; Drive.Ready Readiness; UI.Driver.Draw drawControls; UI.Driver.Mini UpdateMini",
		kind = "always",
		when = function(sit) return (sit.crew_setup or "off") ~= "off" and (sit.role == "warlock" or sit.role == "friend") end,
		check = function(ctx)
			local d = dr(ctx)
			if not (d and d.IsCaptain and d.IsCaptain() and d.Mode() == "sell") then return end
			if d.IsOpen() or not d.CrewShort() then return end

			local foundLine = false
			for _, item in ipairs(d.Readiness() or {}) do
				if item.ok == false and item.text == d.CREW_LINE then
					foundLine = true
					break
				end
			end
			if not foundLine then
				ctx:fail("You are closed with fewer than 2 online crew members in your group, and Ready to drive does not show \"" .. tostring(d.CREW_LINE) .. "\".")
			end

			local v = consoleOf(ctx.me)
			if v and v.open and ctx:visible(v.open) then
				if v.open.inactive ~= true then
					ctx:fail("You are closed with an incomplete crew and the Drive console's Open button is not disabled.")
				end
			end

			local mini = ctx.me.env and ctx.me.env.WuberDriveMini
			if mini and mini.IsShown and mini:IsShown() and mini.close and ctx:visible(mini.close) then
				if mini.close.inactive ~= true then
					ctx:fail("You are closed with an incomplete crew and the floating mini console's Open button is not disabled.")
				end
			end
		end,
	}

	Hunt.promise{
		id = "crew20.short_closed_click_refused",
		area = "CrewRule",
		text = "Clicking Open or typing /wuber drive open while fewer than two online crew members are in your group refuses to open and keeps you off the rider list.",
		source = "Drive.Service SetOpen (returns false, crew); UI.Driver.Console OPEN_WHY.crew",
		kind = "scenario",
		needs = {
			role = "warlock",
			crew_setup = CREW_ON,
			crew_flow = { "closed_solo", "closed_one_here", "closed_one_offline" },
			crew_event = "none",
			ride = "none",
			phone = "drive",
			combat = "no",
		},
		check = function(ctx)
			local d = dr(ctx)
			local v = consoleOf(ctx.me)
			if not (v and v.open and ctx:visible(v.open)) then ctx:cannot("Open button not visible on Drive console") end
			ctx.me:clickOn(v.open)
			ctx:advance(1)
			if d.IsOpen() then
				ctx:fail("You clicked Open on the Drive console with only " .. tostring(d.CrewHere()) .. " online crew in your group and the shop opened.")
			end
			ctx.me:slash("/wuber drive open")
			ctx:advance(1)
			if d.IsOpen() then
				ctx:fail("You typed /wuber drive open with only " .. tostring(d.CrewHere()) .. " online crew in your group and the shop opened.")
			end
			if d.NetBeacon() ~= nil then
				ctx:fail("Your shop refused to open for an incomplete crew, yet your network beacon is non-nil.")
			end
		end,
	}

	Hunt.promise{
		id = "crew20.member_leaves_autopause_and_return",
		area = "CrewRule",
		text = "When a crew member leaves your group while you are open, Wuber pauses your service with 'Paused: crew not complete', unlists your beacon, greys out Advertise, and resumes automatically as soon as they rejoin.",
		source = "Drive.Service AutoPauseReason/AutoPauseLine; Drive.Net NetBeacon; UI.Driver.Draw PaintAdvert",
		kind = "scenario",
		needs = {
			role = "warlock",
			crew_setup = CREW_ON,
			crew_flow = "member_left",
			crew_event = "none",
			ride = "none",
			phone = "drive",
			combat = "no",
		},
		check = function(ctx)
			local d = dr(ctx)
			local mate = ctx.facts.leftMate
			if not mate then ctx:cannot("no leftMate recorded") end
			if not d.IsOpen() then ctx:fail("A crew member left your group and Wuber closed your shop instead of pausing it.") end
			if d.AutoPauseReason() ~= "crew" or d.AutoPauseLine() ~= "Paused: crew not complete" then
				ctx:fail("A crew member left while you were open and AutoPauseLine reads \"" .. tostring(d.AutoPauseLine()) .. "\" instead of \"Paused: crew not complete\".")
			end
			if d.NetBeacon() ~= nil then
				ctx:fail("A crew member left with no active ride and your driver beacon is still listed (" .. tostring(d.NetBeacon().state) .. ").")
			end

			local v = consoleOf(ctx.me)
			if not (v and v.advert and ctx:visible(v.advert)) then ctx:cannot("Advertise pill not visible") end
			if v.advert.inactive ~= true then
				ctx:fail("While paused for an incomplete crew, the Advertise pill is not greyed out.")
			end
			ctx.W.db.advertAt = nil
			ctx.me:clickOn(v.advert)
			ctx:advance(1)
			if ctx.W.db.advertAt ~= nil then
				ctx:fail("Clicking the greyed Advertise pill while paused for an incomplete crew still posted an advert.")
			end
			ctx.me.chatBox = nil
			ctx.me:slash("/wuber drive ad")
			ctx:advance(0.5)
			if ctx.me.chatBox ~= nil then
				ctx:fail("Typing /wuber drive ad while paused for an incomplete crew put an advert into the chat box.")
			end

			-- Mate rejoins: automatic resume without clicking Open
			ctx.w:join(ctx.me.player, ctx.w:player(mate))
			ctx:advance(2)
			if d.AutoPauseReason() ~= nil then
				ctx:fail("Your missing crew member rejoined the group and AutoPauseReason is still \"" .. tostring(d.AutoPauseReason()) .. "\".")
			end
			if not d.IsOpen() then
				ctx:fail("Your missing crew member rejoined the group and your shop is no longer open.")
			end
			local b = d.NetBeacon()
			if not b or b.state ~= "open" then
				ctx:fail("Your crew is complete again and your beacon state is \"" .. tostring(b and b.state) .. "\" instead of \"open\".")
			end
			v = consoleOf(ctx.me)
			if v and v.advert and v.advert.inactive == true then
				ctx:fail("Your crew is complete again and the Advertise pill stayed greyed out (" .. tostring(tipText(v.advert)) .. ").")
			end
		end,
	}

	Hunt.promise{
		id = "crew20.member_offline_autopause_and_reconnect",
		area = "CrewRule",
		text = "When a crew member in your party disconnects, they stay in the party but do not count as a portal clicker: your service pauses for an incomplete crew, Crew marks them offline, and reconnecting resumes your service automatically.",
		source = "Drive.Service CrewHere/CrewOffline; UI.Driver.Crew (offline); Drive.Ready Readiness",
		kind = "scenario",
		needs = {
			role = "warlock",
			crew_setup = CREW_ON,
			crew_flow = "member_offline",
			crew_event = "none",
			ride = "none",
			phone = "drive_crew",
			combat = "no",
		},
		check = function(ctx)
			local d = dr(ctx)
			local mate = ctx.facts.offlineMate
			if not mate then ctx:cannot("no offlineMate recorded") end
			local p = ctx.w:player(mate)
			local g = ctx.me.player.group
			if not (p and g and p.group == g) then
				ctx:cannot("the disconnected member is not in the group")
			end
			if d.CrewHere() ~= 2 or not d.CrewShort() or not d.CrewOffline(key(mate)) then
				ctx:fail("A crew member disconnected in your party and CrewHere/CrewOffline read (" .. tostring(d.CrewHere()) .. ", " .. tostring(d.CrewOffline(key(mate))) .. ").")
			end
			if d.AutoPauseReason() ~= "crew" then
				ctx:fail("A crew member disconnected while you were open and AutoPauseReason is \"" .. tostring(d.AutoPauseReason()) .. "\" instead of \"crew\".")
			end
			if d.NetBeacon() ~= nil then
				ctx:fail("A crew member disconnected with no ride going on and your beacon is still listed.")
			end
			if not findText(ctx, "offline") then
				ctx:fail("A crew member in your party disconnected and the Crew screen does not show \"offline\".")
			end

			-- Reconnect in place
			p.online = true
			ctx.w:rosterChanged(g)
			ctx:advance(2)
			if d.CrewHere() ~= 3 or d.CrewShort() or d.AutoPauseReason() ~= nil then
				ctx:fail("Your disconnected crew member came back online and your service stayed paused (" .. tostring(d.AutoPauseReason()) .. ").")
			end
			local b = d.NetBeacon()
			if not b or b.state ~= "open" then
				ctx:fail("Your disconnected crew member came back online and your beacon state is \"" .. tostring(b and b.state) .. "\" instead of \"open\".")
			end
			if findText(ctx, "offline") then
				ctx:fail("Your disconnected crew member came back online and the Crew screen still says \"offline\".")
			end
		end,
	}

	Hunt.promise{
		id = "crew20.crew_screen_words_match_roster",
		area = "CrewRule",
		text = "On the Crew screen, a crew member outside your group is marked 'not in your group' and a disconnected member in your group is marked 'offline', while online members in your group show neither warning.",
		source = "UI.Driver.Crew update (not in your group / offline)",
		kind = "always",
		when = function(sit)
			return (sit.crew_setup or "off") ~= "off" and sit.phone == "drive_crew" and (sit.role == "warlock" or sit.role == "friend")
		end,
		check = function(ctx)
			local d = dr(ctx)
			if not (d and d.IsCaptain and d.IsCaptain()) then return end
			local S = ctx:mod("UI.Driver.Screens")
			local s = S and S.st and S.st.screens and S.st.screens.crew
			if not (s and s.frame and ctx:visible(s.frame)) then return end
			local crew = d.Crew() or {}
			local idx = 0
			for _, m in ipairs(crew) do
				if not m.me then
					idx = idx + 1
					local r = s.members and s.members.items and s.members.items[idx]
					if r and ctx:visible(r) and r.sub then
						local sub = strip(r.sub:GetText() or "")
						local offline = m.here ~= false and d.CrewOffline(m.key) == true
						if m.here == false and not sub:find("not in your group", 1, true) then
							ctx:fail(tostring(m.name) .. " is out of your group and their Crew card says \"" .. sub .. "\" instead of \"not in your group\".")
						elseif offline and not sub:find("offline", 1, true) then
							ctx:fail(tostring(m.name) .. " is disconnected in your party and their Crew card says \"" .. sub .. "\" instead of \"offline\".")
						elseif m.here ~= false and not offline and (sub:find("not in your group", 1, true) or sub:find("offline", 1, true)) then
							ctx:fail(tostring(m.name) .. " is online in your party and their Crew card still warns \"" .. sub .. "\".")
						end
					end
				end
			end
		end,
	}

	Hunt.promise{
		id = "crew20.member_leaves_mid_ride_finishes",
		area = "CrewRule",
		text = "If a crew member leaves or disconnects after a rider is already invited or arrived, your beacon switches to paused so that rider keeps their active ride while new riders cannot book.",
		source = "Drive.Net NetBeacon (a ride already going on keeps a paused beacon)",
		kind = "scenario",
		needs = {
			role = "warlock",
			crew_setup = CREW_ON,
			crew_flow = { "member_left", "member_offline" },
			crew_event = "none",
			ride = { "invited", "arrived" },
		},
		check = function(ctx)
			local d = dr(ctx)
			local rider = ctx.peers.rider
			if not rider then ctx:cannot("no rider client") end
			local b = d.NetBeacon()
			if not b or b.state ~= "paused" then
				ctx:fail("A crew member dropped mid-ride (" .. tostring(ctx.sit.ride) .. ") and your beacon is \"" .. tostring(b and b.state) .. "\" instead of \"paused\".")
			end
			if not rider.W.RideActive() then
				ctx:fail("A crew member dropped mid-ride and your active rider's ride was ended (" .. tostring(rider.W.ride and rider.W.ride.state) .. ").")
			end
		end,
	}

	Hunt.promise{
		id = "crew20.nonwarlock_runner_crew_rule",
		area = "CrewRule",
		text = "A non-Warlock runner who runs a summoning service with a Warlock friend and a helper follows the same three-person crew rule: losing the helper pauses the service, and their return resumes it.",
		source = "Drive.Service SetOpen / CrewShort; Drive.Core IsRunner",
		kind = "scenario",
		needs = {
			role = "friend",
			crew_setup = CREW_ON,
			crew_flow = "member_left",
			crew_event = "none",
			ride = "none",
			combat = "no",
		},
		check = function(ctx)
			local d = dr(ctx)
			local mate = ctx.facts.leftMate
			if not mate then ctx:cannot("no leftMate") end
			if not d.CrewShort() or d.AutoPauseReason() ~= "crew" then
				ctx:fail("A non-Warlock runner dropped to 2 people in the group and AutoPauseReason is \"" .. tostring(d.AutoPauseReason()) .. "\" instead of \"crew\".")
			end
			if d.NetBeacon() ~= nil then
				ctx:fail("A non-Warlock runner has an incomplete crew with no active ride and still beacons on the network.")
			end
			ctx.w:join(ctx.me.player, ctx.w:player(mate))
			ctx:advance(2)
			if d.CrewShort() or d.AutoPauseReason() ~= nil then
				ctx:fail("The helper rejoined the non-Warlock runner's group and the service stayed paused (" .. tostring(d.AutoPauseReason()) .. ").")
			end
			local b = d.NetBeacon()
			if not b or b.state ~= "open" then
				ctx:fail("The helper rejoined the non-Warlock runner's group and the beacon state is \"" .. tostring(b and b.state) .. "\" instead of \"open\".")
			end
		end,
	}

	Hunt.promise{
		id = "crew20.raid_mode_exempt_from_crew_rule",
		area = "CrewRule",
		text = "Raid summons mode has no three-person crew rule, and switching back to Sell summons enforces the crew rule again.",
		source = "Drive.Service CrewShort (DR.Mode() ~= 'sell' returns false)",
		kind = "scenario",
		needs = {
			role = "warlock",
			crew_setup = CREW_ON,
			crew_flow = "closed_solo",
			crew_event = "none",
			ride = "none",
			combat = "no",
		},
		check = function(ctx)
			local d = dr(ctx)
			if not d.CrewShort() then ctx:cannot("expected CrewShort in sell mode while solo") end
			d.SetMode("raid")
			ctx:advance(0.5)
			if d.CrewShort() then
				ctx:fail("You switched to Raid summons mode while solo and CrewShort() is still true.")
			end
			d.SetMode("sell")
			ctx:advance(0.5)
			if not d.CrewShort() then
				ctx:fail("You switched back to Sell summons mode while solo and CrewShort() became false.")
			end
			local okOpen, why = d.SetOpen(true)
			if okOpen ~= false or why ~= "crew" then
				ctx:fail("After switching back to Sell summons while solo, SetOpen(true) returned (" .. tostring(okOpen) .. ", " .. tostring(why) .. ") instead of (false, \"crew\").")
			end
		end,
	}

	---------------------------------------------------------------------------
	-- (c) Group full
	---------------------------------------------------------------------------

	Hunt.promise{
		id = "crew20.group_full_zero_seats_and_queues",
		area = "CrewRule",
		text = "When your group reaches its maximum size, your beacon reports 0 free seats, a whispering rider waits in the queue without an invite, and as soon as a rider leaves the group the waiting rider is invited automatically.",
		source = "Drive.Net NetBeacon (seats); Drive.Queue inviteRoom (size + pending >= DR.MaxGroup())",
		kind = "scenario",
		needs = {
			role = "warlock",
			crew_setup = CREW_ON,
			crew_flow = "group_full_party",
			crew_event = "whisper_booked",
			ride = "none",
			opt_autoInvite = { "default", "on" },
			opt_oneAtATime = "off",
			combat = "no",
		},
		check = function(ctx)
			local d = dr(ctx)
			local askName = ctx.facts.bookerName or "Nora Bell"
			local b = d.NetBeacon()
			if not b or b.seats ~= 0 then
				ctx:fail("Your 5-player party is at MaxGroup=5 and your beacon reports " .. tostring(b and b.seats) .. " free seats instead of 0.")
			end
			local row = d.customers[key(askName)]
			if not row or row.state ~= "queued" then
				ctx:fail("A rider whispered while your party was full (5/5) and their state is \"" .. tostring(row and row.state) .. "\" instead of \"queued\".")
			end
			if invitesTo(ctx, askName) > 0 then
				ctx:fail("Your party was full (5/5) and Wuber still called InviteUnit for " .. askName .. ".")
			end

			local filler = ctx.facts.fillerRiders and ctx.facts.fillerRiders[1]
			if not filler then ctx:cannot("no filler rider to free a seat") end
			-- Mark filler rider out of group (simulating a finished rider leaving)
			local fc = d.customers[key(filler)]
			if fc then d.MarkPaid(fc) end
			ctx.w:leave(filler)
			if not waitFor(ctx, function() return invitesTo(ctx, askName) >= 1 end, 5) then
				ctx:fail("A seat opened in your group and the queued whisper rider (" .. askName .. ") was not invited automatically.")
			end
		end,
	}

	Hunt.promise{
		id = "crew20.group_full_app_rider_position_and_invite",
		area = "CrewRule",
		text = "A Wuber rider who books you while your party is full is accepted into the queue, told they are #1 in line, and invited automatically as soon as a seat opens.",
		source = "Drive.Net onRequest / checkQueue; Net.Rides heardQueue",
		kind = "scenario",
		needs = {
			role = "warlock",
			crew_setup = CREW_ON,
			crew_flow = "group_full_party",
			crew_event = "app_asked",
			ride = "none",
			opt_autoInvite = { "default", "on" },
			opt_oneAtATime = "off",
			combat = "no",
		},
		check = function(ctx)
			local d = dr(ctx)
			local nora = ctx.peers.extraRider
			if not nora then ctx:cannot("no extraRider client") end
			local r = nora.W.ride
			if not r or r.state ~= "accepted" then
				ctx:fail("A Wuber rider booked you while your party was full (5/5) and their ride state is \"" .. tostring(r and r.state) .. "\" instead of \"accepted\".")
			end
			if r.position ~= 1 then
				ctx:fail("A Wuber rider waiting first in line for a full party has queue position " .. tostring(r.position) .. " instead of 1.")
			end
			if invitesTo(ctx, nora.player.name) > 0 then
				ctx:fail("Your party was full (5/5) and Wuber still tried to invite " .. nora.player.name .. " immediately.")
			end

			local filler = ctx.facts.fillerRiders and ctx.facts.fillerRiders[1]
			if not filler then ctx:cannot("no filler rider") end
			local fc = d.customers[key(filler)]
			if fc then d.MarkPaid(fc) end
			ctx.w:leave(filler)
			if not waitFor(ctx, function() return nora.W.ride and nora.W.ride.state == "invited" end, 6) then
				ctx:fail("A seat freed up in your group and the queued Wuber rider stayed in state \"" .. tostring(nora.W.ride and nora.W.ride.state) .. "\" instead of \"invited\".")
			end
		end,
	}

	Hunt.promise{
		id = "crew20.group_full_system_err_holds_invites",
		area = "CrewRule",
		text = "When the game reports ERR_GROUP_FULL, Wuber holds automatic invites for 15 seconds instead of retrying every second, then invites the waiting rider once the hold expires.",
		source = "Drive.Queue CHAT_MSG_SYSTEM ERR_GROUP_FULL (DR.inviteHold = GetTime() + 15); docs/POLITE-SENDING.md",
		kind = "scenario",
		needs = {
			role = "warlock",
			crew_setup = CREW_ON,
			crew_flow = "none",
			crew_event = "none",
			ride = "none",
			opt_autoInvite = { "default", "on" },
			opt_oneAtATime = "off",
			combat = "no",
		},
		check = function(ctx)
			local d = dr(ctx)
			local errLine = ctx.me.env.ERR_GROUP_FULL or "Your party is full."
			ctx.me:fire("CHAT_MSG_SYSTEM", errLine)
			local askName = "Nora Bell"
			local rc = ctx.w:addClient(askName, { spot = "Orgrimmar", class = "MAGE", money = 500000, saved = { Wuber = { autoAccept = false, coach = true } } })
			rc.player.acceptsInvites = false
			ctx:advance(1)
			ctx.w:whisper(rc, ctx.name, "summon pls", "macro")
			ctx:advance(9)
			if invitesTo(ctx, askName) > 0 then
				ctx:fail("Within 10 seconds of ERR_GROUP_FULL, Wuber sent " .. invitesTo(ctx, askName) .. " automatic invite(s) instead of holding for 15 seconds.")
			end
			ctx:advance(8)
			if invitesTo(ctx, askName) < 1 then
				ctx:fail("More than 15 seconds after ERR_GROUP_FULL with room in the group, Wuber still has not invited the waiting rider.")
			end
			local row = d.customers[key(askName)]
			if not row or row.state ~= "invited" then
				ctx:fail("After the 15-second ERR_GROUP_FULL hold expired, the rider's state is \"" .. tostring(row and row.state) .. "\" instead of \"invited\".")
			end
		end,
	}

	Hunt.promise{
		id = "crew20.group_raid_conversion_at_five",
		area = "CrewRule",
		text = "With a three-person crew and the default 10-player cap, inviting a sixth player into a 5-player party warns you once to convert to raid so the rider can join.",
		source = "Drive.Core MaxGroup (10 once me + crew >= 3); Drive.Queue inviteOne (raidHint)",
		kind = "scenario",
		needs = {
			role = "warlock",
			crew_setup = CREW_ON,
			crew_flow = "group_raid_edge",
			crew_event = "whisper_booked",
			ride = "none",
			opt_autoInvite = { "default", "on" },
			opt_oneAtATime = "off",
			combat = "no",
		},
		check = function(ctx)
			local d = dr(ctx)
			local askName = ctx.facts.bookerName or "Nora Bell"
			ctx:advance(2)
			if d.MaxGroup() ~= 10 then
				ctx:fail("With a 3-person crew and maxGroup=10, MaxGroup() returned " .. tostring(d.MaxGroup()) .. ".")
			end
			if invitesTo(ctx, askName) < 1 then
				ctx:fail("With a 5-player party and MaxGroup=10, Wuber did not invite the 6th player (" .. askName .. ").")
			end
			if d.raidHint ~= true then
				ctx:fail("Inviting a 6th player into a 5-player party with MaxGroup=10 did not trigger the Convert to raid alert.")
			end
		end,
	}

	---------------------------------------------------------------------------
	-- (d) Rider booked while paused
	---------------------------------------------------------------------------

	Hunt.promise{
		id = "crew20.booked_paused_app_declined",
		area = "CrewRule",
		text = "While your service is paused — manually, for an incomplete crew, or automatically while away, on a flight, or in an instance — Wuber does not advertise you as open and accept a new app ride.",
		source = "Drive.Net NetBeacon / onRequest; Drive.Service AutoPauseReason (runtime pause while away, in an instance, on a flight, or crew short)",
		kind = "scenario",
		needs = {
			role = "warlock",
			crew_setup = CREW_ON,
			crew_flow = { "paused_manual", "member_left", "member_offline", "paused_afk", "paused_flight", "paused_instance" },
			crew_event = "app_asked",
			ride = "none",
		},
		check = function(ctx)
			local d = dr(ctx)
			local nora = ctx.peers.extraRider
			if not nora then ctx:cannot("no extraRider client") end
			local r = nora.W.ride
			local why = (d.IsPaused() and "manual") or tostring(d.AutoPauseReason())
			if r and (r.state == "accepted" or r.state == "invited" or r.state == "ingroup") then
				ctx:fail("While your service was paused (" .. why .. "), a Wuber rider was able to book you and got ride state \"" .. tostring(r.state) .. "\" (beacon state \"" .. tostring(d.NetBeacon() and d.NetBeacon().state) .. "\").")
			end
		end,
	}

	Hunt.promise{
		id = "crew20.booked_paused_public_ignored",
		area = "CrewRule",
		text = "While you are auto-paused for an incomplete crew, AFK, flight or an instance, a buyer asking in public chat gets no invite, no auto-reply whisper, and no lead row.",
		source = "Drive.Queue publicLine (AutoPauseReason: no invite, no whisper, no lead); Drive.AutoReply CanReply",
		kind = "scenario",
		needs = {
			role = "warlock",
			crew_setup = CREW_ON,
			crew_flow = { "member_left", "member_offline", "paused_afk", "paused_flight", "paused_instance" },
			crew_event = "public_asked",
			opt_watchPublic = "on",
			opt_autoPublic = "on",
			opt_autoInvite = { "default", "on" },
			ride = "none",
		},
		check = function(ctx)
			local d = dr(ctx)
			local askName = ctx.facts.bookerName or "Nora Bell"
			local why = tostring(d.AutoPauseReason())
			if invitesTo(ctx, askName) > 0 then
				ctx:fail("While auto-paused (" .. why .. "), Wuber invited a public chat buyer (" .. askName .. ").")
			end
			if #whispersFrom(ctx, ctx.name, askName, "reply") > 0 then
				ctx:fail("While auto-paused (" .. why .. "), Wuber sent an automatic reply whisper to a public chat buyer.")
			end
			if d.customers[key(askName)] ~= nil then
				ctx:fail("While auto-paused (" .. why .. "), Wuber listed a public chat buyer on your console (" .. tostring(d.customers[key(askName)].state) .. ").")
			end
		end,
	}

	Hunt.promise{
		id = "crew20.booked_paused_whisper_waits_then_invites",
		area = "CrewRule",
		text = "A rider who whispers you for a summon while you are paused or waiting on a missing crew member stays queued without getting an invite or 'You're next' whisper, and is invited automatically when you resume or your crew returns.",
		source = "Drive.Queue onWhisper / inviteRoom; Drive.AutoLines CanLine (next); Drive.Service SetPaused / AutoPauseCheck",
		kind = "scenario",
		needs = {
			role = "warlock",
			crew_setup = CREW_ON,
			crew_flow = { "paused_manual", "member_left", "member_offline", "paused_afk" },
			crew_event = "whisper_booked",
			opt_autoInvite = { "default", "on" },
			opt_oneAtATime = "off",
			ride = "none",
			combat = "no",
		},
		check = function(ctx)
			local d = dr(ctx)
			local askName = ctx.facts.bookerName or "Nora Bell"
			d.SetLineOn("next", true)
			ctx:advance(12)

			local row = d.customers[key(askName)]
			if not row or row.state ~= "queued" then
				ctx:fail("A rider whispered while paused (" .. tostring(ctx.sit.crew_flow) .. ") and their state is \"" .. tostring(row and row.state) .. "\" instead of \"queued\".")
			end
			if invitesTo(ctx, askName) > 0 then
				ctx:fail("While paused (" .. tostring(ctx.sit.crew_flow) .. "), Wuber invited a rider who whispered.")
			end
			local last = d.LastLine and d.LastLine()
			if last and key(last.to) == key(askName) and last.kind == "next" then
				ctx:fail("While paused (" .. tostring(ctx.sit.crew_flow) .. "), Wuber sent the automatic \"You're next\" whisper to a waiting rider.")
			end

			-- Clear the pause cause
			local flow = ctx.sit.crew_flow
			if flow == "paused_manual" then
				d.SetPaused(false)
			elseif flow == "member_left" then
				ctx.w:join(ctx.me.player, ctx.w:player(ctx.facts.leftMate))
			elseif flow == "member_offline" then
				ctx.w:player(ctx.facts.offlineMate).online = true
				ctx.w:rosterChanged(ctx.me.player.group)
			elseif flow == "paused_afk" then
				ctx.facts.crewHooks.afk[key(ctx.name)] = false
				ctx.me:fire("PLAYER_FLAGS_CHANGED", "player")
			end
			if not waitFor(ctx, function() return invitesTo(ctx, askName) >= 1 end, 5) then
				ctx:fail("After clearing " .. tostring(flow) .. ", the rider who whispered during the pause was not invited automatically.")
			end
		end,
	}

	Hunt.promise{
		id = "crew20.queued_app_rider_when_crew_drops",
		area = "CrewRule",
		text = "If a Wuber rider is already accepted and waiting in your queue when a crew member leaves or disconnects, Wuber keeps a paused beacon for that rider (or declines the request) instead of broadcasting X offline while still keeping the rider stuck in accepted queue.",
		source = "Drive.Net NetBeacon (the crew is not complete: off the list; a ride already going on keeps a paused beacon, its rider keeps the driver); Net.Inbox X",
		kind = "scenario",
		needs = {
			role = "warlock",
			crew_setup = CREW_ON,
			crew_flow = "group_full_party",
			crew_event = "app_asked",
			ride = "none",
			opt_autoInvite = { "default", "on" },
			combat = "no",
		},
		check = function(ctx)
			local d = dr(ctx)
			local nora = ctx.peers.extraRider
			if not nora then ctx:cannot("no extraRider client") end
			if not (nora.W.ride and nora.W.ride.state == "accepted") then
				ctx:cannot("rider was not accepted into the full-party queue")
			end
			-- Hold auto-invite briefly while filler riders leave and one crew member leaves,
			-- leaving Nora as an accepted Wuber rider in state="queued" when the crew drops short.
			d.SetOpt("autoInvite", false)
			for _, fn in ipairs(ctx.facts.fillerRiders or {}) do
				local fc = d.customers[key(fn)]
				if fc then d.MarkPaid(fc) end
				ctx.w:leave(fn)
			end
			ctx:advance(0.5)
			ctx.w:leave(ctx.facts.removableMate)
			d.SetOpt("autoInvite", true)
			ctx:advance(10)

			local sk = key(ctx.name)
			local b = d.NetBeacon()
			local r = nora.W.ride
			local driverListed = nora.W.drivers[sk] ~= nil
			-- Either the ride was declined cleanly (not active), OR the driver kept a paused beacon so the rider keeps the driver.
			if nora.W.RideActive() and r.state == "accepted" and b == nil and not driverListed then
				ctx:fail("A crew member left while " .. nora.player.name .. " had an accepted Wuber ride in your queue: your driver sent X (unlisted from her Wuber), yet her ride stays stuck on \"accepted\" (#" .. tostring(r.position or 1) .. " in queue) with no invite possible.")
			end
		end,
	}

	---------------------------------------------------------------------------
	-- (e) /reload mid-state
	---------------------------------------------------------------------------

	Hunt.promise{
		id = "crew20.reload_keeps_manual_pause",
		area = "CrewRule",
		text = "When you pause your service and /reload, your service comes back paused on the console and on your beacon, and a queued rider is still not invited until you tap Resume.",
		source = "Drive.Core char().paused (saved) / RestoreQueue; Drive.Service IsPaused / SetPaused",
		kind = "scenario",
		needs = {
			role = "warlock",
			crew_setup = CREW_ON,
			crew_flow = "paused_manual",
			crew_event = { "reload_mid", "whisper_then_reload" },
			opt_autoInvite = { "default", "on" },
			opt_oneAtATime = "off",
			ride = "none",
			combat = "no",
		},
		check = function(ctx)
			local d = dr(ctx)
			if not d.IsOpen() then ctx:fail("You paused your service, ran /reload, and your shop came back closed.") end
			if not d.IsPaused() then ctx:fail("You paused your service, ran /reload, and your pause was forgotten.") end
			local b = d.NetBeacon()
			if not b or b.state ~= "paused" then
				ctx:fail("After /reload while paused, your beacon state is \"" .. tostring(b and b.state) .. "\" instead of \"paused\".")
			end
			if ctx.sit.crew_event == "whisper_then_reload" then
				local askName = ctx.facts.bookerName or "Nora Bell"
				local row = d.customers[key(askName)]
				if not row or row.state ~= "queued" then
					ctx:fail("A rider whispered while you were paused, you ran /reload, and their row is \"" .. tostring(row and row.state) .. "\" instead of \"queued\".")
				end
				if invitesTo(ctx, askName) > 0 then
					ctx:fail("You ran /reload while paused and Wuber invited the queued rider before you resumed.")
				end
				d.SetPaused(false)
				if not waitFor(ctx, function() return invitesTo(ctx, askName) >= 1 end, 5) then
					ctx:fail("After /reload, tapping Resume did not invite the restored queued rider.")
				end
			end
		end,
	}

	Hunt.promise{
		id = "crew20.reload_keeps_crew_short_autopause",
		area = "CrewRule",
		text = "If you are open with a missing or disconnected crew member and /reload, Wuber immediately sees your crew is still incomplete: you stay paused for the crew, stay unlisted, and invite no restored rider until the crew member returns.",
		source = "Drive.Service PLAYER_ENTERING_WORLD AutoPauseCheck / CrewShort; Drive.Core RestoreQueue",
		kind = "scenario",
		needs = {
			role = "warlock",
			crew_setup = CREW_ON,
			crew_flow = { "member_left", "member_offline" },
			crew_event = { "reload_mid", "whisper_then_reload" },
			opt_autoInvite = { "default", "on" },
			opt_oneAtATime = "off",
			ride = "none",
			combat = "no",
		},
		check = function(ctx)
			local d = dr(ctx)
			if not d.IsOpen() then ctx:fail("You ran /reload while open with an incomplete crew and your shop closed.") end
			if not d.CrewShort() or d.AutoPauseReason() ~= "crew" or d.AutoPauseLine() ~= "Paused: crew not complete" then
				ctx:fail("After /reload with an incomplete crew, AutoPauseReason/Line read (" .. tostring(d.AutoPauseReason()) .. ", " .. tostring(d.AutoPauseLine()) .. ").")
			end
			if d.NetBeacon() ~= nil then
				ctx:fail("After /reload with an incomplete crew and no active ride, your beacon is listed (" .. tostring(d.NetBeacon().state) .. ").")
			end
			if ctx.sit.crew_event == "whisper_then_reload" then
				local askName = ctx.facts.bookerName or "Nora Bell"
				local row = d.customers[key(askName)]
				if not row or row.state ~= "queued" then
					ctx:fail("A rider whispered while your crew was short, you ran /reload, and their row is \"" .. tostring(row and row.state) .. "\" instead of \"queued\".")
				end
				if invitesTo(ctx, askName) > 0 then
					ctx:fail("You ran /reload with an incomplete crew and Wuber invited the queued rider before your crew was complete.")
				end
				if ctx.sit.crew_flow == "member_left" then
					ctx.w:join(ctx.me.player, ctx.w:player(ctx.facts.leftMate))
				else
					ctx.w:player(ctx.facts.offlineMate).online = true
					ctx.w:rosterChanged(ctx.me.player.group)
				end
				if not waitFor(ctx, function() return invitesTo(ctx, askName) >= 1 end, 5) then
					ctx:fail("After /reload, your missing crew member returned and the restored queued rider was not invited.")
				end
			end
		end,
	}

	Hunt.promise{
		id = "crew20.reload_keeps_closed_crew_short",
		area = "CrewRule",
		text = "If you are closed with an incomplete crew and /reload, your shop stays closed and Open stays disabled for the missing crew.",
		source = "Drive.Service SetOpen / CrewShort; UI.Driver.Draw drawControls",
		kind = "scenario",
		needs = {
			role = "warlock",
			crew_setup = CREW_ON,
			crew_flow = { "closed_solo", "closed_one_here", "closed_one_offline" },
			crew_event = "reload_mid",
			ride = "none",
			phone = "drive",
			combat = "no",
		},
		check = function(ctx)
			local d = dr(ctx)
			if d.IsOpen() then ctx:fail("You were closed with an incomplete crew, ran /reload, and your shop opened.") end
			if not d.CrewShort() then ctx:fail("After /reload while closed with an incomplete crew, CrewShort() became false.") end
			local v = consoleOf(ctx.me)
			if not (v and v.open and ctx:visible(v.open)) then ctx:cannot("Open button not visible") end
			if v.open.inactive ~= true then
				ctx:fail("After /reload while closed with an incomplete crew, the Open button on the Drive console is live instead of disabled.")
			end
			ctx.me:clickOn(v.open)
			ctx:advance(1)
			if d.IsOpen() then
				ctx:fail("After /reload while closed with an incomplete crew, clicking Open opened the shop.")
			end
		end,
	}

	Hunt.promise{
		id = "crew20.reload_mid_ride_preserves_crew_and_ride",
		area = "CrewRule",
		text = "When you /reload with a three-person crew and an arrived rider in your group, none of your crew members are mistaken for riders, your rider stays on your console at arrived with the same fare, and trade payment completes the ride.",
		source = "Drive.Core RestoreQueue (not DR.IsCrewKey); Drive.Queue SyncRoster / NeverRider",
		kind = "scenario",
		needs = {
			role = "warlock",
			crew_setup = CREW_ON,
			crew_flow = { "none", "member_left", "member_offline", "paused_manual" },
			crew_event = "reload_mid",
			ride = "arrived",
			combat = "no",
		},
		check = function(ctx)
			local d = dr(ctx)
			local rider = ctx.peers.rider
			if not rider then ctx:cannot("no rider client") end
			for _, m in ipairs(ctx.facts.crewMates or {}) do
				if d.customers[key(m)] ~= nil then
					ctx:fail("After /reload mid-ride, crew member " .. m .. " was listed as a customer (" .. tostring(d.customers[key(m)].state) .. ").")
				end
			end
			local c = d.customers[key(rider.player.name)]
			if not c then
				ctx:fail("After /reload mid-ride, arrived rider " .. rider.player.name .. " vanished from your console.")
			end
			if c.state ~= "arrived" then
				ctx:fail("After /reload mid-ride, arrived rider " .. rider.player.name .. " has state \"" .. tostring(c.state) .. "\" instead of \"arrived\".")
			end
			if c.price ~= ctx.facts.price then
				ctx:fail("After /reload mid-ride, rider fare changed from " .. tostring(ctx.facts.price) .. " to " .. tostring(c.price) .. ".")
			end
			local fare = c.price
			if not rider.player.trade then ctx.w:openTrade(ctx.me.player, rider.player) end
			ctx.w:tradeMoney(rider.player, fare)
			ctx.w:tradeAccept(ctx.me.player)
			ctx.w:tradeAccept(rider.player)
			if not waitFor(ctx, function()
				local c2 = d.customers[key(rider.player.name)]
				return c2 and (c2.state == "paid" or c2.state == "done")
			end, 5) then
				ctx:fail("After /reload mid-ride, trading the full fare did not mark the rider paid.")
			end
		end,
	}

	Hunt.promise{
		id = "crew20.reload_crew_window_resyncs_pause_and_open",
		area = "CrewRule",
		text = "When a crew member /reloads while the captain's service is open and paused, the captain syncs the open state, crew list and pause back to the reloaded crew window without losing the pause.",
		source = "Drive.Team SyncNow (CFG, SVC, PAU, CRW, ST); Drive.Core OnLogin Hello(true)",
		kind = "scenario",
		needs = {
			role = "crew",
			crew_setup = "wuber_crew",
			crew_flow = "paused_manual",
			crew_event = "reload_mid",
			combat = "no",
		},
		check = function(ctx)
			local cap = ctx.peers.captain
			if not cap then ctx:cannot("no captain client") end
			local d = dr(ctx)
			if not waitFor(ctx, function()
				return d.Selling() == true and d.IsPaused() == true and crewKeys(ctx.me) == crewKeys(cap)
			end, 8) then
				ctx:fail("A crew member ran /reload while the captain was open and paused: captain paused=" .. tostring(cap.W.Drive.IsPaused())
					.. ", member selling=" .. tostring(d.Selling()) .. ", member paused=" .. tostring(d.IsPaused())
					.. ", crew match=" .. tostring(crewKeys(ctx.me) == crewKeys(cap)) .. ".")
			end
			if not cap.W.Drive.IsPaused() then
				ctx:fail("A crew member's /reload cleared the captain's manual pause.")
			end
		end,
	}

	Hunt.promise{
		id = "crew20.reload_group_full_keeps_queued_rider",
		area = "CrewRule",
		text = "When your party is full and a rider is waiting in your queue, a /reload keeps both your group's full seat count and the waiting rider's place in line, inviting them once a seat frees up.",
		source = "Drive.Core RestoreQueue (state == queued); Drive.Queue inviteRoom (size + pending >= MaxGroup)",
		kind = "scenario",
		needs = {
			role = "warlock",
			crew_setup = CREW_ON,
			crew_flow = "group_full_party",
			crew_event = "whisper_then_reload",
			ride = "none",
			opt_autoInvite = { "default", "on" },
			opt_oneAtATime = "off",
			combat = "no",
		},
		check = function(ctx)
			local d = dr(ctx)
			local askName = ctx.facts.bookerName or "Nora Bell"
			if d.GroupSize() ~= 5 or d.MaxGroup() ~= 5 then
				ctx:fail("After /reload on a 5/5 party, GroupSize/MaxGroup read (" .. tostring(d.GroupSize()) .. ", " .. tostring(d.MaxGroup()) .. ").")
			end
			local row = d.customers[key(askName)]
			if not row or row.state ~= "queued" then
				ctx:fail("A rider whispered while your party was 5/5, you ran /reload, and their row is \"" .. tostring(row and row.state) .. "\" instead of \"queued\".")
			end
			if invitesTo(ctx, askName) > 0 then
				ctx:fail("You ran /reload while your party was 5/5 and Wuber still sent an invite to the queued rider.")
			end
			local filler = ctx.facts.fillerRiders and ctx.facts.fillerRiders[1]
			if not filler then ctx:cannot("no filler rider") end
			local fc = d.customers[key(filler)]
			if fc then d.MarkPaid(fc) end
			ctx.w:leave(filler)
			if not waitFor(ctx, function() return invitesTo(ctx, askName) >= 1 end, 5) then
				ctx:fail("After /reload on a full party, freeing a seat did not invite the restored queued rider.")
			end
		end,
	}
end
