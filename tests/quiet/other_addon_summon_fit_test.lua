-- (2.9.5) the "another addon accepts summons for you" note fits its toast in every language: normal width, all of its words shown.
local T = ...
local test, ok = T.test, T.ok

test("other addon's summons: the note keeps the toast's normal width in all ten languages", function()
	for _, l in ipairs({ "enUS", "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }) do
		local w = T.newWorld()
		local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", locale = l })
		w:advance(15)
		local W = r.W
		local en = "%s accepts summons for you. To check the fare first, switch that off: %s"
		if l ~= "enUS" then ok(W.L[en] ~= en, l .. ": translated") end
		local t = W.UI.Toast(W.Lf(en, "Naowh Forever", "/naowh > Dungeons & Groups > Group Tools > Accept Summons"), "autosummon")
		ok(t, l .. ": shown")
		ok(t:GetWidth() <= 330, l .. ": width " .. t:GetWidth())
		ok(t.text:GetStringHeight() + 16 <= t:GetHeight(), l .. ": words " .. t.text:GetStringHeight() .. " in a card of " .. t:GetHeight())
		ok(t:GetHeight() <= 160, l .. ": height " .. t:GetHeight())
		T.clean(w)
	end
end)
