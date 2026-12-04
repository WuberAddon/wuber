-- Group M of the language fixes from the six in-game language rounds (deDE ruRU frFR ptBR esES esMX): the Messages
-- page (its list and its editor's Reset to default) and the setup wizard (its Skip pill and its close X), plus the
-- coach card's buttons. Each check runs on a client in the language that showed the fault, and on English, whose
-- layout must stay exactly as it was. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function plain(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

-- a client whose game and Wuber are in loc (the real language pack, the saved test switch on), or English (nil)
local function client(w, name, class, loc)
	local opts = { spot = "Orgrimmar", class = class, money = 100000, shards = 20, allowMissing = not T.HAVE_UI }
	if loc then
		w:setLocale(loc)
		opts.locale = loc
		opts.saved = { Wuber = { languageTest = true } }
		opts.prepare = function(env) env.GetLocale = function() return loc end end
	end
	local c = w:addClient(name, opts)
	T.settle(w)
	eq(c.W.Locale.Code(), loc or "enUS", "the language Wuber shows")
	return c
end

local LOCALES = { "deDE", "ruRU", "frFR", "esES", "esMX", "ptBR" }

-- a driver on the Messages page, folded (wide false) or unfolded
local function messagesPage(loc, wide)
	local w = T.newWorld()
	local d = client(w, "Lockale", "WARLOCK", loc)
	local W = d.W
	W.db.coach = true
	W.Char().wizard = true
	W.UI.Toggle(true)
	w:advance(3)
	W.UI.SelectTab("Drive")
	w:advance(1)
	W.Drive.SetMode("sell")
	w:advance(1)
	d.wide = wide
	W.db.fold = (not wide) and { v = 1, pages = {}, narrow = true } or nil
	W.UI.Fold.Apply()
	w:advance(1)
	W.Driver.ShowScreen("messages")
	w:advance(1)
	local s = (W.Driver.ui.subs and W.Driver.ui.subs.messages) or W.UI.drive.screens.messages
	ok(s and s.rows, "the Messages screen")
	return w, d, s
end

---------------------------------------------------------------------------
-- 1. the Messages list: every row shows its whole title (ruRU showed only "·" on the rows with a when-text)
---------------------------------------------------------------------------

local function rowsProbe(loc, wide)
	local w, d, s = messagesPage(loc, wide)
	local out = {}
	for _, r in ipairs(s.rows) do
		local t = r.title
		out[#out + 1] = { kind = r.kind, text = plain(t:GetText()), width = t:GetWidth(), cut = H.truncation(t),
			need = d.W.Theme.TextWidth(t), row = r }
	end
	T.clean(w)
	return out
end

test("locale rounds m: every Messages row shows its whole title, folded and unfolded, in six languages and English", function()
	local bad = {}
	for _, loc in ipairs({ false, "ruRU", "deDE", "frFR", "esES", "esMX", "ptBR" }) do
		for _, wide in ipairs({ false, true }) do
			for _, r in ipairs(rowsProbe(loc or nil, wide)) do
				local tag = ("%s %s %s"):format(loc or "enUS", wide and "unfolded" or "folded", r.kind)
				-- the fake measures a label in the client's own font by its bytes (H measureFS): a Cyrillic letter is two
				-- bytes, so it reads a Russian word about twice as wide as the game draws it; half its answer is the game's
				if r.cut and loc == "ruRU" and r.cut.need / 2 <= r.cut.room * math.max(1, tonumber(r.cut.max) or 1) then r.cut = nil end
				if r.text == "" then bad[#bad + 1] = tag .. ": no title"
				elseif r.cut then bad[#bad + 1] = ("%s: '%s' is cut (needs %s, room %s, stale %s, %s of %s lines)"):format(tag, r.text, tostring(r.cut.need), tostring(r.cut.room), tostring(r.cut.stale), tostring(r.cut.lines), tostring(r.cut.max))
				elseif r.width < 20 then bad[#bad + 1] = tag .. ": the title is " .. r.width .. " wide" end
			end
		end
	end
	eq(#bad, 0, "titles:\n  " .. table.concat(bad, "\n  "))
end)
