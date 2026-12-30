-- 3.0.0: a click on the big card opens a closed driver and resumes a paused one. Not while a rider's trade is open: the card shows the trade
-- as it does while open, and the click accepts it with the right gold in it. Nor in the two seconds after the trade window has closed: the
-- second click of a double click on the trade lands there. (3.0.3) A closed card goes on waiting for the gold of a rider who still owes it.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)

local KEY = "F6"
local function plain(fs) return fs.wuberText or fs:GetText() end

-- a rider has landed and owes 1g; the driver is closed or paused, the card in the Drive tab or floating with the phone shut
local function landed(how, place)
	local w = T.newWorld()
	local d, r = P.driver(w), P.rider(w)
	local DR = d.W.Drive
	T.settle(w)
	P.noEats(d, r)
	DR.SetKey(KEY)
	P.open(w, d, true)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.finish(w, d, r)
	if how == "closed" then DR.SetOpen(false) else DR.SetPaused(true) end
	if place == "floating" then
		DR.Button.KeepClosed(true)
		d.W.UI.Toggle(false)
	else
		P.window(w, d)
		T.openDrive(d)
		d.W.UI.ShowDrive("console")
	end
	w:advance(2)
	eq(DR.Button.Docked() == true, place == "docked", "control: the card is " .. place)
	local b = d.env.WuberDriveButton
	local function still(what)
		if how == "closed" then eq(DR.IsOpen(), false, what .. ": not opened") else eq(DR.IsPaused(), true, what .. ": not resumed") end
	end
	if not r.player.trade then ok(w:openTrade(r, d), "control: the trade window opens") end -- (Wuber may have opened it itself)
	w:advance(1)
	return w, d, r, b, still
end
local function press(d, b, by) if by == "key" then ok(d:pressKey(KEY), "control: the key clicks") else eq(d:clickOn(b), b, "control: the mouse clicks the card") end end
local function goesOn(w, d, b, how)
	local DR = d.W.Drive
	eq(plain(b.sub), how == "closed" and "Click here to start taking riders" or "Click here to take riders again", "then the card asks for the click again")
	d:clickOn(b)
	if how == "closed" then eq(DR.IsOpen(), true, "and it opens") else eq(DR.IsPaused(), false, "and it resumes") end
end

for _, how in ipairs({ "closed", "paused" }) do
	for _, place in ipairs({ "docked", "floating" }) do
		for _, by in ipairs({ "mouse", "key" }) do
			local name = ("v300 trade while %s, %s, by %s: "):format(how, place, by)
			test(name .. "the right gold is accepted, a double click does no more", function()
				local w, d, r, b, still = landed(how, place)
				w:typeTradeMoney(r.player, 1, 0, 0)
				w:advance(0.5)
				w:tradeAccept(r)
				w:advance(0.5)
				ok(plain(b.title):find("^Accept 1g from "), "the card: " .. tostring(plain(b.title)))
				local gold = d.player.money
				press(d, b, by)
				eq(d.player.trade, nil, "the trade went through")
				still("the click that accepts")
				d:clickOn(b)
				still("the second click")
				w:advance(1.2)
				d:clickOn(b)
				still("a third one a second later")
				eq(d.player.money, gold + 10000, "the gold is there")
				ok(not plain(b.sub):find("Click here"), "and the card asks for no click: " .. plain(b.sub))
				w:advance(4)
				goesOn(w, d, b, how)
				T.clean(w)
			end)
			test(name .. "too little gold is not accepted, and a cancelled trade opens nothing", function()
				local w, d, r, b, still = landed(how, place)
				ok(plain(b.title):find("is trading$"), "nothing typed yet: " .. tostring(plain(b.title)))
				press(d, b, by)
				still("a click on an empty trade")
				w:typeTradeMoney(r.player, 0, 50, 0)
				w:advance(0.5)
				w:tradeAccept(r)
				w:advance(0.5)
				ok(plain(b.title):find("offers 50s$"), "the card: " .. tostring(plain(b.title)))
				eq(plain(b.sub), "1g is due - accept by hand if that is fine")
				local gold = d.player.money
				press(d, b, by)
				press(d, b, by)
				w:advance(0.5)
				ok(d.player.trade, "the trade is still open")
				eq(d.player.trade.accepted[d.player.name] or 0, 0, "and not accepted")
				eq(d.player.money, gold, "no gold")
				still("two clicks on too little")
				w:tradeCancel(r)
				w:advance(0.5)
				eq(d.player.trade, nil, "control: cancelled")
				press(d, b, by)
				still("a click just after")
				w:advance(2.2)
				eq(plain(b.sub), "they open a trade with any of you and type the gold", "the card goes back to the gold it waits for")
				if how == "closed" then -- (3.0.3) a Stop leaves nobody behind: the click that opens comes back once that rider is off the list
					press(d, b, by)
					still("a click while their gold is still to come")
					w:advance(4)
					press(d, b, by)
					still("nor one later: they still owe it")
					local DR = d.W.Drive
					local c = DR.customers[d.W.Key(r.player.name)]
					ok(c, "control: the rider is still on the list")
					DR.Remove(c, "removed")
					w:advance(1)
					eq(plain(b.title), "Closed", "nobody left to serve")
					press(d, b, by)
					still("a click right after the last rider")
					w:advance(4)
					goesOn(w, d, b, how)
				end
				T.clean(w)
			end)
		end
	end
end
