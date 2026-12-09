-- Tests of 2.6.3 step 03d: Plain driver page in Simple mode and each number once in Advanced (rank 3).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function plain(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local function openDriverConfirm(adv, queue)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", adv = adv })
	T.settle(w)
	local W = r.W
	W.db.advanced = adv and true or false
	W.TravelSaved = function() return 540 end
	W.FlightCost = function() return 2300, 1 end
	local k = W.Key(T.ANITA)
	W.drivers[k] = {
		name = T.ANITA,
		key = k,
		dest = "Undercity",
		price = 5000,
		state = queue and queue > 0 and "busy" or "open",
		team = 3,
		service = "Anita's Rides",
		heard = r.env.GetTime(),
		queue = queue or 0,
	}
	T.openConfirm(r, k)
	w:advance(1)
	return w, r, W.UI.state.screens.confirm
end

test("ui.rider.confirm_plain: Simple mode shows price and pay line with no flying maths; Advanced shows dial", function()
	-- Simple mode (W.db.advanced = false)
	local w, r, s = openDriverConfirm(false, 0)
	local all = plain(table.concat(r:visibleTexts(), " | "))
	ok(not H.visible(s.dial), "Simple: dial is hidden")
	ok(not H.visible(s.dialSimple), "Simple: dialSimple is hidden")
	ok(not H.visible(s.saved), "Simple: saved pill is hidden")
	ok(all:find("50s", 1, true) ~= nil, "Simple: price 50s is shown (" .. all .. ")")
	ok(all:find("Pay 50s by trade when you land. Nothing up front.", 1, true) ~= nil, "Simple: pay line is shown (" .. all .. ")")
	ok(all:find("Fly about", 1, true) == nil, "Simple: no Fly about (" .. all .. ")")
	ok(all:find("costing", 1, true) == nil, "Simple: no costing (" .. all .. ")")
	ok(all:find("net", 1, true) == nil and all:find("Net ", 1, true) == nil, "Simple: no net (" .. all .. ")")
	ok(all:find("wins by", 1, true) == nil, "Simple: no wins by (" .. all .. ")")
	ok(all:find("faster", 1, true) == nil, "Simple: no faster (" .. all .. ")")
	T.clean(w)

	-- Advanced mode (W.db.advanced = true)
	local w2, r2, s2 = openDriverConfirm(true, 0)
	local all2 = plain(table.concat(r2:visibleTexts(), " | "))
	ok(H.visible(s2.dial), "Advanced: dial is shown")
	ok(all2:find("Trade 50s after you arrive", 1, true) ~= nil, "Advanced: keeps Trade after you arrive (" .. all2 .. ")")
	T.clean(w2)
end)

test("ui.rider.confirm_plain: Advanced mode (rank 3) says each number once when summon wins", function()
	-- Ready driver (wait shown)
	local w, r, s = openDriverConfirm(true, 0)
	local verdict = plain(s.dial.verdict.wuberText)
	local line = plain(s.dial.line.wuberText)
	local summonText = plain(s.dial.summonText.wuberText)
	eq(verdict, "Summon wins by about 9 min", "verdict states 9 min once")
	eq(line, "Net 27s vs flying", "line states only the money when summon wins (no 'about 9 min faster')")
	ok(not line:find("9 min", 1, true), "9 min is not repeated in dial.line: " .. line)
	ok(not summonText:find("27s", 1, true), "27s is not repeated in dial.summonText: " .. summonText)
	T.clean(w)

	-- Busy driver (no wait shown: Booking.lua must not repeat '(net 27s)' when dial.line already says 'Net 27s vs flying')
	local w2, r2, s2 = openDriverConfirm(true, 3)
	local verdict2 = plain(s2.dial.verdict.wuberText)
	local line2 = plain(s2.dial.line.wuberText)
	local summonText2 = plain(s2.dial.summonText.wuberText)
	eq(verdict2, "Summon wins by about 9 min", "busy: verdict states 9 min once")
	eq(line2, "Net 27s vs flying", "busy: line states Net 27s vs flying")
	ok(not summonText2:find("net", 1, true) and not summonText2:find("27s", 1, true), "busy: dial.summonText does not repeat (net 27s): " .. summonText2)
	T.clean(w2)
end)
