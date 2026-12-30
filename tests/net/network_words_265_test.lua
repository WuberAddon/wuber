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
	"Ask for a summon: Wuber can't send messages right now.",
	"Wuber channel (optional)",
	"not joined: %s",
}
local LANGS = { "enGB", "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }

for _, lang in ipairs(LANGS) do
	test("network words 265: " .. lang .. ": a client that cannot send reads so on Home, and every new line is in its language", function()
		local w = T.newWorld({ joinFails = true })
		local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", locale = lang ~= "enGB" and lang or nil, languageOn = lang ~= "enGB" })
		T.settle(w)
		local L = r.W.L
		if lang ~= "enGB" then
			for _, k in ipairs(KEYS) do ok(L[k] ~= k and L[k] ~= "", "translated: " .. k) end
		end
		r.W.net.cantSend = true
		r:slash("/wuber")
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

-- the diagnostics row: not joined says why, in the game's own words
test("network words 265: the Wuber channel row gives the game's own reason, and none when the game gave none", function()
	local w = T.newWorld({ joinFails = true })
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	local function row()
		for _, c in ipairs(r.W.SelfTest()) do
			if c.name == "Wuber channel (optional)" then return c end
		end
	end
	r.W.net.chanNotice = nil
	eq(row().ok, false, "not in the channel")
	eq(row().detail, nil, "no notice: no reason")
	r.env.CHAT_BANNED_NOTICE = "[%s] You are banned from that channel."
	r.W.net.chanNotice = { name = "BANNED", at = 1 }
	eq(row().detail, "not joined: You are banned from that channel.", "the game's sentence without the channel tag")
	r.env.CHAT_PLAYER_KICKED_NOTICE = "[%s] Player %s kicked by %s."
	r.W.net.chanNotice = { name = "PLAYER_KICKED", at = 2 }
	eq(row().detail, "not joined: PLAYER_KICKED", "a sentence that needs names: the notice's name")
	r.W.net.chanNotice = { name = "THROTTLED", at = 3 }
	r.env.CHAT_THROTTLED_NOTICE = nil
	eq(row().detail, "not joined: THROTTLED", "no sentence in the game: the notice's name")
	T.clean(w)
end)
