-- 3.0.0: an account that hears Wuber's channels and whose hidden messages reach nobody (W.ListenOnly): one quiet line on the Ride page,
-- once a session, and asking goes by the chat whisper. Every other account: exactly as before.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local LINE, AKEY = "You may not see every driver here. Try asking a driver by whisper.", "anita lift"

-- a driver who is open and a rider; calls: what the game says of the rider's account
local function world(calls, nobody)
	local w = T.newWorld()
	local d = not nobody and T.driver(w, T.ANITA) or nil
	local r = T.rider(w, T.TESTCHAR, { prepare = function(env)
		for name, fn in pairs(calls) do env[name] = fn end
		if not calls.lost then return end
		env.lost = nil
		-- the game takes every hidden message and nobody gets it
		env.C_ChatInfo.SendAddonMessage = function() return 0 end
	end })
	T.settle(w)
	if d then T.goOnline(d) end
	w:advance(5)
	return w, r, d
end
local function limited(name) return { [name] = function() return true end, lost = true } end
local function open(w, r) r.W.db.advanced = false r.W.UI.Toggle(true) w:advance(3) end
local function shut(w, r) r.W.UI.Toggle(false) w:advance(2) end
local function said(r) return #r:findText(LINE) end

for _, name in ipairs({ "IsTrialAccount", "IsRestrictedAccount", "IsVeteranTrialAccount" }) do
	test("v300 listen only (" .. name .. "): the Ride page says it the first time it is open, and never again", function()
		local w, r = world(limited(name))
		eq(r.W.ListenOnly(), true)
		local chat = #r.chatLines
		open(w, r)
		eq(said(r), 1, "one line")
		r:clickText("See all drivers")
		w:advance(1)
		eq(said(r), 1, "over the list too, in the same look")
		eq(#r:findText("send messages right now"), 0, "and nothing louder")
		shut(w, r)
		open(w, r)
		eq(said(r), 0, "the next time: no line in the list")
		r.W.UI.HomeView("where")
		w:advance(1)
		eq(said(r), 0)
		for i = chat + 1, #r.chatLines do ok(not r.chatLines[i]:find("send addon messages", 1, true), "nothing in chat: " .. r.chatLines[i]) end
		T.clean(w)
	end)
end

test("v300 listen only: nobody is open: the line stands on the first page as well", function()
	local w, r = world(limited("IsTrialAccount"), true)
	open(w, r)
	eq(said(r), 1)
	shut(w, r)
	open(w, r)
	eq(said(r), 0)
	T.clean(w)
end)

test("v300 listen only: no booking waits for an answer that can't come; the driver's page asks by whisper and the driver takes it", function()
	local w, r, d = world(limited("IsTrialAccount"))
	eq((select(2, r.W.Booking.Start(d.W.Char().dest, 100000))), "nonet", "one click for a place asks nobody")
	T.openConfirm(r, AKEY)
	w:advance(1.5)
	r:clickText("^Summon me", { pattern = true })
	w:advance(5)
	ok(r.W.ride and r.W.ride.driverKey == AKEY, "asked")
	eq(r.W.ride.noAddon, true, "by whisper alone: the longer wait for an answer")
	ok(d.W.Drive.customers[r.W.Key(T.TESTCHAR)], "the driver has them on the list")
	T.clean(w)
end)

test("v300 listen only: only the game's plain true counts; everybody else has the page and the booking they always had", function()
	local function page(r)
		local out = {}
		for _, s in ipairs(r:visibleTexts()) do out[#out + 1] = type(s) == "table" and s:GetText() or tostring(s) end
		table.sort(out)
		return table.concat(out, "|")
	end
	local want
	for i, answer in ipairs({ "none", false, "nil", 1, "true", "error" }) do
		local function fn()
			if answer == "error" then error("not now") end
			if answer ~= "nil" then return answer end
		end
		local w, r = world(answer == "none" and {} or { IsTrialAccount = fn, IsRestrictedAccount = fn, IsVeteranTrialAccount = fn })
		eq(r.W.ListenOnly(), false, tostring(answer))
		open(w, r)
		eq(said(r), 0)
		want = want or page(r)
		eq(page(r), want, "the same page: " .. tostring(answer))
		ok(want:find("Summon me", 1, true), "with its one click")
		T.openConfirm(r, AKEY)
		w:advance(1.5)
		r:clickText("^Summon me", { pattern = true })
		w:advance(3)
		ok(r.W.ride, "asked")
		eq(r.W.ride.noAddon, nil, "through Wuber")
		T.clean(w)
	end
end)

test("v300 listen only: a clicker's and a driver's own messages still go out", function()
	local w, r = world({ IsTrialAccount = function() return true end })
	local n = r.W.net.sent
	r.W.SendTo(T.ANITA, "Q")
	w:advance(3)
	ok(r.W.net.sent > n, "sent as before")
	ok(not r.W.net.cantSend)
	T.clean(w)
end)
