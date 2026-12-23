-- 2.9.6: what a message says is shown only as what it stands for. A name (whom to pay, who casts) is a character's name in
-- any of the languages the game has; a clicker's place is a place the game or Wuber knows; and the names one player passes on
-- leave room for the names of others. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR
local NOTE = "www.example.com/hello now" -- (words that are no name and no place)

local function drawn(c, word)
	for _, e in ipairs(H.drawnTexts(c)) do
		if e.text:lower():find(word, 1, true) then return e.text end
	end
	return nil
end

local HONEST = {
	"Anita Lift", "Al Bo", "Jean-Luc Picard", "Conan O'Neil", "Anita", "Bartholomews Longsurnamex",
	"Jörg Müßig", "Zoë Großmann",                    -- deDE
	"Élodie Lefèvre", "François Œuvrard",              -- frFR
	"Íñigo Núñez", "Ángela Muñoz",                     -- esES, esMX
	"João Conceição",                                  -- ptBR
	"Анна Петрова", "Дмитрий Ёлкин", "Александрина Преображенск", -- ruRU (the last: 12 and 12 letters, 49 bytes)
	"김하늘 이바다", "가나다라마바사아자차카타 가나다라마바사아자차카타", -- koKR
	"李小龙 王大明", "張學友 陳奕迅",                       -- zhCN, zhTW
	"Dot Cotton", "Buy Moria",                         -- (words a service name may not hold are fine in a name)
}

test("2.9.6 said names: every honest name passes unchanged, in all languages, with and without a realm", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	for _, n in ipairs(HONEST) do
		eq(r.W.SaidName(n), n, n)
		eq(r.W.SaidName((n:gsub(" ", "  "))), n, n .. ": two spaces are one")
		for _, realm in ipairs({ "CAMWOW EU4 Realm 5", "CAMWOWEU4Realm7PvE" }) do
			eq(r.W.SaidName(n .. "-" .. realm), n, n .. " with the realm " .. realm)
			eq(r.W.CleanName(n .. "-" .. realm), n, n .. " from the game, with the realm " .. realm)
		end
	end
	eq(r.W.SaidName("Anita-Lift"), "Anita Lift", "the spelling of a whisper line")
	T.clean(w)
end)

test("2.9.6 said names: words that can be no character's name are no name", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	for _, n in ipairs({ "", " ", NOTE, "www.example.com", "example.com", "Pay me 50g", "Three Word Name", "Ana2 Smith", "Ana Smith!", "Ana, Smith",
		"Ana/Smith", "Ana:Smith", "(Ana) Smith", "-Ana Smith", "'Ana", "- -", "50", "Ana\226\128\174 Smith", "Ana\194\160Smith", "Ana\239\188\142com",
		"Ana\227\128\130com", "\204\129\204\129 Smith", "A\204\129\204\129\204\129\204\129 Smith", "Ana \208", "\128\128 Smith", "Ana \237\160\128",
		"Ana \195\151", "Ana \240\159\152\128", ("A"):rep(17), "Ana " .. ("W"):rep(30), "Ana _", "Ana\1Smith" }) do
		eq(r.W.SaidName(n), nil, string.format("%q", n))
	end
	eq(r.W.SaidName(nil), nil, "nothing")
	eq(r.W.SaidName(12), nil, "a number")
	T.clean(w)
end)

-- a rider whose ride a driver accepted, the ride's page open
local function rideUp()
	local w = T.newWorld({ seed = 5 })
	local d = T.driver(w, ANITA, { spot = "Ratchet" })
	local r = T.rider(w, TESTCHAR)
	T.settle(w)
	T.goOnline(d)
	w:advance(20)
	r.W.UI.Show("home")
	w:advance(5)
	T.requestVia(r, r.W.Key(ANITA))
	w:advance(10)
	ok(r.W.ride and r.W.ride.acceptedAt, "the ride is accepted")
	return w, d, r, r.W.ride.id
end

test("2.9.6 said names: the pay page names a character or keeps to the driver", function()
	local w, _, r, id = rideUp()
	w:inject(ANITA, "S~1~" .. id .. "~summoning~" .. NOTE, "WHISPER", r)
	w:advance(1)
	eq(r.W.ride.payee, nil, "no payee from words that are no name")
	r.W.ride.state = "arrived"
	r.W.Fire("RIDE", r.W.ride)
	w:advance(2)
	eq(drawn(r, "example"), nil, "drawn on the pay page")
	T.clean(w)
	-- an honest one, in Cyrillic
	w, _, r, id = rideUp()
	w:inject(ANITA, "S~1~" .. id .. "~summoning~Александрина Преображенск", "WHISPER", r)
	w:advance(1)
	eq(r.W.ride.payee, "Александрина Преображенск", "the summoner who is paid")
	eq(r.W.ride.payto, r.W.Short("Александрина Преображенск"), "and the short name")
	T.clean(w)
end)

test("2.9.6 said names: the summon's line names the caster or the driver", function()
	local w, _, r, id = rideUp()
	w:inject(ANITA, "G~1~" .. id .. "~t~0~2~" .. ("www.example.com"):sub(1, 24) .. "~0", "WHISPER", r)
	w:advance(1)
	local rit = r.W.ride.ritual
	ok(rit and rit.phase == "t", "the step itself counts")
	eq(rit.caster, nil, "no caster from words that are no name")
	eq(drawn(r, "example"), nil, "drawn on the ride page")
	w:advance(2)
	w:inject(ANITA, "G~1~" .. id .. "~t~0~2~Дмитрий~0", "WHISPER", r)
	w:advance(1)
	eq(r.W.ride.ritual.caster, "Дмитрий", "an honest short name")
	T.clean(w)
end)

local function askAt(place, map) return "H~1~A~" .. place .. "~" .. map .. "~1~H~30" end

test("2.9.6 clickers: the board shows places, in the reader's language, and Unknown for the rest", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR)
	T.settle(w)
	local live = r.W.CHANNEL
	w:inject("Kim Known", askAt("Ratchet", 0), "CHANNEL", nil, nil, live)
	w:inject("Zoe Zone", askAt("Das Brachland", 1413), "CHANNEL", nil, nil, live)
	w:inject("Rus Zone", askAt("Степи", 1413), "CHANNEL", nil, nil, live)
	w:inject("Una Unknown", askAt(NOTE, 0), "CHANNEL", nil, nil, live)
	w:inject("Una Nomap", askAt(NOTE, 987654), "CHANNEL", nil, nil, live)
	w:inject("Una Withmap", askAt(NOTE, 1454), "CHANNEL", nil, nil, live)
	w:inject("Nil Place", askAt("", 1413), "CHANNEL", nil, nil, live)
	w:advance(2)
	local at = {}
	for _, row in ipairs(r.W.Clickers.List()) do at[row.key] = row.place end
	eq(at["kim known"], "Ratchet", "a place Wuber knows")
	eq(at["zoe zone"], "The Barrens", "a zone's name in another language: the map says which")
	eq(at["rus zone"], "The Barrens", "in Cyrillic too")
	eq(at["una unknown"], "Unknown", "no place and no map: no guess")
	eq(at["una nomap"], "Unknown", "a map the game does not have: no guess")
	eq(at["una withmap"], "Orgrimmar", "the map the message names, never its words")
	eq(at["nil place"], nil, "an ask that names no place is dropped, as before")
	r.W.UI.Show("home")
	ok(r.W.UI.SelectTab("Clickers"), "the Clickers tab opens")
	w:advance(2)
	ok(drawn(r, "ratchet"), "the board is drawn")
	ok(drawn(r, "unknown"), "with the row whose place is not known")
	eq(drawn(r, "example"), nil, "drawn on the board")
	T.clean(w)
end)

test("2.9.6 clickers: somebody who can click, in the Warlock's own zone, still stands first", function()
	local w = T.newWorld()
	local a = w:addClient("Ana Smith", { spot = "Undercity", class = "WARLOCK", saved = { Wuber = { chars = { ["ana smith"] = { captain = "", wizard = true,
		crew = { { name = "Bea Jones", role = "helper", app = false } } } } } } })
	a.crewRule = true
	T.settle(w)
	local live = a.W.CHANNEL
	a.W.Clickers.Ask(true)
	w:inject("Fay Far", "H~1~V~" .. NOTE .. "~0~H", "CHANNEL", nil, nil, live)
	w:inject("Nia Near", "H~1~V~Unterstadt~1458~H", "CHANNEL", nil, nil, live)
	w:inject("Tia Text", "H~1~V~Undercity~0~H", "CHANNEL", nil, nil, live)
	w:advance(1)
	local list = a.W.Clickers.AvailList()
	eq(#list, 3, "three can click")
	eq(list[1].key .. "," .. list[2].key, "nia near,tia text", "the same zone first, by map or by name")
	eq(list[1].place, "Undercity", "shown in the reader's language")
	eq(list[3].place, "Unknown", "no place: Unknown")
	eq(list[3].here, false, "not known is not here")
	T.clean(w)
end)

test("2.9.6 passed-on names: one player's lists leave room for the names of others", function()
	local w = T.newWorld({ seed = 5 })
	local r = T.rider(w, TESTCHAR)
	T.settle(w)
	r.W.UI.Show("home") -- (somebody is looking for a driver)
	w:advance(5)
	local fb = r.W.fallback
	local function waiting(from)
		local n = 0
		for _, u in pairs(fb.unconfirmed) do if u.from == from then n = n + 1 end end
		return n
	end
	local function letters(i) return string.char(97 + i % 26) .. string.char(97 + math.floor(i / 26) % 26) end
	for m = 1, 10 do
		local names = {}
		for i = 1, 8 do names[i] = "Nobody X" .. letters(m * 8 + i) end
		w:inject("Many Names", "K~1~" .. table.concat(names, "~"), "WHISPER", r)
	end
	w:inject("Good Friend", "K~1~Dora Driver~Dina Driver", "WHISPER", r)
	eq(waiting("many names"), 8, "one player's names in as many places as one K has names")
	eq(waiting("good friend"), 2, "the other player's names are all taken")
	w:advance(120)
	local asked = {}
	for _, e in ipairs(w:messages("Q", TESTCHAR, "WHISPER")) do asked[(e.target or ""):lower()] = true end
	ok(asked["dora driver"] and asked["dina driver"], "and both are asked within two minutes")
	-- once a player's names are done with, new ones from the same player are taken again
	w:advance(1200)
	eq(waiting("many names"), 0, "the names nobody plays are given up")
	w:inject("Many Names", "K~1~Later Driver", "WHISPER", r)
	eq(waiting("many names"), 1, "a later name is taken")
	T.clean(w)
end)
