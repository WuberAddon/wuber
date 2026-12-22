-- Version 3, "Just 10 more minutes" (UI.Driver.State, UI.Driver.Build): a whole evening of a driver as the player sees it, open, longer
-- and closed, word for word as before the data stopped writing (3.0.0); and asking for the data changes nothing in it. Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- the evening; nosy(f): called between all steps -> what the player saw after each
local function evening(nosy)
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local W, DR, D = d.W, d.W.Drive, d.W.Driver
	DR.BusySoon = function() return 12 end -- stub: what it takes is tests/stay_card's
	W.CommunityInvite = function() return nil end
	T.goOnline(d)
	T.openDrive(d)
	W.UI.ShowDrive("console")
	w:advance(1)
	local saw = {}
	local function look(what)
		if nosy then nosy(d) end
		D.RefreshNow()
		if nosy then nosy(d) end
		D.RefreshNow()
		local card = D.ui.console.tenMore
		local text = card and card:IsVisible() and card.text:GetText() or "-"
		saw[#saw + 1] = ("%s: %s, %s"):format(what, DR.IsOpen() and "open" or "closed", text)
	end
	local function press(b) d:clickOn(b) end
	local function wait(s)
		if nosy then nosy(d) end
		w:advance(s)
	end
	local card = function() return D.ui.console.tenMore end
	-- "Shift complete" lies over the page after a close: away with it, then open again
	local function reopen()
		if D.SheetOpen() then
			d:pressEscape()
			wait(1)
		end
		ok(not D.SheetOpen(), "no sheet lies over the page")
		T.goOnline(d)
	end
	look("opened")
	press(card().soon)
	look("ten more")
	wait(5)
	DR.LogRide(8000, "Riderone", "t", 8000)
	wait(594)
	look("a second to go")
	wait(1)
	look("over")
	wait(5)
	DR.LogRide(9000, "Ridertwo", "t", 9000)
	wait(5)
	look("a rider after it")
	press(card().again)
	look("another ten")
	wait(601)
	look("over again")
	wait(5)
	press(card().again)
	wait(5)
	W.UI.Toggle(false)
	wait(700)
	DR.LogRide(7000, "Riderthree", "t", 7000)
	wait(5)
	W.UI.Toggle(true)
	wait(3)
	look("the window was shut at the end")
	press(card().close)
	wait(1)
	look("Close on the card")
	reopen()
	look("opened again")
	press(card().soon)
	wait(60)
	look("counting")
	D.SetOnline(false)
	wait(1)
	look("closed while it counts")
	reopen()
	look("opened a third time")
	press(card().soon)
	look("ten more at once")
	DR.SetOpen(false)
	wait(1)
	look("closed by the engine")
	reopen()
	look("opened a fourth time")
	T.clean(w)
	return saw
end

local BEFORE = {
	"opened: open, Busy hour in 12 min",
	"ten more: open, Staying 10:00",
	"a second to go: open, Staying 0:01",
	"over: open, In those ten minutes: 1 rider, 80s. Another ten?",
	"a rider after it: open, In those ten minutes: 1 rider, 80s. Another ten?",
	"another ten: open, Staying 10:00",
	"over again: open, Nobody this time. Thanks for staying.",
	"the window was shut at the end: open, In those ten minutes: 1 rider, 70s. Another ten?",
	"Close on the card: closed, -",
	"opened again: open, Busy hour in 12 min",
	"counting: open, Staying 9:00",
	"closed while it counts: closed, -",
	"opened a third time: open, Busy hour in 12 min",
	"ten more at once: open, Staying 10:00",
	"closed by the engine: closed, -",
	"opened a fourth time: open, Busy hour in 12 min",
}
local function same(saw)
	for i, line in ipairs(BEFORE) do eq(saw[i], line) end
	eq(#saw, #BEFORE, "steps")
end

test("v3 ten more minutes: a driver's evening, opened, longer and closed, reads as it always did", function() same(evening()) end)

test("v3 ten more minutes: asking for the data between all steps, for later, closed or in raid mode, changes nothing", function()
	local asked = 0
	same(evening(function(d)
		local Mod, DR = d.W.Mod("UI.Driver.Build"), d.W.Drive
		local later = { view = "tenmore", now = d.env.GetTime() + 700 }
		Mod.Data(later)
		local isOpen, mode = DR.IsOpen, DR.Mode
		DR.IsOpen = function() return false end
		eq(Mod.Data(later), nil, "closed: nothing")
		DR.IsOpen = isOpen
		DR.Mode = function() return "raid" end
		eq(Mod.Data(later), nil, "raid summons: nothing")
		DR.Mode = mode
		asked = asked + 1
	end))
	ok(asked > 30, "it was asked: " .. asked)
end)
