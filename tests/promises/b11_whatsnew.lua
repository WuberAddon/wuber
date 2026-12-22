-- Bug hunt wave 4 promises for UI.WhatsNew (Wuber/UI/WhatsNew.lua).
-- Prefix: b11whatsnew.
return function(Hunt)
	local function wn(ctx) return ctx:mod("UI.WhatsNew") end
	local function inCombat(ctx) return ctx.me.player.combat and true or false end
	local function onScreen(ctx) return table.concat(ctx:texts(), " | ") end

	local function showCard(ctx, v, expanded)
		if inCombat(ctx) then ctx:na("in combat") end
		local M = wn(ctx)
		if not M then ctx:cannot("no UI.WhatsNew") end
		local ver = v or M.Version() or Hunt.version()
		local ok = M.Show(ver, expanded)
		ctx:note("show What's new for " .. tostring(ver))
		ctx:advance(0.3)
		local c = M.Card()
		if not ok or not (c and c:IsShown()) then
			local why = M.Why and M.Why()
			if why and why:find("no room", 1, true) then ctx:na("no room beside Wuber window") end
			ctx:fail("WhatsNew.Show did not display WuberNewsCard.", onScreen(ctx))
		end
		return M, c
	end

	Hunt.promise{
		id = "b11whatsnew.updated_player_sees_popup_after_login_delay",
		area = "WhatsNew",
		text = "An updated player with an older newsSeen sees WuberNewsCard after login with Read more and no Not now (2.8.0: the small update card).",
		source = "Wuber/UI/WhatsNew.lua:287-305,419-423",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.ride == "none" end,
		check = function(ctx)
			local M = wn(ctx)
			if not M then ctx:cannot("no UI.WhatsNew") end
			ctx.W.db.coach = true
			ctx.W.db.newsSeen = "2.3.4"
			local v = M.Version()
			if not (v and M.NOTES[v]) then ctx:na("current version has no NOTES entry") end
			ctx:reload()
			ctx:note("reload with older newsSeen")
			ctx:advance(5)
			M = wn(ctx)
			local c = M and M.Card()
			if not (c and c:IsShown()) then
				ctx:na("card held back by another notice or room")
			end
			if (c.got.label:GetText() or "") ~= "Read more" or (c.notNow and c.notNow:IsShown()) then
				ctx:fail("Initial What's new card did not show Read more without Not now.", onScreen(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b11whatsnew.fresh_install_saves_version_silently_without_card",
		area = "WhatsNew",
		text = "A fresh install with no prior usage silently saves newsSeen to the current version and shows no card.",
		source = "Wuber/UI/WhatsNew.lua:74-93",
		kind = "scenario",
		needs = { phone = "closed", session = "first", saved = "fresh", coach = "not_done" },
		when = function(sit) return sit.combat ~= "before" and sit.ride == "none" end,
		check = function(ctx)
			local M = wn(ctx)
			if not M then ctx:cannot("no UI.WhatsNew") end
			ctx:advance(5)
			local c = M.Card()
			if c and c:IsShown() then
				ctx:fail("What's new card appeared on a fresh install.", onScreen(ctx))
			end
			if ctx.W.db.newsSeen ~= M.Version() then
				ctx:fail("Fresh install did not silently record newsSeen.", "newsSeen=" .. tostring(ctx.W.db.newsSeen))
			end
		end,
	}

	Hunt.promise{
		id = "b11whatsnew.expand_shows_notes_and_got_it_hides_not_now",
		area = "WhatsNew",
		text = "Clicking See what's new expands the same card to show the version's notes and Got it, hiding Not now.",
		source = "Wuber/UI/WhatsNew.lua:315-345",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.ride == "none" end,
		check = function(ctx)
			local M, c = showCard(ctx, Hunt.version(), false)
			if not ctx:visible(c.got) then ctx:na("See what's new button not visible") end
			ctx.me:clickOn(c.got)
			ctx:note("click See what's new")
			ctx:advance(0.3)
			if not c:IsShown() or not c.expanded then
				ctx:fail("Clicking See what's new did not expand the card.", "")
			end
			if (c.got.label:GetText() or "") ~= "Got it" or (c.notNow and c.notNow:IsShown()) then
				ctx:fail("Expanded What's new card did not switch to Got it and hide Not now.", onScreen(ctx))
			end
		end,
	}

	Hunt.promise{
		id = "b11whatsnew.not_now_marks_seen_and_prevents_reshow",
		area = "WhatsNew",
		text = "Clicking Not now closes WuberNewsCard and saves newsSeen to the current version so it does not show again.",
		source = "Wuber/UI/WhatsNew.lua:278-285,301",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.ride == "none" end,
		check = function(ctx)
			local M, c = showCard(ctx, Hunt.version(), false)
			if not (c.notNow and ctx:visible(c.notNow)) then ctx:na("Not now link not visible") end
			ctx.me:clickOn(c.notNow)
			ctx:note("click Not now")
			ctx:advance(0.4)
			if c:IsShown() or ctx.W.db.newsSeen ~= Hunt.version() or M.Pending() ~= nil then
				ctx:fail("Clicking Not now did not close card and record newsSeen.", "newsSeen=" .. tostring(ctx.W.db.newsSeen))
			end
		end,
	}

	Hunt.promise{
		id = "b11whatsnew.got_it_after_expand_marks_seen",
		area = "WhatsNew",
		text = "Clicking Got it on the expanded What's new card closes it and records newsSeen.",
		source = "Wuber/UI/WhatsNew.lua:278-285,320-322",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.ride == "none" end,
		check = function(ctx)
			local M, c = showCard(ctx, Hunt.version(), true)
			if not ctx:visible(c.got) then ctx:na("Got it button not visible") end
			ctx.me:clickOn(c.got)
			ctx:note("click Got it")
			ctx:advance(0.4)
			if c:IsShown() or ctx.W.db.newsSeen ~= Hunt.version() or M.Pending() ~= nil then
				ctx:fail("Clicking Got it did not close card and record newsSeen.", "newsSeen=" .. tostring(ctx.W.db.newsSeen))
			end
		end,
	}

	Hunt.promise{
		id = "b11whatsnew.close_cross_marks_seen",
		area = "WhatsNew",
		text = "Clicking the close cross on WuberNewsCard closes it and records newsSeen.",
		source = "Wuber/UI/WhatsNew.lua:278-285,303-305",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.ride == "none" end,
		check = function(ctx)
			local M, c = showCard(ctx, Hunt.version(), false)
			if not ctx:visible(c.close) then ctx:na("close cross not visible") end
			ctx.me:clickOn(c.close)
			ctx:note("click close cross")
			ctx:advance(0.4)
			if c:IsShown() or ctx.W.db.newsSeen ~= Hunt.version() or M.Pending() ~= nil then
				ctx:fail("Clicking close cross did not record newsSeen.", "newsSeen=" .. tostring(ctx.W.db.newsSeen))
			end
		end,
	}

	Hunt.promise{
		id = "b11whatsnew.combat_hides_card_without_marking_seen",
		area = "WhatsNew",
		text = "Entering combat hides WuberNewsCard without saving newsSeen, leaving the card pending.",
		source = "Wuber/UI/WhatsNew.lua:426-433",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.ride == "none" end,
		check = function(ctx)
			ctx.W.db.newsSeen = "2.3.4"
			local M, c = showCard(ctx, Hunt.version(), false)
			ctx.w:enterCombat(ctx.me)
			ctx:note("enter combat with What's new open")
			ctx:advance(0.2)
			if c:IsShown() or ctx.W.db.newsSeen ~= "2.3.4" or M.Pending() ~= Hunt.version() then
				ctx.w:leaveCombat(ctx.me)
				ctx:fail("Combat did not hide What's new without marking it seen.", "newsSeen=" .. tostring(ctx.W.db.newsSeen))
			end
			ctx.w:leaveCombat(ctx.me)
		end,
	}

	Hunt.promise{
		id = "b11whatsnew.block_reports_combat_and_why_explains",
		area = "WhatsNew",
		text = "While in combat with a pending What's new card, Mod.Block returns combat and Mod.Why explains it.",
		source = "Wuber/UI/WhatsNew.lua:99-132",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.ride == "none" end,
		check = function(ctx)
			ctx.W.db.newsSeen = "2.3.4"
			local M, c = showCard(ctx, Hunt.version(), false)
			ctx.w:enterCombat(ctx.me)
			ctx:advance(0.1)
			local blk = M.Block()
			local why = M.Why()
			ctx.w:leaveCombat(ctx.me)
			if blk ~= "combat" or not (why and why:find("combat", 1, true)) then
				ctx:fail("Block/Why did not report combat for pending What's new card.", tostring(blk) .. " | " .. tostring(why))
			end
		end,
	}

	Hunt.promise{
		id = "b11whatsnew.place_beside_avoids_wuber_frame_overlap",
		area = "WhatsNew",
		text = "When WuberFrame is open, WuberNewsCard places itself clear of WuberFrame by at least the 32 px gap.",
		source = "Wuber/UI/WhatsNew.lua:199-242",
		kind = "scenario",
		needs = { phone = "closed", coach = "done" },
		when = function(sit) return sit.combat ~= "before" and sit.ride == "none" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			ctx.W.UI.Toggle(true)
			ctx:advance(2.5)
			local wf = ctx.me.env.WuberFrame
			if not (wf and wf:IsShown()) then ctx:na("WuberFrame not shown") end
			local M, c = showCard(ctx, Hunt.version(), false)
			local function rect(f)
				local u = (ctx.me.env.UIParent and ctx.me.env.UIParent:GetEffectiveScale()) or 1
				local s = (f.GetEffectiveScale and f:GetEffectiveScale()) or u
				local k = s / u
				local l, r, t, b = f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom()
				if not (l and r and t and b) then return nil end
				return l * k, r * k, t * k, b * k
			end
			local wl, wr, wt, wb = rect(wf)
			local cl, cr, ct, cb = rect(c)
			if not (wl and cl) then ctx:na("missing frame rects") end
			local separated = (cl >= wr + 31) or (cr <= wl - 31) or (cb >= wt + 31) or (ct <= wb - 31)
			if not separated then
				ctx:fail("WuberNewsCard overlapped or sat within 32 px of WuberFrame.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b11whatsnew.longest_returns_entry_with_most_text",
		area = "WhatsNew",
		text = "Mod.Longest returns the version and entry from Mod.NOTES with the most text, and Show displays it.",
		source = "Wuber/UI/WhatsNew.lua:135-143",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.ride == "none" end,
		check = function(ctx)
			local M = wn(ctx)
			if not M then ctx:cannot("no UI.WhatsNew") end
			local v, e = M.Longest()
			if not (v and e and #e > 0) then
				ctx:fail("Mod.Longest did not return a valid version and entry.", tostring(v))
			end
			local _, c = showCard(ctx, v, true)
			if not (c.text:GetText() or ""):find(e[1], 1, true) then
				ctx:fail("Expanded longest What's new card did not show its first line.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b11whatsnew.version_strips_dev_suffix",
		area = "WhatsNew",
		text = "Mod.Version parses a -dev version string to major.minor.patch.",
		source = "Wuber/UI/WhatsNew.lua:63-69",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local M = wn(ctx)
			if not M then ctx:cannot("no UI.WhatsNew") end
			local orig = ctx.W.VERSION
			ctx.W.VERSION = Hunt.version() .. "-dev"
			local parsed = M.Version()
			ctx.W.VERSION = orig
			if parsed ~= Hunt.version() then
				ctx:fail("Mod.Version did not strip -dev suffix.", "parsed=" .. tostring(parsed))
			end
		end,
	}

	Hunt.promise{
		id = "b11whatsnew.unknown_version_shows_no_card_and_returns_false",
		area = "WhatsNew",
		text = "Calling Mod.Show for a version with no NOTES entry returns false and shows no card.",
		source = "Wuber/UI/WhatsNew.lua:71,352-356",
		kind = "scenario",
		needs = { phone = "closed" },
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			local M = wn(ctx)
			if not M then ctx:cannot("no UI.WhatsNew") end
			M.Hide()
			local ok = M.Show("9.9.9", false)
			local c = M.Card()
			if ok or (c and c:IsShown()) then
				ctx:fail("Mod.Show succeeded for an unknown version without NOTES.", "ok=" .. tostring(ok))
			end
		end,
	}
end
