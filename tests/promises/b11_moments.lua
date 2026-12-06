-- Bug hunt wave 4 promises for UI.Moments (Wuber/UI/Moments.lua).
-- Prefix: b11moments.
return function(Hunt)
	local function inCombat(ctx) return ctx.me.player.combat and true or false end
	local function onScreen(ctx) return table.concat(ctx:texts(), " | ") end

	Hunt.promise{
		id = "b11moments.milestone_icon_maps_tiers_and_fallbacks",
		area = "Moments",
		text = "UI.MilestoneIcon returns the level's medal for tiers, each milestone's own glyph for known ids, and star fallback.",
		source = "Wuber/UI/Moments.lua:89-107",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local UI = ctx.W.UI
			if UI.MilestoneIcon("tier2") ~= "tier_silver" then ctx:fail("tier2 did not map to the silver medal.", "") end
			if UI.MilestoneIcon("rides10") ~= "ms_10" then ctx:fail("rides10 did not map to its number.", "") end
			if UI.MilestoneIcon("loyal") ~= "ms_heart" then ctx:fail("loyal did not map to the heart.", "") end
			if UI.MilestoneIcon("unknown_id") ~= "star" then ctx:fail("unknown_id did not fall back to star.", "") end
		end,
	}

	Hunt.promise{
		id = "b11moments.milestone_info_returns_table_or_nil",
		area = "Moments",
		text = "UI.MilestoneInfo returns a milestone info table for known ids and nil for unknown ids.",
		source = "Wuber/UI/Moments.lua:109-120",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local UI = ctx.W.UI
			local firstId = ctx.W.MILESTONES and ctx.W.MILESTONES[1] and ctx.W.MILESTONES[1].id or "first"
			local m = UI.MilestoneInfo(firstId)
			if type(m) ~= "table" then ctx:fail("MilestoneInfo('" .. tostring(firstId) .. "') did not return a table.", tostring(m)) end
			if UI.MilestoneInfo("definitely_missing_id_xyz") ~= nil then
				ctx:fail("MilestoneInfo returned non-nil for unknown id.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b11moments.celebrate_shows_pop_card_when_free",
		area = "Moments",
		text = "UI.Celebrate shows the milestone pop card when not in combat, ride, or blocked.",
		source = "Wuber/UI/Moments.lua:193-260",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			ctx:advance(16)
			if not ctx.W.UI.MayOpen("milestone") then ctx:na("MayOpen blocked") end
			ctx.W.UI.Celebrate("firstride", { "firstride" })
			ctx:advance(0.5)
			local pop = ctx.W.UI.state.pop
			if not (pop and pop:IsShown()) then
				ctx:fail("UI.Celebrate did not show the milestone pop card.", onScreen(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b11moments.clicking_pop_card_opens_trips_tab",
		area = "Moments",
		text = "Clicking the milestone pop card opens Wuber on the Trips tab.",
		source = "Wuber/UI/Moments.lua:164-174",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			ctx:advance(16)
			ctx.W.UI.Celebrate("firstride", { "firstride" })
			ctx:advance(0.5)
			local pop = ctx.W.UI.state.pop
			if not (pop and ctx:visible(pop)) then ctx:na("pop card not visible") end
			ctx.me:clickOn(pop)
			ctx:advance(0.5)
			if not (ctx.W.UI.IsShown and ctx.W.UI.IsShown()) or ctx.W.UI.state.tab ~= "Trips" then
				ctx:fail("Clicking pop card did not open Wuber on Trips tab.", "tab=" .. tostring(ctx.W.UI.state.tab))
			end
		end,
	}

	Hunt.promise{
		id = "b11moments.pop_card_waits_out_combat",
		area = "Moments",
		text = "A milestone pop card held during combat appears once combat ends.",
		source = "Wuber/UI/Moments.lua:181-205",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			ctx:advance(16)
			if not ctx.W.UI.MayOpen("milestone") then ctx:na("MayOpen blocked before combat") end
			ctx.me.player.combat = true
			ctx.W.UI.Celebrate("firstride", { "firstride" })
			ctx:advance(0.5)
			local pop = ctx.W.UI.state.pop
			if pop and pop:IsShown() then
				ctx:fail("Milestone pop card showed during combat.", "")
			end
			ctx.me.player.combat = false
			ctx.me:fire("PLAYER_REGEN_ENABLED")
			ctx:advance(1.5)
			pop = ctx.W.UI.state.pop
			if not (pop and pop:IsShown()) then
				ctx:fail("Milestone pop card did not appear after combat ended.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b11moments.pop_card_waits_for_world_map",
		area = "Moments",
		text = "A milestone pop card waits while WorldMapFrame is open and shows after closing it.",
		source = "Wuber/UI/Moments.lua:185-205",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			ctx:advance(16)
			local wm = ctx.me.env.WorldMapFrame
			if not wm then ctx:na("no WorldMapFrame") end
			wm:Show()
			ctx.W.UI.Celebrate("firstride", { "firstride" })
			ctx:advance(0.5)
			local pop = ctx.W.UI.state.pop
			if pop and pop:IsShown() then
				ctx:fail("Milestone pop card showed over WorldMapFrame.", "")
			end
			wm:Hide()
			ctx:advance(1.5)
			pop = ctx.W.UI.state.pop
			if not (pop and pop:IsShown()) then
				ctx:fail("Milestone pop card did not show after WorldMapFrame closed.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b11moments.pop_card_sits_over_bird_card_in_tooltip_strata",
		area = "Moments",
		text = "The milestone pop card sits in TOOLTIP strata at level 900 above a bird card.",
		source = "Wuber/UI/Moments.lua:128-129",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			ctx:advance(16)
			ctx.W.UI.Celebrate("firstride", { "firstride" })
			ctx:advance(0.5)
			local pop = ctx.W.UI.state.pop
			if not (pop and pop:IsShown()) then ctx:na("pop card not shown") end
			if pop:GetFrameStrata() ~= "TOOLTIP" or (pop:GetFrameLevel() or 0) < 900 then
				ctx:fail("Pop card strata/level below TOOLTIP/900.", tostring(pop:GetFrameStrata()) .. "/" .. tostring(pop:GetFrameLevel()))
			end
		end,
	}

	Hunt.promise{
		id = "b11moments.celebrate_queues_multiple_milestones_one_at_a_time",
		area = "Moments",
		text = "Multiple milestones queued via UI.Celebrate show one at a time.",
		source = "Wuber/UI/Moments.lua:193-260",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			ctx:advance(16)
			ctx.W.UI.Celebrate("firstride", { "firstride", "loyal" })
			ctx:advance(0.5)
			local pop = ctx.W.UI.state.pop
			if not (pop and pop:IsShown()) then ctx:fail("First milestone pop card did not show.", "") end
			ctx.me:clickOn(pop)
			ctx:advance(1)
			-- Second milestone should show after fade-out + 0.3s
			if not (pop and pop:IsShown()) then
				ctx:fail("Second queued milestone did not show after dismissing the first.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b11moments.raincheck_offer_waits_for_combat",
		area = "Moments",
		text = "UI.RaincheckOffer holds while in combat and opens once combat ends.",
		source = "Wuber/UI/Moments.lua:450-580",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local R = ctx.W.Raincheck
			if not (R and type(R.Pending) == "function") then ctx:na("no W.Raincheck.Pending") end
			ctx:advance(16)
			if not ctx.W.UI.MayOpen("raincheck") then ctx:na("MayOpen blocked before combat") end
			local origPending = R.Pending
			R.Pending = function() return { { id = "rc-test-1", driver = "Mia-Realm", cover = 5000, expires = 9999999999 } } end
			ctx.me.player.combat = true
			local shownInCombat = ctx.W.UI.RaincheckOffer()
			if shownInCombat then
				R.Pending = origPending
				ctx:fail("Raincheck offer card showed during combat.", "")
			end
			ctx.me.player.combat = false
			ctx.me:fire("PLAYER_REGEN_ENABLED")
			ctx:advance(1.5)
			R.Pending = origPending
			local rc = ctx.W.UI.state.rcOffer
			if not (rc and rc:IsShown()) then
				ctx:fail("Raincheck offer card did not show after combat.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b11moments.ride_accepted_shows_toast",
		area = "Moments",
		text = "Moving a ride to accepted shows a toast with the driver and destination.",
		source = "Wuber/UI/Moments.lua:43-81",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			ctx.W.ride = {
				id = "mom-ride-1",
				driver = "Mia-Realm",
				driverKey = "mia-realm",
				dest = "Orgrimmar",
				price = 5000,
				state = "accepted",
			}
			ctx.W.Fire("RIDE")
			ctx:advance(0.2)
			if not (ctx.W.UI.ToastShowing and ctx.W.UI.ToastShowing()) then
				ctx:fail("RIDE event for accepted ride did not show a toast.", "")
			end
		end,
	}
end
