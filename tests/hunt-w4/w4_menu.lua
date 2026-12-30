-- Wave 4 (issue 211): the driver's ROW MENU (Wuber/UI/Driver/Sheets.lua D.screens.menu, opened by a queue row's "...").
-- Every step is a click on the frame on top (c:clickOn); the menu is read from D.ui.sheets.menu.
return function(Hunt)
	local X = Hunt.w4
	local ON_QUEUE = { "requested", "invited", "summoning", "arrived" }
	local NEEDS = { role = { "warlock", "friend" }, phone = "drive_direct", ride = ON_QUEUE, combat = "no" }

	local function cust(ctx, name)
		for _, c in pairs(ctx.W.Drive.customers or {}) do if type(c) == "table" and c.name == name then return c end end
	end
	local function row(ctx, name)
		local v = ctx.W.Driver.ui and ctx.W.Driver.ui.console
		for _, r in ipairs(v and v.rows or {}) do
			if r:IsVisible() and r.c and r.c.name == name then return r end
		end
	end
	-- the "..." is the frame on top at its centre (a row scrolled below the list's clip is not)
	local function reach(ctx, f)
		local r = Hunt.H.rect(f)
		local top = r and ctx.me:frameAt(r.l + r.w / 2, r.b + r.h / 2)
		while top and top ~= f do top = top:GetParent() end
		return top == f
	end
	-- one turn of the mouse wheel down the console, as a player scrolls to a row under the fold; false at the end
	local function wheelDown(ctx)
		local s = ctx.W.Driver.ui and ctx.W.Driver.ui.console and ctx.W.Driver.ui.console.scroll
		if not (s and (tonumber(s.target) or 0) < (tonumber(s.max) or 0)) then return false end
		pcall(Hunt.H.runScript, s, "OnMouseWheel", -1)
		ctx:advance(0.5)
		return true
	end
	local function inSight(ctx, r) return r and r.more and r.more:IsVisible() and reach(ctx, r.more) end
	-- the menu of the customer's row (or of the first row whose customer passes want), opened by its "..."
	-- (a row under the console's fold is scrolled to first)
	local function open(ctx, want)
		local name = ctx.facts.riderName
		if want then
			name = nil
			for _ = 1, 12 do
				for _, r in ipairs(ctx.W.Driver.ui.console.rows or {}) do
					if r:IsVisible() and r.c and want(r.c) and inSight(ctx, r) then name = r.c.name break end
				end
				if name or not wheelDown(ctx) then break end
			end
			if not name then ctx:na("no such row on the console") end
		end
		local r = row(ctx, name)
		for _ = 1, 12 do
			if inSight(ctx, r) or not wheelDown(ctx) then break end
			r = row(ctx, name)
		end
		if not inSight(ctx, r) then ctx:na("no row with a ... in sight for " .. tostring(name)) end
		ctx.me:clickOn(r.more)
		ctx:advance(0.5)
		local s = ctx.W.Driver.ui.sheets.menu
		if not (s and s.frame.open) then ctx:fail("You click the ... on " .. name .. "'s row and no menu opens.", X.seen(ctx)) end
		return s, name, r.c
	end
	local function items(s)
		local out, ids = {}, {}
		for id, it in pairs(s.items) do if it:IsVisible() then out[id] = it ids[#ids + 1] = id end end
		table.sort(ids)
		return out, table.concat(ids, ",")
	end
	local function pick(ctx, s, id, who)
		local it = items(s)[id]
		if not it then ctx:fail(("%s's menu has no %s item."):format(who, id), X.seen(ctx)) end
		ctx.me:clickOn(it)
		ctx:advance(0.6)
	end
	local function P(p) p.area, p.kind, p.source = "RowMenu", "scenario", p.source or "Wuber/UI/Driver/Sheets.lua (D.screens.menu)" Hunt.promise(p) end
	P{ id = "w4menu.dots_open_menu", needs = NEEDS,
		text = "Clicking the ... on a rider's queue row opens the row menu with that rider's name at its top.",
		check = function(ctx)
			local s, name = open(ctx)
			local title = X.strip(s.frame.title and s.frame.title:GetText())
			if title ~= name then ctx:fail(("The row menu for %s is headed \"%s\"."):format(name, title)) end
		end }
	P{ id = "w4menu.drop_and_block_offered", needs = NEEDS,
		text = "A rider's row menu always offers Take off the list and Block...",
		check = function(ctx)
			local s, name = open(ctx)
			local it, ids = items(s)
			if not (it.drop and it.block) then ctx:fail(name .. "'s row menu has no Take off the list or no Block... item.", ids) end
		end }
	P{ id = "w4menu.drop_removes_quietly", needs = NEEDS,
		text = "Take off the list in the row menu closes the menu and takes the rider off your queue without a whisper to them.",
		check = function(ctx)
			local s, name = open(ctx)
			local before = #(ctx.w.whispers or {})
			pick(ctx, s, "drop", name)
			if s.frame.open then ctx:fail("You pick Take off the list and the row menu stays open.") end
			if row(ctx, name) then ctx:fail("You pick Take off the list for " .. name .. " and the row is still on your console.", X.seen(ctx)) end
			for i = before + 1, #(ctx.w.whispers or {}) do
				local w = ctx.w.whispers[i]
				if w.from == ctx.name and w.to == name then ctx:fail("You take " .. name .. " off the list and Wuber whispers them: " .. tostring(w.text)) end
			end
		end }
	P{ id = "w4menu.block_asks_why_first", needs = NEEDS,
		text = "Block... in the row menu first asks why, with a reason box and a Block button; nobody is blocked until you click Block.",
		check = function(ctx)
			local s, name = open(ctx)
			local n0 = #(ctx.W.Drive.BlockedList() or {})
			pick(ctx, s, "block", name)
			if not (s.frame.open and s.reason:IsVisible() and s.doBlock:IsVisible()) then
				ctx:fail("You pick Block... for " .. name .. " and no reason box and Block button show.", X.seen(ctx))
			end
			if #(ctx.W.Drive.BlockedList() or {}) ~= n0 then ctx:fail("You pick Block... and " .. name .. " is blocked before you click Block.") end
		end }
	P{ id = "w4menu.block_blocks", needs = NEEDS,
		text = "Clicking Block after Block... blocks the rider, takes them off your queue and closes the menu.",
		check = function(ctx)
			local s, name = open(ctx)
			pick(ctx, s, "block", name)
			ctx.me:clickOn(s.doBlock)
			ctx:advance(0.6)
			local found = false
			for _, b in ipairs(ctx.W.Drive.BlockedList() or {}) do
				local n = type(b) == "table" and (b.name or b.key) or b
				if Hunt.oneLine(n):lower():gsub("%-.*", "") == name:lower() then found = true end
			end
			if not found then ctx:fail("You block " .. name .. " from the row menu and they are not on your blocked list.", Hunt.serLine(ctx.W.Drive.BlockedList())) end
			if row(ctx, name) then ctx:fail("You block " .. name .. " and their row stays on your console.") end
			if s.frame.open then ctx:fail("You click Block and the row menu stays open.") end
		end }
	P{ id = "w4menu.block_reason_prefilled", needs = NEEDS,
		text = "The block reason starts as \"didn't pay\" for a rider who landed and has not paid, else as \"blocked by hand\".",
		check = function(ctx)
			local s, name, c = open(ctx)
			pick(ctx, s, "block", name)
			local want = ((tonumber(c.paid) or 0) == 0 and (c.state == "arrived" or c.state == "waiting")) and "didn't pay" or "blocked by hand"
			local got = s.reason:Text()
			if got ~= want then ctx:fail(("The block reason for %s (%s) starts as \"%s\", not \"%s\"."):format(name, tostring(c.state), tostring(got), want)) end
		end }
	P{ id = "w4menu.summon_next_only_in_group", needs = NEEDS,
		text = "The row menu offers Summon next (or Summon again) only for a rider who is in your group waiting for a summon.",
		check = function(ctx)
			local s, name, c = open(ctx)
			local it = items(s)
			local want = c.state == "joined" or c.state == "waiting"
			if want and not it.next then ctx:fail(name .. " is in your group (" .. c.state .. ") and the menu has no Summon next.") end
			if not want and it.next then ctx:fail(name .. " is not in your group (" .. tostring(c.state) .. ") and the menu offers " .. X.words(it.next) .. ".") end
		end }
	P{ id = "w4menu.paid_follows_simple_switch", needs = NEEDS,
		text = "Mark as paid is in the row menu in Advanced mode only, and switching to Simple with the menu open takes it away.",
		check = function(ctx)
			ctx.W.SetAdvanced(true)
			local s, name = open(ctx)
			if not items(s).paid then ctx:fail(name .. "'s row menu in Advanced mode has no Mark as paid.") end
			ctx.W.SetAdvanced(false)
			ctx:advance(0.3)
			local it, ids = items(s)
			if it.paid then ctx:fail("You switch to Simple with the row menu open and it still offers Mark as paid.", ids) end
		end }
	P{ id = "w4menu.mark_paid", needs = { role = { "warlock", "friend" }, phone = "drive_direct", ride = "arrived", combat = "no" },
		text = "Mark as paid in the row menu marks a rider who landed as paid.",
		check = function(ctx)
			ctx.W.SetAdvanced(true)
			local s, name = open(ctx)
			pick(ctx, s, "paid", name)
			local c = cust(ctx, name)
			if c and c.state ~= "paid" and c.state ~= "done" then ctx:fail("You mark " .. name .. " as paid and their row says " .. tostring(c.state) .. ".") end
		end }
	P{ id = "w4menu.lead_offers_invite", needs = NEEDS,
		text = "The row menu of someone in your group who has not asked for a ride (a grey row) offers Invite and never Summon next.",
		check = function(ctx)
			ctx.W.SetAdvanced(true)
			local s, name = open(ctx, function(c) return c.state == "lead" end)
			local it, ids = items(s)
			if not it.invite then ctx:fail(name .. "'s grey row menu has no Invite.", ids) end
			if it.next then ctx:fail(name .. " has not asked for a ride and the menu offers " .. X.words(it.next) .. ".", ids) end
		end }
	P{ id = "w4menu.items_tipped_and_inside", needs = NEEDS,
		text = "Every item in the row menu has a tooltip and sits inside the menu, none on top of another.",
		check = function(ctx)
			local s, name = open(ctx)
			local it = items(s)
			local boxes = {}
			for id, f in pairs(it) do
				if id ~= "custnote" and not X.tip(f) then ctx:fail(("The %s item in %s's row menu has no tooltip."):format(X.words(f), name)) end
				if not X.inside(f, s.frame) then ctx:fail(("The %s item sticks out of %s's row menu."):format(X.words(f), name)) end
				local r = id ~= "custnote" and Hunt.H.rect(f) or nil -- (custnote is the frame that holds Note and Gift ride, side by side)
				for _, o in ipairs(boxes) do
					if r and r.b < o.r.b + o.r.h - 1 and o.r.b < r.b + r.h - 1 and r.l < o.r.l + o.r.w - 1 and o.r.l < r.l + r.w - 1 then ctx:fail(("The %s and %s items overlap in the row menu."):format(id, o.id)) end
				end
				if r then boxes[#boxes + 1] = { id = id, r = r } end
			end
		end }
end
