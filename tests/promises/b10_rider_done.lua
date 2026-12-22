-- Bug hunt wave 4 promises for UI.Rider.Done (Wuber/UI/Rider/Done.lua).
-- Prefix: b10done.
return function(Hunt)
	local function ui(ctx)
		local K = ctx:mod("UI.Kit")
		return K and K.ui or {}
	end
	local function inCombat(ctx) return ctx.me.player.combat and true or false end
	local function onScreen(ctx) return table.concat(ctx:texts(), " | ") end

	local function showRideScreen(ctx, screen, ride)
		if inCombat(ctx) then ctx:na("in combat") end
		local W = ctx.W
		if not (W.UI.IsShown and W.UI.IsShown()) then
			W.UI.Toggle(true)
			ctx:advance(2.5)
		end
		W.ride = ride
		W.UI.Show(screen)
		ctx:note("show " .. screen .. " screen")
		ctx:advance(0.5)
		local u = ui(ctx)
		local scr = u.screens and u.screens[screen]
		if not (scr and scr.frame and scr.frame:IsShown()) then
			ctx:na(screen .. " screen did not open")
		end
		return scr
	end

	local function paidRide(ctx, extra)
		local r = {
			id = "ride-done-1",
			driver = "Mia-Realm",
			driverKey = "mia-realm",
			dest = "Undercity",
			service = "Mia's Portal",
			price = 6000,
			paid = 6000,
			state = "done",
			arrived = true,
			saved = 180,
			savedHow = "own",
		}
		if extra then for k, v in pairs(extra) do r[k] = v end end
		return r
	end

	Hunt.promise{
		id = "b10done.paid_done_shows_title_stars_and_saved_pill",
		area = "RiderDone",
		text = "A paid Done screen shows the destination and paid amount, five rating stars, and the time-saved pill.",
		source = "Wuber/UI/Rider/Done.lua:84-187,335-368",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local s = showRideScreen(ctx, "done", paidRide(ctx))
			local title, paid = s.title:GetText() or "", s.paid:IsVisible() and s.paid:GetText() or ""
			if not title:find("Undercity", 1, true) or not paid:find("Paid 60s", 1, true) then
				ctx:fail("Done page does not show the place and what was paid.", "title=" .. title .. " paid=" .. paid)
			end
			for i = 1, 5 do
				if not (s.stars[i] and s.stars[i]:IsShown()) then
					ctx:fail("Rating star " .. i .. " is hidden on a paid Done screen.", "")
				end
			end
			if not (s.savedPill and s.savedPill:IsShown()) then
				ctx:fail("Time-saved pill is hidden on a paid Done screen.", onScreen(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b10done.star_click_rates_and_locks_stars",
		area = "RiderDone",
		text = "Clicking a star on the Done screen sends the rating, fills the chosen stars, and thanks the rider.",
		source = "Wuber/UI/Rider/Done.lua:174-185",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local ratedStars
			ctx.W.Rate = function(n) ratedStars = n return true end
			local s = showRideScreen(ctx, "done", paidRide(ctx))
			if not (s.stars[4] and ctx:visible(s.stars[4])) then ctx:na("star 4 not visible") end
			ctx.me:clickOn(s.stars[4])
			ctx:note("click 4th star")
			ctx:advance(0.3)
			if ratedStars ~= 4 or not s.rated then
				ctx:fail("Clicking 4th star did not record a 4-star rating.", "ratedStars=" .. tostring(ratedStars))
			end
			local note = s.rate.note:GetText() or ""
			if not note:find("4 stars", 1, true) then
				ctx:fail("Rating note did not thank the rider for 4 stars.", "note=" .. note)
			end
		end,
	}

	Hunt.promise{
		id = "b10done.done_button_dismisses_to_home",
		area = "RiderDone",
		text = "Clicking Done on the Done screen dismisses the ride and returns to Home.",
		source = "Wuber/UI/Rider/Done.lua:220-226",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local s = showRideScreen(ctx, "done", paidRide(ctx))
			if not (s.done and ctx:visible(s.done)) then ctx:na("Done button not visible") end
			ctx.me:clickOn(s.done)
			ctx:note("click Done")
			ctx:advance(0.4)
			if ui(ctx).tab == "Done" or s.frame:IsShown() then
				ctx:fail("Clicking Done did not leave the Done screen.", onScreen(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b10done.unpaid_done_hides_stars_and_warns",
		area = "RiderDone",
		text = "An unpaid Done screen shows 'Ride ended', hides stars and time-saved pills, and warns about blocking.",
		source = "Wuber/UI/Rider/Done.lua:289-334",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local s = showRideScreen(ctx, "done", paidRide(ctx, { paid = 0, unpaid = true }))
			if (s.title:GetText() or "") ~= "Ride ended" then
				ctx:fail("Unpaid Done screen title is not 'Ride ended'.", "title=" .. tostring(s.title:GetText()))
			end
			if s.stars[1]:IsShown() or s.savedPill:IsShown() then
				ctx:fail("Unpaid Done screen showed rating stars or saved pill.", "")
			end
			if not (s.unpaidText and s.unpaidText:IsShown()) then
				ctx:fail("Unpaid Done screen did not show the unpaid warning.", onScreen(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b10done.removed_unpaid_shows_removed_no_mail_line",
		area = "RiderDone",
		text = "If removed from the group before taking a summon, the unpaid Done screen says 'Removed from the group' with no mail payment line.",
		source = "Wuber/UI/Rider/Done.lua:314-325",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local s = showRideScreen(ctx, "done", paidRide(ctx, { paid = 0, unpaid = true, removed = true }))
			local txt = s.unpaidText:GetText() or ""
			if not txt:find("Removed from the group", 1, true) then
				ctx:fail("Removed unpaid Done screen did not say 'Removed from the group'.", "text=" .. txt)
			end
			if s.mailLine ~= nil then
				ctx:fail("Removed unpaid Done screen included a mail payment line.", "mailLine=" .. tostring(s.mailLine))
			end
		end,
	}

	Hunt.promise{
		id = "b10done.raincheck_askable_false_after_arrived",
		area = "RiderDone",
		text = "UI.RaincheckAskable returns false once the rider has arrived.",
		source = "Wuber/UI/Rider/Done.lua:43-55",
		kind = "scenario",
		check = function(ctx)
			local r = paidRide(ctx, { state = "done", arrived = true })
			local rv = { id = r.id, price = r.price, state = r.state, raw = r }
			if ctx.W.UI.RaincheckAskable(rv) then
				ctx:fail("UI.RaincheckAskable returned true for an arrived ride.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b10done.sorry_timeout_shows_no_answer_copy",
		area = "RiderDone",
		text = "A timed-out ride on the Sorry screen says 'No answer from <driver>'.",
		source = "Wuber/UI/Rider/Done.lua:460-463",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local s = showRideScreen(ctx, "sorry", paidRide(ctx, { state = "timeout", paid = 0, arrived = false }))
			local title = s.title:GetText() or ""
			if not title:find("No answer from Mia", 1, true) then
				ctx:fail("Timeout Sorry screen did not say 'No answer from Mia'.", "title=" .. title)
			end
		end,
	}

	Hunt.promise{
		id = "b10done.sorry_cancelled_shows_ride_cancelled",
		area = "RiderDone",
		text = "A cancelled ride on the Sorry screen says 'Ride cancelled'.",
		source = "Wuber/UI/Rider/Done.lua:464-472",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local s = showRideScreen(ctx, "sorry", paidRide(ctx, { state = "cancelled", paid = 0, arrived = false }))
			if (s.title:GetText() or "") ~= "Ride cancelled" then
				ctx:fail("Cancelled Sorry screen did not say 'Ride cancelled'.", "title=" .. tostring(s.title:GetText()))
			end
		end,
	}

	Hunt.promise{
		id = "b10done.sorry_failed_shows_didnt_work_out",
		area = "RiderDone",
		text = "A failed ride on the Sorry screen says 'This ride didn't work out'.",
		source = "Wuber/UI/Rider/Done.lua:473-476",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local s = showRideScreen(ctx, "sorry", paidRide(ctx, { state = "failed", paid = 0, arrived = false }))
			if (s.title:GetText() or "") ~= "This ride didn't work out" then
				ctx:fail("Failed Sorry screen did not say 'This ride didn't work out'.", "title=" .. tostring(s.title:GetText()))
			end
		end,
	}

	Hunt.promise{
		id = "b10done.sorry_declined_busy_shows_reason_copy",
		area = "RiderDone",
		text = "A declined ride with reason 'busy' shows '<driver> can't take this one' and 'They're busy with another ride.'.",
		source = "Wuber/UI/Rider/Done.lua:376-382,477-481",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local s = showRideScreen(ctx, "sorry", paidRide(ctx, { state = "declined", reason = "busy", paid = 0, arrived = false }))
			local title = s.title:GetText() or ""
			local sub = s.sub:GetText() or ""
			if not title:find("Mia can't take this one", 1, true) or not sub:find("busy with another ride", 1, true) then
				ctx:fail("Declined Sorry screen did not show busy reason copy.", "title=" .. title .. " sub=" .. sub)
			end
		end,
	}

	Hunt.promise{
		id = "b10done.sorry_try_another_driver_dismisses",
		area = "RiderDone",
		text = "Clicking 'Try another driver' on the Sorry screen dismisses the ride back to Home.",
		source = "Wuber/UI/Rider/Done.lua:448-450",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local s = showRideScreen(ctx, "sorry", paidRide(ctx, { state = "failed", paid = 0, arrived = false }))
			if not (s.again and ctx:visible(s.again)) then ctx:na("Try another driver button not visible") end
			ctx.me:clickOn(s.again)
			ctx:note("click Try another driver")
			ctx:advance(0.4)
			if s.frame:IsShown() then
				ctx:fail("Clicking Try another driver left the Sorry screen open.", onScreen(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b10done.sorry_raincheck_button_shown_when_paid_failed",
		area = "RiderDone",
		text = "When a paid ride fails before arrival, the Sorry screen shows 'Ask for a raincheck'.",
		source = "Wuber/UI/Rider/Done.lua:43-55,482-483",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local nowT = (ctx.W.Now and ctx.W.Now()) or time()
			local r = paidRide(ctx, { state = "failed", paid = 6000, paidAt = nowT, arrived = false })
			local R = ctx.W.Raincheck
			if type(R) == "table" and type(R.CanAsk) == "function" and not R.CanAsk(r.id) then
				ctx:na("Raincheck.CanAsk is false for synthetic ride")
			end
			local s = showRideScreen(ctx, "sorry", r)
			if not (s.ask and s.ask:IsShown()) then
				ctx:fail("Sorry screen hid 'Ask for a raincheck' for a freshly paid failed ride.", onScreen(ctx))
			end
		end,
	}
end
