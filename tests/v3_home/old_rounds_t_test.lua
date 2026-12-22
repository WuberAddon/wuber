-- Cases taken out of tests/locale/rounds_t_test.lua when version 3 was split up: they look at the screens of the part "home" and nothing else,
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

-- Home's "Usually here ..." hours after five evening rides at the given hour, on five days
local function usualHours(loc, hour)
	local w, c = client(loc, { class = "MAGE" })
	local W = c.W
	local base = c.env.time()
	W.db.rides, W.db.seenDrivers = {}, nil
	for back = 1, 5 do
		local t = os.date("*t", base)
		W.db.rides[back] = { at = os.time({ year = t.year, month = t.month, day = t.day - back, hour = hour, min = 30 }), dest = "Undercity" }
	end
	local text = W.Mod("UI.Rider.Home").usualHours()
	T.clean(w)
	return text
end

test("locale rounds t: Home's usual hours use the 24-hour form of the shown language; English keeps 7-8pm", function()
	eq(usualHours("deDE", 19), "19-20 Uhr", "German")
	eq(usualHours("frFR", 19), "19h-20h", "French")
	eq(usualHours("ptBR", 19), "19h-20h", "Portuguese")
	eq(usualHours("esES", 19), "19-20 h", "Spanish")
	eq(usualHours("ruRU", 19), "19:00-20:00", "Russian")
	eq(usualHours("deDE", 23), "23-0 Uhr", "German, past midnight")
	eq(usualHours(nil, 19), "7-8pm", "English as before")
end)
