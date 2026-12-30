-- 3.0.0: who is in a crew is the captain's word and theirs. Whom the captain has blocked is not in it because their window says so, who
-- left one character's crew is not in the crew of another one, and a crew that was lost still comes back by itself.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local A, B, ALT = "Ana Smith", "Bea Jones", "Alt Smith"
local function key(n) return (n:lower():gsub("[%s%-]+", " ")) end
local function crewOf(c)
	local out = {}
	for _, m in ipairs(c.W.Drive.char().crew) do out[#out + 1] = m.name .. (m.app == false and "-" or "") end
	return table.concat(out, ",")
end
local function lock(n, app) return { name = n, role = "lock", app = app ~= false } end
-- o.drive: what Ana's account saved; o.own, o.alt: her character, another one of hers; o.b: Bea's character; o.class: Ana's class
local function two(o)
	local w = H.NewWorld({ latency = 0.1 })
	w.helperEvents = false
	local a = w:addClient(A, { spot = "Undercity", class = o.class or "WARLOCK", shards = 20, saved = { Wuber = { coach = true, drive = o.drive,
		chars = { [key(A)] = o.own or { wizard = true, price = 10000 }, [key(ALT)] = o.alt } } } })
	local b = w:addClient(B, { spot = "Undercity", class = "WARLOCK", shards = 20, saved = { Wuber = { coach = true,
		chars = { [key(B)] = o.b or { wizard = true, price = 10000, captain = A, crew = { lock(A) } } } } } })
	w:addBot("Pat One", { spot = "Undercity", class = "ROGUE" })
	if not o.apart then w:group({ A, B, "Pat One" }) end
	return w, a, b
end
local function blocks(n) return { [key(n)] = { reason = "rude", at = "1 Dec", hand = true } } end

test("v300 crew words: one added without Wuber whose window says it is in the crew is linked, but not while they are blocked", function()
	for _, blocked in ipairs({ false, true }) do
		local w, a = two({ own = { wizard = true, price = 10000, crew = { lock(B, false) } }, drive = blocked and { blocklist = blocks(B) } or nil })
		w:advance(35)
		eq(crewOf(a), blocked and B .. "-" or B, "blocked " .. tostring(blocked))
		eq(a.W.Drive.TrustKey(key(B)), not blocked)
		eq(a.W.Drive.BlockEntry(key(B)) ~= nil, blocked, "the block list is as the player left it")
		T.clean(w)
	end
end)

test("v300 crew words: the same for a yes that nobody asked for", function()
	for _, blocked in ipairs({ false, true }) do
		local w, a, b = two({ apart = true, b = { wizard = true, price = 10000 }, own = { wizard = true, price = 10000, crew = { lock(B, false) } },
			drive = blocked and { blocklist = blocks(B) } or nil })
		w:advance(5)
		b.W.Drive.Whisper(A, "TY", "L")
		w:advance(5)
		eq(crewOf(a), blocked and B .. "-" or B, "blocked " .. tostring(blocked))
		eq(a.W.Drive.BlockEntry(key(B)) ~= nil, blocked)
		T.clean(w)
	end
end)

test("v300 crew words: a yes nobody asked for is answered, but not one of somebody the player blocked", function()
	for _, blocked in ipairs({ false, true }) do
		local w, a, b = two({ apart = true, b = { wizard = true, price = 10000 }, drive = blocked and { blocklist = blocks(B) } or nil })
		w:advance(5)
		local heard = 0
		b:fire("PLAYER_ENTERING_WORLD", false, false)
		local on = b.W.Drive.Whisper
		b.W.On("CHAT_MSG_ADDON", function(_, text) if tostring(text):find("^TL~") then heard = heard + 1 end end)
		on(A, "TY", "L")
		w:advance(5)
		eq(heard, blocked and 0 or 1, "blocked " .. tostring(blocked))
		eq(crewOf(a), "")
		T.clean(w)
	end
end)

test("v300 crew words: a crew is that of one character; a list that was lost comes back where it was", function()
	-- Bea stands on the other character's list only
	local w, a = two({ alt = { wizard = true, price = 10000, captain = "", crew = { lock(B) } } })
	w:advance(35)
	eq(crewOf(a), "", "not in this one's crew by her word")
	T.clean(w)
	-- and here she was on this one's too
	w, a = two({ own = { wizard = true, price = 10000, crew = { lock(B) } }, alt = { wizard = true, price = 10000, captain = "", crew = { lock(B) } } })
	w:advance(12)
	eq(crewOf(a), B, "control")
	a.W.Drive.char().crew = {}
	a = w:reload(a)
	w:advance(35)
	eq(crewOf(a), B, "back by herself")
	T.clean(w)
end)

test("v300 crew words: who left stays gone, also while another character still has them on its list", function()
	local w, a, b = two({ own = { wizard = true, price = 10000, crew = { lock(B) } }, alt = { wizard = true, price = 10000, captain = "", crew = { lock(B) } } })
	w:advance(12)
	b.W.Drive.LeaveCrew()
	w:advance(5)
	eq(crewOf(a), "", "control: she left")
	a = w:reload(a)
	w:advance(5)
	b.W.Drive.char().captain = A
	b.W.Drive.Hello(true)
	w:advance(35)
	eq(crewOf(a), "", "her word alone does not bring her back")
	b.W.Drive.char().captain = ""
	b.W.Drive.Hello(true)
	w:advance(5)
	ok(a.W.Drive.OfferCrew(B) ~= false, "asked")
	w:advance(3)
	b.W.Drive.AnswerOffer(key(A), true)
	w:advance(5)
	eq(crewOf(a), B, "asked, and she said yes")
	T.clean(w)
end)

test("v300 'Choose who summons' is on: a Warrior whose crew gets a Warlock can open, with that Warlock on the list", function()
	local w, a, b = two({ class = "WARRIOR", b = { wizard = true, price = 10000 }, drive = { opts = { chooseCaster = true } } })
	w:advance(8)
	local DR = a.W.Drive
	eq(DR.ChoosesCaster(), true, "control")
	ok(DR.OfferCrew(B), "asked")
	w:advance(4)
	b.W.Drive.AnswerOffer(A, true)
	w:advance(8)
	eq(DR.Role(), "driver")
	eq(DR.Summoners()[1], key(B))
	ok(DR.SetOpen(true) ~= false, "opens")
	T.clean(w)
end)

test("v300 'Choose who summons' is on: each of two follows the other: the Warrior leads from now on and runs the service", function()
	local w, a = two({ class = "WARRIOR", own = { wizard = true, price = 10000, captain = B, crew = { lock(B) } }, drive = { opts = { chooseCaster = true } },
		b = { wizard = true, price = 10000, captain = A, crew = { { name = A, role = "helper", app = true } } } })
	w:advance(40)
	ok(a.W.Drive.IsCaptain(), "control: the Warrior leads")
	eq(a.W.Drive.Role(), "driver")
	T.clean(w)
end)

test("v300 a clicker who said they would go, left the group and is back is not taken out of it", function()
	local w, a, b = two({ own = { wizard = true, price = 10000, crew = { lock(B) } } })
	w:advance(12)
	local DR = a.W.Drive
	b.W.Drive.Send("STAY", 0)
	w:advance(3)
	eq(#DR.ExpiredStayCrew(), 1, "control: they said they go")
	w:leave(B)
	w:advance(5)
	w:join(w:player(A), w:player(B))
	w:advance(8)
	ok(DR.units[key(B)], "control: here again")
	eq(#DR.ExpiredStayCrew(), 0)
	T.clean(w)
end)
