-- tests/v3_foundation/word_sums_test.lua: how many lines words take (Theme/Tokens.lua lineCount, wraps). A line's width is the sum of
-- its words, so no beginning of a line is measured and kept. The answer must be the one measuring every beginning gives, and the kept
-- widths must not fill up with half lines (tests/soak/long_session_test.lua (b)).
local T = ...
local test, ok, eq = T.test, T.ok, T.eq

-- a local function of Theme/Tokens.lua, through the functions that use it
local function inner(fn, path)
	for name in path:gmatch("[%w_]+") do
		local got
		for i = 1, 60 do
			local k, v = debug.getupvalue(fn, i)
			if not k then break end
			if k == name then got = v break end
		end
		if got == nil then error("no " .. name .. " in " .. path, 0) end
		fn = got
	end
	return fn
end

-- as it was: every beginning of a line measured
local function countSlow(measure, text, px, weight, room)
	local n, cur = 1, ""
	for word in text:gmatch("%S+") do
		local try = cur == "" and word or (cur .. " " .. word)
		if cur ~= "" and measure(try, px, weight) / 1.03 > room then n, cur = n + 1, word else cur = try end
	end
	return n
end
local function wrapsSlow(TH, text, px, weight, room, lines)
	local n, cur = 1, ""
	for word in text:gmatch("%S+") do
		if TH.MeasureText(word, px, weight) > room then return false end
		local try = cur == "" and word or (cur .. " " .. word)
		if TH.MeasureText(try, px, weight) <= room then cur = try
		else
			n, cur = n + 1, word
			if n > lines then return false end
		end
	end
	return true
end

local TEXTS = {
	"", "Open", "Auto-accept on \194\183 your time 10g an hour", "  two  spaces and a\ttab\nand a line  ",
	"Tippe auf einen Fahrer, um eine Beschw\195\182rung nach Orgrimmar zu bestellen.", "\230\137\147\229\188\128 Wuber \232\174\190\231\189\174",
	"|cffffd100Open now|r \194\183 2 riders", "Pay |TInterface\\MoneyFrame\\UI-GoldIcon:0|t 5 to Anita", "Donaudampfschifffahrtsgesellschaft",
}

test("word sums: the lines a text takes are what measuring every beginning of a line gives", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local TH = r.W.Theme
	local measure = inner(TH.MeasureText, "measureAt")
	local lineCount, wraps = inner(TH.Fit, "lineCount"), inner(TH.Fit, "wraps")
	local two, no = 0, 0
	for _, text in ipairs(TEXTS) do
		for _, weight in ipairs({ "regular", "medium", "bold" }) do
			for _, px in ipairs({ 10, 11.5, 13, 17 }) do
				for room = 20, 320, 7.5 do
					local at = ("%q %s %s in %s"):format(text, weight, px, room)
					local n = countSlow(measure, text, px, weight, room)
					eq(lineCount(text, px, weight, room), n, at)
					if n > 1 then two = two + 1 end
					for lines = 1, 3 do
						local fits = wrapsSlow(TH, text, px, weight, room, lines)
						eq(wraps(text, px, weight, room, lines), fits, at .. ", " .. lines .. " lines")
						if not fits then no = no + 1 end
					end
				end
			end
		end
	end
	ok(two > 500 and no > 500, "control: many of them take more lines or do not fit")
	T.clean(w)
end)

test("word sums: a label that wraps leaves only its own words in the kept widths, not every beginning of its lines", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local TH = r.W.Theme
	local wraps, measure = inner(TH.Fit, "wraps"), inner(TH.MeasureText, "measureAt")
	local function kept()
		local n = 0
		for _, t in pairs(inner(measure, "sums")) do for _ in pairs(t) do n = n + 1 end end
		return n
	end
	local before = kept()
	for i = 1, 50 do wraps("rider number " .. i .. " waits at the big stone and reads this line", 13, "medium", 120, 4) end
	eq(kept(), before, "nothing was kept for fifty texts that wrap")
	T.clean(w)
end)

test("word sums: at most 600 widths are kept, and what is on the screen stays among them", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local TH = r.W.Theme
	local measure = inner(TH.MeasureText, "measureAt")
	local function count(name)
		local n = 0
		for _, t in pairs(inner(measure, name)) do for _ in pairs(t) do n = n + 1 end end
		return n
	end
	local most, least, lost = 0, 1e9, 0
	local want = TH.MeasureText("Open for riders", 13, "bold")
	for i = 1, 3000 do -- (a clock's texts, and one label drawn again every few of them)
		TH.MeasureText("seen " .. i .. " s ago", 13, "regular")
		if i % 7 == 0 then
			eq(TH.MeasureText("Open for riders", 13, "bold"), want, "the same width every time")
			local known = false
			for _, t in pairs(inner(measure, "sums")) do known = known or t["Open for riders"] ~= nil end
			if not known then lost = lost + 1 end
		end
		local n = count("sums") + count("before")
		if i > 700 then most, least = math.max(most, n), math.min(least, n) end
	end
	ok(most <= 600, "never more than 600 are kept: " .. most)
	ok(least >= 300, "never thrown away whole: " .. least)
	eq(lost, 0, "the label that is drawn again was known every time")
	T.clean(w)
end)
