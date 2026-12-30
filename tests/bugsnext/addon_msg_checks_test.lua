-- Incoming whispers and addon messages: every honest ride request older Wuber versions, other realms and names in any
-- alphabet can send is still taken; saved and shared text loses the game's codes and Battle.net tags; the session's
-- memory of senders stays small.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local NAMES = {
	{ "Dan Miller", "Dan Miller" },
	{ "Dan-Miller", "Dan Miller (hyphen spelling)" },
	{ "Dan Miller-CAMWOWEU4Realm7PvE", "a player of another realm" },
	{ "Dan-CAMWOWEU4Realm7PvE", "one name, another realm" },
	{ "Dan-Miller-CAMWOWEU4Realm7PvE", "hyphen spelling, another realm" },
	{ "Jean-Luc Picard", "a hyphen in the first name" },
	{ "Zoë Müller", "accents" },
	{ "Éowyn Ñandú-CAMWOWEU4Realm7PvE", "accents, another realm" },
	{ "Иван Петров", "Cyrillic" },
	{ "Иван-Петров", "Cyrillic, hyphen spelling" },
	{ "김철수", "Korean" },
	{ "김철수-CAMWOWEU4Realm7PvE", "Korean, another realm" },
	{ "王小明", "Chinese" },
}
-- what a rider's R held, version by version (new fields only ever went on the end)
local SHAPES = {
	{ "round one", "R~1~%s~Ratchet~10000" },
	{ "2.0 (tier and rides)", "R~1~%s~Ratchet~10000~1~12" },
	{ "2.2 (tier, rides unknown)", "R~1~%s~Ratchet~10000~0~" },
	{ "2.3 (version)", "R~1~%s~Ratchet~10000~1~12~2.3.0" },
	{ "2.3 (release candidate)", "R~1~%s~Ratchet~10000~1~12~2.3.3-rc1" },
	{ "2.3 (raincheck)", "R~1~%s~Ratchet~10000~1~12~2.3.1~AbCd1234" },
	{ "2.9 (own price)", "R~1~%s~Ratchet~10000~1~12~2.9.4~~4000" },
	{ "a later version with more fields", "R~1~%s~Ratchet~10000~1~12~3.1.0~~~x~y~z" },
}

local function driver()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local d = T.driver(w, T.ANITA, { netOnly = true })
	T.settle(w)
	d.W.SetDriving(true)
	w:advance(5)
	return w, d
end

local function countKeys(t)
	local n = 0
	for _ in pairs(t) do n = n + 1 end
	return n
end

local function names(list)
	local out = {}
	for _, r in ipairs(list) do out[#out + 1] = tostring(r.buyer) .. " " .. tostring(r.dest) end
	return table.concat(out, ", ")
end

test("addon msg checks: a ride request in every older shape, from every kind of name, is listed", function()
	for i, shape in ipairs(SHAPES) do
		local w, d = driver()
		for j, n in ipairs(NAMES) do
			local id = "Rid" .. string.char(64 + i, 64 + j) .. "x"
			w:inject(n[1], shape[2]:format(id), "WHISPER", d)
			w:advance(0.5)
			local r = d.W.incoming[1]
			local what = shape[1] .. " from " .. n[2]
			eq(#d.W.incoming, 1, what .. ": listed")
			eq(r.id, id, what .. ": its id")
			eq(r.buyer, n[1], what .. ": answered at the address it came from")
			eq(r.price, 10000, what .. ": its price")
			ok(d.W.AcceptRequest(id, 5, n[1]), what .. ": can be accepted")
			w:inject(n[1], "C~1~" .. id, "WHISPER", d)
			w:advance(3)
			eq(#d.W.incoming, 0, what .. ": its cancel is heard")
		end
		T.clean(w)
	end
end)

test("addon msg checks: a request by chat only is listed from every kind of name", function()
	local w, d = driver()
	for _, n in ipairs(NAMES) do
		d:fire("CHAT_MSG_WHISPER", "WTB summon to Ratchet for 1g", n[1])
		d:fire("CHAT_MSG_WHISPER", "WTB summon to Ratchet for 1g", n[1]) -- sent twice: still one ride
		w:advance(3)
		eq(#d.W.incoming, 1, n[2] .. ": listed once (" .. names(d.W.incoming) .. ")")
		ok(d.W.incoming[1].chat, n[2] .. ": as a chat request")
		d.W.DeclineRequest(d.W.incoming[1].id, "busy", n[1])
	end
	T.clean(w)
end)

test("addon msg checks: a chat request a moment before the driver opens still counts", function()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local d = T.driver(w, T.ANITA, { netOnly = true })
	T.settle(w)
	d:fire("CHAT_MSG_WHISPER", "WTB summon to Ratchet for 1g", "Dan Miller")
	w:advance(1)
	d.W.SetDriving(true)
	w:advance(3)
	eq(#d.W.incoming, 1, "listed when its 2 s wait ends")
	T.clean(w)
end)

test("addon msg checks: a chat request corrected within 2 s is taken as corrected", function()
	local w, d = driver()
	d:fire("CHAT_MSG_WHISPER", "WTB summon to Ratchet for a hug", "Dan Miller")
	w:advance(0.5)
	d:fire("CHAT_MSG_WHISPER", "WTB summon to Ratchet for 1g", "Dan Miller")
	w:advance(3)
	eq(#d.W.incoming, 1, "the second whisper is listed")
	eq(d.W.incoming[1].price, 10000, "with its price")
	T.clean(w)
end)

test("addon msg checks: a chat request sent again counts on its own when the driver opens in between", function()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local d = T.driver(w, T.ANITA, { netOnly = true })
	T.settle(w)
	d:fire("CHAT_MSG_WHISPER", "WTB summon to Ratchet for 1g", "Dan Miller")
	w:advance(1.5)
	d:fire("CHAT_MSG_WHISPER", "WTB summon to Ratchet for 1g", "Dan Miller")
	w:advance(1)
	eq(#d.W.incoming, 0, "control: the first one found the driver closed")
	d.W.SetDriving(true)
	w:advance(3)
	eq(#d.W.incoming, 1, "the second one is listed")
	T.clean(w)
end)

test("addon msg checks: old marks of who asked are forgotten, fresh ones kept", function()
	local w, d = driver()
	local lastR = d.W.Mod("Net.Requests").lastR
	w:inject("Old Rider", "R~1~OldRid~Ratchet~10000", "WHISPER", d)
	w:advance(45)
	ok(lastR["old rider"], "control: kept after 45 s (it is read for 30)")
	w:advance(30)
	eq(lastR["old rider"], nil, "gone after a minute")
	T.clean(w)
end)

test("addon msg checks: an alert character that never touched the alert window setting still hears its crew", function()
	for _, n in ipairs(NAMES) do
		local w = T.newWorld()
		local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
		T.settle(w)
		local DR, key = r.W.Drive, r.W.Key(n[1])
		eq(DR.AlertWindow(), false, "control: the setting is off")
		w:inject(n[1], "BH~1~Fast Rides~" .. key .. "~Dan~2.3.1", "WHISPER", r, "WUBERT")
		w:inject(n[1], "BE~1~Dan~Dan: summon pls", "WHISPER", r, "WUBERT")
		w:advance(1)
		eq(r.W.db.drive.bell.team[1], key, n[2] .. ": learned from an older version's hello")
		eq(DR.bell.heard, 1, n[2] .. ": its alert is heard")
		T.clean(w)
	end
end)

test("addon msg checks: no alert character, no timer per whisper", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	local waits, real = 0, r.W.After
	r.W.After = function(delay, fn) -- stub: counts the timers and passes every call on
		waits = waits + 1
		return real(delay, fn)
	end
	r:fire("CHAT_MSG_WHISPER", "hello there", "Bea Jones")
	local none = waits
	ok(r.W.Drive.BellSet("Wuber Rocks"), "control: an alert character")
	waits = 0
	r:fire("CHAT_MSG_WHISPER", "hello there", "Bea Jones")
	r.W.After = real
	eq(waits - none, 1, "the bell's own timer runs only with an alert character")
	T.clean(w)
end)

test("addon msg checks: the hint about a stranger is remembered for the last 64 senders only", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	local function hello(who)
		w:inject(who, "BH~1~Svc~" .. who:lower() .. "~" .. who .. "~2.9.0", "WHISPER", r, "WUBERT")
	end
	hello("Crewmate")
	eq(#r.W.db.drive.bell.team, 1, "setup: a crew is known")
	local hints, real = 0, r.W.Print
	r.W.Print = function(s, ...) -- stub: counts the hint lines and prints them
		if tostring(s):find("not one of your crew", 1, true) then hints = hints + 1 end
		return real(s, ...)
	end
	for i = 1, 70 do hello("Other" .. i) end
	eq(hints, 70, "one hint per stranger")
	hello("Other70")
	eq(hints, 70, "a recent stranger gets no second hint")
	hello("Other1")
	r.W.Print = real
	eq(hints, 71, "one long gone was forgotten")
	T.clean(w)
end)

test("addon msg checks: kept chat lines and the bug report hold no game codes and no Battle.net tag", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	local DR, Bug = d.W.Drive, d.W.UI.Bug
	DR.ClearUnsure()
	ok(DR.RecordUnsure("lf sum |TInterface\\Icons\\Coin:512:512|t|Aatlas:16:16|a|K123|k |cffffffff|Hitem:1234|h[Sword]|h|r now || |Hbroken Zoë#1234",
		"unclear", "Dan Miller"), "the line is kept")
	local saved = DR.UnsureLog()[1]
	eq(saved, "lf sum [Sword] now / Hbroken <battletag>", "words kept, codes and tag gone")
	ok(not Bug.Report():find("Sword", 1, true), "(3.0.0) and no word of it is in the report")
	eq(Bug.ScrubNames("whisper Player#98765 for sum"), "whisper <battletag> for sum", "tag scrubbed")
	eq(Bug.ScrubNames("Ошибка: 김철수#1234, item #5"), "Ошибка: <battletag>, item #5", "whole tag in any alphabet, other numbers stay")

	d.W.Error("test", "first ||Then |TInterface\\Icons\\Coin:64:64|tit broke ||two, ask User#4321")
	d.W.lastError = nil
	local rep = Bug.Report()
	ok(rep:find("first /Then it broke /two, ask <battletag>", 1, true), "an error keeps its words: " .. rep)
	ok(not rep:find("|T", 1, true), "no picture in the report")
	T.clean(w)
end)

test("addon msg checks: a wrong invite's line stays out of the bug report, which counts it", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	d.W.Drive.OopsLog = function() -- stub: one marked line as the game hands it over (a typed bar arrives doubled)
		return { "LFM dungeon ||Tank and healer||tell me ||Hurry|| |cnIQ3:|Hitem:1234|h[Sword]|h|r" }
	end
	local rep = d.W.UI.Bug.Report("x")
	for _, part in ipairs({ "LFM", "Tank", "Hurry", "Sword" }) do ok(not rep:find(part, 1, true), "no chat text: " .. part .. " " .. rep) end
	ok(rep:find("Kept on this PC, not in here (words of the chat): 1 wrong invites", 1, true), "how many there are: " .. rep)
	T.clean(w)
end)

test("addon msg checks: a tag that starts with a known player's name goes whole", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	eq(d.W.UI.Bug.ScrubNames("add Dan#98765 for sum", "Dan Miller"), "add <name> for sum", "no number left behind")
	T.clean(w)
end)

test("addon msg checks: a shared flight price remembers at most 16 different values and still takes a newer one", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	local W, now = r.W, r.env.time()
	W.db.flights, W.FLY.vouch = {}, {}
	local key = "H|" .. W.NormPlace("Orgrimmar") .. "|" .. W.NormPlace("Crossroads")
	ok(W.FlightMerge("H", "Orgrimmar", "Crossroads", 500, nil, now - 3600, "Peer A"), "a first price")
	for i = 1, 40 do W.FlightMerge("H", "Orgrimmar", "Crossroads", 1000 + i, nil, now - 7200, "Junk " .. i) end
	eq(W.db.flights[key].c, 500, "older prices change nothing")
	ok(countKeys(W.FLY.vouch[key .. "|c"]) <= 16, "values remembered: " .. countKeys(W.FLY.vouch[key .. "|c"]))
	W.FlightMerge("H", "Orgrimmar", "Crossroads", 500, nil, now - 3600, "Peer A")
	eq(W.db.flights[key].n, 1, "the kept value still knows who said it")
	ok(W.FlightMerge("H", "Orgrimmar", "Crossroads", 600, nil, now, "Peer B"), "one newer honest price is taken")
	eq(W.db.flights[key].c, 600, "and kept")
	T.clean(w)
end)
