-- (3.0.0) A gift is still known when the surprise has gone: with the rider's window open or shut, given before the summon, with the summon box up
-- or after the landing, and with the rider taken out of the group straight away. Two real windows, the driver's own button.
-- lua5.1 tests/run.lua --files=v3_gift/told_test
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local G = dofile(T.dir .. "/v3_guild_rides/lib.lua")(T)
local GIFTED, GAVE = "Ana gifted you this ride!", "Ana gave you this ride"

local function scene()
	local s = G.scene({ wuber = true, guild = false, set = false })
	s.DR.SetOpt("autoTrade", false)
	T.openDrive(s.d)
	s.d.W.UI.ShowDrive("console")
	s.toasts, s.from = {}, #s.r.chatLines
	local toast = s.r.W.UI.Toast
	s.r.W.UI.Toast = function(text, ...) s.toasts[#s.toasts + 1] = text return toast(text, ...) end
	function s.count(list, text, from)
		local n = 0
		for i = (from or 0) + 1, #list do if list[i]:find(text, 1, true) then n = n + 1 end end
		return n
	end
	function s.shut() if s.r.W.UI.IsShown() then s.r.W.UI.Toggle(false) end s.w:advance(1) end
	function s.show() if not s.r.W.UI.IsShown() then s.r.W.UI.Toggle(true) end s.w:advance(1) end
	-- the driver gives the ride: the button on the row, and the time in which Undo is there
	function s.give()
		s.d.W.Driver.RefreshNow()
		s.w:advance(1)
		for _, row in ipairs(s.d.W.Driver.ui.console.rows) do
			if row.c == G.row(s) and row:IsVisible() then s.d:clickOn(row.give) break end
		end
		s.w:advance(0.2)
		eq(G.row(s).gifted, true, "control: given")
		s.w:advance(5.5)
		eq(s.r.W.ride.gifted, true, "control: heard")
	end
	function s.land()
		s.w:move(G.DAN, G.HOME)
		s.w:advance(6)
		eq(s.r.W.ride.state, "done", "control: landed, and over")
	end
	function s.page(what)
		local seen = false
		for _, f in ipairs(s.r:findText(GAVE, nil, true)) do seen = seen or H.visible(f) end
		ok(seen, what .. ": the page says who gave it")
	end
	return s
end

test("v3 gift told: the window is shut, given before the summon: the chat says it at once, and the landing says it again, once", function()
	local s = scene()
	G.join(s)
	s.shut()
	s.give()
	eq(s.count(s.r.chatLines, GIFTED, s.from), 1, "a line that stays")
	eq(s.count(s.toasts, GIFTED), 0, "the surprise says it now")
	s.w:advance(5)
	G.cast(s)
	s.shut()
	s.land()
	eq(s.count(s.toasts, GIFTED), 1, "landed: told, though there is no fare for which the window opens")
	eq(s.r.W.UI.IsShown(), false, "no window opens by itself")
	s.w:leave(G.DAN)
	s.w:advance(120)
	eq(s.count(s.toasts, GIFTED), 1, "once")
	eq(s.count(s.r.chatLines, GIFTED, s.from), 1)
	s.show()
	s.page("opened two minutes later")
	T.clean(s.w)
end)

test("v3 gift told: the window is shut, given with the summon box up, and out of the group at the landing: the surprise, the chat, the page", function()
	local s = scene()
	G.join(s)
	G.cast(s)
	s.shut()
	s.give()
	s.w:move(G.DAN, G.HOME)
	s.w:leave(G.DAN)
	s.w:advance(12)
	eq(s.count(s.r.chatLines, GIFTED, s.from), 1)
	ok(s.r.W.ride.gifted, "control")
	s.show()
	s.page("opened later")
	T.clean(s.w)
end)

test("v3 gift told: the window is open: the page says it until the rider puts it away; no toast beside it; there after a /reload", function()
	local s = scene()
	G.join(s)
	s.show()
	s.give()
	s.w:advance(5)
	G.cast(s)
	s.land()
	s.w:advance(1)
	eq(s.count(s.toasts, GIFTED), 0, "the open page says it")
	s.page("landed")
	s.w:leave(G.DAN)
	s.w:advance(60)
	s.page("a minute later, out of the group")
	s.shut()
	s.w:advance(60)
	s.show()
	s.page("shut and opened again")
	local r = s.w:reload(s.r)
	s.r, s.toasts = r, {}
	local toast = r.W.UI.Toast
	r.W.UI.Toast = function(text, ...) s.toasts[#s.toasts + 1] = text return toast(text, ...) end
	local from = #r.chatLines
	s.w:advance(10)
	if not r.W.UI.IsShown() then r.W.UI.Toggle(true) end
	s.w:advance(2)
	s.page("after a /reload")
	eq(s.count(s.toasts, GIFTED), 0, "nothing is told anew")
	eq(s.count(r.chatLines, GIFTED, from), 0)
	T.clean(s.w)
end)

test("v3 gift told: given after the landing: the page turns to it, the chat says it, and no toast on top of the surprise", function()
	local s = scene()
	G.ride(s)
	s.give()
	s.w:advance(6)
	eq(s.r.W.ride.state, "done")
	eq(s.count(s.r.chatLines, GIFTED, s.from), 1)
	eq(s.count(s.toasts, GIFTED), 0)
	s.show()
	s.page("the pay page that opened at the landing")
	T.clean(s.w)
end)
