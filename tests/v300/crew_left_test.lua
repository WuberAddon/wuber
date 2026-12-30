-- 3.0.0: who is in a captain's crew is the captain's word and theirs. Somebody who was in it once and left it, or whom the player has put on
-- the block list, does not get back into it because their window says so: an ask and a yes bring them back. (A list that was lost comes
-- back by itself: tests/v2915/crew_link_test.lua.)
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local A, B = "Ana Smith", "Bea Jones"

local function key(n) return (n:lower():gsub("[%s%-]+", " ")) end
local function crewOf(c)
	local out = {}
	for _, m in ipairs(c.W.Drive.char().crew) do out[#out + 1] = m.name end
	return table.concat(out, ",")
end
-- Ana leads the group; drive: what her account saved; own: her character
local function two(drive, own)
	local w = H.NewWorld({ latency = 0.1 })
	w.helperEvents = false
	local a = w:addClient(A, { spot = "Undercity", class = "WARLOCK", shards = 20,
		saved = { Wuber = { drive = drive, chars = { [key(A)] = own or { wizard = true, price = 10000 } } } } })
	local b = w:addClient(B, { spot = "Undercity", class = "WARLOCK", shards = 20,
		saved = { Wuber = { chars = { [key(B)] = { wizard = true, price = 10000, captain = A, crew = { { name = A, role = "lock", app = true } } } } } } })
	w:group({ A, B })
	return w, a, b
end

test("v300 crew: a list that was lost comes back by their hello, but not with somebody the player blocked", function()
	for _, blocked in ipairs({ false, true }) do
		local w, a = two({ mates = { [key(B)] = "mine" }, blocklist = blocked and { [key(B)] = { reason = "rude", at = "1 Dec", hand = true } } or nil })
		w:advance(35)
		eq(crewOf(a), blocked and "" or B, "blocked " .. tostring(blocked))
		eq(a.W.Drive.TrustKey(key(B)) == true, not blocked, "one of the crew")
		eq(a.W.Drive.BlockEntry(key(B)) ~= nil, blocked, "the block list is as the player left it")
		T.clean(w)
	end
end)

test("v300 crew: who left the crew is not back in it by a hello, but by an ask and a yes", function()
	local w, a, b = two({ mates = { [key(B)] = "mine" } }, { wizard = true, price = 10000, crew = { { name = B, role = "lock", app = true } } })
	w:advance(20)
	eq(crewOf(a), B, "control: one crew")
	b.W.Drive.LeaveCrew()
	w:advance(5)
	eq(crewOf(a), "", "control: she left")
	b.W.Drive.char().captain = A
	b.W.Drive.Hello(true)
	w:advance(35)
	eq(crewOf(a), "", "her hello alone does not bring her back")
	b.W.Drive.char().captain = ""
	b.W.Drive.Hello(true)
	w:advance(5)
	ok(a.W.Drive.OfferCrew(B) ~= false, "asked")
	w:advance(3)
	b.W.Drive.AnswerOffer(key(A), true)
	w:advance(5)
	eq(crewOf(a), B, "asked, and she said yes")
	eq(b.W.Drive.char().captain, A)
	T.clean(w)
end)
