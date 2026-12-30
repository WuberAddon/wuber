-- tests/attacks/rows_test.lua: driver rows open the driver's page and never ask by themselves, a status line that comes and goes in a
-- fight pushes no button, and the big summon button is no dead spot once its place is gone. Run through tests/run.lua.
local T = ...
local A = dofile(T.dir .. "/lib/attacks.lua")(T)
local C = dofile(T.dir .. "/attacks/contracts.lua")(T, A)
local SCREENS = dofile(T.dir .. "/attacks/screens.lua")(T)
local H, eq, ok = T.H, T.eq, T.ok
local ROWS = SCREENS.rows

-- One click on `part(S, key)` of the second driver's row: nothing is sent, that driver's page opens, and there one click on Request
-- asks that driver. No invisible button lies over the row.
local function rowOpensPage(part)
	local S = C.scene({ second = { price = 10200, spot = "Booty Bay" } })
	local r = S.r
	ROWS.open(S)
	S.w:advance(2.5)
	local b = part(S, S.bkey)
	A.promise(b ~= nil, "the row has the button")
	ok(H.visible(b), "control: it is drawn")
	A.promise(not H.state[r:topAt(b)].secure, "no invisible button lies over a row")
	C.mark(S)
	r:clickOn(b)
	S.w:advance(1)
	local sent = C.sent(S)
	A.promise(#sent.asks == 0 and #sent.whispers == 0, "a click on a row asks for nothing")
	A.promise(r.W.UI.state.screen == "confirm" and C.sees(r, "Bob") and C.seesPrice(r, 10200), "it opens that driver's page")
	r:clickOn(SCREENS.confirm.button(S))
	S.w:advance(0.5)
	C.oneRequest(S, C.sent(S), "after", { to = T.BOB, place = "Booty Bay", price = 10200 }, "Request there")
	T.clean(S.w)
end
A.attack("row-opens", "a click on a driver's row", function() rowOpensPage(ROWS.row) end)
A.attack("row-ride", "a click on the small Ride button of a row", function() rowOpensPage(ROWS.ride) end)

local function statusLine(grow, swap, first)
	local S = C.booked(SCREENS.confirm)
	C.accepted(S)
	if first then first(S) end
	C.holdsStill(S, S.r.W.UI.state.screens.found.cancel, S.r.env.WuberCancelButton, "stuck", grow, function()
		return #C.sent(S).cancels == 1 and not S.r.W.RideActive()
	end, swap)
end
A.attack("status-look", "the status line inside the window comes up in a fight", function()
	statusLine(function(S) SCREENS.status.line(S, true) end, nil, function(S)
		A.promise(SCREENS.status.look(S) ~= false, "a look with a live island and no status bar can be tested")
	end)
end)
A.attack("status-tried", "the same contract, tried on today's status bar: the minute turns and the signal drops", function()
	statusLine(function(S)
		S.r.W.UI.SignalBars = function() return 1 end
		S.w:advance(61)
	end, true) -- (the bar's words keep their height: only its signs change)
end)

-- A Warlock on Drive, the big button in its place on the page; then a sheet or a card comes up over that place.
local OVER = {
	sheet = function(d, at)
		local W = d.W
		local sheet = W.Theme.Sheet(W.UI.GetTab("Drive"), 200, "A sheet")
		return sheet, function() sheet:Open() end, function() sheet:Close() end
	end,
	card = function(d, at)
		local card = d.W.UI.Float("WuberTestCard", { near = "top", title = "Tip", width = 240, at = function(self)
			return at.l + at.w / 2 - self.wide / 2, at.b + at.h / 2 - self.tall / 2
		end })
		return card, function() ok(card:Open(true), "control: the card opens") end, function() card:Close() end
	end,
}
for _, what in ipairs({ "sheet", "card" }) do
	for _, how in ipairs({ "calm", "fight" }) do
		A.attack("big-" .. what .. "-" .. how, "a " .. what .. " comes up over the big button" .. (how == "fight" and " in a fight" or ""), function()
			local w = T.newWorld()
			local d = T.driver(w, T.ANITA)
			T.settle(w)
			local W, b = d.W, d.env.WuberDriveButton
			W.db.coach, W.Char().wizard = true, true
			W.Driver.SetOnline(true)
			w:advance(2)
			W.UI.Toggle(true)
			w:advance(2.5)
			W.UI.SelectTab("Drive")
			w:advance(1.5)
			eq(d:topAt(b), b, "control: the big button is in front on Drive")
			local at, slot = H.rect(b), W.UI.DriveSlot()
			ok(slot, "control: it stands in its place")
			local frame, open, close = OVER[what](d, at)
			if how == "fight" then C.fightStuck({ w = w }, d) w:advance(0.5) end
			open()
			w:advance(1.5)
			ok(H.visible(frame), "control: it is up")
			A.promise(W.UI.DriveSlot() == nil, "the big button's place is taken while something lies over it")
			local top = d:frameAt(at.l + at.w / 2, at.b + at.h / 2)
			local over = top
			while over and over ~= frame do over = over:GetParent() end
			A.promise(top ~= b and over == frame, "a click there reaches what lies on top, never the big button")
			close()
			w:advance(1.5)
			if how == "fight" then w:leaveCombat(d) w:advance(2) end
			A.promise(W.UI.DriveSlot() == slot and d:topAt(slot) == b, "and when it is gone the big button is back in its place")
			T.clean(w)
		end)
	end
end

for _, map in ipairs({ "shut", "open" }) do
	A.attack("big-gone-" .. map, "a Warlock on Drive is attacked and goes to Ride; the click falls where the big button was, the map " .. map, function()
		local w = T.newWorld()
		local d = T.driver(w, T.ANITA)
		T.settle(w)
		local W, b = d.W, d.env.WuberDriveButton
		W.db.coach, W.Char().wizard = true, true
		W.Driver.SetOnline(true)
		w:advance(2)
		if map == "open" then w:openMap(d) end
		W.UI.Toggle(true)
		w:advance(2.5)
		W.UI.SelectTab("Drive")
		w:advance(1.5)
		eq(d:topAt(b), b, "control: the big button is in front on Drive")
		local at = H.rect(b)
		C.fightStuck({ w = w }, d)
		w:advance(0.5)
		W.UI.SelectTab("Ride")
		w:advance(1.5)
		local top = d:frameAt(at.l + at.w / 2, at.b + at.h / 2)
		local over = top
		while over and over ~= W.UI.state.win do over = over:GetParent() end
		A.promise(top ~= b and over ~= nil, "the window is above the big button's old place, so a click there is not lost")
		T.clean(w)
	end)
end
