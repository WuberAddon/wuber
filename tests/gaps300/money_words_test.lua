-- The words a rider pays by, in every language: "50 in silver" may not become "50 in gold", "don't pay this trade" may not lose its
-- "don't", and the two amounts of a raincheck may not change places. The other language tests only ask whether a line exists and fits.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local WORDS = dofile(T.dir .. "/gaps300/money_words.lua")
local CHANGED = "a line about money changed: read it (the coin beside each number, the \"not\", the order of the amounts), then change it in tests/gaps300/money_words.lua: "

for _, loc in ipairs({ "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }) do
	test("gaps 300: what to type and whom to pay, in " .. loc, function()
		local w = T.newWorld()
		local c = T.rider(w, T.TESTCHAR, { locale = loc, languageOn = true })
		T.settle(w)
		local W, n = c.W, 0
		for key, by in pairs(WORDS) do
			ok(by[loc], "tests/gaps300/money_words.lua has no " .. loc .. " for " .. key)
			eq(W.L[key], by[loc], CHANGED .. key)
			n = n + 1
		end
		eq(n, 15, "the lines")
		-- and the line the trade window gets says those words, each amount with its own coin
		local function line(key, ...)
			local args, i = { ... }, 0
			return (WORDS[key][loc]:gsub("%%s", function() i = i + 1 return tostring(args[i]) end))
		end
		eq(W.FareSteps(5000), line("Type %s in silver, then click Trade.", 50), "50 silver")
		eq(W.FareSteps(20000), line("Type %s in gold, then click Trade.", 2), "2 gold")
		eq(W.FareSteps(25000), line("Type %s in gold, %s in silver, then click Trade.", 2, 50), "2 gold 50 silver")
		eq(W.FareSteps(25007), line("Type %s in gold, %s in silver, %s in copper, then click Trade.", 2, 50, 7), "2 gold 50 silver 7 copper")
		eq(W.Lf("Raincheck covers %s · type %s", "AAA", "BBB"), line("Raincheck covers %s · type %s", "AAA", "BBB"), "covered first, then what to type")
	end)
end

test("gaps 300: what to type, in English: each amount with its own coin", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR)
	T.settle(w)
	eq(c.W.FareSteps(5000), "Type 50 in silver, then click Trade.")
	eq(c.W.FareSteps(20000), "Type 2 in gold, then click Trade.")
	eq(c.W.FareSteps(25007), "Type 2 in gold, 50 in silver, 7 in copper, then click Trade.")
	for key in pairs(WORDS) do eq(c.W.L[key], key, "English is the key") end
end)
