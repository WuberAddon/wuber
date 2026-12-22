-- Cases taken out of tests/locale/rounds_t_test.lua when version 3 was split up: they look at the screens of the part "recap" and nothing else,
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

-- the Wrapped story's last slide (the summary): its kicker, for November
local function wrappedKicker(loc)
	local w, c = client(loc, { class = "MAGE" })
	local W = c.W
	local slides = W.Mod("UI.Rider.Wrapped").Slides({ name = W.L["November"], rides = 3, places = 2, saved = 0 })
	local kicker
	for _, s in ipairs(slides) do if s.summary then kicker = s.kicker end end
	T.clean(w)
	return kicker
end

test("locale rounds t: the Wrapped summary heading starts with a capital (Novembre en bref)", function()
	eq(wrappedKicker("frFR"), "Novembre en bref", "French")
	eq(wrappedKicker("esES"), "Noviembre en resumen", "Spanish")
	eq(wrappedKicker("deDE"), "November kurz gefasst", "German as before")
	eq(wrappedKicker(nil), "November in short", "English as before")
end)
