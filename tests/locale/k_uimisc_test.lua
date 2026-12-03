-- Localisation of the small UI and core words (Core/Runtime.lua, UI/Kit.lua, UI/Window.lua, UI/Phone.lua, UI/Commands.lua,
-- Core/Stats.lua, FX/Emblem.lua): a client with a German pack reads the words through the framework, an English client
-- reads the old English byte for byte. A made-up German pack marks each key with "[de] " (put into Locales/deDE.lua as
-- the client loads it, harness option rewrite). Loaded by tests/run.lua (tests/locale is found by folder).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local KEYS = {
	"%d min ago", "%d h ago", "under a minute", "%d min", "%d h", "%d h %d min", "Take %s rides.",
	"Your price is now %s.", "Update notes: on.", "Update notes: off.", "Advanced mode: on.", "Advanced mode: off.",
	"%s of %s", "Portal opening", "Arrived", "Ride", "Trips", "Pioneer emblem look %s.",
	"Pioneer emblems: on, look %s. Art: %s.", "Pioneer emblems: off, look %s. Art: %s.",
	"You drive with %s. Use its own window.", "All %s checks passed.",
}

local function packSource()
	local lines = { "", "W.LocalePacks.deDE = function(L)" }
	for _, k in ipairs(KEYS) do lines[#lines + 1] = ("\tL[%q] = %q"):format(k, "[de] " .. k) end
	lines[#lines + 1] = "end"
	return table.concat(lines, "\n")
end

local function germanClient(w)
	local extra = packSource()
	local r = w:addClient(T.TESTCHAR, { spot = "Orgrimmar", class = "MAGE", money = 100000, locale = "deDE", languageOn = true,
		allowMissing = not T.HAVE_UI,
		rewrite = function(addon, file, text)
			if addon == "Wuber" and file:gsub("\\", "/") == "Locales/deDE.lua" then return text .. extra end
			return nil
		end })
	T.settle(w)
	eq(r.W.Locale.Code(), "deDE", "the client plays in German")
	return r
end

local function englishClient(w)
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	eq(r.W.Locale.Code(), "enUS", "the client plays in English")
	return r
end

-- what a /wuber command prints
local function said(W, cmd)
	local out, old = {}, W.Print
	W.Print = function(t) out[#out + 1] = tostring(t) end
	W.SlashCommand(cmd)
	W.Print = old
	return table.concat(out, " | ")
end

test("locale k uimisc: times (W.Ago, UI.Duration) fill their numbers into the client's words, English unchanged", function()
	local w = T.newWorld()
	local r = germanClient(w)
	local W = r.W
	eq(W.Ago(120), "[de] 2 min ago", "German minutes ago")
	eq(W.Ago(7200), "[de] 2 h ago", "German hours ago")
	local D = W.UI.Duration
	eq(D(10), "[de] under a minute", "German under a minute")
	eq(D(1800), "[de] 30 min", "German minutes")
	eq(D(7200), "[de] 2 h", "German hours")
	eq(D(5400), "[de] 1 h 30 min", "German hours and minutes")
	T.clean(w)
	local w2 = T.newWorld()
	local e = englishClient(w2).W
	eq(e.Ago(120), "2 min ago", "English minutes ago")
	eq(e.Ago(7200), "2 h ago", "English hours ago")
	eq(e.UI.Duration(10), "under a minute", "English under a minute")
	eq(e.UI.Duration(1800), "30 min", "English minutes")
	eq(e.UI.Duration(7200), "2 h", "English hours")
	eq(e.UI.Duration(5400), "1 h 30 min", "English hours and minutes")
	T.clean(w2)
end)

test("locale k uimisc: a level-up milestone's how-to-earn line (Core/Stats.lua) is one key with its number", function()
	local w = T.newWorld()
	local de = germanClient(w).W
	eq(de.MilestoneInfo("tier2").desc, "[de] Take 10 rides.", "German")
	T.clean(w)
	local w2 = T.newWorld()
	eq(englishClient(w2).W.MilestoneInfo("tier2").desc, "Take 10 rides.", "English")
	T.clean(w2)
end)

test("locale k uimisc: slash command lines (UI/Commands.lua) are whole sentences in the client's language", function()
	local w = T.newWorld()
	local W = germanClient(w).W
	local out = said(W, "price 50s")
	ok(out:find("[de] Your price is now ", 1, true), "German price line: " .. out)
	out = said(W, "updates on")
	ok(out:find("[de] Update notes: on.", 1, true), "German update notes line: " .. out)
	out = said(W, "updates off")
	ok(out:find("[de] Update notes: off.", 1, true), "German update notes off line: " .. out)
	local first = said(W, "advanced")
	local second = said(W, "advanced")
	ok((first .. second):find("[de] Advanced mode: on.", 1, true) and (first .. second):find("[de] Advanced mode: off.", 1, true), "German advanced lines: " .. first .. second)
	T.clean(w)
	local w2 = T.newWorld()
	local e = englishClient(w2).W
	out = said(e, "price 50s")
	ok(out:find("Your price is now ", 1, true) and not out:find("[de]", 1, true), "English price line: " .. out)
	eq(said(e, "updates on"), "Update notes: on.", "English update notes")
	eq(said(e, "updates off"), "Update notes: off.", "English update notes off")
	first = said(e, "advanced")
	second = said(e, "advanced")
	ok((first .. second):find("Advanced mode: on.", 1, true) and (first .. second):find("Advanced mode: off.", 1, true), "English advanced lines: " .. first .. second)
	T.clean(w2)
end)

test("locale k uimisc: the phone pill's words (UI/Phone.lua) and the window's tab labels read the language", function()
	local w = T.newWorld()
	local r = germanClient(w)
	local Ph = r.W.Mod("UI.Phone")
	local s1, step1 = Ph.pillWords({ id = "p1", state = "summoning", raw = { ritual = { tapped = 1, need = 2 } } })
	eq(s1, "[de] Portal opening", "German state")
	eq(step1, "[de] 1 of 2", "German step")
	local s2 = Ph.pillWords({ id = "p1", state = "arrived", price = 0 })
	eq(s2, "[de] Arrived", "German arrived")
	r.W.UI.Toggle(true)
	w:advance(3)
	ok(#r:findText("[de] Ride", false, true) > 0, "the Ride tab label is translated (" .. table.concat(r:visibleTexts(), " | ") .. ")")
	ok(#r:findText("[de] Trips", false, true) > 0, "the Trips tab label is translated")
	T.clean(w)
	local w2 = T.newWorld()
	local e = englishClient(w2)
	local Pe = e.W.Mod("UI.Phone")
	local t1, tstep1 = Pe.pillWords({ id = "p1", state = "summoning", raw = { ritual = { tapped = 1, need = 2 } } })
	eq(t1, "Portal opening", "English state")
	eq(tstep1, "1 of 2", "English step")
	eq((Pe.pillWords({ id = "p1", state = "arrived", price = 0 })), "Arrived", "English arrived")
	e.W.UI.Toggle(true)
	w2:advance(3)
	ok(#e:findText("Ride", false, true) > 0 and #e:findText("[de]", false, true) == 0, "English tab labels")
	T.clean(w2)
end)

test("locale k uimisc: the Pioneer emblem command lines (FX/Emblem.lua) are whole sentences", function()
	local w = T.newWorld()
	local W = germanClient(w).W
	local out = said(W, "emblem")
	ok(out:find("[de] Pioneer emblems: o", 1, true), "German emblem status: " .. out)
	T.clean(w)
	local w2 = T.newWorld()
	local e = englishClient(w2).W
	out = said(e, "emblem")
	ok(out:find("Pioneer emblems: o", 1, true) and not out:find("[de]", 1, true), "English emblem status: " .. out)
	ok(out:find(", look ", 1, true) and out:find(". Art: ", 1, true), "English emblem line shape: " .. out)
	T.clean(w2)
end)
