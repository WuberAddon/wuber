-- Guard tests for the public chat rule: a public line becomes a rider only when it asks for a place the
-- driver serves; a mage's portal ask, a line with no place and an unclear line are ignored with a plain
-- reason; the demand log still counts a buyer for another place, no place or an unclear place; whispers
-- are never ignored. Each test names the lines it guards (Wuber/Drive/Careful.lua, Queue.lua, Places.lua).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- A Warlock selling at Orgrimmar who reads public chat.
local function driver(autoPublic)
	local w = T.newWorld()
	local a = w:addClient("Kel Dorn", { spot = "Orgrimmar", class = "WARLOCK" })
	local DR = a.W.Drive
	DR.opts().watchPublic = true
	if autoPublic then DR.opts().autoPublic = true end
	DR.SetOpen(true)
	w:advance(3)
	return w, a, DR
end

local function verdictOf(DR, line)
	local v, why = DR.Careful(line, "public", "Dan Miller")
	return v, why
end

-- How many demand-log lines one public line adds.
local function logged(DR, line, who)
	local before = #DR.Log().asks
	DR.PublicLine(line, who, true)
	return #DR.Log().asks - before
end

-- guards Wuber/Drive/Careful.lua:406 (tele/teleport dropped from the portal words: "LF teleport" no longer reads as a mage's portal)
-- guards Wuber/Drive/Places.lua:630 (tele/teleport dropped from the topic words: "LF teleport" is no longer a buyer at all)
test("mutation b19 publicchat a teleport ask with no place is ignored as a mage's portal", function()
	local w, a, DR = driver()
	for _, line in ipairs({ "LF teleport", "LF tele" }) do
		local v, why = verdictOf(DR, line)
		eq(v, "ignore", line)
		eq(why, "asks for a mage's portal", line)
	end
	T.clean(w)
end)

-- guards Wuber/Drive/Careful.lua:407 (misspelt portal words dropped: "lf poral" reads as no place named)
test("mutation b19 publicchat a misspelt portal ask is still a mage's portal", function()
	local w, a, DR = driver()
	for _, line in ipairs({ "lf poral", "lf protal", "LF portl" }) do
		local v, why = verdictOf(DR, line)
		eq(v, "ignore", line)
		eq(why, "asks for a mage's portal", line)
	end
	T.clean(w)
end)

-- guards Wuber/Drive/Careful.lua:408 (mage words emptied: "LF mage or warlock" reads as no place named)
-- guards Wuber/Drive/Careful.lua:413 (a mage word no longer marks the line as a mage's ask)
test("mutation b19 publicchat a line naming a mage first is a mage's ask", function()
	local w, a, DR = driver()
	local v, why = verdictOf(DR, "LF mage or warlock")
	eq(v, "ignore", "LF mage or warlock")
	eq(why, "asks for a mage's portal", "LF mage or warlock")
	T.clean(w)
end)

-- guards Wuber/Drive/Careful.lua:409 (Warlock words emptied: "LF lock or mage" is called a mage's ask)
test("mutation b19 publicchat a line naming a Warlock first is not a mage's ask", function()
	local w, a, DR = driver()
	for _, line in ipairs({ "LF lock or mage", "LF warlock portal" }) do
		local v, why = verdictOf(DR, line)
		eq(v, "ignore", line)
		eq(why, "no place named", line)
	end
	T.clean(w)
end)

-- guards Wuber/Drive/Careful.lua:414 (a portal word no longer marks the line)
-- guards Wuber/Drive/Careful.lua:417 (the portal mark is not returned)
-- (Wuber/Drive/Places.lua:629 skipped: unobservable, the typo reader already counts portal words as topic words)
test("mutation b19 publicchat a bare portal ask is ignored as a mage's portal", function()
	local w, a, DR = driver()
	for _, line in ipairs({ "LF portal", "WTB portal", "need portal", "LF MAGE portal" }) do
		local v, why = verdictOf(DR, line)
		eq(v, "ignore", line)
		eq(why, "asks for a mage's portal", line)
	end
	T.clean(w)
end)

-- guards Wuber/Drive/Careful.lua:415 (a summon word no longer stops the mage reading: "LF summon portal" is a mage's ask)
test("mutation b19 publicchat a summon word before the portal word is no mage's ask", function()
	local w, a, DR = driver()
	for _, line in ipairs({ "LF summon portal", "summon or portal plz", "LF summon tp" }) do
		local v, why = verdictOf(DR, line)
		eq(v, "ignore", line)
		eq(why, "no place named", line)
	end
	T.clean(w)
end)

-- guards Wuber/Drive/Careful.lua:425 (an empty public line is a lead instead of ignored)
test("mutation b19 publicchat an empty public line is ignored, an empty whisper is a lead", function()
	local w, a, DR = driver()
	eq((DR.Careful("   ", "public", "Dan Miller")), "ignore", "empty public")
	eq((DR.Careful("   ", "whisper", "Dan Miller")), "lead", "empty whisper")
	T.clean(w)
end)

-- guards Wuber/Drive/Careful.lua:433 (whispers read by the public rule: "LF MAGE portal" whispered is ignored)
test("mutation b19 publicchat a whisper is never ignored by the public rule", function()
	local w, a, DR = driver()
	for _, line in ipairs({ "LF MAGE portal", "summon plz", "LF summon to uc", "LF summon org uc" }) do
		local v = DR.Careful(line, "whisper", "Dan Miller")
		ok(v == "lead" or v == "invite", "a whisper is never ignored: " .. line .. " " .. tostring(v))
	end
	T.clean(w)
end)

-- guards Wuber/Drive/Careful.lua:444 (a [Wuber] advert loses its own reason)
-- guards Wuber/Drive/Careful.lua:445 (a game link loses its own reason)
test("mutation b19 publicchat a Wuber advert and a game link say why they are ignored", function()
	local w, a, DR = driver()
	local v, why = verdictOf(DR, "[Wuber] summons to Orgrimmar")
	eq(v, "ignore", "advert")
	eq(why, "wuber advert", "advert reason")
	v, why = verdictOf(DR, "LF summon to org |cffffd000|Hitem:6948::::::::::|h[Hearthstone]|h|r")
	eq(v, "ignore", "link")
	eq(why, "game link", "link reason")
	T.clean(w)
end)

-- guards Wuber/Drive/Careful.lua:450 (another place is no longer stopped here: it falls through as unclear)
-- guards Wuber/Drive/Careful.lua:451 (the "another place" reason)
test("mutation b19 publicchat a line for another place is ignored as another place", function()
	local w, a, DR = driver()
	for _, line in ipairs({ "LF summon to UC", "LF portal UC", "LF summon to dalaran" }) do
		local v, why = verdictOf(DR, line)
		eq(v, "ignore", line)
		eq(why, "another place", line)
	end
	local v, why = verdictOf(DR, "LF dungeon")
	eq(v, "ignore", "LF dungeon")
	eq(why, "not a buyer", "LF dungeon")
	T.clean(w)
end)

-- guards Wuber/Drive/Careful.lua:455 (a line for my place with no asking word and no question mark becomes a lead)
test("mutation b19 publicchat a bare place line with no ask is ignored", function()
	local w, a, DR = driver(true)
	local v, why = verdictOf(DR, "Port Orgrimmar")
	eq(v, "ignore", "Port Orgrimmar")
	eq(why, "no asking word", "Port Orgrimmar")
	DR.PublicLine("Port Orgrimmar", "Eve Hart", true)
	eq(DR.customers[key("Eve Hart")], nil, "no rider")
	T.clean(w)
end)

-- guards Wuber/Drive/Careful.lua:456 (and->or: a clear ask with no place is read as a request)
-- guards Wuber/Drive/Careful.lua:467 (~=->==: a line with no place falls through to a lead)
test("mutation b19 publicchat a clear ask with no place is ignored as no place named", function()
	local w, a, DR = driver()
	for _, line in ipairs({ "summon plz", "LF summon", "WTB summon", "LF summon pls", "need a summon?" }) do
		local v, why = verdictOf(DR, line)
		eq(v, "ignore", line)
		eq(why, "no place named", line)
	end
	T.clean(w)
end)

-- guards Wuber/Drive/Careful.lua:468 (no place / unclear reasons swapped, or the mage reading skipped)
test("mutation b19 publicchat the three ignore reasons stay apart", function()
	local w, a, DR = driver()
	local v, why = verdictOf(DR, "LF summon org uc")
	eq(v, "ignore", "two places")
	eq(why, "unclear destination", "two places")
	v, why = verdictOf(DR, "LF summon")
	eq(why, "no place named", "no place")
	v, why = verdictOf(DR, "LF MAGE portal")
	eq(why, "asks for a mage's portal", "mage")
	T.clean(w)
end)

-- guards Wuber/Drive/Careful.lua:470 (a question for my place with no asking word is ignored instead of held as a lead)
test("mutation b19 publicchat a question for my place is held as a lead", function()
	local w, a, DR = driver()
	for _, line in ipairs({ "summon to org?", "summon org?", "org summon?" }) do
		local v, why = verdictOf(DR, line)
		eq(v, "lead", line)
		eq(why, "no asking word", line)
	end
	T.clean(w)
end)

-- guards Wuber/Drive/Queue.lua:680 (verdict ~= "ignore": a request for my place is no longer counted as demand)
test("mutation b19 publicchat a request for my place is counted in the demand log", function()
	local w, a, DR = driver()
	eq(logged(DR, "LF summon to org", "Ann Lee"), 1, "invite counted")
	eq(logged(DR, "summon to org?", "Bob Lee"), 1, "lead counted")
	T.clean(w)
end)

-- guards Wuber/Drive/Queue.lua:680 (why == "another place" dropped: a buyer for another place is not counted)
test("mutation b19 publicchat a buyer for another place is counted but not listed", function()
	local w, a, DR = driver(true)
	eq(logged(DR, "LF summon to UC", "Cid Lee"), 1, "another place counted")
	eq(DR.customers[key("Cid Lee")], nil, "never listed")
	T.clean(w)
end)

-- guards Wuber/Drive/Queue.lua:680 (why == "no place named" dropped: a buyer with no place is not counted)
test("mutation b19 publicchat a buyer with no place is counted but not listed", function()
	local w, a, DR = driver(true)
	eq(logged(DR, "summon plz", "Dee Lee"), 1, "no place counted")
	eq(DR.customers[key("Dee Lee")], nil, "never listed")
	T.clean(w)
end)

-- guards Wuber/Drive/Queue.lua:680 (why == "unclear destination" dropped: an unclear buyer is not counted)
test("mutation b19 publicchat an unclear buyer is counted but not listed", function()
	local w, a, DR = driver(true)
	eq(logged(DR, "LF summon org uc", "Eli Lee"), 1, "unclear counted")
	eq(DR.customers[key("Eli Lee")], nil, "never listed")
	T.clean(w)
end)

-- guards Wuber/Drive/Queue.lua:680 (the demand log counts only buyers: a mage's ask, a seller and a non-buyer are not counted)
test("mutation b19 publicchat a mage's ask, a seller and a non-buyer are not demand", function()
	local w, a, DR = driver(true)
	eq(logged(DR, "LF MAGE portal", "Fay Lee"), 0, "mage's ask")
	eq(logged(DR, "WTS summons", "Gus Lee"), 0, "seller")
	eq(logged(DR, "LF tank", "Hal Lee"), 0, "not a buyer")
	T.clean(w)
end)

-- guards Wuber/Drive/Queue.lua:682 (an ignored line with no portal ask is kept as a lead)
test("mutation b19 publicchat an ignored public line adds no rider", function()
	local w, a, DR = driver(true)
	for i, line in ipairs({ "summon plz", "LF MAGE portal", "LF summon org uc", "LF summon to UC" }) do
		local who = "Ivy Lee" .. string.rep("x", i)
		DR.PublicLine(line, who, true)
		eq(DR.customers[key(who)], nil, "no rider: " .. line)
	end
	DR.PublicLine("LF summon to org", "Jon Lee", true)
	ok(DR.customers[key("Jon Lee")] ~= nil, "a rider for my place")
	T.clean(w)
end)
