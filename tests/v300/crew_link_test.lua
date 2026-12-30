-- 3.0.0: one player with two or three Warlocks makes them one crew with one click, whatever their windows remember. The question of a
-- captain stands as a row with Yes and No on the page this player looks at until it is answered or over; a Warlock counts as linked once
-- their own window has said so in this session; nobody is in somebody's old crew without seeing whose it is and a way out of it.
-- (The same crew in 2.9.15: tests/v2915/crew_link_test.lua.) Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local A, B, C, RIDER, OLD = "Ana Smith", "Bea Jones", "Cal Brown", "Fay Miller", "Old Captain"
local PAT = { "Pat One", "Pat Two" }

local function key(n) return (n:lower():gsub("[%s%-]+", " ")) end
local function lock(n) return { name = n, role = "lock", app = true } end
local function captain(c) return c.W.Drive.char().captain end
local function unlinked(a, n) return a.W.Drive.Unlinked ~= nil and a.W.Drive.Unlinked(key(n)) end
local function texts(c)
	local out = {}
	for _, s in ipairs(c:visibleTexts()) do out[#out + 1] = type(s) == "table" and s:GetText() or tostring(s) end
	return "|" .. table.concat(out, "|") .. "|"
end
local function has(c, part, why) ok(texts(c):find(part, 1, true), (why or "") .. " '" .. part .. "' in: " .. texts(c):sub(1, 1500)) end
local function hasNot(c, part, why) ok(not texts(c):find(part, 1, true), (why or "") .. " no '" .. part .. "'") end
local function card(c)
	local f = rawget(c.env, "WuberCrewOffer")
	return f and f:IsVisible() and (f:GetAlpha() or 1) > 0.5 and f or nil
end

-- The windows of one player (o.names; the first one asks and leads the group), two clickers without Wuber (o.alone: none).
-- o.chars[n]: what a window saved before; o.advanced
local function windows(o)
	o = o or {}
	local w = H.NewWorld({ latency = 0.1 })
	w.helperEvents = false
	local cs, group = {}, {}
	for i, n in ipairs(o.names or { A, B, C }) do
		local s = { coach = true, advanced = o.advanced == true, chars = { [key(n)] = o.chars and o.chars[n] or { wizard = true, price = 10000 } } }
		cs[i] = w:addClient(n, { spot = "Undercity", class = "WARLOCK", shards = 20, crewRule = true, youDecide = true, saved = { Wuber = s } })
		group[i] = n
	end
	for _, n in ipairs(o.alone and {} or PAT) do w:addBot(n, { spot = "Undercity", class = "ROGUE" }) group[#group + 1] = n end
	w:addBot(RIDER, { spot = "Orgrimmar", class = "PRIEST", money = 500000 })
	w:group(group)
	w:advance(8)
	return w, cs[1], cs[2], cs[3], cs
end
local function page(w, c, tab, screen)
	if not c.W.UI.IsShown() then c.W.UI.Toggle(true) w:advance(1) end
	c.W.UI.SelectTab(tab) w:advance(1)
	if screen then c.W.UI.ShowDrive(screen) w:advance(1) end
	w:advance(1)
end
-- the card is kept away as long as another window of the game stands there
local function noCard(c) c.W.UI.MayOpen = function() return false, "other" end end
local ASKED = "Join Ana Smith's summoning crew?"
local function row(c) return texts(c):find(ASKED, 1, true) ~= nil and texts(c):find("|Yes|", 1, true) ~= nil and texts(c):find("|No thanks|", 1, true) ~= nil end

---------------------------------------------------------------------------
-- The question stands on the page
---------------------------------------------------------------------------

local PAGES = {
	{ "the Drive page", "Drive" },
	{ "the setup of a window without a crew", "Drive", setup = true },
	{ "'Where to?'", "Ride" },
	{ "Ride with the list of drivers", "Ride", advanced = true },
}
for _, p in ipairs(PAGES) do
	test("crew link: a question that no card can show stands as a row with Yes and No on " .. p[1], function()
		local w, a, b = windows({ names = { A, B }, advanced = p.advanced,
			chars = p.setup and { [B] = { price = 10000 } } or { [B] = { wizard = true, price = 10000, crew = { lock(OLD) } } } })
		noCard(b)
		page(w, b, p[2])
		ok(not row(b), "nobody asked yet")
		if p.setup then eq(b.W.Driver.Mode(), "setup") end
		if p[2] == "Ride" then eq(b.W.UI.HomeView(), p.advanced and "list" or "where") end
		a.W.Drive.OfferCrew(B)
		w:advance(3)
		eq(card(b), nil, "setup: no card")
		ok(row(b), "the row: " .. texts(b):sub(1, 900))
		w:advance(200)
		ok(row(b), "still there after more than three minutes")
		b:clickText("Yes")
		w:advance(3)
		eq(captain(b), A)
		eq(a.W.Drive.NotLinked(key(B)), false)
		ok(a.W.Drive.CrewEntry(key(B)), "on the list of the one who asked")
		ok(not row(b), "answered: the row is gone")
		T.clean(w)
	end)
end

test("crew link: No on the row says no; a question that is over is gone from the page", function()
	local w, a, b, c = windows({ chars = { [B] = { wizard = true, price = 10000, crew = { lock(OLD) } }, [C] = { wizard = true, price = 10000, crew = { lock(OLD) } } } })
	noCard(b) noCard(c)
	page(w, b, "Drive") page(w, c, "Drive")
	a.W.Drive.OfferCrew(B) a.W.Drive.OfferCrew(C)
	w:advance(3)
	b:clickText("No thanks")
	w:advance(3)
	eq((a.W.Drive.offers[key(B)] or {}).state, "no")
	eq(captain(b), "") ok(not row(b), "answered")
	w:advance(280)
	ok(row(c), "nearly five minutes")
	w:advance(30)
	ok(not row(c), "over: gone from the page by itself")
	T.clean(w)
end)

test("crew link: the row and the card never stand there together, and asked again the same question gets its five minutes anew", function()
	local w, a, b = windows({ names = { A, B }, chars = { [B] = { wizard = true, price = 10000, crew = { lock(OLD) } } } })
	page(w, b, "Drive")
	a.W.Drive.OfferCrew(B)
	w:advance(4)
	ok(card(b), "the card")
	local _, n = texts(b):gsub("Join Ana Smith's summoning crew%?", "")
	eq(n, 1, "asked once on the screen")
	noCard(b)
	w:advance(20)
	a.W.Drive.OfferCrew(B) -- (within the minute)
	w:advance(285)
	ok(b.W.Drive.pendingOffers[key(A)], "it waits since the second time")
	ok(card(b) or row(b), "and is there to answer")
	w:advance(30)
	eq(b.W.Drive.pendingOffers[key(A)], nil, "five minutes after the second time it is over")
	T.clean(w)
end)

test("crew link: a click on a row that says something else by now answers nothing", function()
	local w, a, b = windows({ names = { A, B }, chars = { [B] = { wizard = true, price = 10000, crew = { lock(OLD) } } } })
	noCard(b)
	a.W.Drive.OfferCrew(B)
	w:advance(3)
	local d = b.W.Mod("UI.Driver.Mini").Data({ view = "waiting" })
	b.W.Drive.AnswerOffer(A, false)
	w:advance(1)
	eq(b.W.UI.Act(b.W.Mod("UI.Driver.Mini"), d.yes.act, d.yes.arg), false)
	eq(captain(b), "")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Linked: only who said so in this session
---------------------------------------------------------------------------

local ADVICE = "No answer? The question waits on their Drive tab."
test("crew link: one who is on the list and has not said a word tonight is not linked yet: asked again, or taken off, with one click", function()
	local w, a = windows({ names = { A }, chars = { [A] = { wizard = true, price = 10000, crew = { lock(PAT[1]) } } } })
	page(w, a, "Drive", "crew")
	has(a, "not linked yet") has(a, "|Ask again|") has(a, "|Remove|")
	hasNot(a, "not heard lately")
	eq(a.W.Drive.CrewHere(), 2, "they count as a clicker all the same")
	hasNot(a, ADVICE, "nobody was asked")
	a:clickText("Ask again")
	w:advance(3)
	has(a, "Waiting") hasNot(a, "|Ask again|", "on its way")
	w:advance(20)
	has(a, ADVICE, "after 20 seconds")
	has(a, "|No answer? Press Add anyway.|") has(a, "|Add anyway|", "asking again helps nobody")
	hasNot(a, "|Ask again|")
	a:clickText("Remove")
	w:advance(2)
	eq(#a.W.Drive.char().crew, 0)
	hasNot(a, ADVICE, "nobody is asked any more")
	T.clean(w)
end)

test("crew link: one who hid this player gives no sign of it: the captain's page says what it always says without an answer", function()
	local said = {}
	for i, hide in ipairs({ true, false }) do
		local w, a, b = windows({ names = { A, B } })
		if hide then b.W.db.hidden[key(A)] = true end
		noCard(b)
		a.W.Drive.OfferCrew(B)
		w:advance(3)
		eq(next(b.W.Drive.pendingOffers) == nil, hide)
		page(w, a, "Drive", "crew")
		w:advance(25)
		has(a, ADVICE)
		said[i] = texts(a):gsub("%d+:%d%d", "")
		T.clean(w)
	end
	eq(said[1], said[2], "word for word the same")
end)

---------------------------------------------------------------------------
-- Whose crew, and the way out
---------------------------------------------------------------------------

test("crew link: in an old crew whose captain is not here the Drive page says whose it is, and there is a way out of it", function()
	for _, class in ipairs({ "WARLOCK", "MAGE" }) do
		local w = H.NewWorld({ latency = 0.1 })
		w.helperEvents = false
		local b = w:addClient(B, { spot = "Undercity", class = class, shards = class == "WARLOCK" and 20 or nil, crewRule = true,
			saved = { Wuber = { coach = true, chars = { [key(B)] = { wizard = true, price = 10000, captain = OLD, crew = { lock(OLD) } } } } } })
		w:addBot(PAT[1], { spot = "Undercity", class = "ROGUE" })
		w:group({ B, PAT[1] })
		w:advance(5)
		page(w, b, "Drive")
		if class == "WARLOCK" then
			has(b, "You're in Old Captain's crew", class) has(b, "|Leave this crew|")
		else -- (who only clicks sees whose crew it is; the way out is on the Crew page and asks twice)
			has(b, "Old Captain's crew", class) hasNot(b, "Leave this crew", class)
		end
		hasNot(b, "invite them", "a member can't invite the crew of somebody else")
		if class ~= "WARLOCK" then
			page(w, b, "Drive", "crew")
			b:clickText("Leave this crew")
			w:advance(2)
			eq(captain(b), OLD, "asked first")
			b:clickText("Click again to leave")
		else
			b:clickText("Leave this crew")
		end
		w:advance(2)
		eq(captain(b), "")
		hasNot(b, "Old Captain")
		T.clean(w)
	end
end)

---------------------------------------------------------------------------
-- One click, whatever they remember
---------------------------------------------------------------------------

local function crewOf(cap, ...) local l = {} for i, n in ipairs({ ... }) do l[i] = lock(n) end return { wizard = true, price = 10000, captain = cap, crew = l } end
local BEFORE = {
	{ "nothing", {} },
	{ "each a crew of their own with the two others", { [A] = crewOf("", B, C), [B] = crewOf("", A, C), [C] = crewOf("", A, B) } },
	{ "the two others in an old crew", { [A] = crewOf("", B, C), [B] = crewOf(OLD, OLD, C), [C] = crewOf(OLD, OLD, B) } },
	{ "the third in the second's crew", { [A] = crewOf("", B, C), [B] = crewOf("", A, C), [C] = crewOf(B, B, A) } },
	{ "the one who asks was the only one to forget", { [B] = crewOf(A, A, C), [C] = crewOf(A, A, B) } },
	{ "the one who asks has an old crew of others", { [A] = crewOf("", OLD), [B] = crewOf("", A), [C] = crewOf("", OLD) } },
}
for _, s in ipairs(BEFORE) do
	test("crew link: one click on the setup asks everybody who is not linked, whatever they remember: " .. s[1], function()
		local w, a, b, c = windows({ chars = s[2] })
		page(w, a, "Drive", "wizard")
		a:clickText("Start")
		w:advance(4)
		for i = 1, 70 do
			for _, x in ipairs({ b, c }) do
				local f = card(x)
				if f then w:advance(0.6) x:clickOn(f.yes) end
			end
			w:advance(1)
			if captain(b) == A and captain(c) == A and not unlinked(a, B) and not unlinked(a, C) then break end
		end
		for _, x in ipairs({ b, c }) do
			eq(captain(x), A, x.player.name)
			eq(unlinked(a, x.player.name), false, x.player.name .. " is linked")
			local m = a.W.Drive.CrewEntry(key(x.player.name))
			ok(m and m.app ~= false, x.player.name .. " is on the list, with Wuber")
		end
		eq(captain(a), "")
		eq(a.W.Drive.IsOpen(), true, "and the same click opened")
		w:advance(60)
		eq(captain(b), A, "and so it stays") eq(captain(c), A)
		-- every one of the three may cast (whoever clicks first)
		w:join(w:player(A), w:player(RIDER))
		w:advance(4)
		for _, x in ipairs({ a, b, c }) do eq(x.W.Drive.Plan().title, "Summon Fay", x.player.name .. "'s button") end
		T.clean(w)
	end)
end

-- (the last one's hello was here before the captain's list with their name: nobody answered it, and the others' next hello was up to 20 s off)
test("crew link: whoever joins last is known to every window of the crew within five seconds, and knows them", function()
	for gap = 1, 5 do
		local w, a, b, c = windows()
		for _, x in ipairs({ b, c }) do
			a.W.Drive.OfferCrew(x.player.name)
			w:advance(1)
			x.W.Drive.AnswerOffer(A, true)
			w:advance(x == b and gap or 5)
		end
		for _, x in ipairs({ a, b, c }) do
			for _, n in ipairs({ A, B, C }) do
				if n ~= x.player.name then ok(x.W.Drive.peers[key(n)], ("%s knows %s (%d s between the two)"):format(x.player.name, n, gap)) end
			end
		end
		T.clean(w)
	end
end)

---------------------------------------------------------------------------
-- A raid: the click asks this player's own Warlocks, and no stranger
---------------------------------------------------------------------------

local WORDS = { "Ash", "Birch", "Cedar", "Dale", "Elm", "Fern", "Grove", "Heath", "Ivy", "Lake", "Moss", "Oak", "Pine", "Reed", "Sage", "Thorn", "Vale" }
local KNOWN = {
	{ "on the crew list", { [A] = crewOf("", B, C) } },
	{ "once a crew together, under one of the others", { [A] = { wizard = true, price = 10000 } }, mates = { [key(B)] = "seen", [key(C)] = "seen" } },
	{ "marked as own characters", { [A] = { wizard = true, price = 10000, bookOwn = { [key(B)] = true, [key(C)] = true } } } },
	{ "taken off the list by hand, and never seen before", {}, mates = { [key(B)] = "out" }, none = true },
}
for _, s in ipairs(KNOWN) do
	test("crew link: three own Warlocks among 17 strangers in a raid, " .. s[1] .. (s.none and ": nobody is asked by the big button" or ": exactly two questions go out"), function()
		local w = H.NewWorld({ latency = 0.1 })
		w.helperEvents = false
		local cs, group = {}, {}
		local function add(n, class, ch, mates)
			local c = w:addClient(n, { spot = "Undercity", class = class, shards = class == "WARLOCK" and 20 or nil, crewRule = true, youDecide = true,
				saved = { Wuber = { coach = true, drive = mates and { mates = mates } or nil, chars = { [key(n)] = ch or { wizard = true, price = 10000 } } } } })
			cs[#cs + 1] = c
			return c
		end
		local a = add(A, "WARLOCK", s[2][A], s.mates)
		-- (the strangers first: two of them are Warlocks with Wuber, one of them plays another class with it)
		for i, word in ipairs(WORDS) do
			local n, class = "Alf " .. word, (i == 6 or i == 12) and "WARLOCK" or i % 2 == 0 and "MAGE" or "ROGUE"
			if i == 3 or i == 6 or i == 12 then add(n, class) else w:addBot(n, { spot = i == 17 and "Orgrimmar" or "Undercity", class = class }) end
			group[#group + 1] = n
		end
		local b, c = add(B, "WARLOCK"), add(C, "WARLOCK")
		table.insert(group, 1, A) group[#group + 1] = B group[#group + 1] = C
		w:group(group)
		w:advance(10)
		eq(#w:player(A).group.members, 20) ok(w:player(A).group.raid, "a raid")
		page(w, a, "Drive", "wizard")
		local order = {}
		for _, row in ipairs(a.W.Driver.ui.subs.wizard.people.list) do if row:IsShown() then order[#order + 1] = row.person.key end end
		local top = {}
		for i = 1, 4 do top[order[i] or "?"] = true end
		for _, n in ipairs({ B, C, "Alf Fern", "Alf Oak" }) do ok(top[key(n)], n .. " stands on top, with the Warlocks") end
		local function asked()
			local who, n = {}, 0
			for _, e in ipairs(w.addonLog) do
				if e.from == A and e.text:find("^TO") and not who[tostring(e.target)] then who[tostring(e.target)] = true n = n + 1 end
			end
			return n
		end
		if s.none then
			has(a, "|Raid summons|") hasNot(a, "|Start|")
			w:advance(30)
			eq(asked(), 0, "nobody is asked before a click on their own row")
		else
			has(a, "|Raid summons|") hasNot(a, "|Start|")
			ok(not a.W.Driver.ui.subs.wizard.second:IsShown(), "one button, no second one beside it")
			a:clickOn(a.W.Driver.ui.subs.wizard.main)
			w:advance(8)
			eq(a.W.Drive.Mode(), "raid") eq(next(a.W.Drive.customers), nil, "nobody is a rider")
			eq(asked(), 2, "questions")
			for _, x in ipairs(cs) do eq(card(x) ~= nil, x == b or x == c, x.player.name .. " has a card") end
			for _, x in ipairs({ b, c }) do x:clickOn(card(x).yes) w:advance(2) end
			w:advance(20)
			for _, x in ipairs({ b, c }) do eq(captain(x), A) eq(unlinked(a, x.player.name), false) end
			eq(#a.W.Drive.char().crew, 2, "and nobody else is on the list")
			eq(asked(), 2, "still two")
			-- the raid's own summons: all three can cast for a raider who is far away
			ok(a.W.Drive.SetOpen(true)) w:advance(2)
			w:chatFrom("Alf Vale", "123", "RAID") w:advance(4)
			for _, x in ipairs({ a, b, c }) do x.W.Drive.Button.Refresh() eq(x.W.Drive.Plan().title, "Summon Alf", x.player.name) end
		end
		T.clean(w)
	end)
end
