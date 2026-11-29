-- Bug hunt wave 4 promises for UI.Share (Wuber/UI/Share.lua).
-- Prefix: b11share.
return function(Hunt)
	local function inCombat(ctx) return ctx.me.player.combat and true or false end
	local function makePill(ctx)
		local T = ctx.W.Theme
		local p = T.Pill(ctx.me.env.UIParent, "Share", "accent", 90, 30)
		T.Tip(p, "Share", "Share to chat")
		p:Show()
		return p
	end

	Hunt.promise{
		id = "b11share.register_rejects_invalid_and_accepts_valid_pill",
		area = "Share",
		text = "UI.Share.Register rejects invalid inputs and returns true for a valid pill and text function.",
		source = "Wuber/UI/Share.lua:75-91",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local S = ctx.W.UI.Share
			if S.Register(nil, function() return "hi" end) ~= false then
				ctx:fail("Share.Register accepted nil pill.", "")
			end
			local p = makePill(ctx)
			if S.Register(p, "not a function") ~= false then
				ctx:fail("Share.Register accepted non-function textFn.", "")
			end
			if S.Register(p, function() return "Hello party" end) ~= true then
				ctx:fail("Share.Register rejected valid pill.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b11share.state_solo_when_not_in_group",
		area = "Share",
		text = "UI.Share.State returns 'solo' when the player is not in a group.",
		source = "Wuber/UI/Share.lua:105-116",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local S = ctx.W.UI.Share
			local p = makePill(ctx)
			S.Register(p, function() return "My Wuber recap" end)
			ctx.me.env.IsInGroup = function() return false end
			if S.State(p) ~= "solo" then
				ctx:fail("Share.State did not return 'solo' when out of group.", tostring(S.State(p)))
			end
		end,
	}

	Hunt.promise{
		id = "b11share.state_none_for_nil_gold_or_url",
		area = "Share",
		text = "UI.Share.State returns 'none' when textFn returns nil, mentions 'gold', or contains a URL.",
		source = "Wuber/UI/Share.lua:94-110",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local S = ctx.W.UI.Share
			ctx.me.env.IsInGroup = function() return true end
			local txt = nil
			local p = makePill(ctx)
			S.Register(p, function() return txt end)
			if S.State(p) ~= "none" then ctx:fail("Expected 'none' for nil text.", tostring(S.State(p))) end
			txt = "Paid 5 gold for ride"
			if S.State(p) ~= "none" then ctx:fail("Expected 'none' for text containing 'gold'.", tostring(S.State(p))) end
			txt = "Visit https://example.com"
			if S.State(p) ~= "none" then ctx:fail("Expected 'none' for URL text.", tostring(S.State(p))) end
			txt = "Arrived at Goldshire!"
			if S.State(p) ~= (inCombat(ctx) and "combat" or "ok") then
				ctx:fail("Goldshire should be allowed by the whole-word gold filter.", tostring(S.State(p)))
			end
		end,
	}

	Hunt.promise{
		id = "b11share.state_combat_shows_after_combat_label",
		area = "Share",
		text = "In combat, UI.Share.State returns 'combat' and Share.Sync sets the pill label to 'Share after combat'.",
		source = "Wuber/UI/Share.lua:108,119-141",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local S = ctx.W.UI.Share
			ctx.me.env.IsInGroup = function() return true end
			local p = makePill(ctx)
			S.Register(p, function() return "Summon ready" end)
			ctx.me.player.combat = true
			S.Sync()
			if S.State(p) ~= "combat" then
				ctx:fail("Expected 'combat' state.", tostring(S.State(p)))
			end
			local lbl = p.label and p.label:GetText() or ""
			if lbl ~= "Share after combat" then
				ctx:fail("Pill label did not change to 'Share after combat'.", lbl)
			end
		end,
	}

	Hunt.promise{
		id = "b11share.macro_prefixes_party_raid_and_guild",
		area = "Share",
		text = "UI.Share.Macro returns '/p ' in party, '/ra ' in raid, and '/g ' when guild=true and in guild.",
		source = "Wuber/UI/Share.lua:153-167",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			local S = ctx.W.UI.Share
			local p = makePill(ctx)
			S.Register(p, function() return "My Wuber trip" end)
			ctx.me.env.IsInGroup = function() return true end
			ctx.me.env.IsInRaid = function() return false end
			local mParty = S.Macro(p)
			if mParty ~= "/p My Wuber trip" then
				ctx:fail("Expected '/p My Wuber trip'.", tostring(mParty))
			end
			ctx.me.env.IsInRaid = function() return true end
			local mRaid = S.Macro(p)
			if mRaid ~= "/ra My Wuber trip" then
				ctx:fail("Expected '/ra My Wuber trip'.", tostring(mRaid))
			end
			local pg = makePill(ctx)
			S.Register(pg, function() return "Guild trip" end, { guild = true })
			ctx.me.env.IsInGuild = function() return true end
			local mGuild = S.Macro(pg)
			if mGuild ~= "/g Guild trip" then
				ctx:fail("Expected '/g Guild trip'.", tostring(mGuild))
			end
		end,
	}

	Hunt.promise{
		id = "b11share.macro_nil_in_combat",
		area = "Share",
		text = "UI.Share.Macro returns nil while in combat.",
		source = "Wuber/UI/Share.lua:155",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local S = ctx.W.UI.Share
			ctx.me.env.IsInGroup = function() return true end
			local p = makePill(ctx)
			S.Register(p, function() return "My Wuber trip" end)
			ctx.me.player.combat = true
			if S.Macro(p) ~= nil then
				ctx:fail("Share.Macro returned a macro string in combat.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b11share.target_returns_visible_ok_pill_only_out_of_combat",
		area = "Share",
		text = "UI.Share.Target returns the visible 'ok' pill out of combat and nil in combat.",
		source = "Wuber/UI/Share.lua:144-150",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			local S = ctx.W.UI.Share
			ctx.me.env.IsInGroup = function() return true end
			local p = makePill(ctx)
			S.Register(p, function() return "My Wuber trip" end)
			S.Sync()
			if S.Target() ~= p then
				ctx:fail("Share.Target did not return the visible ready pill.", tostring(S.Target()))
			end
			ctx.me.player.combat = true
			if S.Target() ~= nil then
				ctx:fail("Share.Target returned a pill during combat.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b11share.target_skips_dock_hold_pill",
		area = "Share",
		text = "UI.Share.Target skips a pill that has dockHold set.",
		source = "Wuber/UI/Share.lua:147",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			local S = ctx.W.UI.Share
			ctx.me.env.IsInGroup = function() return true end
			local p = makePill(ctx)
			p.dockHold = true
			S.Register(p, function() return "Held pill" end)
			S.Sync()
			if S.Target() == p then
				ctx:fail("Share.Target returned a pill with dockHold=true.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b11share.shared_calls_callback_and_toasts",
		area = "Share",
		text = "UI.Share.Shared invokes opts.onShared with the shared line and shows a toast.",
		source = "Wuber/UI/Share.lua:170-180",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local S = ctx.W.UI.Share
			ctx.me.env.IsInGroup = function() return true end
			local got
			local p = makePill(ctx)
			S.Register(p, function() return "Trip summary" end, function(line) got = line end)
			S.Shared(p, "Trip summary")
			if got ~= "Trip summary" then
				ctx:fail("Share.Shared did not invoke onShared with the line.", tostring(got))
			end
			if not (ctx.W.UI.ToastShowing and ctx.W.UI.ToastShowing()) then
				ctx:fail("Share.Shared did not show a confirmation toast.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b11share.sync_hides_pill_when_solo",
		area = "Share",
		text = "UI.Share.Sync hides the registered pill when the player is solo.",
		source = "Wuber/UI/Share.lua:119-125",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local S = ctx.W.UI.Share
			ctx.me.env.IsInGroup = function() return false end
			local p = makePill(ctx)
			S.Register(p, function() return "Trip summary" end)
			S.Sync()
			if p:IsShown() then
				ctx:fail("Share.Sync left the pill shown while solo.", "")
			end
		end,
	}
end
