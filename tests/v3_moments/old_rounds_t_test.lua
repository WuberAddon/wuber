-- Cases taken out of tests/locale/rounds_t_test.lua when version 3 was split up: they look at the screens of the part "moments" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- a client whose game and Wuber are in loc (nil: English)
local function client(loc, opts0)
	local w = T.newWorld()
	local opts = { spot = "Orgrimmar", class = "WARLOCK", money = 100000, shards = 20, allowMissing = not T.HAVE_UI }
	for k, v in pairs(opts0 or {}) do opts[k] = v end
	if loc then
		w:setLocale(loc)
		opts.locale = loc
		opts.saved = { Wuber = { languageTest = true } }
		local prep = opts.prepare
		opts.prepare = function(env) env.GetLocale = function() return loc end if prep then prep(env) end end
	end
	local c = w:addClient(opts.name or "Lockale", opts)
	T.settle(w)
	eq(c.W.Locale.Code(), loc or "enUS", "the language Wuber shows")
	return w, c
end

-- 3 December 2026, noon, on the PC's clock
local DEC3 = os.time({ year = 2026, month = 12, day = 3, hour = 12 })

test("locale rounds t: a short date takes the shown language's month (Dez., déc., dic, dez, дек); English keeps 3 Dec", function()
	local want = { deDE = "3. Dez.", frFR = "3 déc.", esES = "3 dic", esMX = "3 dic", ptBR = "3 dez", ruRU = "3 дек" }
	for _, loc in ipairs({ "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU" }) do
		local w, c = client(loc)
		eq(c.W.UI.RaincheckDate(DEC3), want[loc], loc .. ": the raincheck's day")
		T.clean(w)
	end
	local w, c = client(nil)
	eq(c.W.UI.RaincheckDate(DEC3), "3 Dec", "English: as before")
	eq(c.W.Locale.ShortDate(DEC3), nil, "English: no translated date")
	T.clean(w)
end)
