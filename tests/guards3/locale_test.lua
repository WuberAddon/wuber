-- Guard tests for Core.Locale (2.5.0): fallbacks, the language gate and fonts; lines no older locale test protected
-- (issue 238, the mutation audit). Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function client(locale)
	local w = T.newWorld()
	local c = w:addClient("Lockale", { spot = "Orgrimmar", class = "MAGE", locale = locale, languageOn = true })
	return c.W, w
end

-- guards Wuber/Core/Locale.lua:64, :72, :86, :96, :197, :198
test("guards3 238 locale 1: a text that cannot be filled falls back to the English or the key, and at most 20 are noted", function()
	local W, w = client(nil)
	eq(W.Format("%2$s and %1$s", "a"), "%2$s and %1$s", "a numbered place with no argument: the text as it is")
	eq(W.Lf("%d riders", "x"), "%d riders", "the English cannot be filled either: the key")
	eq(W.Locale.fallbacks[1], "%d riders", "noted")
	W.Locale.fallbacks = {}
	eq(W.Plural(2, "%d shard", "%d %d shards"), "%d %d shards", "a plural that cannot be filled: the key")
	eq(W.Locale.fallbacks[1], "%d %d shards", "noted by its plural key")
	for i = 1, 25 do W.Lf("%d riders", "x") end
	eq(#W.Locale.fallbacks, 20, "at most 20 noted")
	W.Locale.fallbacks = {}
	W.Locale.Use("deDE", function(L) L["%d shard"] = "%d %d Splitter" end)
	eq(W.Plural(1, "%d shard", "%d shards"), "1 shard", "a broken singular falls back to the English singular")
	W.Locale.fallbacks = {} -- (on purpose: this test broke the line)
	W.Locale.Use("enUS")
	T.clean(w)
end)

-- guards Wuber/Core/Locale.lua:168, :178, :191
test("guards3 238 locale 2: plural forms and decimals: French 1 is singular, Russian few reads the many line, English keeps the point", function()
	local W, w = client(nil)
	eq(W.Locale.Decimal("1.7"), "1.7", "English keeps the point")
	W.Locale.Use("frFR", function(L) L["%d shard"] = "%d éclat"; L["%d shards"] = "%d éclats" end)
	eq(W.Plural(1, "%d shard", "%d shards"), "1 éclat", "French 1 is singular")
	eq(W.Locale.Decimal("1.7"), "1,7", "French writes a comma")
	W.Locale.Use("ruRU", function(L) L["%d shards"] = "%d осколков" end)
	eq(W.Plural(3, "%d shard", "%d shards"), "3 осколков", "Russian few with no few line reads the many line")
	W.Locale.Use("enUS")
	T.clean(w)
end)

-- guards Wuber/Core/Locale.lua:114, :136, :147, :311, :333, :348
test("guards3 238 locale 3: the language gate: enGB is English, an English client offers nothing, the saved English choice", function()
	local W, w = client("enGB")
	eq(W.Locale.Client(), "enUS", "an enGB client is an English client")
	eq(W.Locale.Offered(), false, "an English client is offered no language")
	T.clean(w)
	W, w = client("esMX")
	ok(W.Locale.Packs().esES ~= nil, "Latin American Spanish keeps the Spanish of Spain it falls back to")
	T.clean(w)
	W, w = client("deDE")
	eq(W.Locale.Wanted({ showEnglish = false }), "deDE", "showEnglish false is not the English choice")
	W.Locale.Command("off")
	eq(W.db.showEnglish, true, "/wuber language off saves the English choice")
	W.Locale.Command("on")
	eq(W.db.showEnglish, nil, "/wuber language on takes it away")
	W.Locale.Saved({ showEnglish = true })
	eq(W.Locale.Code(), "enUS", "the English choice shows English")
	W.Locale.Saved({})
	eq(W.Locale.Code(), "enUS", "the German pack was let go: German comes back only with a /reload")
	T.clean(w)
end)

-- guards Wuber/Core/Locale.lua:290, :301
test("guards3 238 locale 4: fonts: a Korean preview on another client takes the font file; Russian still draws Hangul", function()
	local W, w = client("deDE")
	W.Locale.Use("koKR", function() end)
	eq(W.Locale.Font(), "Fonts\\2002.TTF", "not the client's own standard font: the client is not Korean")
	W.Locale.Use("ruRU", function() end)
	eq(W.Locale.ScriptFont("\237\149\156"), "Fonts\\2002.TTF", "Hangul in a Russian screen takes the Korean font")
	W.Locale.Use("enUS")
	T.clean(w)
end)
