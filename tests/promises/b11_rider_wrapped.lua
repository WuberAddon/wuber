-- Bug hunt wave 4 promises for UI.Rider.Wrapped (Wuber/UI/Rider/Wrapped.lua).
-- Prefix: b11wrapped.
return function(Hunt)
	local function inCombat(ctx) return ctx.me.player.combat and true or false end
	local function mod(ctx) return ctx:mod("UI.Rider.Wrapped") end

	local function sampleRecap(extra)
		local r = {
			name = "October",
			rides = 14,
			places = 6,
			topPlace = "Orgrimmar",
			saved = 7200,
			about = false,
			flightSaved = 15000,
			topDriver = "Mia",
			topDriverN = 5,
			longestHop = { from = "Ratchet", to = "Winterspring" },
			newPlaces = { "Winterspring", "Tanaris", "Silithus", "Felwood" },
			streak = 3,
			tier = 2,
		}
		if extra then for k, v in pairs(extra) do r[k] = v end end
		return r
	end

	Hunt.promise{
		id = "b11wrapped.share_text_formats_summons_saved_and_driver",
		area = "RiderWrapped",
		text = "Mod.ShareText formats summons, time saved, and favourite driver, omitting saved under 60s.",
		source = "Wuber/UI/Rider/Wrapped.lua:126-134",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local M = mod(ctx)
			if not M then ctx:cannot("no UI.Rider.Wrapped") end
			local txt = M.ShareText(sampleRecap())
			if not (txt and txt:find("14 summons", 1, true) and txt:find("favourite driver Mia", 1, true)) then
				ctx:fail("ShareText missing summons or favourite driver.", tostring(txt))
			end
			local shortTxt = M.ShareText({ name = "October", rides = 1, places = 1, saved = 30 })
			if not shortTxt or shortTxt:find("saved", 1, true) or not shortTxt:find("1 summon.", 1, true) then
				ctx:fail("ShareText did not omit saved<60s or singularize 1 summon.", tostring(shortTxt))
			end
		end,
	}

	Hunt.promise{
		id = "b11wrapped.share_text_uses_about_prefix_when_estimated",
		area = "RiderWrapped",
		text = "Mod.ShareText prefixes saved time with 'about ' when recap.about is true.",
		source = "Wuber/UI/Rider/Wrapped.lua:129",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local M = mod(ctx)
			local txt = M.ShareText(sampleRecap({ about = true }))
			if not (txt and txt:find("about ", 1, true)) then
				ctx:fail("ShareText did not include 'about ' for estimated savings.", tostring(txt))
			end
		end,
	}

	Hunt.promise{
		id = "b11wrapped.slides_builds_5_for_rider_and_6_with_driver",
		area = "RiderWrapped",
		text = "Mod.Slides returns 5 slides for a rider-only month and 6 slides when driver.rides > 0.",
		source = "Wuber/UI/Rider/Wrapped.lua:137-175",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local M = mod(ctx)
			local s5 = M.Slides(sampleRecap())
			if #s5 ~= 5 then ctx:fail("Expected 5 slides without driver recap.", tostring(#s5)) end
			local s6 = M.Slides(sampleRecap({ driver = { rides = 4, gold = 20000, bestHour = 21, helpers = 2 } }))
			if #s6 ~= 6 then ctx:fail("Expected 6 slides with driver recap.", tostring(#s6)) end
		end,
	}

	Hunt.promise{
		id = "b11wrapped.slides_notes_capped_last_100_rides",
		area = "RiderWrapped",
		text = "Mod.Slides includes 'From your last 100 rides' on the summary slide when recap.capped is true.",
		source = "Wuber/UI/Rider/Wrapped.lua:172",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local M = mod(ctx)
			local slides = M.Slides(sampleRecap({ capped = true }))
			local sum = slides[#slides]
			local found = false
			for _, l in ipairs(sum.lines or {}) do
				if l:find("last 100 rides", 1, true) then found = true end
			end
			if not found then
				ctx:fail("Summary slide did not note 'From your last 100 rides'.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b11wrapped.mark_seen_suppresses_due",
		area = "RiderWrapped",
		text = "Mod.MarkSeen records YYYY-MM in W.db.wrapped.seen so Mod.Due returns nil for that month.",
		source = "Wuber/UI/Rider/Wrapped.lua:93-109",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local M = mod(ctx)
			M.MarkSeen(2099, 12)
			if not (ctx.W.db.wrapped and ctx.W.db.wrapped.seen == "2099-12") then
				ctx:fail("MarkSeen did not store '2099-12'.", tostring(ctx.W.db.wrapped and ctx.W.db.wrapped.seen))
			end
			if M.Due() ~= nil then
				ctx:fail("Mod.Due() still returned a month when seen='2099-12'.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b11wrapped.months_returns_table_of_prior_months",
		area = "RiderWrapped",
		text = "Mod.Months returns a list (at most 6 entries) of prior months with rides.",
		source = "Wuber/UI/Rider/Wrapped.lua:112-123",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local M = mod(ctx)
			local list = M.Months()
			if type(list) ~= "table" or #list > 6 then
				ctx:fail("Mod.Months() returned invalid list.", tostring(type(list)))
			end
		end,
	}

	Hunt.promise{
		id = "b11wrapped.open_and_close_toggles_story_visibility",
		area = "RiderWrapped",
		text = "Mod.Open opens the Wrapped story over Trips (Mod.Shown=true) and Mod.Close hides it.",
		source = "Wuber/UI/Rider/Wrapped.lua:240-390",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			local W = ctx.W
			local CW = ctx:mod("Core.Wrapped")
			if not (CW and CW.Month) then ctx:cannot("no Core.Wrapped") end
			local origMonth = CW.Month
			CW.Month = function() return sampleRecap() end
			W.UI.Toggle(true)
			ctx:advance(0.5)
			W.UI.SelectTab("Trips")
			ctx:advance(0.3)
			local M = mod(ctx)
			M.Open(2026, 10)
			ctx:advance(0.3)
			local shown = M.Shown()
			M.Close()
			ctx:advance(0.3)
			local closed = not M.Shown()
			CW.Month = origMonth
			if not shown then ctx:fail("Mod.Open did not show Wrapped story.", "") end
			if not closed then ctx:fail("Mod.Close did not hide Wrapped story.", "") end
		end,
	}

	Hunt.promise{
		id = "b11wrapped.next_and_prev_step_through_slides",
		area = "RiderWrapped",
		text = "Mod.Next and Mod.Prev step forward and backward through the Wrapped slides.",
		source = "Wuber/UI/Rider/Wrapped.lua:340-410",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			local W = ctx.W
			local CW = ctx:mod("Core.Wrapped")
			local origMonth = CW.Month
			CW.Month = function() return sampleRecap() end
			W.UI.Toggle(true)
			ctx:advance(0.5)
			W.UI.SelectTab("Trips")
			ctx:advance(0.3)
			local M = mod(ctx)
			M.Open(2026, 10)
			ctx:advance(0.2)
			M.Next()
			ctx:advance(0.2)
			M.Prev()
			ctx:advance(0.2)
			local stillShown = M.Shown()
			M.Close()
			CW.Month = origMonth
			if not stillShown then
				ctx:fail("Wrapped story closed unexpectedly during Next/Prev.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b11wrapped.open_hides_trips_alpha_and_close_restores_it",
		area = "RiderWrapped",
		text = "Opening Wrapped sets underlying Trips widgets alpha to 0 and Close restores them to 1.",
		source = "Wuber/UI/Rider/Wrapped.lua:53-64",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			local W = ctx.W
			local CW = ctx:mod("Core.Wrapped")
			local origMonth = CW.Month
			CW.Month = function() return sampleRecap() end
			W.UI.Toggle(true)
			ctx:advance(0.5)
			W.UI.SelectTab("Trips")
			ctx:advance(0.3)
			local M = mod(ctx)
			M.Open(2026, 10)
			ctx:advance(0.2)
			local tr = W.UI.trips
			local aOpen = tr and tr.clip and tr.clip:GetAlpha()
			M.Close()
			ctx:advance(0.2)
			local aClose = tr and tr.clip and tr.clip:GetAlpha()
			CW.Month = origMonth
			if aOpen ~= 0 then ctx:fail("Trips clip alpha was not 0 while Wrapped was open.", tostring(aOpen)) end
			if aClose ~= 1 then ctx:fail("Trips clip alpha was not restored to 1 on Close.", tostring(aClose)) end
		end,
	}

	Hunt.promise{
		id = "b11wrapped.card_and_chip_return_frames_when_built",
		area = "RiderWrapped",
		text = "The Trips tab offers last month's Wrapped: its card, or the Wrapped chip when the card was seen.",
		source = "Wuber/UI/Rider/Wrapped.lua (UI.Block)",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			local W = ctx.W
			if not W.Advanced() then ctx:na("Simple has no recap") end
			local CW = ctx:mod("Core.Wrapped")
			local origMonth = CW.Month
			CW.Month = function() return sampleRecap() end
			W.UI.Toggle(true)
			ctx:advance(0.5)
			W.UI.SelectTab("Trips")
			ctx:advance(0.3)
			local tr = W.UI.trips
			local offered = tr and (tr.wrapCard and tr.wrapCard:IsVisible() or tr.wrapChip and tr.wrapChip:IsVisible())
			CW.Month = origMonth
			if not offered then ctx:fail("neither the Wrapped card nor the Wrapped chip is on the Trips tab.", "") end
		end,
	}
end
