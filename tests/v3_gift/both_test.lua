-- (3.0.0) The whole gift, from the driver's click to the rider's surprise: two real windows, the driver's button on the rider's row and the Undo
-- in the toast clicked with the mouse, and what the rider's screen plays. What each half does by itself: hold_test, row_test and
-- v3_moments/gift_test. lua5.1 tests/run.lua --files=v3_gift/both_test
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local G = dofile(T.dir .. "/v3_guild_rides/lib.lua")(T)

-- the driver on their page, the rider with the window open; s.plays: what the rider's surprise said each time it came
local function open(o)
	local s = G.scene(o or { wuber = true, guild = false, set = false })
	local D, R = s.d.W, s.r.W
	s.plays, s.toasts, s.sent = {}, {}, #s.w.addonLog
	local gift = R.Mod("UI.Gift")
	local play, toast = gift.Play, R.UI.Toast
	gift.Play = function(ride, ...)
		local card = play(ride, ...)
		s.plays[#s.plays + 1] = card and gift.Data(ride).saved or "nothing"
		return card
	end
	R.UI.Toast = function(text, ...) s.toasts[#s.toasts + 1] = text return toast(text, ...) end
	T.openDrive(s.d)
	D.UI.ShowDrive("console")
	if not R.UI.IsShown() then R.UI.Toggle(true) end
	s.gift = gift
	-- everything the driver's window told this rider since the scene began that names a gift
	function s.told()
		local n = 0
		for i = s.sent + 1, #s.w.addonLog do
			local e = s.w.addonLog[i]
			local f = T.fields(e)
			if e.prefix == "WUBER" and e.result == 0 and G.key(e.from) == G.key(G.LOCK) and f[1] == "S" and f[4] == "gift" then n = n + 1 end
		end
		return n
	end
	function s.row()
		D.Driver.RefreshNow()
		s.w:advance(1) -- (a new row under the mouse takes no click for half a second)
		local c = G.row(s)
		for _, r in ipairs(D.Driver.ui.console.rows) do if r.c == c and r:IsVisible() then return r end end
	end
	function s.give()
		local r = s.row()
		ok(r and r.give and r.give:IsVisible(), "the button is on the row")
		s.d:clickOn(r.give)
		s.w:advance(0.3)
		eq(G.row(s).gifted, true, "one click")
		ok(r.given:IsVisible() and r.given.tick:IsVisible() and not r.give:IsVisible(), "the row says it is done, with no button left")
	end
	function s.undo()
		for _, f in ipairs(s.d.frames) do
			if H.state[f] and H.state[f].otype == "Button" and H.visible(f) and f.label and f.label.GetText and f.label:GetText() == "Undo" then s.d:clickOn(f) return true end
		end
	end
	-- nothing has reached the rider: no message, nothing on their screen, and their ride has its fare
	function s.quiet(what)
		eq(s.told(), 0, what .. ": no message")
		eq(#s.plays, 0, what .. ": nothing plays")
		eq(gift.Near(), false, what .. ": and nothing waits to")
		eq(R.ride.gifted, nil, what .. ": no gift on their ride")
		eq(R.ride.price, G.FARE, what .. ": the fare is on their screen")
	end
	return s
end

test("v3 gift, both windows: a click; nothing on the rider's screen while Undo is there; then the surprise, once, and nothing is owed", function()
	local s = open()
	local c = G.join(s)
	s.w:advance(8)
	s.give()
	eq(s.DR.Due(c), 0)
	for i = 1, 4 do
		s.quiet("second " .. i)
		s.w:advance(1)
	end
	s.w:advance(2.5)
	eq(s.told(), 1, "one message")
	eq(#s.plays, 1, "the surprise")
	eq(s.plays[1], "You saved " .. s.r.W.Money(G.FARE), "with this ride's fare")
	eq(s.gift.Up(), true)
	s.w:advance(9)
	eq(s.gift.Up(), false, "gone by itself")
	G.cast(s)
	s.w:move(G.DAN, G.HOME)
	s.w:advance(40)
	eq(s.r.W.ride.state, "done", "landed: over")
	eq(s.r.W.UI.PayTotal(s.r.W.ride), 0, "nothing to pay")
	eq(G.row(s), nil, "nor does the driver's window wait for gold")
	G.free(s, "a gift")
	ok(s.told() > 1, "control: the driver's window says it again at each step, for a rider who missed it")
	eq(#s.plays, 1, "and it never played again")
	T.clean(s.w)
end)

test("v3 gift, both windows: Undo in time: nothing ever reaches the rider, and the ride is paid as before", function()
	local s = open()
	local c = G.join(s)
	s.w:advance(8)
	local due = s.DR.Due(c)
	s.give()
	s.w:advance(3.5)
	ok(s.undo(), "Undo is on the toast")
	s.w:advance(0.5)
	eq(s.DR.Due(c), due, "the fare is back")
	local r = s.row()
	ok(r.give:IsVisible() and not r.given:IsVisible(), "and so is the button")
	s.w:advance(20)
	s.quiet("20 seconds later")
	G.cast(s)
	G.land(s)
	eq(s.r.W.ride.state, "paying", "they are asked for the fare")
	s.quiet("landed")
	s.w:advance(5)
	eq(s.r.W.UI.PayTotal(s.r.W.ride), G.FARE)
	eq(#s.plays, 0, "never")
	T.clean(s.w)
end)

test("v3 gift, both windows: the rider has landed and stands on the pay page: they keep owing during Undo, then the surprise and nothing to pay", function()
	local s = open()
	s.DR.SetOpt("autoTrade", false) -- (with a trade open there is no Undo: trade_test)
	G.ride(s)
	eq(s.r.W.ride.state, "arrived")
	s.w:advance(8)
	s.give()
	s.w:advance(3)
	s.quiet("Undo is still there")
	eq(s.r.W.UI.PayTotal(s.r.W.ride), G.FARE)
	s.w:advance(3.5)
	eq(#s.plays, 1, "the surprise")
	eq(s.plays[1], "You saved " .. s.r.W.Money(G.FARE))
	local trades = s.w.tradeOpens or 0 -- (one for the fare may have been there before the gift)
	eq(s.r.W.ride.state, "done")
	eq(s.r.W.UI.PayTotal(s.r.W.ride), 0, "nothing to pay")
	eq(#s.r:findText("Trade Ana"), 0, "and nothing asks for it")
	s.w:advance(30)
	eq(#s.plays, 1, "once")
	eq(s.w.tradeOpens or 0, trades, "no trade is opened after the gift")
	for _, kind in ipairs({ "pay", "short", "mailpay" }) do ok(not G.owed(s):find(kind, 1, true), "no whisper about gold: " .. kind) end
	G.clean(s, "a gift after the landing")
	T.clean(s.w)
end)

test("v3 gift, both windows: a guild ride is no gift: no button for it, its own words, and no surprise from the booking to the end", function()
	local s = open({ wuber = true })
	G.join(s)
	s.w:advance(8)
	local r = s.row()
	ok(r, "control: the row")
	ok(not (r.give and r.give:IsVisible()) and not (r.given and r.given:IsVisible()), "no button, and no gift of the driver's")
	eq(s.DR.GiftRide(G.row(s), true) and true or false, false, "nor by the menu")
	eq(s.r.W.ride.guildRide, true, "the rider knows it is the guild's")
	G.cast(s)
	s.w:move(G.DAN, G.HOME)
	s.w:advance(100) -- (the pay card stays a minute and a half for a tip)
	eq(s.r.W.ride.state, "done")
	eq(#s.plays, 0, "no surprise")
	eq(s.gift.Near(), false)
	local own, gifted = 0, 0
	for _, text in ipairs(s.toasts) do
		if text == "Ana's guild ride: on the house" then own = own + 1 end
		if tostring(text):find("gift", 1, true) then gifted = gifted + 1 end
	end
	ok(own <= 1, "its words at most once: " .. own)
	eq(gifted, 0, "nobody calls it a gift: " .. table.concat(s.toasts, " | "))
	G.free(s, "a guild ride")
	T.clean(s.w)
end)
