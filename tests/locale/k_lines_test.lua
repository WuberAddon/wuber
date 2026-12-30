-- Localisation of the lines Wuber writes to other players for the driver (Wuber/Drive/Chat.lua, AutoReply.lua,
-- AutoLines.lua) and of the driver's own words in those files and in Drive/Cast.lua. The lines go out in the driver's
-- client language, with one saved switch "Write to other players in English" (opts.writeEnglish): Wuber's own wording
-- is translated when the line is made, a message the driver saved goes out as saved, nothing translated is saved, a
-- translation that is broken or too long for a whisper gives the English line, and an English client writes every
-- byte as before. A made-up German pack ("[de] ...") is added to Locales/deDE.lua as the client loads it (the harness
-- option rewrite). Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local ANITA = T.ANITA or "Anita Lift"

-- English key -> the made-up German ({places} and %s kept, the request word "summon" kept)
local PACK = {
	-- Drive/Chat.lua: Wuber's own wording of the messages (the keys are the defaults of DR.TEMPLATES)
	["Sorry {name}, that invite was my mistake. Have a good one!"] = "[de] Entschuldige {name}, die Einladung war mein Fehler!",
	["You're next, {name}. I'll invite you as soon as there is room."] = "[de] {name}, du bist dran, sobald Platz ist.",
	["Summoning {name} - click the portal please"] = "[de] Beschwoere {name} - bitte das Portal anklicken",
	["{summoner}: please summon {name}"] = "[de] {summoner}: bitte {name} beschwoeren",
	["Summon coming from {caster} - accept it when it pops"] = "[de] Beschwoerung von {caster} - bitte annehmen",
	["{service}: summoning you to {dest} now - please accept the summon! The ride is {price}; just open trade with any of us when you land."] =
		"[de] {service}: Beschwoerung nach {dest}, bitte annehmen! Preis {price}.",
	-- (3.0.0: the greeting names who is paid as soon as that is known: a driver alone is)
	["{service}: summoning you to {dest} now - please accept the summon! The ride is {price}; please open a trade with {payto} when you land."] =
		"[de] {service}: Beschwoerung nach {dest}, bitte annehmen! Preis {price}, Handel mit {payto}.",
	["{service}: we summon to {places}. Where would you like to go? Whisper me the place."] = "[de] {service}: wir beschwoeren nach {places}. Wohin?",
	["any of us"] = "[de] einem von uns",
	["pay to: me"] = "[de] mir",
	["%s and %s"] = "[de] %s und %s",
	["it is %s letters long: whispers are %s at most"] = "[de] %s Zeichen lang: hoechstens %s",
	["type this in chat: %s"] = "[de] im Chat eingeben: %s",
	["no such message"] = "[de] keine solche Nachricht",
	-- Drive/AutoReply.lua
	['I\'m in %s and can summon you here. Whisper me "summon %s".'] = '[de] Ich bin in %s. Fluester mir "summon %s".',
	['Deal: I\'m in %s and can summon you here for %s. Whisper me "summon %s".'] = '[de] Abgemacht: in %s fuer %s. Fluester mir "summon %s".',
	-- Drive/Cast.lua (tables filled while the file loads)
	["Thank"] = "[de] Danke", ["Greet"] = "[de] Begruesse", ["the greeting"] = "[de] die Begruessung", ["a reminder to pay"] = "[de] eine Zahlungserinnerung",
}

local function packSource()
	local lines = { "", "W.LocalePacks.deDE = function(L)" }
	for k, v in pairs(PACK) do lines[#lines + 1] = ("\tL[%q] = %q"):format(k, v) end
	lines[#lines + 1] = "end"
	return table.concat(lines, "\n")
end

-- a Warlock driver: German (the made-up pack, the language switched on) or English
local function driver(w, german, spot)
	local o = { spot = spot or "Undercity", class = "WARLOCK", shards = 10 }
	if german then
		local extra = packSource()
		o.locale, o.languageOn = "deDE", true
		o.rewrite = function(addon, file, text)
			if addon == "Wuber" and file:gsub("\\", "/") == "Locales/deDE.lua" then return text .. extra end
			return nil
		end
	end
	local a = w:addClient(ANITA, o)
	w:advance(1)
	eq(a.W.Locale.Code(), german and "deDE" or "enUS", "the client's language")
	return a, a.W.Drive
end

local DAN = { name = "Dan Rider", key = "dan rider", price = 5000, paid = 5000 }

test("locale k lines: Wuber's own messages go out in the driver's language, the English client's bytes unchanged", function()
	local w = T.newWorld()
	local a, DR = driver(w, true)
	eq(DR.WritesEnglish(), false, "a German client with the language on writes German")
	eq(DR.Text("oops", DAN), "[de] Entschuldige Dan, die Einladung war mein Fehler!", "oops")
	eq(DR.Text("next", DAN), "[de] Dan, du bist dran, sobald Platz ist.", "next")
	eq(DR.Text("raidclick", { name = "Dan Rider" }), "[de] Beschwoere Dan - bitte das Portal anklicken", "raidclick")
	eq(DR.Text("callsum", { name = "Dan Rider", summoner = "bea jones" }), "[de] Bea: bitte Dan beschwoeren", "callsum")
	eq(DR.Text("raidsum", { name = "Dan Rider", caster = "bea jones" }), "[de] Beschwoerung von Bea - bitte annehmen", "raidsum")
	-- a message without a translation stays English
	eq(DR.Text("getapp", DAN), "Thanks for riding with me! You can also book me with the Wuber addon.", "no translation: English")
	-- nothing translated is saved, and the identity tables are the English
	eq(DR.TEMPLATES.oops, "Sorry {name}, that invite was my mistake. Have a good one!", "the default stays the English")
	eq(DR.Template("oops"), "Sorry {name}, that invite was my mistake. Have a good one!", "DR.Template gives the English default")
	eq(next(a.W.db.drive.templates or {}), nil, "no template saved")
	T.clean(w)

	w = T.newWorld()
	a, DR = driver(w, false)
	eq(DR.WritesEnglish(), true, "an English client writes English")
	eq(DR.Text("oops", DAN), "Sorry Dan, that invite was my mistake. Have a good one!", "oops, English")
	eq(DR.Text("next", DAN), "You're next, Dan. I'll invite you as soon as there is room.", "next, English")
	eq(DR.Text("raidclick", { name = "Dan Rider" }), "Summoning Dan - click the portal please", "raidclick, English")
	eq(DR.Text("callsum", { name = "Dan Rider", summoner = "bea jones" }), "Bea: please summon Dan", "callsum, English")
	eq(DR.Text("raidsum", { name = "Dan Rider", caster = "bea jones" }), "Summon coming from Bea - accept it when it pops", "raidsum, English")
	-- an English client never reads the pack, whatever it holds
	a.W.L["Sorry {name}, that invite was my mistake. Have a good one!"] = "XX {name}"
	eq(DR.Text("oops", DAN), "Sorry Dan, that invite was my mistake. Have a good one!", "English client: never translated")
	a.W.L["Sorry {name}, that invite was my mistake. Have a good one!"] = nil
	T.clean(w)
end)

test("locale k lines: the switch Write to other players in English, read when the line is made", function()
	local w = T.newWorld()
	local a, DR = driver(w, true)
	eq(DR.Text("oops", DAN), "[de] Entschuldige Dan, die Einladung war mein Fehler!", "off: German")
	DR.opts().writeEnglish = true
	eq(DR.WritesEnglish(), true, "the switch is on")
	eq(DR.Text("oops", DAN), "Sorry Dan, that invite was my mistake. Have a good one!", "on: the English client's bytes")
	eq(DR.Text("pay", nil, "open trade with {payto}"), "open trade with any of us", "on: {payto} in English")
	eq(DR.ReplyText("Orgrimmar"), 'I\'m in Orgrimmar and can summon you here. Whisper me "summon Org".', "on: the whisper back in English")
	eq(next(a.W.db.drive.templates or {}), nil, "the switch saves no template")
	DR.opts().writeEnglish = nil
	eq(DR.Text("oops", DAN), "[de] Entschuldige Dan, die Einladung war mein Fehler!", "off again: German")
	T.clean(w)
end)

test("locale k lines: a message the driver saved goes out as saved; saving Wuber's own words saves nothing", function()
	local w = T.newWorld()
	local a, DR = driver(w, true)
	ok(DR.SetTemplate("oops", "My bad {name}, wrong invite."), "the driver's own words are saved")
	eq(a.W.db.drive.templates.oops, "My bad {name}, wrong invite.", "saved as written")
	eq(DR.Text("oops", DAN), "My bad Dan, wrong invite.", "sent as saved, not translated")
	ok(DR.SetTemplate("oops", "Sorry {name}, that invite was my mistake. Have a good one!"), "Wuber's own English words saved again")
	eq(a.W.db.drive.templates.oops, nil, "the default is not saved (and never its translation)")
	eq(DR.Text("oops", DAN), "[de] Entschuldige Dan, die Einladung war mein Fehler!", "the default is translated when sent")
	ok(DR.SetTemplate("oops", nil), "reset")
	eq(a.W.db.drive.templates.oops, nil, "nothing saved after a reset")
	-- the editor's preview of the untouched default (a draft equal to it) reads what is sent
	eq(DR.Text("oops", DAN, DR.Template("oops")), "[de] Entschuldige Dan, die Einladung war mein Fehler!", "the preview of the default")
	eq(DR.Text("oops", DAN, "Oops {name}"), "Oops Dan", "the preview of a draft is the draft")
	T.clean(w)
end)

test("locale k lines: a translation too long for a whisper, or one that lost a {place}, gives the whole English line", function()
	local w = T.newWorld()
	local a, DR = driver(w, true)
	local key = "You're next, {name}. I'll invite you as soon as there is room."
	-- Cyrillic: 2 bytes a letter. 100 letters are 200 bytes, over the 190 a whisper holds
	a.W.L[key] = "{name} " .. string.rep("\208\150", 100)
	eq(DR.Text("next", DAN), "You're next, Dan. I'll invite you as soon as there is room.", "over 190 bytes: English, not cut")
	a.W.L[key] = "{name} " .. string.rep("\208\150", 90)
	eq(DR.Text("next", DAN), "Dan " .. string.rep("\208\150", 90), "184 bytes fit")
	ok(#DR.Text("next", DAN) <= DR.TEXT_MAX, "counted in bytes")
	a.W.L[key] = "[de] du bist dran"
	eq(DR.Text("next", DAN), "You're next, Dan. I'll invite you as soon as there is room.", "{name} lost: English")
	a.W.L[key] = "[de] {name} {dest}"
	eq(DR.Text("next", DAN), "You're next, Dan. I'll invite you as soon as there is room.", "a {place} the English has not: English")
	-- the English line of a too long translation carries English values too
	local greet = "{service}: summoning you to {dest} now - please accept the summon! The ride is {price}; please open a trade with {payto} when you land."
	local en
	DR.opts().writeEnglish = true
	en = DR.Text("greet", DAN)
	DR.opts().writeEnglish = nil
	ok(DR.Text("greet", DAN):find("^%[de%] "), "the greeting in German: " .. DR.Text("greet", DAN))
	a.W.L[greet] = "{service} {dest} {price} {payto} " .. string.rep("\208\150", 100)
	eq(DR.Text("greet", DAN), en, "too long: the same bytes as with the English switch")
	T.clean(w)
end)

test("locale k lines: {payto} and {places} follow the language written; English unchanged", function()
	local w = T.newWorld()
	local a, DR = driver(w, true)
	eq(DR.Text("pay", nil, "open trade with {payto}"), "open trade with [de] einem von uns", "any of us, German")
	eq(DR.Text("pay", { name = "Dan Rider", payee = a.W.myKey }, "trade {payto}"), "trade [de] mir", "me, German")
	local was = DR.Stations
	DR.Stations = function() return { { place = "Undercity" }, { place = "Orgrimmar" }, { place = "Ratchet" } } end
	eq(DR.PlacesText(), "[de] Undercity, Orgrimmar und Ratchet", "the places, German")
	ok(DR.Text("where", DAN):find("wir beschwoeren nach [de] Undercity, Orgrimmar und Ratchet. Wohin?", 1, true), "the where line: " .. DR.Text("where", DAN))
	DR.Stations = was
	T.clean(w)

	w = T.newWorld()
	a, DR = driver(w, false)
	eq(DR.Text("pay", nil, "open trade with {payto}"), "open trade with any of us", "any of us, English")
	eq(DR.Text("pay", { name = "Dan Rider", payee = a.W.myKey }, "trade {payto}"), "trade me", "me, English")
	DR.Stations = function() return { { place = "Undercity" }, { place = "Orgrimmar" }, { place = "Ratchet" } } end
	eq(DR.PlacesText(), "Undercity, Orgrimmar and Ratchet", "the places, English")
	T.clean(w)
end)

test("locale k lines: the whisper back (DR.ReplyText, DR.DealText) in German keeps the request word; English unchanged", function()
	local w = T.newWorld()
	local a, DR = driver(w, true)
	eq(DR.ReplyText("Orgrimmar"), '[de] Ich bin in Orgrimmar. Fluester mir "summon Org".', "the whisper back, German")
	eq(DR.DealText("Orgrimmar", 7000), '[de] Abgemacht: in Orgrimmar fuer ' .. a.W.Money(7000) .. '. Fluester mir "summon Org".', "the deal, German")
	local key = 'I\'m in %s and can summon you here. Whisper me "summon %s".'
	a.W.L[key] = '[de] In %s? Fluester mir "beschwoeren %s".'
	eq(DR.ReplyText("Orgrimmar"), 'I\'m in Orgrimmar and can summon you here. Whisper me "summon Org".', "the request word lost: English")
	a.W.L[key] = '[de] %s "summon %s" ' .. string.rep("\208\150", 120)
	eq(DR.ReplyText("Orgrimmar"), 'I\'m in Orgrimmar and can summon you here. Whisper me "summon Org".', "over 255 bytes: English")
	a.W.L[key] = '[de] %s %s %s "summon"'
	eq(DR.ReplyText("Orgrimmar"), 'I\'m in Orgrimmar and can summon you here. Whisper me "summon Org".', "broken places: English")
	a.W.Locale.fallbacks = {}
	T.clean(w)

	w = T.newWorld()
	a, DR = driver(w, false)
	eq(DR.ReplyText("Orgrimmar"), 'I\'m in Orgrimmar and can summon you here. Whisper me "summon Org".', "the whisper back, English")
	eq(DR.DealText("Orgrimmar", 7000), 'Deal: I\'m in Orgrimmar and can summon you here for 70s. Whisper me "summon Org".', "the deal, English")
	eq(DR.ReplyText(""), nil, "no place, no line")
	eq(DR.DealText("Orgrimmar", 0), nil, "no price, no deal line")
	T.clean(w)
end)

test("locale k lines: the driver's own words (why a message is not saved, the chat box fallback, the big button's words)", function()
	local w = T.newWorld()
	local a, DR = driver(w, true)
	local long = "Hello {name}, " .. string.rep("a", 187)
	local saved, why = DR.SetTemplate("oops", long)
	eq(saved, false, "a message over 190 letters is refused")
	eq(why, "[de] 198 Zeichen lang: hoechstens 190", "why, German")
	eq(select(2, DR.SetTemplate("nonsense", "x")), "[de] keine solche Nachricht", "no such message, German")
	local out = {}
	a.W.Print = function(t) out[#out + 1] = tostring(t) end
	rawset(a.env, "ChatFrameUtil", false) rawset(a.env, "ChatFrame_OpenChat", false) -- (no chat box to open)
	eq(DR.ChatBox("/w Dan hi"), false, "no chat box")
	eq(out[1], "[de] im Chat eingeben: /w Dan hi", "the fallback line, German")
	local Cast = a.W.Mod("Drive.Cast")
	eq(Cast.VERB.thanks, "[de] Danke", "the big button's verb")
	eq(Cast.VERB.greet, "[de] Begruesse", "the big button's verb")
	eq(Cast.SAY.greet, "[de] die Begruessung", "what the big button says it whispers")
	eq(Cast.SAY.pay, "[de] eine Zahlungserinnerung", "what the big button says it whispers")
	eq(Cast.VERB.where, "Ask", "no translation: English")
	T.clean(w)

	w = T.newWorld()
	a, DR = driver(w, false)
	saved, why = DR.SetTemplate("oops", long)
	eq(saved, false, "refused in English too")
	eq(why, "it is 198 letters long: whispers are 190 at most", "why, English")
	eq(select(2, DR.SetTemplate("nonsense", "x")), "no such message", "no such message, English")
	out = {}
	a.W.Print = function(t) out[#out + 1] = tostring(t) end
	rawset(a.env, "ChatFrameUtil", false) rawset(a.env, "ChatFrame_OpenChat", false) -- (no chat box to open)
	eq(DR.ChatBox("/w Dan hi"), false, "no chat box")
	eq(out[1], "type this in chat: /w Dan hi", "the fallback line, English")
	Cast = a.W.Mod("Drive.Cast")
	eq(Cast.VERB.thanks, "Thank", "English verb")
	eq(Cast.SAY.greet, "the greeting", "English words")
	eq(Cast.SAY.pay, "a reminder to pay", "English words")
	T.clean(w)
end)

-- the whispers that went by themselves (how = "auto") to one player
local function autos(w, name)
	local list = {}
	for _, x in ipairs(w.whispers) do
		if x.how == "auto" and H.key(x.to) == H.key(name) then list[#list + 1] = x end
	end
	return list
end

-- a driver, open, two helpers in the group, the greeting switched on; Dan whispers a request and joins; his cast starts
local function greeted(german, english)
	local w = T.newWorld()
	local a, DR = driver(w, german)
	w:addBot("Bob Helper", { spot = "Undercity" })
	w:addBot("Bo Second", { spot = "Undercity" })
	w:group({ ANITA, "Bob Helper", "Bo Second" })
	w:advance(1)
	ok(DR.SetOpen(true), "the driver opens")
	w:advance(2)
	DR.SetLineOn("greet", true)
	if english then DR.opts().writeEnglish = true end
	w:addBot("Dan Moss", { spot = "Orgrimmar" })
	w:botWhisper("Dan Moss", a, "summon pls")
	w:advance(3)
	local c = DR.Find("Dan Moss")
	eq(c and c.state, "joined", "Dan asked by a whisper and is in the group")
	local want = DR.Text("greet", c)
	a.W.Fire("DRIVE_RITUAL", c.name, "c", { key = c.key, mine = true })
	w:advance(1)
	local sent = autos(w, "Dan Moss")
	eq(#sent, 1, "one greeting went by itself")
	eq(sent[1] and sent[1].text, want, "the words sent are DR.Text's")
	ok(#tostring(sent[1] and sent[1].text) <= 255, "within a chat line")
	local text = sent[1] and sent[1].text
	T.clean(w)
	return tostring(text)
end

test("locale k lines: the greeting sent by itself goes out in German, in English with the switch, and as before on an English client", function()
	local de = greeted(true)
	ok(de:find("^%[de%] .+: Beschwoerung nach Undercity, bitte annehmen! Preis "), "the German greeting was sent: " .. de)
	local en = greeted(false)
	ok(en:find(": summoning you to Undercity now - please accept the summon! The ride is ", 1, true), "the English greeting: " .. en)
	ok(en:find("; please open a trade with me when you land.", 1, true), "the English greeting's end: " .. en)
	eq(greeted(true, true), en, "a German client with the switch on sends the English client's bytes")
end)

-- the settings row of that switch (UI/Settings/Rows.lua): built only on a translated client
local function openDriving(a, w)
	a.W.UI.Toggle(true)
	w:advance(3)
	a.W.UI.OpenSettings("driving")
	w:advance(1)
	return a.W.UI.settings
end

test("locale k lines: Settings, Driving has the row Write to other players in English on a German client only, and it flips the language written", function()
	local w = T.newWorld()
	local a, DR = driver(w, true)
	a.W.db.coach = true
	a.W.L["Write to other players in English"] = "[de] Anderen Spielern auf Englisch schreiben"
	local st = openDriving(a, w)
	local t = st.controls["drive.writeEnglish"]
	ok(t, "a German client has the row")
	local row = t.row or t:GetParent()
	eq(row.label:GetText(), "[de] Anderen Spielern auf Englisch schreiben", "the row's name, in German")
	eq(t.on, false, "off by default")
	eq(DR.Opt("writeEnglish"), false, "the default of the option")
	eq(DR.Text("oops", DAN), "[de] Entschuldige Dan, die Einladung war mein Fehler!", "off: German")
	ok(a:scrollIntoView(t), "the switch scrolls into view")
	a:clickOn(t)
	w:advance(0.5)
	eq(t.on, true, "on after a click")
	eq(DR.opts().writeEnglish, true, "the option is saved on")
	eq(DR.WritesEnglish(), true, "Wuber writes English now")
	eq(DR.Text("oops", DAN), "Sorry Dan, that invite was my mistake. Have a good one!", "on: the English client's bytes")
	a:clickOn(t)
	w:advance(0.5)
	eq(DR.opts().writeEnglish, false, "off again after a second click")
	eq(DR.Text("oops", DAN), "[de] Entschuldige Dan, die Einladung war mein Fehler!", "off again: German")
	T.clean(w)

	w = T.newWorld()
	a, DR = driver(w, false)
	a.W.db.coach = true
	st = openDriving(a, w)
	ok(st.controls["drive.autoReply"], "the English Driving page is built")
	eq(st.controls["drive.writeEnglish"], nil, "an English client has no such row")
	eq(DR.WritesEnglish(), true, "and writes English")
	T.clean(w)
end)
