-- 3.0.0: somebody without Wuber who has paid asks for another summon before the driver's thanks: a new ride when the words are clear,
-- a row to decide on when they are not, also when they have left the group. Thanks and praise are no request.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local KIM = "Kim Walker"

local function row(d) return P.row(d, KIM) end

-- Kim, no Wuber, was summoned and has paid; the driver has not thanked them yet
local function paid()
	local w = T.newWorld()
	local d = P.driver(w, P.DRIVER)
	P.open(w, d)
	w:addBot(KIM, { spot = "Orgrimmar", class = "WARRIOR", money = 900000, acceptsSummon = false })
	local kim = w:player(KIM)
	w:botWhisper(KIM, d, "summon pls")
	P.wait(w, 40, "Kim joins", function()
		if not kim.group and tostring(d.env.WuberDriveButton.title:GetText()):find("nvite") then P.press(d) end
		return kim.group and row(d) and row(d).state == "joined"
	end)
	P.cast(w, d, KIM)
	P.portal(w, d.clickers[1], d.clickers[2])
	P.wait(w, 20, "Kim's box", function() return kim.pendingSummon end)
	kim.summonAnswer = { status = 2, at = w.time }
	w:arrive(kim, kim.pendingSummon)
	w:advance(3)
	if not kim.trade then ok(w:openTrade(kim, d), "the trade opens") end
	w:advance(1)
	local due = d.W.Drive.Due(row(d))
	w:typeTradeMoney(kim, math.floor(due / 10000), math.floor(due % 10000 / 100), due % 100)
	w:advance(0.5)
	w:tradeAccept(kim)
	w:advance(0.5)
	if kim.trade then P.press(d) w:advance(0.5) end
	if kim.trade then w:tradeAccept(d) end
	w:advance(1)
	eq(row(d).state, "paid", "Kim has paid")
	return w, d, kim
end

test("asks again after paying: clear words are a new ride, others a row to decide on, thanks are neither", function()
	local w, d = paid()
	local asks = d.W.Drive.AsksAgain
	for _, s in ipairs({ "summon pls", "can i get another summon pls", "another summon pls", "one more summon please", "1 more summon pls", "summon again pls" }) do
		eq(asks(s, KIM), s == "summon pls" and asks("wtb summon pls", KIM) or "invite", s)
	end
	for _, s in ipairs({ "can you port me again", "can you port me again?", "ty! another port pls", "noch ein summon bitte", "kannst du mich nochmal porten bitte, summon",
		"otro summon por favor", "otra invocación", "encore un tp svp", "mais um summon", "de novo pls, summon", "ещё один суммон", "Ещё призыв пж", "소환 한번 더 부탁드려요",
		"再来一次召唤", "请再召唤我一次", "請再召喚我一次" }) do eq(asks(s, KIM), "lead", s) end
	for _, s in ipairs({ "thanks again for the summon", "ty again for the summon", "thank you again, great summon", "great summon, will use you again", "nice ride, see you again",
		"no need for another summon", "i dont need another summon", "danke nochmal für den summon", "merci encore pour le tp", "спасибо ещё раз за суммон", "再次感谢召唤", "ty", "another", "again" }) do
		eq(asks(s, KIM), nil, s)
	end
	T.clean(w)
end)

test("asks again after paying, still in the group: a new ride that costs its fare", function()
	local w, d = paid()
	w:move(KIM, "Orgrimmar") -- (flown off to fetch something)
	w:advance(3)
	w:botWhisper(KIM, d, "another summon pls")
	w:advance(2)
	eq(row(d).state, "joined", "listed for a summon again")
	ok(d.W.Drive.Due(row(d)) > 0, "and the fare is due")
	eq(d.W.Drive.session.rides, 1, "the first ride counts once")
	T.clean(w)
end)

test("asks again after paying, words that are not all clear: on the list in their own words, not lost behind the thanks", function()
	local w, d = paid()
	w:move(KIM, "Orgrimmar")
	w:advance(3)
	w:botWhisper(KIM, d, "can you port me again")
	w:advance(2)
	eq(row(d).state, "joined", "listed: they are in the group")
	eq(row(d).msg, "can you port me again", "in the rider's own words")
	T.clean(w)
end)

test("paid, left the group and asks again before the thanks: a new ride, not a row that only says thanks", function()
	local w, d, kim = paid()
	w:leave(KIM)
	w:advance(3)
	ok(row(d) and row(d).state == "paid", "the thanks still wait")
	w:move(KIM, "Orgrimmar")
	w:botWhisper(KIM, d, "summon pls")
	P.wait(w, 40, "Kim is back", function()
		if not kim.group and tostring(d.env.WuberDriveButton.title:GetText()):find("nvite") then P.press(d) end
		return kim.group and row(d) and row(d).state == "joined"
	end)
	ok(d.W.Drive.Due(row(d)) > 0, "the new ride costs its fare")
	T.clean(w)
end)

test("asks again just after landing: standing at the stone they are asked for no gold and offered no summon", function()
	local w, d = paid()
	w:botWhisper(KIM, d, "can you port me again")
	w:advance(5)
	ok(not tostring(d.env.WuberDriveButton.title:GetText()):find("Kim"), "the button names somebody else or nobody")
	T.clean(w)
end)

test("thanks and praise after paying leave the row as it is", function()
	local w, d = paid()
	w:botWhisper(KIM, d, "thanks again for the summon")
	w:advance(2)
	eq(row(d).state, "paid")
	T.clean(w)
end)
