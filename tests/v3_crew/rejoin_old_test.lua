-- Version 3: a yes to a captain with an older Wuber counts, also when that captain was in my own crew before and my list still says so
-- (they left while I was logged out). The older window is the release itself (tests/lib/release_dir.lua). What both windows say is
-- read from the captain's list and the clicker's captain. lua5.1 tests/run.lua "v3 crew rejoin, older"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local ANA, BEA = T.ANA, T.BEA
local release = dofile(T.dir .. "/lib/release_dir.lua")(T)

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
local function listed(cap, member) return cap.W.Drive.CrewEntry(member.W.myKey) end
local function names(member, cap) return member.W.Drive.char().captain ~= "" and member.W.Drive.CaptainKey() == cap.W.myKey end

-- fn(open): open(w, name, saved) is a Warlock's window, Bea's with the older Wuber
local function with(tag, fn)
	local dir, why = release(tag)
	if not dir then return T.pending and T.pending(why) or ok(false, why) end
	local before = H.ADDONS.WuberOlder
	H.ADDONS.WuberOlder = dir
	local good, err = pcall(fn, function(w, name, saved)
		return w:addClient(name, { spot = "Orgrimmar", class = "WARLOCK", saved = saved, addonDirs = name == BEA and { Wuber = dir } or nil })
	end)
	H.ADDONS.WuberOlder = before
	if not good then error(err, 0) end
end
local function joined(w, cap, member)
	ok(cap.W.Drive.OfferCrew(member.player.name), "control: asked")
	w:advance(4)
	member.W.Drive.AnswerOffer(cap.player.name, true)
	w:advance(6)
	ok(listed(cap, member) and names(member, cap), "control: " .. member.player.name .. " joined " .. cap.player.name)
end

for _, tag in ipairs({ "v2.9.11", "v2.9.6", "v2.8.2" }) do
	-- (the ask in the group for one taken with "Add anyway" came with 2.9.5)
	for _, how in ipairs({ "asks her when she is back", "asks her with her name still in his own old list",
		tag ~= "v2.8.2" and "takes her with Add anyway and is asked for her yes in the group" or nil }) do
		test("v3 crew rejoin, older: a clicker with " .. tag .. " left while his captain was logged out, " .. how .. ": her yes puts her in his crew", function()
			with(tag, function(open)
				local w = T.newWorld()
				local a, b = open(w, ANA), open(w, BEA)
				T.settle(w)
				joined(w, a, b)
				local saved = w:logout(a)
				w:advance(5)
				b.W.Drive.LeaveCrew()
				w:advance(5)
				if how:find("anyway") then b.W.Drive.AddPlainHelper(ANA, "lock") end
				a = open(w, ANA, saved)
				w:advance(70)
				ok(listed(a, b), "control: her list still has him")
				if how:find("anyway") then
					w:group({ BEA, ANA })
					w:advance(15)
				else
					if how:find("old list") then b.W.Drive.SetCrewMember(ANA, "lock", true) end
					ok(b.W.Drive.OfferCrew(ANA), "asked")
					w:advance(5)
				end
				ok(a.W.Drive.pendingOffers[key(BEA)], "control: she has his card")
				a.W.Drive.AnswerOffer(BEA, true)
				w:advance(10)
				ok(names(a, b), "her window names him")
				local e = listed(b, a)
				ok(e and e.app ~= false, "and his list has her")
				eq(names(b, a), false, "he is not in hers")
				T.clean(w)
			end)
		end)
	end

	test("v3 crew rejoin, older: she and a player with " .. tag .. " ask each other, his yes comes first, then hers: she is in his crew only", function()
		with(tag, function(open)
			local w = T.newWorld()
			local a, b = open(w, ANA), open(w, BEA)
			T.settle(w)
			ok(b.W.Drive.OfferCrew(ANA)) w:advance(3)
			joined(w, a, b)
			a.W.Drive.AnswerOffer(BEA, true)
			w:advance(8)
			eq(names(b, a), false, "he left her crew first")
			ok(names(a, b), "her window names him")
			ok(listed(b, a), "and his list has her")
			T.clean(w)
		end)
	end)
end
