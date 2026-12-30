-- (3.0.0) What a rider asks for, in 2.9.9 (its release, whole and unchanged) and today, side by side: every name of every place, what
-- players call it (the word lists of the group finder addons) and its names in the languages of the game, typed into "Where to?", looked up,
-- and said in a chat line to a driver. A text 2.9.9 read right is read right today; today every one is. Common chat lines: place_chat_test.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local G = dofile(T.dir .. "/lib/place_grid.lua")(T)
local S = dofile(T.dir .. "/lib/place_said.lua")(T, G)
local TAG, SAID, each, pair, lacks = S.TAG, S.SAID, S.each, S.pair, S.lacks

-- What each version makes of a text, by the four ways a rider's word is read
local WAYS = {
	box = function(W, text) -- "Where to?": the place, or the two its words name
		local p, choices = W.PlaceFromWords(text, true)
		return p and p.name or choices[1] and choices[1].name, not p and choices.whole and choices[2] and choices[2].name or nil
	end,
	["/wuber"] = function(W, text) local p, choices = W.PlaceFromWords(text) return p and p.name or choices[1] and choices[1].name end,
	find = function(W, text) local p = W.FindPlace(text) return p and p.name end,
	list = function(W, text) local p = W.SearchPlaces(text, 8, "")[1] return p and p.name end,
	chat = function(W, text) return W.Drive.DestIn("wtb summon to " .. text) end,
	["chat, no to"] = function(W, text) return W.Drive.DestIn("wtb " .. text .. " summon pls") end,
}

-- every text: fn(place, text, how, ways). how: "name", "said" or "to"; ways: the ones that are asked
local ALL, BESIDE, TO = { "box", "/wuber", "find", "list", "chat", "chat, no to" }, { "box", "list", "chat", "chat, no to" }, { "box", "list", "chat" }
local function texts(W, fn)
	for _, p in ipairs(W.PLACES) do
		fn(p.name, p.name, "name", { "box", "/wuber", "find", "list", "chat" })
		for _, n in ipairs(p.names) do
			if n ~= "dm" and n ~= "vc" and n ~= "if" then fn(p.name, n, "name", { "box", "/wuber", "find", "list", "chat" }) end
		end
	end
	for _, s in ipairs(SAID) do
		each(s[2], function(w) fn(s[1], w, "said", ALL) end)
		each(s[3], function(w) fn(s[1], w, "beside summon", BESIDE) end)
		each(s[4], function(w) fn(s[1], w, "to", TO) end)
	end
end

test("300 words: every name and nickname of every place, today and in " .. TAG .. ": never a worse answer, and always the right one", function()
	G.with(function()
		local now, was, worse, before = G.tally(), G.tally(), G.tally(), 0
		for _, side in ipairs({ "H", "A" }) do
			local W, O = pair(side)
			if not W then return lacks(O) end
			texts(W, function(place, text, how, ways)
				local p = W.ExactPlace(place)
				local mine = p.side == nil or p.side == side
				for _, way in ipairs(ways) do
					if mine or way == "find" then
						local a, b = WAYS[way](W, text)
						local c, d = WAYS[way](O, text)
						local own = way:find("^chat") and W.GoesTo(place, (W.DestHere())) and W.DestHere() -- (said to a driver in Stormwind, its Stockade is where he is)
						local good = a == place or b == place or own and a == own
						local wasGood = c == place or d == place or own and c == own
						now:cell(way .. ", " .. how, good, "%q (%s) gives %s, not %s; %s gave %s", text, side, tostring(a), place, TAG, tostring(c))
						was:cell(way .. ", " .. how, wasGood, "%q gave %s, not %s", text, tostring(c), place)
						worse:cell(way .. ", " .. how, good or not wasGood, "%q (%s) gives %s, %s gave %s", text, side, tostring(a), TAG, tostring(c))
					end
				end
			end)
		end
		if os.getenv("WUBER_WORDS") then print("now " .. now:sum()) print(TAG .. " " .. was:sum()) print("worse " .. worse:sum()) end
		ok(worse.wrong == 0, "worse than " .. TAG .. ": " .. worse:sum())
		ok(now.wrong == 0, now:sum())
	end)
end)

test("300 words: a name half typed gives the place first that it gave in " .. TAG, function()
	G.with(function()
		local worse, n, right = G.tally(), 0, 0
		for _, side in ipairs({ "H", "A" }) do
			local W, O = pair(side)
			if not W then return lacks(O) end
			for _, p in ipairs(O.PLACES) do
				for _, name in ipairs({ p.name, p.names[1] }) do
					for len = 2, #name do
						local text = name:sub(1, len)
						local a, b = WAYS.list(W, text), WAYS.list(O, text)
						n = n + 1
						if a == p.name then right = right + 1 end
						worse:cell("typed", a == b or b == nil or b ~= p.name, "%q (%s): %s, %s gave %s", text, side, tostring(a), TAG, tostring(b))
						if b and not a then worse:cell("nothing", false, "%q (%s): nothing, %s gave %s", text, side, TAG, b) end
					end
				end
			end
		end
		if os.getenv("WUBER_WORDS") then print("half typed: " .. n .. ", " .. right .. " the place already; " .. worse:sum()) end
		ok(worse.wrong == 0, worse:sum())
	end)
end)

test("300 words: every place by its name in every language, typed on that client and on an English one, today and in " .. TAG, function()
	G.with(function()
		local now, was, worse = G.tally(), G.tally(), G.tally()
		local EN = { H = { pair("H") }, A = { pair("A") } }
		if not EN.H[1] then return lacks(EN.H[2]) end
		for _, lang in ipairs(G.L.OTHER) do
			local OWN = { H = { pair("H", lang) }, A = { pair("A", lang) } }
			for _, p in ipairs(EN.H[1].PLACES) do
				local side = p.side == "A" and "A" or "H"
				local name = G.text(p.name)
				local own = G.L.place(lang, name)
				if own ~= name then
					for on, c in pairs({ [lang] = OWN[side], enUS = EN[side] }) do
						for _, way in ipairs({ "box", "find", "list" }) do
							if on == lang or not own:find("[\128-\255]") then
								local a, b = WAYS[way](c[1], own)
								local d, e = WAYS[way](c[2], own)
								local good, wasGood = a == p.name or b == p.name, d == p.name or e == p.name
								local kind = way .. ", " .. (on == lang and "own client" or "English client")
								now:cell(kind, good, "%q (%s on %s) gives %s, not %s; %s gave %s", own, lang, on, tostring(a), p.name, TAG, tostring(d))
								was:cell(kind, wasGood, "%q (%s on %s) gave %s, not %s", own, lang, on, tostring(d), p.name)
								worse:cell(kind, good or not wasGood, "%q (%s on %s) gives %s, %s gave %s", own, lang, on, tostring(a), TAG, tostring(d))
							end
						end
					end
				end
			end
		end
		if os.getenv("WUBER_WORDS") then print("languages now " .. now:sum()) print(TAG .. " " .. was:sum()) print("worse " .. worse:sum()) end
		ok(worse.wrong == 0, "worse than " .. TAG .. ": " .. worse:sum())
		ok(now.wrong == 0, now:sum())
	end)
end)
