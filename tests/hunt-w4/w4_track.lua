-- Wave 4 (issue 211): the rider's LIVE PORTAL TRACKER (Wuber/UI/Rider/Ride.lua UI.RitualText / the kitchen card on the
-- Found screen; Net/Portal.lua hears kind G). The news comes the real way: the driver's own window sends it
-- (W.SendRitual, as its Drive.Kitchen does), the rider's window hears it over the fake network.
return function(Hunt)
	local X = Hunt.w4
	local WAY = { role = "rider", net = "one", ride = "requested", phone = "home", combat = "no", session = { "login", "reload" } }

	local function found(ctx) local ui = ctx:mod("UI.Kit").ui return ui.screens and ui.screens.found end
	-- (3.0.0) the tracker is no card of its own: its words are the page's own line, the queue's row or the foot, and its lights stand in the clickers' row
	local function card(ctx) local s = found(ctx) return s and s.taps end
	local function line(ctx)
		local s = found(ctx)
		if not (s and s.frame:IsVisible()) then return nil end
		local live = ctx.W.UI.RitualText(ctx:mod("UI.Kit").rideView())
		for _, fs in ipairs({ s.sub, s.action.label }) do
			if live and fs:IsVisible() and X.strip(fs:GetText()) == live then return live end
		end
		if live and live:find("^In the queue") and s.queueText:IsVisible() then return X.strip(s.queueText:GetText()) end
		return s.taps:IsVisible() and X.strip(s.taps.label:GetText()) .. " " .. X.strip(s.taps.count:GetText()) or nil
	end
	local function lit(ctx)
		local n = 0
		if card(ctx):IsVisible() then
			for _, dot in ipairs(found(ctx).portal.dotRow) do if dot.on:IsVisible() and dot.on:GetAlpha() > 0.5 then n = n + 1 end end
		end
		return n
	end
	-- the driver's window says how the summon goes (one G); false when it would not send
	local function news(ctx, phase, tapped, need, caster)
		local d, id = ctx.peers.driver, ctx.facts.rideId
		if not (d and id and ctx.W.ride and ctx.W.ride.id == id) then ctx:na("no ride with a driver window") end
		ctx.W.SetAdvanced(true)
		-- (the summon needs the rider in the driver's group)
		ctx.w:group({ d.player.name, ctx.name })
		ctx:advance(2)
		local ok = d.W.SendRitual(id, ctx.name, phase, tapped or 0, need or 2, caster or d.player.name, 0)
		if not ok then ctx:cannot("the driver's window would not send G " .. phase) end
		ctx:advance(1.5)
		if not (ctx.W.UI.IsShown() and found(ctx) and found(ctx).frame:IsVisible()) then ctx:na("the ride screen is not on screen") end
	end
	local function want(ctx, phase, tapped, need, words, pips)
		news(ctx, phase, tapped, need)
		local got = line(ctx)
		if got ~= words then ctx:fail(("Your driver's Wuber says %s and the tracker says %s."):format(words, got and ('"' .. got .. '"') or "nothing")) end
		if pips and lit(ctx) ~= pips then ctx:fail(("The tracker says \"%s\" with %d of 2 clicker lights lit."):format(words, lit(ctx))) end
	end
	local function short(ctx) return (ctx.peers.driver.player.name:match("^%S+")) end
	local function P(p) p.area, p.kind, p.source = "PortalTracker", "scenario", p.source or "Wuber/UI/Rider/Ride.lua (UI.RitualText, kitchenTick); Net/Portal.lua" Hunt.promise(p) end
	P{ id = "w4track.quiet_before_news", needs = WAY,
		text = "Before your driver's Wuber says anything about the summon, the ride screen shows no tracker card.",
		check = function(ctx)
			ctx.W.SetAdvanced(true)
			ctx:advance(1)
			if ctx.W.ride and ctx.W.ride.ritual then ctx:na("the driver already sent news") end
			if line(ctx) then ctx:fail("No news came from your driver and the tracker says \"" .. line(ctx) .. "\".") end
		end }
	P{ id = "w4track.caster_getting_ready", needs = WAY,
		text = "When your driver's Wuber says the caster is getting ready, the tracker names the caster.",
		check = function(ctx) want(ctx, "t", 0, 2, short(ctx) .. " is getting ready", 0) end }
	P{ id = "w4track.clickers_counted", needs = WAY,
		text = "When one of two clickers has tapped the portal, the tracker says that 1 of 2 have tapped and lights one of its two lights.",
		check = function(ctx) want(ctx, "h", 1, 2, "Clickers 1 of 2 have clicked", 1) end }
	P{ id = "w4track.summon_sent", needs = WAY,
		text = "When the summon is sent, the tracker says to accept it and lights both lights.",
		check = function(ctx) want(ctx, "s", 0, 2, "Summon sent - accept it!", 2) end }
	P{ id = "w4track.rift_closed", needs = WAY,
		text = "When the summon fails, the tracker says the rift closed and that the driver tries again, with no light lit.",
		check = function(ctx) want(ctx, "f", 0, 2, "The portal closed - trying again", 0) end }
	P{ id = "w4track.pill_agrees_when_sent", needs = { role = "rider", net = "one", ride = "summoning", phone = "home", combat = "no" }, source = "Wuber/UI/Phone.lua pillWords; Ride.lua UI.RitualText",
		text = "When the tracker says the summon was sent, the status pill at the top does not say the portal is still opening.",
		check = function(ctx)
			ctx.W.SetAdvanced(true)
			ctx:advance(1)
			if line(ctx) == "Summon sent - accept it!" and X.has(ctx, "Portal opening") then
				ctx:fail("The tracker says \"Summon sent - accept it!\" while the status pill says \"Portal opening 0 of 2\".", X.seen(ctx))
			end
		end }
	P{ id = "w4track.other_ride_ignored", needs = WAY,
		text = "News about another ride, even from your driver, never changes your tracker.",
		check = function(ctx)
			local d = ctx.peers.driver
			ctx.W.SetAdvanced(true)
			d.W.SendTo(ctx.name, "G", "zz" .. tostring(ctx.facts.rideId):sub(3), "s", 2, 2, d.player.name, 0)
			ctx:advance(2)
			if line(ctx) then ctx:fail("News about another ride came and your tracker says \"" .. line(ctx) .. "\".") end
		end }
	P{ id = "w4track.simple_hides", needs = WAY,
		text = "In Simple mode the tracker card never shows, even while your driver's Wuber sends news.",
		check = function(ctx)
			news(ctx, "h", 1, 2)
			ctx.W.SetAdvanced(false)
			ctx:advance(1)
			if line(ctx) then ctx:fail("You switched to Simple and the tracker still says \"" .. line(ctx) .. "\".") end
		end }
	P{ id = "w4track.gone_after_landing", needs = { role = "rider", net = "one", ride = "arrived", phone = "home", combat = "no" },
		text = "Once you have landed, the tracker card is gone.",
		check = function(ctx)
			ctx.W.SetAdvanced(true)
			ctx:advance(1)
			if line(ctx) then ctx:fail("You have landed and the tracker still says \"" .. line(ctx) .. "\".", X.seen(ctx)) end
		end }
	P{ id = "w4track.tip_and_fit", needs = WAY,
		text = "The tracker card has a tooltip, sits inside the Wuber window and is never scaled.",
		check = function(ctx)
			news(ctx, "h", 1, 2)
			local k = card(ctx)
			if not k:IsVisible() then ctx:fail("Your driver's Wuber sends news and no tracker card shows.", X.seen(ctx)) end
			if not X.tip(k) then ctx:fail("The tracker card has no tooltip.") end
			local win = ctx:mod("UI.Kit").ui.win
			if win and not X.inside(k, win) then ctx:fail("The tracker card sticks out of the Wuber window.") end
			if math.abs((k:GetScale() or 1) - 1) > 0.001 then ctx:fail("The tracker card is drawn scaled (" .. k:GetScale() .. ").") end
		end }
	P{ id = "w4track.queue_line", needs = WAY,
		text = "When your driver's Wuber says you are in the queue, the tracker says In the queue.",
		check = function(ctx)
			news(ctx, "q", 0, 2)
			local got = line(ctx)
			-- ("You're next" and "You're 2nd in line" when the driver's Wuber said the place too)
			if not (got and (got:find("^In the queue") or got:find("^You're %d*%a+"))) then ctx:fail("Your driver's Wuber says you are in the queue and the tracker says " .. tostring(got) .. ".") end
		end }
end
