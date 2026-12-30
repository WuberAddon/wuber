-- Cases taken out of tests/locale/rounds_t_test.lua when version 3 was split up: they look at the screens of the part "sheets" and nothing else,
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

test("locale rounds t: the rider menu's Block... row is translated", function()
	local want = { deDE = "Sperren...", frFR = "Bloquer...", esES = "Bloquear...", ptBR = "Bloquear...", ruRU = "Заблокировать..." }
	for _, loc in ipairs({ "deDE", "frFR", "esES", "ptBR", "ruRU" }) do
		local w, c = client(loc)
		c.W.Driver.screens.menu(c.env.UIParent).enter({ name = "Dan Rider", state = "lead" })
		ok(#c:findText(want[loc], true, true) > 0, loc .. ": the menu has " .. want[loc])
		eq(#c:findText("Block...", true, true), 0, loc .. ": no English Block...")
		T.clean(w)
	end
	local w, c = client(nil)
	c.W.Driver.screens.menu(c.env.UIParent).enter({ name = "Dan Rider", state = "lead" })
	ok(#c:findText("Block...", true, true) > 0, "English: Block... as before")
	T.clean(w)
end)
