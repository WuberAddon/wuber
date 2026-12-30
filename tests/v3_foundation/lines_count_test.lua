-- tests/v3_foundation/lines_count_test.lua: how many lines a paragraph is given (Theme/Forms.lua, T.ParaLines). It measures each word once and adds
-- up; this holds it to the plain way, which measured every beginning of every line, for words of nine languages, room by room.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

-- the plain way
local function plain(Th, text, px, weight, room, slack)
	local total = 0
	for line in (text .. "\n"):gmatch("([^\n]*)\n") do
		local n, cur = 1, ""
		for word in line:gmatch("%S+") do
			local pieces = {}
			if word:find("[\227-\233\239]") then
				local at = 1
				while at <= #word do
					local s, e = word:find("^[\227-\233\239][\128-\191]*", at)
					if not s then s, e = word:find("^[^\227-\233\239]+", at) end
					pieces[#pieces + 1] = word:sub(s, e)
					at = e + 1
				end
			else pieces[1] = word end
			for p, piece in ipairs(pieces) do
				local try = cur == "" and piece or cur .. (p > 1 and "" or " ") .. piece
				if cur ~= "" and Th.MeasureText(try, px, weight) * (slack or 1.07) > room then n, cur = n + 1, piece else cur = try end
			end
		end
		total = total + n
	end
	return math.max(1, total)
end

local WORDS = {
	"A", "bounty", "is", "a", "wish,", "not", "payment:", "riders", "still", "pay", "your", "fare.", "Wuber", "never", "moves", "gold.",
	"Rechtsschutzversicherungen", "Beschwörung", "für", "Straße", "Fähre", "invocación", "señal", "où", "déjà", "Призыв", "водитель", "소환", "운전사",
	"召唤术士", "正在前往加基森的司机", "Wuber司机", "术士，请稍等。", "|cffF9C53EGold", "now|r", "|TInterface\\Icons\\Spell", "x:12|t", "-", "12", "3/5",
}

test("v3 lines: words measured once and added up give the lines that measuring every beginning gave", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local Th = c.W.Theme
	local seed, checked, wrapped = 7, 0, 0
	local function draw(n) seed = (seed * 16807) % 2147483647 return seed % n + 1 end
	for _ = 1, 400 do
		local words = {}
		for i = 1, draw(24) do words[i] = WORDS[draw(#WORDS)] .. (draw(9) == 1 and "\n" or draw(12) == 1 and " " or "") end
		local text, px = table.concat(words, " "), ({ "body", "caption", "sub", "heading", 13 })[draw(5)]
		local weight, room, slack = ({ "regular", "bold", "medium" })[draw(3)], 60 + draw(400), ({ false, 1.12, 1 })[draw(3)] or nil
		local n = plain(Th, text, px, weight, room, slack)
		checked, wrapped = checked + 1, wrapped + (n > 1 and 1 or 0)
		eq(Th.ParaLines(text, px, weight, room, slack), n, ("%s %s in %d: %s"):format(tostring(px), weight, room, text))
	end
	ok(checked == 400 and wrapped > 200, "control: many texts, most of them wrapped (" .. wrapped .. ")")
	eq(Th.ParaLines("", "body", "regular", 100), 1, "no words: one line") eq(Th.ParaLines(nil, "body", "regular", 100), 1, "nor without a text")
	T.clean(w)
end)
