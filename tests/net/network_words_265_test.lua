-- 2.6.5: the lines that show only when this account cannot send Wuber's hidden messages say that, and no longer blame the
-- chat channel. The approved English, on screen, and a translation in each of the nine other languages.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local EMPTY = "Wuber can't send messages right now. It keeps trying; drivers' adverts in chat still show."
local CHIP = "Can't send"
local KEYS = {
	EMPTY, CHIP,
	"Wuber can't send messages yet. It keeps trying by itself.",
	"Wuber can't send messages right now, so riders may not see you. Your adverts in chat still work.",
	"Wuber can't send messages right now.",
	"Can't send right now",
	"Bounty offers: Wuber can't send messages right now.",
	"Wuber channel (optional)",
}
local LANGS = { "enGB", "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }

for _, lang in ipairs(LANGS) do
	test("network words 265: " .. lang .. ": a client that cannot send reads so on Home, and every new line is in its language", function()
		local w = T.newWorld()
		local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", locale = lang ~= "enGB" and lang or nil, languageOn = lang ~= "enGB" })
		T.settle(w)
		local L = r.W.L
		if lang ~= "enGB" then
			for _, k in ipairs(KEYS) do ok(L[k] ~= k and L[k] ~= "", "translated: " .. k) end
		end
		r.W.net.cantSend = true
		r.W.UI.Toggle(true)
		w:advance(3)
		if r.W.UI.EndCoach then r.W.UI.EndCoach() w:advance(0.5) end
		r.W.UI.Show("home")
		w:advance(30)
		r.W.UI.Refresh(true)
		w:advance(1)
		local seen = table.concat(r:visibleTexts(), " | ")
		ok(seen:find(L[EMPTY], 1, true), "the empty list says it cannot send (" .. seen .. ")")
		ok(seen:find(L[CHIP], 1, true), "the map chip says it cannot send (" .. seen .. ")")
		eq(r.W.UI.SignalBars(), 0, "no bars")
		T.clean(w)
	end)
end
