-- Wave 4 (issue 211): the END-OF-SHIFT CARD (Wuber/UI/Driver/Sheets.lua D.screens.shift, shown by D.ShiftEnded in
-- Wuber/UI/Driver/State.lua when a driver closes after a ride). The close is the console's Close pill (c:clickOn).
return function(Hunt)
	local X = Hunt.w4
	local NEEDS = { role = "warlock", phone = "drive_direct", ride = "ended", combat = "no" }

	local function D(ctx) return ctx.W.Driver end
	local function card(ctx) local s = D(ctx).ui and D(ctx).ui.sheets.shift return s and s.frame.open and s or nil end
	-- the Close pill on the console; the shift's numbers as Wuber sums them just before
	local function close(ctx)
		local v = D(ctx).ui and D(ctx).ui.console
		if not (v and v.open:IsVisible()) then ctx:na("no Open/Close pill on screen") end
		if not ctx.W.Drive.IsOpen() then ctx:na("the driver is not open") end
		local sum = ctx.W.Drive.ShiftSummary() or {}
		ctx.me:clickOn(v.open)
		ctx:advance(1)
		return sum, v
	end
	local function closeWithCard(ctx)
		local sum, v = close(ctx)
		local s = card(ctx)
		if not s then ctx:fail("You close after a shift with a paid ride and no Shift complete card shows.", X.seen(ctx)) end
		return s, sum, v
	end
	local function money(ctx, c) return X.strip(ctx.W.Money(c)) end
	local function P(p) p.area, p.kind, p.source = "ShiftCard", "scenario", p.source or "Wuber/UI/Driver/Sheets.lua (D.screens.shift); State.lua D.ShiftEnded" Hunt.promise(p) end
	P{ id = "w4shift.close_shows_card", needs = NEEDS,
		text = "Closing on the Drive tab after a shift with a paid ride shows the Shift complete card.",
		check = function(ctx)
			closeWithCard(ctx)
			if not X.has(ctx, "Shift complete") then ctx:fail("The shift card shows without its Shift complete title.", X.seen(ctx)) end
		end }
	P{ id = "w4shift.headline_is_takings", needs = NEEDS,
		text = "The shift card's big number is what the shift took, yours and your crew's together.",
		check = function(ctx)
			local s, sum = closeWithCard(ctx)
			local want = money(ctx, (tonumber(sum.copper) or 0) + (tonumber(sum.crewCopper) or 0))
			local got = X.strip(s.gold:GetText())
			if got ~= want then ctx:fail(("Your shift took %s and the shift card says %s."):format(want, got)) end
		end }
	P{ id = "w4shift.rides_tile_counts", needs = NEEDS,
		text = "The shift card's Rides tile counts every paid ride of the shift.",
		check = function(ctx)
			local s, sum = closeWithCard(ctx)
			local want = tostring((tonumber(sum.rides) or 0) + (tonumber(sum.crewRides) or 0))
			local got = X.strip(s.tiles[1].value:GetText())
			if got ~= want then ctx:fail(("You gave %s paid rides this shift and the Rides tile says %s."):format(want, got)) end
		end }
	P{ id = "w4shift.tips_tile", needs = NEEDS,
		text = "The shift card's Tips tile shows the tips taken, or a dash when there were none.",
		check = function(ctx)
			local s, sum = closeWithCard(ctx)
			local tips = tonumber(sum.tips) or 0
			local want = tips > 0 and money(ctx, tips) or "-"
			local got = X.strip(s.tiles[2].value:GetText())
			if got ~= want then ctx:fail(("Your shift's tips were %s and the Tips tile says %s."):format(want, got)) end
		end }
	P{ id = "w4shift.nice_closes", needs = NEEDS,
		text = "Nice on the shift card closes it and leaves you on your console, closed.",
		check = function(ctx)
			local s = closeWithCard(ctx)
			ctx.me:clickOn(s.done)
			ctx:advance(1)
			if card(ctx) then ctx:fail("You click Nice and the shift card stays open.") end
			if not D(ctx).ui.console:IsVisible() then ctx:fail("You click Nice on the shift card and the console is not on screen.", X.seen(ctx)) end
			if ctx.W.Drive.IsOpen() then ctx:fail("You closed, clicked Nice, and you are open again.") end
		end }
	P{ id = "w4shift.no_rides_no_card", needs = { role = "warlock", phone = "drive_direct", ride = "none", combat = "no" },
		text = "Closing after a shift with no paid ride shows no shift card.",
		check = function(ctx)
			local sum = close(ctx)
			if (tonumber(sum.rides) or 0) + (tonumber(sum.crewRides) or 0) > 0 then ctx:na("this shift has rides") end
			if card(ctx) then ctx:fail("You close after a shift with no ride and a Shift complete card shows.") end
		end }
	P{ id = "w4shift.riders_listed_asks", needs = { role = "warlock", phone = "drive_direct", ride = { "summoning", "arrived" }, combat = "no" },
		text = "Stop with a rider still with you closes at once, without a question, and the rider stays on your list.",
		check = function(ctx)
			local n = ctx.W.Drive.UnfinishedCount()
			close(ctx)
			if (ctx.me.popups or {}).WUBER_CLOSE_RIDERS then ctx:fail("You click Stop with a rider still with you and Wuber asks a question.") end
			if ctx.W.Drive.IsOpen() then ctx:fail("You click Stop with a rider still with you and you are still open.") end
			if n > 0 and ctx.W.Drive.UnfinishedCount() == 0 then ctx:fail("You click Stop and the rider with you is off your list.") end
		end }
	P{ id = "w4shift.slash_close_summary", needs = NEEDS, source = "State.lua D.ShiftEnded comment: the shift that ends when a seller closes is shown as a card",
		text = "Closing with /wuber drive off after a shift with a paid ride also gives the shift summary (the card, or a Shift closed toast).",
		check = function(ctx)
			if not ctx.W.Drive.IsOpen() then ctx:na("the driver is not open") end
			ctx.me:slash("/wuber drive off")
			ctx:advance(1)
			if ctx.W.Drive.IsOpen() then ctx:na("/wuber drive off did not close") end
			if not card(ctx) and not X.has(ctx, "Shift closed") then ctx:fail("You close with /wuber drive off after a paid ride and no shift summary shows.", X.seen(ctx)) end
		end }
	P{ id = "w4shift.advanced_tiles", needs = NEEDS,
		text = "The shift card shows its Best hour and Open tiles in Advanced mode only, also when you switch with the card open.",
		check = function(ctx)
			ctx.W.SetAdvanced(false)
			ctx:advance(0.3)
			local s = closeWithCard(ctx)
			if s.tiles[3]:IsVisible() then ctx:fail("In Simple mode the shift card shows the Best hour tile.") end
			ctx.W.SetAdvanced(true)
			ctx:advance(0.3)
			if not (s.tiles[3]:IsVisible() and s.tiles[4]:IsVisible()) then ctx:fail("You switch to Advanced with the shift card open and its Best hour and Open tiles do not show.") end
		end }
	P{ id = "w4shift.new_shift_no_card", needs = NEEDS,
		text = "Opening again after the shift card and closing with no new ride shows no second shift card.",
		check = function(ctx)
			local s, _, v = closeWithCard(ctx)
			ctx.me:clickOn(s.done)
			ctx:advance(1)
			ctx.me:clickOn(v.open)
			ctx:advance(2)
			if not ctx.W.Drive.IsOpen() then ctx:na("could not open again") end
			close(ctx)
			if card(ctx) then ctx:fail("You open again and close with no new ride and the shift card shows again.", Hunt.serLine(D(ctx).lastShift or {})) end
		end }
	P{ id = "w4shift.card_fits", needs = NEEDS,
		text = "The shift card and its Nice button sit inside the Wuber window.",
		check = function(ctx)
			local s = closeWithCard(ctx)
			local win = ctx:mod("UI.Kit").ui.win
			if win and not X.inside(s.frame, win) then ctx:fail("The shift card sticks out of the Wuber window.") end
			if not (s.done:IsVisible() and X.inside(s.done, s.frame)) then ctx:fail("The shift card's Nice button is not inside the card.") end
		end }
end
