-- 2.6.5 "nothing unasked": a driver's row is not pushed to earlier askers when it changes, and a flight price nobody asked
-- for goes only from an idle outbox to a player who is not an open driver. Old clients keep the open and close notices, the
-- list changes of a subscriber and an answer to every question.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, BOB, ANA = T.ANITA, T.BOB, T.ANA
local R = dofile(T.dir .. "/lib/rings.lua")(T)

local function whispered(w, from, kind, to, since)
	local out = {}
	for i = (since or 0) + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == from and e.prefix == "WUBER" and e.chatType == "WHISPER" and e.target == to and e.text
			and e.text:find("^" .. kind .. "~") then
			out[#out + 1] = e
		end
	end
	return out
end

local function openDriver()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Ratchet" })
	w:addBot(BOB)
	w:addBot(ANA)
	T.settle(w)
	T.goOnline(d)
	w:advance(20)
	return w, d
end

test("nothing unasked 265: three changes of her row in a ride whisper nobody who asked earlier; asking again is answered", function()
	local w, d = openDriver()
	w:inject(BOB, "Q~1~0", "WHISPER", d)
	w:inject(ANA, "Q~1~0", "WHISPER", d)
	w:advance(20)
	local mark = #w.addonLog
	for _, price in ipairs({ 60000, 70000, 80000 }) do
		d.W.Char().price = price
		w:advance(20)
	end
	eq(#whispered(w, ANITA, "D", BOB, mark), 0, "BOB is not told the changes")
	eq(#whispered(w, ANITA, "D", ANA, mark), 0, "ANA is not told the changes")
	ok(d.W.Mod("Net.Base").fb.riders[d.W.Key(BOB)] ~= nil, "she is still on the list of recent askers")
	w:inject(BOB, "Q~1~0", "WHISPER", d)
	w:advance(5)
	local ds = whispered(w, ANITA, "D", BOB, mark)
	eq(#ds, 1, "her question is answered")
	ok(ds[1] and ds[1].text:find("~80000~"), "with the row as it is now")
	T.clean(w)
end)

test("nothing unasked 265: closing and opening are still told, once each", function()
	local w, d = openDriver()
	w:inject(BOB, "Q~1~0", "WHISPER", d)
	w:advance(20)
	local mark = #w.addonLog
	d.W.SetDriving(false)
	w:advance(10)
	eq(#whispered(w, ANITA, "X", BOB, mark), 1, "the close is told")
	mark = #w.addonLog
	T.goOnline(d)
	w:advance(10)
	eq(#whispered(w, ANITA, "D", BOB, mark), 1, "the next opening is told")
	T.clean(w)
end)

test("nothing unasked 265: a question's answer goes before the open notices", function()
	local w, d = openDriver()
	d.W.SetDriving(false)
	w:advance(5)
	w:inject(BOB, "Q~1~0", "WHISPER", d) -- asked while closed: owed the opening notice
	w:advance(1)
	w:addBot("Filler One")
	w:addBot("Filler Two")
	d.chatLock = true
	w:inject("Filler One", "Q~1~0", "WHISPER", d)
	w:inject("Filler Two", "Q~1~0", "WHISPER", d)
	T.goOnline(d, { wait = 0 })
	w:advance(2)
	w:inject(ANA, "Q~1~0", "WHISPER", d)
	local mark = #w.addonLog
	d.chatLock = false
	w:advance(15)
	local order = {}
	for i = mark + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == ANITA and e.chatType == "WHISPER" and (e.target == ANA or e.target == BOB) and e.text:find("^D~") then
			order[#order + 1] = e.target
		end
	end
	eq(order[1], ANA, "the asker's answer first")
	eq(order[2], BOB, "the notice after it")
	T.clean(w)
end)

test("nothing unasked 265: the passphrase flag still reaches a recent asker who rides with us", function()
	local w, d = openDriver()
	w:inject(BOB, "Q~1~0", "WHISPER", d)
	w:advance(20)
	d.W.incoming = { { buyerKey = d.W.Key(BOB), buyer = BOB, state = "accepted" } }
	w:advance(10)
	local mark = #w.addonLog
	d.W.Drive.opts().showPass = true
	w:advance(20)
	eq(#whispered(w, ANITA, "D", BOB, mark), 1, "one D with the flag")
	d.W.incoming = {}
	T.clean(w)
end)

test("nothing unasked 265: a bounty still goes by whisper to a driver asked a moment ago", function()
	local w = T.newWorld()
	local r = T.rider(w)
	w:addBot(BOB)
	T.settle(w)
	local fb = r.W.Mod("Net.Base").fb
	local key = r.W.Key(BOB)
	fb.qAddr[key], fb.qAt[key] = BOB, r.W.Mod("Net.Base").now()
	local mark = #w.addonLog
	eq(r.W.Bounty.Pin("gadget", 6000), true, "pinned")
	w:advance(10)
	eq(#whispered(w, r.player.name, "W", BOB, mark), 1, "W by whisper")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- A 2.6.4 subscriber of a driver's list keeps her change messages
---------------------------------------------------------------------------

test("nothing unasked 265: a list subscriber still gets the change of a driver in the ring, and no push of my own row", function()
	local w = T.newWorld({ seed = 5 })
	local c = R.driver(w, T.BOB, { netOnly = true, rewrite = R.onLists, spot = "Ratchet" })
	w:splitChannel(c, "copy " .. c.player.name)
	c.W.Mod("Net.Rings").K.MIN_VER = c.W.VERSION
	T.settle(w)
	T.goOnline(c)
	local function member(name, price)
		if not w:player(name) then w:addBot(name, { spot = "Ratchet" }) end
		w:inject(name, "D~1~Ratchet~1413~500~500~" .. price .. "~~open~1~0~~" .. c.W.VERSION, "WHISPER", c)
	end
	member("Dra Test", 6000)
	member("Drb Test", 6100)
	w:advance(2)
	w:addBot("Ria Rider", { spot = "Orgrimmar" })
	w:inject("Ria Rider", c.W.Encode("Q", "1", "", "", "", "l", ""), "WHISPER", c)
	w:advance(15)
	local me = c.player.name
	ok(#whispered(w, me, "M", "Ria Rider") >= 1, "her first list")
	ok(#whispered(w, me, "D", "Ria Rider") >= 1, "her question is answered with my D")
	local mark = #w.addonLog
	member("Dra Test", 9000)
	w:advance(30)
	ok(#whispered(w, me, "M", "Ria Rider", mark) >= 1, "the change in the ring reaches her")
	mark = #w.addonLog
	c.W.Char().price = 77000
	w:advance(30)
	eq(#whispered(w, me, "D", "Ria Rider", mark), 0, "my own change is not pushed to her")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Flight prices
---------------------------------------------------------------------------

local RATCHET = {
	{ name = "Ratchet, The Barrens", type = "CURRENT", cost = 0 },
	{ name = "Gadgetzan, Tanaris", type = "REACHABLE", cost = 2345 },
	{ name = "Orgrimmar, Durotar", type = "REACHABLE", cost = 610 },
}
local function dRow(state) return "D~1~Gadgetzan~1446~515~285~5000~Rides~" .. state .. "~1~1~H~2.2.1" end

local function flightWorld()
	local w = T.H.NewWorld({})
	local a = T.rider(w, T.TESTCHAR, { spot = "Ratchet" })
	T.settle(w)
	w:openTaxi(a, RATCHET)
	w:addBot("New Lock", { spot = "Gadgetzan" })
	return w, a
end

local function prices(w, since)
	return whispered(w, T.TESTCHAR, "F", "New Lock", since)
end

test("nothing unasked 265: a whisper or a channel row from an open driver sets off no flight price", function()
	local w, a = flightWorld()
	w:inject("New Lock", dRow("open"), "WHISPER", a)
	w:advance(5)
	w:inject("New Lock", dRow("open"), "CHANNEL")
	w:advance(200)
	eq(#prices(w), 0, "no F")
	T.clean(w)
end)

test("nothing unasked 265: a price she asks for is still answered, open driver or not", function()
	local w, a = flightWorld()
	w:inject("New Lock", dRow("open"), "WHISPER", a)
	w:advance(2)
	w:inject("New Lock", "F~1~H~?~ratchet:gadgetzan", "WHISPER", a)
	w:advance(3)
	eq(#prices(w), 1, "one F answers the ask")
	T.clean(w)
end)

test("nothing unasked 265: an unasked price goes to a busy driver from an idle outbox, not from a full one", function()
	local w, a = flightWorld()
	a.chatLock = true
	a.W.SendTo(BOB, "S", "ride1", "1")
	w:inject("New Lock", dRow("busy"), "WHISPER", a)
	w:advance(1)
	a.chatLock = false
	w:advance(5)
	eq(#prices(w), 0, "nothing while a message of ours waits")
	w:inject("New Lock", dRow("busy"), "WHISPER", a)
	w:advance(5)
	eq(#prices(w), 1, "one F once the outbox is idle")
	T.clean(w)
end)
