-- Cases taken out of tests/locale/rounds_t_test.lua when version 3 was split up: they look at the screens of the part "setshell" and nothing else,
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

-- the Settings home's one-line summaries, every switch on, effects light, advanced on
local function summaries(loc)
	local w, c = client(loc)
	local W = c.W
	W.db.autoAccept, W.db.advertOnline, W.db.mapPins, W.db.minimapHidden = true, true, true, false
	W.db.sound, W.db.plates, W.db.fx = true, true, "light"
	local adv = W.Advanced
	W.Advanced = function() return true end
	local Find = W.Mod("UI.Settings.Find")
	local out = { riding = Find.summary("riding"), driving = Find.summary("driving"), map = Find.summary("map"), sound = Find.summary("sound") }
	W.Advanced = adv
	T.clean(w)
	return out
end

test("locale rounds t: French settings summaries make on/off agree with each switch's name", function()
	local fr = summaries("frFR")
	ok(fr.riding:find("Acceptation auto activée", 1, true), "auto-accept: " .. fr.riding)
	ok(fr.driving:find("annonce activée", 1, true), "advert: " .. fr.driving)
	ok(fr.map:find("Repères de carte activés", 1, true) and fr.map:find("minicarte activée", 1, true), "map: " .. fr.map)
	ok(fr.sound:find("effets sereins", 1, true) and fr.sound:find("badges activés", 1, true) and fr.sound:find("Son activé ", 1, true), "sound: " .. fr.sound)
	local de = summaries("deDE")
	ok(not de.map:find(": on", 1, true) and not de.map:find("on", 1, true), "German keeps its own plain words: " .. de.map)
	local en = summaries(nil)
	eq(en.map, "Map pins on · minimap on", "English map as before")
	eq(en.sound, "Sound on · effects calm · badges on", "English sound: the effects level has the name its button has")
	ok(en.riding:find("^Auto%-accept on$"), "English riding, without the worth of time (3.0.0): " .. en.riding)
	ok(en.driving:find(" · advert on$"), "English driving as before: " .. en.driving)
end)
