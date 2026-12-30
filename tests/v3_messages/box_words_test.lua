-- Version 3, UI.Driver.Messages: the box holds the words that riders read (in the driver's language, for who gets the gold), one
-- changed letter changes one letter, and a driver who never changes a message sends what they always sent. Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local LANGS = { "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }
local BEA = T.BEA
-- who gets the gold: nobody chosen, a crew mate, the driver
local CREWS = { { id = "nobody chosen" }, { id = "a crew mate", mate = true }, { id = "the driver", me = true, mate = true } }

local function driver(lang, crew)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity", locale = lang ~= "enUS" and lang or nil, languageOn = lang ~= "enUS" or nil })
	w:addClient(BEA, { spot = "Undercity", class = "WARLOCK" })
	w:group({ T.ANITA, BEA })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	W.db.advanced = true
	DR.SetCrewMember(BEA, "lock", true)
	local list = {}
	if crew.me then list[#list + 1] = W.myKey end
	if crew.mate then list[#list + 1] = W.Key(BEA) end
	W.Char().summoners = #list > 0 and list or nil
	W.UI.Toast = function() end
	w:advance(5) -- (3.0.0: Bea's window has answered: while two Warlocks may summon, an offer names nobody)
	return w, W, DR, W.Mod("UI.Driver.Messages")
end
local function open(w, Mod, kind)
	Mod.Acts.open({ kind = kind })
	w:advance(1)
	return Mod.page.text
end
local function editor(Mod) return Mod.Data({ view = "messages", page = Mod.page }).editor end
local function customer(DR, W, kind)
	local price = DR.EffectivePrice()
	return { name = "Dan Rider", key = "dan rider", price = price, state = "arrived", reason = W.L["you left without paying last time"],
		summoner = W.Me(), paid = kind == "tip" and math.floor(price * 1.2) or kind == "short" and math.floor(price * 0.6) or price }
end
-- the words of the box with the {places} filled in by the engine, as words of the driver's own
local function asWritten(DR, W, kind, text) return DR.Text(kind, customer(DR, W, kind), text) end
-- the only messages whose box stays English in another language, for the reason it does: too long to be sent (so the whisper is
-- English too), or with "com", which Save refuses in any text
local ENGLISH = { ruRU = { greet = "long", offer = "long", thanks = "long", tip = "long" }, ptBR = { greet = "word", pay = "word", getapp = "word" } }
local function boxIsEnglish(DR, kind, text) return text == DR.TEMPLATES[kind] or text == DR.PAYTO_TEMPLATES[kind] end

for _, lang in ipairs({ "enUS", unpack(LANGS) }) do
	test("v3 messages box: the words in it are the words of the preview and of the whisper, " .. lang, function()
		for _, crew in ipairs(CREWS) do
			local w, W, DR, Mod = driver(lang, crew)
			for _, kind in ipairs(DR.TEMPLATE_ORDER) do
				if kind ~= "advert" then
					local what = lang .. ", " .. crew.id .. ", " .. kind
					local sent = DR.Text(kind, customer(DR, W, kind))
					local text = open(w, Mod, kind)
					local e = editor(Mod)
					eq(e.preview, sent, what .. ": the preview is the whisper")
					local why = ENGLISH[lang] and ENGLISH[lang][kind]
					if lang ~= "enUS" and boxIsEnglish(DR, kind, text) then ok(why, what .. ": the box is English: " .. text) end
					if why ~= "word" then eq(asWritten(DR, W, kind, text), sent, what .. ": the box is the whisper") end
					eq(e.payee, nil, what .. ": nothing to explain") eq(e.why, nil, what)
				end
			end
			T.clean(w)
		end
	end)

	test("v3 messages box: opened and saved untouched, every whisper stays Wuber's own, " .. lang, function()
		for _, crew in ipairs(CREWS) do
			local w, W, DR, Mod = driver(lang, crew)
			local before = {}
			for _, kind in ipairs(DR.TEMPLATE_ORDER) do before[kind] = DR.Text(kind, customer(DR, W, kind)) end
			for _, kind in ipairs(DR.TEMPLATE_ORDER) do
				local text = open(w, Mod, kind)
				Mod.Acts.typed(text)
				ok(Mod.Acts.save({ kind = kind, text = text }), kind .. " is saved")
				w:advance(1)
			end
			eq(next(W.db.drive.templates or {}), nil, lang .. ": nothing is kept as the driver's own")
			for _, kind in ipairs(DR.TEMPLATE_ORDER) do eq(DR.Text(kind, customer(DR, W, kind)), before[kind], lang .. ", " .. kind) end
			T.clean(w)
		end
	end)

	test("v3 messages box: one other letter is one other letter in the whisper, " .. lang, function()
		for _, crew in ipairs(CREWS) do
			local w, W, DR, Mod = driver(lang, crew)
			for _, kind in ipairs(DR.TEMPLATE_ORDER) do
				if kind ~= "advert" then
					local what = lang .. ", " .. crew.id .. ", " .. kind
					local sent = DR.Text(kind, customer(DR, W, kind))
					local text = open(w, Mod, kind)
					-- (a line that is too long in Russian goes out in English; its "me" is the driver's name in words of their own)
					if lang == "ruRU" and text == (DR.PAYTO_TEMPLATES[kind] or "") then sent = sent:gsub(" to me ", " to Anita Lift ") end
					-- (the box is English and the whisper is not: what is changed there is the English)
					if ENGLISH[lang] and ENGLISH[lang][kind] == "word" then sent = asWritten(DR, W, kind, text .. " "):gsub(" $", "") end
					local last = text:match("[%z\1-\127\194-\244][\128-\191]*$")
					ok(last == "}" or sent:sub(-#last) == last, what .. ": both end the same")
					-- (a text that ends with a {place} gets one letter more instead)
					if last == "}" then last = "" end
					text, sent = text:sub(1, -#last - 1) .. "x", sent:sub(1, -#last - 1) .. "x"
					Mod.Acts.typed(text)
					eq(editor(Mod).preview, sent, what .. ": the preview")
					ok(Mod.Acts.save({ kind = kind, text = text }), what .. ": is saved")
					w:advance(1)
					eq(DR.Text(kind, customer(DR, W, kind)), sent, what .. ": the whisper")
				end
			end
			T.clean(w)
		end
	end)
end

test("v3 messages box: a summoner chosen while the box is open: not touched is still Wuber's", function()
	local w, W, DR, Mod = driver("deDE", CREWS[1])
	-- (3.0.0: the offer. The greeting names who casts anyway, whoever is chosen)
	local text = open(w, Mod, "offer")
	DR.SetOpt("chooseCaster", true)
	W.Char().summoners = { W.Key(BEA) }
	local e = editor(Mod)
	eq(e.preview, DR.Text("offer", customer(DR, W, "offer")), "the preview is the whisper of now")
	ok(e.payee and e.payee:find("Bea", 1, true), "and the line says why the box has other words: " .. tostring(e.payee))
	ok(Mod.Acts.save({ kind = "offer", text = text }))
	eq(next(W.db.drive.templates or {}), nil, "nothing is kept as the driver's own")
	T.clean(w)
end)

test("v3 messages box: the line about the gold names the driver, never \"me\"", function()
	for _, lang in ipairs({ "enUS", unpack(LANGS) }) do
		local w, W, DR, Mod = driver(lang, CREWS[3])
		open(w, Mod, "greet")
		Mod.Acts.typed(DR.TEMPLATES.greet)
		eq(editor(Mod).payee, W.Lf("%s takes the gold, so Wuber uses its own words.", DR.ShortOf(W.myKey)), lang)
		T.clean(w)
	end
end)

test("v3 messages box: a long name of the driver leaves an offer Spanish", function()
	for _, lang in ipairs({ "esES", "esMX" }) do
		local w = T.newWorld()
		local a = T.driver(w, "Maximilianas Longfellower", { spot = "Undercity", locale = lang, languageOn = true })
		w:advance(15)
		local W, DR = a.W, a.W.Drive
		W.Char().summoners = { W.myKey }
		local c = customer(DR, W, "offer")
		c.price = 12500
		local line = DR.Text("offer", c)
		ok(line:find("se paga a Maximilianas por intercambio", 1, true), lang .. ": " .. line)
		ok(#line <= DR.TEXT_MAX, "and it is not too long")
		T.clean(w)
	end
end)

test("v3 messages box: Write to other players in English: the box is English too", function()
	local w, W, DR, Mod = driver("deDE", CREWS[1])
	DR.SetOpt("writeEnglish", true)
	eq(open(w, Mod, "busy"), DR.TEMPLATES.busy)
	T.clean(w)
end)

test("v3 messages box: who is paid is said right in Spanish and Russian, and as before in English and German", function()
	local WITH = { enUS = "a trade with me when", deDE = "einen Handel mit mir.", esES = "con Anita Lift cuando", esMX = "con Anita Lift al llegar" }
	for lang, words in pairs(WITH) do
		local w, W, DR = driver(lang, CREWS[3])
		local line = DR.Text("greet", customer(DR, W, "greet"))
		ok(line:find(words, 1, true), lang .. ": " .. line)
		T.clean(w)
	end
	local w, W, DR = driver("ruRU", CREWS[3])
	for _, kind in ipairs({ "greet", "pay" }) do
		local line = DR.Text(kind, customer(DR, W, kind))
		ok(line:find("\209\129 Anita Lift", 1, true), "ruRU, " .. kind .. ": " .. line)
	end
	T.clean(w)
end)
