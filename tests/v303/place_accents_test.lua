-- (3.0.3) A place typed without its accents, or in capital letters, is found: every place by every name it has in every language of the
-- game, on that client and on an English one. And a text that already found a place finds the same one. Core/Places.lua (bare, bareWhole).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local G = dofile(T.dir .. "/lib/place_grid.lua")(T)
local S = dofile(T.dir .. "/lib/place_said.lua")(T, G)

-- The test's own table, not Wuber's: { small, capital, plain }
local LETTERS = {}
for small, capital, plain in ([[à À a|á Á a|â Â a|ã Ã a|ä Ä a|å Å a|æ Æ ae|ç Ç c|è È e|é É e|ê Ê e|ë Ë e|ì Ì i|í Í i|î Î i|ï Ï i|ñ Ñ n|ò Ò o|ó Ó o|ô Ô o|õ Õ o|ö Ö o|
ù Ù u|ú Ú u|û Û u|ü Ü u|ß ß ss|œ Œ oe|ё Ё е]]):gmatch("([^%s|]+) (%S+) ([^%s|]+)") do LETTERS[#LETTERS + 1] = { small, capital, plain } end
local RU_SMALL, RU_CAPITAL = "абвгдежзийклмнопрстуфхцчшщъыьэюя", "АБВГДЕЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯ"
for i = 1, #RU_SMALL, 2 do LETTERS[#LETTERS + 1] = { RU_SMALL:sub(i, i + 1), RU_CAPITAL:sub(i, i + 1) } end
local function plain(s)
	for _, l in ipairs(LETTERS) do if l[3] then s = s:gsub(l[1], l[3]):gsub(l[2], (l[3]:upper())) end end
	return s
end
local function capitals(s)
	s = s:upper()
	for _, l in ipairs(LETTERS) do s = s:gsub(l[1], l[2]) end
	return s
end
local function small(s)
	s = s:lower()
	for _, l in ipairs(LETTERS) do s = s:gsub(l[2], l[1]) end
	return s
end

-- The ways a player's text becomes a place: each gives a name, or where more fit all of them ("dm")
local function words(W, text, whole)
	local p, choices = W.PlaceFromWords(text, whole)
	if p then return p.name end
	local all = {}
	for i, q in ipairs(choices) do all[i] = q.name end
	return all[1] and table.concat(all, " / ") or nil
end
local WAYS = {
	box = function(W, text) return words(W, text, true) end,
	["/wuber"] = function(W, text) return words(W, text) end,
	find = function(W, text) local p = W.FindPlace(text) return p and p.name end,
	list = function(W, text) local p = W.SearchPlaces(text, 8, "")[1] return p and p.name end,
}
-- every name the locale data has for the places of this side: fn(place, name)
local function names(lang, W, side, fn)
	local d = G.L.data(lang)
	for _, p in ipairs(W.PLACES) do
		if p.side == nil or p.side == side then
			local seen = {}
			local function give(e)
				local s = e and G.L.text(e)
				if type(s) == "string" and s ~= "" and not seen[s] then
					seen[s] = true
					fn(p, s)
				end
			end
			for _, english in ipairs({ p.name, G.text(p.name) }) do
				give(d.places[english])
				give(d.subzones[english])
				give(d.maps[G.L.mapIdOf(english) or 0])
			end
		end
	end
end

test("303 accents: bahia del botin is Booty Bay on a Spanish client, half typed and in capitals too, and on an English one", function()
	local g = G.world({ "esES", "enUS" }, { side = "H" })
	local W, E = g.H.esES.W, g.H.enUS.W
	for _, text in ipairs({ "Bahía del Botín", "bahia del botin", "BAHIA DEL BOTIN", "BAHÍA DEL BOTÍN", "bahia del bot", "bahía del botin", "booty bay", "BOOTY BAY", "Bóoty Bay" }) do
		for way, ask in pairs(WAYS) do
			if way ~= "find" or text ~= "bahia del bot" then eq(ask(W, text), "Booty Bay", way .. ": " .. text) end
			if text ~= "bahia del bot" then eq(ask(E, text), "Booty Bay", "English client, " .. way .. ": " .. text) end
		end
	end
	eq(WAYS["/wuber"](W, "summon me to bahia del botin"), "Booty Bay", "with words before it")
	eq(W.PlaceLabel("Booty Bay"), "Bahía del Botín", "shown by the game's own name (localisation/place_spanish_test)")
	T.clean(g.w)
end)

test("303 accents: every place by every name in every language, without accents, small and in capitals", function()
	G.with(function()
		local n, accented = G.tally(), 0
		local g = G.world(G.LANGS)
		for _, lang in ipairs(G.L.OTHER) do
			for _, side in ipairs({ "H", "A" }) do
				local W, E = g[side][lang].W, g[side].enUS.W
				names(lang, W, side, function(p, name)
					local bare = plain(name)
					if bare ~= name then accented = accented + 1 end
					-- half typed: with the accents it is in the list, so without them too
					local function listed(text) for _, q in ipairs(W.SearchPlaces(text, 99)) do if q.name == p.name then return true end end return false end
					local letters = {}
					for c in name:gmatch("[%z\1-\127\194-\244][\128-\191]*") do letters[#letters + 1] = c end
					for len = 2, #letters - 1 do
						local half = table.concat(letters, "", 1, len)
						n:cell("half typed " .. lang, listed(small(plain(half))) or not listed(half), "%s (%s) is not listed", small(plain(half)), p.name)
					end
					local typed = { small = small(bare), capitals = capitals(name), ["plain capitals"] = capitals(bare) }
					for way, ask in pairs(WAYS) do
						local want = ask(W, name)
						n:cell("as written " .. lang, want and (want:find(p.name, 1, true) or W.ExactPlace(name) ~= p), "%s: %s (%s) gives %s", way, name, p.name, tostring(want))
						-- (a client in English knows the names written in our letters: the other scripts have no letter that reaches it)
						local latin = lang ~= "ruRU" and lang ~= "koKR" and lang ~= "zhCN" and lang ~= "zhTW"
						local there = latin and ask(E, name)
						for how, text in pairs(typed) do
							local got = ask(W, text)
							n:cell(how .. " " .. lang, got == want, "%s: %s (%s) gives %s, not %s", way, text, p.name, tostring(got), tostring(want))
							got = latin and ask(E, text)
							n:cell("English client, " .. how .. " " .. lang, got == there, "%s: %s (%s) gives %s, not %s", way, text, p.name, tostring(got), tostring(there))
						end
						local got = ask(W, p.name:upper())
						n:cell("English name " .. lang, got and got:find(p.name, 1, true), "%s: %s gives %s", way, p.name, tostring(got))
					end
				end)
			end
		end
		if os.getenv("WUBER_WORDS") then print("accents: " .. n:sum() .. "; names with accents " .. accented) end
		ok(accented > 150, "names with accents: " .. accented)
		ok(n.wrong == 0, n:sum())
		T.clean(g.w)
	end)
end)

-- 3.0.1's code runs beside today's. A text that was a place's whole name then is the same place now, always. Where 3.0.1 only guessed (by
-- first letters, one word of several or a typo: "sumpfe des elends" was Desolace), the one other answer allowed is the place whose name it is.
test("303 accents: a text that found a place in 3.0.1 finds the same one, in every language", function()
	G.with(function()
		S.TAG = "v3.0.1"
		local n = G.tally()
		local function same(W, O, lang, text, place)
			local p, was = W.ExactPlace(text), O.ExactPlace(text)
			for way, ask in pairs(WAYS) do
				local old, new = ask(O, text), ask(W, text)
				local mended = not was and place and new and new:find(place, 1, true)
				if old then n:cell(way .. " " .. lang, new == old or mended, "%q gives %s, %s gave %s", text, tostring(new), S.TAG, old) end
			end
			n:cell("a driver's text " .. lang, (p and p.name) == (was and was.name), "%q is %s, was %s", text, p and p.name or "nothing", was and was.name or "nothing")
		end
		for _, lang in ipairs(G.LANGS) do
			local W, O = S.pair("H", lang)
			if not W then return S.lacks(O) end
			local function each(text, place)
				same(W, O, lang, text)
				same(W, O, lang, plain(text), place)
				same(W, O, lang, "summon me to " .. plain(text), place)
				local letters = {}
				for c in plain(text):gmatch("[%z\1-\127\194-\244][\128-\191]*") do letters[#letters + 1] = c end
				for _, len in ipairs({ 3, 5, 8 }) do if len < #letters then same(W, O, lang, table.concat(letters, "", 1, len), place) end end
			end
			if lang ~= "enUS" then names(lang, W, "H", function(p, name) each(name, p.name) end) end
			for _, p in ipairs(W.PLACES) do
				same(W, O, lang, p.name)
				for _, a in ipairs(p.names) do same(W, O, lang, a) end
			end
			for _, s in ipairs(S.SAID) do for i = 2, 4 do S.each(s[i], function(w) same(W, O, lang, w) end) end end
		end
		if os.getenv("WUBER_WORDS") then print("as in " .. S.TAG .. ": " .. n:sum()) end
		ok(n.cells > 10000, "texts: " .. n.cells)
		ok(n.wrong == 0, n:sum())
	end)
end)
