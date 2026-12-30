-- 2.9.6, the driver's whispers to a rider: they name who is paid: "me" when the speaker is, else the summoner or the driver, in every
-- language. In a text the driver wrote, "any of us" is right while everybody of the crew takes fares (a Warlock, the driver's own
-- windows); as soon as somebody only clicks the portal, the name goes in there too. (3.0.0: Wuber's own words name them in every crew,
-- from the cast on; before it, while any Warlock may still summon, they name nobody: tests/v300/who_is_paid_test.lua)
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "296 whisper payee"
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local ANA, BEA, CAL, DEE, DAN = "Ana Smith", "Bea Jones", "Cal Brown", "Dee Ward", "Dan Miller"
local LANGS = { "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }
local ANY = "any of us"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- Ana's window with the crew in opts.crew ({ name = class }), all in her group; Bea is a Rogue who clicks, Dee a Warlock.
-- opts: class (Ana's), own (names marked as her windows), locale. Returns w, a, DR, and the rider's row caught by `caster`.
local function scene(opts)
	opts = opts or {}
	local w = H.NewWorld({})
	local me = opts.me or ANA
	local crew, names = {}, { me }
	for _, m in ipairs(opts.crew or {}) do
		crew[#crew + 1] = { name = m[1], role = m[2] == "WARLOCK" and "lock" or "helper", app = true }
		names[#names + 1] = m[1]
		w:addBot(m[1], { spot = "Undercity", class = m[2] })
	end
	local char = { crew = crew, captain = opts.captain or "", wizard = true, summoners = opts.summoners }
	if opts.own then
		char.bookOwn = {}
		for _, n in ipairs(opts.own) do char.bookOwn[key(n)] = true end
	end
	local a = w:addClient(me, { spot = "Undercity", class = opts.class or "WARLOCK", locale = opts.locale, languageOn = opts.locale and true or nil,
		saved = { Wuber = { chars = { [key(me)] = char } } } })
	if #names > 1 then w:group(names) end
	w:advance(3)
	eq(a.W.Locale.Code(), opts.locale or "enUS", "setup: the client's language")
	return w, a, a.W.Drive
end
local function row(caster) return { name = DAN, key = key(DAN), price = 5000, caster = caster and key(caster) or nil } end
local CLICKER = { { BEA, "ROGUE" } }

test("296 whisper payee: a driver alone, with a Warlock or with their own windows says me, and keeps any of us in a text of their own", function()
	for _, o in ipairs({ {}, { crew = { { DEE, "WARLOCK" } } }, { crew = { { BEA, "ROGUE" }, { CAL, "PRIEST" }, { DEE, "WARLOCK" } }, own = { BEA, CAL } } }) do
		local w, _, DR = scene(o)
		ok(DR.Text("greet", row(ANA)):find("; please open a trade with me when you land.", 1, true), DR.Text("greet", row(ANA)))
		eq(DR.Text("pay", row(ANA)), "Thanks for riding Ana Smith! Please open a trade with me and type 50s.", "who summoned them is paid")
		ok(DR.SetTemplate("pay", "Hi {name}, trade any of us {price} or {payto}"), "saved")
		eq(DR.Text("pay", row(ANA)), "Hi Dan, trade any of us 50s or me", "the driver's own words as written")
		T.clean(w)
	end
end)

test("296 whisper payee: with somebody who only clicks, the driver's messages say me, or the Warlock who summons", function()
	local w, _, DR = scene({ crew = { { BEA, "ROGUE" }, { DEE, "WARLOCK" } } })
	ok(DR.Text("greet", row(ANA)):find("The ride is 50s; please open a trade with me when you land.", 1, true), DR.Text("greet", row(ANA)))
	eq(DR.Text("pay", row(ANA)), "Thanks for riding Ana Smith! Please open a trade with me and type 50s.", "pay")
	ok(DR.Text("greet", row(DEE)):find("please open a trade with Dee Ward when you land.", 1, true), DR.Text("greet", row(DEE)))
	eq(DR.Text("pay", row(DEE)), "Thanks for riding Ana Smith! Please open a trade with Dee Ward and type 50s.", "pay, the other Warlock")
	-- a summon that a window of the crew counts for the clicker: the driver is named, never the clicker
	eq(DR.Text("pay", row(BEA)), "Thanks for riding Ana Smith! Please open a trade with me and type 50s.", "never the clicker")
	-- the thanks after paying and the offer stay as they were
	ok(DR.Text("thanks", row(ANA)):find("^Thank you, Dan! Enjoy"), DR.Text("thanks", row(ANA)))
	ok(DR.Text("offer", row(ANA)):find("it's 50s. Accept the invite", 1, true), DR.Text("offer", row(ANA)))
	-- marked as her own window: any of us stays in the driver's own text
	ok(DR.SetTemplate("pay", "{name}, trade any of us"), "saved")
	eq(DR.Text("pay", row(ANA)), "Dan, trade me", "while she only clicks")
	DR.SetBookOwn(key(BEA), true)
	ok(DR.Text("pay", row(ANA)):find(ANY, 1, true), DR.Text("pay", row(ANA)))
	T.clean(w)
end)

test("296 whisper payee: a runner who does not summon names the Warlock, and themselves when no Warlock is known", function()
	local w, _, DR = scene({ class = "MAGE", crew = { { DEE, "WARLOCK" }, { BEA, "ROGUE" } }, summoners = { DEE } })
	ok(DR.Text("greet", row()):find("please open a trade with Dee Ward when you land.", 1, true), DR.Text("greet", row()))
	eq(DR.Text("pay", row(DEE)), "Thanks for riding Ana Smith! Please open a trade with Dee Ward and type 50s.", "pay")
	DR.PayeeKey = function() return nil end
	eq(DR.Text("pay", row()), "Thanks for riding Ana Smith! Please open a trade with me and type 50s.", "nobody known: the driver")
	T.clean(w)
end)

test("296 whisper payee: the hired Warlock's own window names itself; a clicker's window names the driver", function()
	local w, _, DR = scene({ me = DEE, captain = ANA, crew = { { ANA, "MAGE" }, { BEA, "ROGUE" } } })
	ok(DR.Text("greet", row(DEE)):find("please open a trade with me when you land.", 1, true), DR.Text("greet", row(DEE)))
	T.clean(w)
	w, _, DR = scene({ me = BEA, class = "ROGUE", captain = ANA, crew = { { ANA, "WARLOCK" } } })
	ok(DR.Text("greet", row(ANA)):find("please open a trade with Ana Smith when you land.", 1, true), DR.Text("greet", row(ANA)))
	T.clean(w)
end)

test("296 whisper payee: a text the driver wrote with the old words names who is paid, and nothing else in it changes", function()
	local w, _, DR = scene({ crew = { { BEA, "ROGUE" }, { DEE, "WARLOCK" } } })
	ok(DR.SetTemplate("pay", "Hi {name}! Any of us takes the {price}, trade any of us. Many of us say hi, {payto} too."), "saved")
	eq(DR.Text("pay", row(ANA)), "Hi Dan! me takes the 50s, trade me. Many of us say hi, me too.", "the speaker")
	eq(DR.Text("pay", row(DEE)), "Hi Dan! Dee Ward takes the 50s, trade Dee Ward. Many of us say hi, Dee Ward too.", "the Warlock")
	eq(DR.Template("pay"), "Hi {name}! Any of us takes the {price}, trade any of us. Many of us say hi, {payto} too.", "saved as written")
	eq(DR.Text("pay", row(DEE), DR.Template("pay")):find("trade any of us", 1, true) ~= nil, true, "the editor's preview shows the words as written")
	ok(DR.SetTemplate("busy", "{name}, whisper any of us again"), "saved")
	eq(DR.Text("busy", row(ANA)), "Dan, whisper any of us again", "a message that is not about paying")
	T.clean(w)
end)

test("296 whisper payee: every language: Wuber's own words and a text written from them name who is paid", function()
	for _, loc in ipairs(LANGS) do
		local w, a, DR = scene({ locale = loc, crew = { { BEA, "ROGUE" }, { DEE, "WARLOCK" } } })
		local L = a.W.L
		local any, own = L[ANY], {}
		ok(any ~= ANY, loc .. ": translated")
		for _, kind in ipairs({ "greet", "pay" }) do
			own[kind] = L[DR.TEMPLATES[kind]]
			ok(own[kind] ~= DR.TEMPLATES[kind], loc .. ": " .. kind .. " translated")
			local dee, me = DR.Text(kind, row(DEE)), DR.Text(kind, row(ANA))
			for _, text in ipairs({ dee, me }) do
				ok(#text <= DR.TEXT_MAX, loc .. ": fits: " .. text)
				ok(not text:find(any, 1, true) and not text:find(ANY, 1, true), loc .. ": " .. text)
			end
			ok(dee:find("Dee Ward", 1, true), loc .. ": " .. dee)
			-- the driver's own text, made from Wuber's words: sent by a client of that language, and by an English one
			DR.char() DR.db.templates[kind] = own[kind]
			local mine = DR.Text(kind, row(DEE))
			ok(mine:find("Dee Ward", 1, true) or #mine >= DR.TEXT_MAX - 3, loc .. ", own text: " .. mine)
			ok(not mine:find(any, 1, true), loc .. ", own text: " .. mine)
			DR.db.templates[kind] = nil
		end
		T.clean(w)
		local w2, _, EN = scene({ crew = { { BEA, "ROGUE" }, { DEE, "WARLOCK" } } })
		EN.db.templates.pay = own.pay
		ok(EN.Text("pay", row(DEE)):find("Dee Ward", 1, true), loc .. " text on an English client: " .. EN.Text("pay", row(DEE)))
		-- "me" is an English word there: the speaker's name instead
		local me = EN.Text("pay", row(ANA))
		ok(me:find("Ana Smith", 1, true) and not me:find(" me[%s%.]"), loc .. " text on an English client, the speaker: " .. me)
		T.clean(w2)
	end
end)

test("296 whisper payee: a German driver: German words, English with the switch, and a name instead of me across the two", function()
	local w, _, DR = scene({ locale = "deDE", crew = CLICKER })
	eq(DR.Text("pay", row(ANA)), "Danke fürs Mitfahren mit Ana Smith! Bitte eröffne einen Handel mit mir und tippe 50s.", "German")
	DR.opts().writeEnglish = true
	eq(DR.Text("pay", row(ANA)), "Thanks for riding Ana Smith! Please open a trade with me and type 50s.", "written in English")
	DR.db.templates.pay = "Hallo {name}, handel bitte mit einem von uns ({price}). Danke, keinem von uns eilt es!"
	eq(DR.Text("pay", row(ANA)), "Hallo Dan, handel bitte mit Ana Smith (50s). Danke, keinem von uns eilt es!", "a German text, though Wuber writes English")
	DR.opts().writeEnglish = nil
	eq(DR.Text("pay", row(ANA)), "Hallo Dan, handel bitte mit mir (50s). Danke, keinem von uns eilt es!", "and in German")
	DR.db.templates.pay = "Hi {name}, trade any of us {price}"
	eq(DR.Text("pay", row(ANA)), "Hi Dan, trade Ana Smith 50s", "an English text on a German client")
	T.clean(w)
end)

test("296 whisper payee: a long name never pushes a message over its length: the first name is used", function()
	local LONG = "Bartholomeus Wolfeschlegel"
	local w, _, DR = scene({ crew = { { BEA, "ROGUE" }, { LONG, "WARLOCK" } } })
	local text = "Hi {name}, " .. string.rep("please ", 22) .. "trade any of us {price} end"
	DR.db.templates.pay = text
	local plain = "Hi Dan, " .. string.rep("please ", 22) .. "trade Bartholomeus 50s end"
	ok(#plain <= DR.TEXT_MAX and #plain + #" Wolfeschlegel" > DR.TEXT_MAX, "setup: " .. #plain)
	eq(DR.Text("pay", row(LONG)), plain, "the first name, and nothing cut off")
	DR.db.templates.pay = nil
	for _, kind in ipairs({ "greet", "pay" }) do ok(#DR.Text(kind, row(LONG)) <= DR.TEXT_MAX, kind) end
	T.clean(w)
end)

test("296 whisper payee: hide names: the whisper keeps the real name, and the editor's preview shows nobody of the crew", function()
	local w, a, DR = scene({ crew = { { BEA, "ROGUE" }, { DEE, "WARLOCK" } } })
	a.W.db.streamHide = true
	eq(a.W.StreamOn(), true, "setup: names are hidden")
	eq(DR.Text("pay", row(DEE)), "Thanks for riding Ana Smith! Please open a trade with Dee Ward and type 50s.", "sent with the real name")
	ok(DR.Text("pay", row(DEE), DR.TEMPLATES.pay):find(ANY, 1, true), "the preview")
	T.clean(w)
end)

test("296 whisper payee: the greeting that goes out to a rider without Wuber says me", function()
	local w, a, DR = scene({ crew = CLICKER })
	ok(DR.SetOpen(true), "setup: open")
	w:advance(2)
	w:addBot(DAN, { spot = "Orgrimmar" })
	w:botWhisper(DAN, a, "summon pls")
	w:advance(3)
	local c = DR.Find(DAN)
	ok(c, "setup: Dan is listed")
	DR.SetLineOn("greet", true)
	a.W.Fire("DRIVE_RITUAL", c.name, "c", { key = c.key, mine = true })
	w:advance(1)
	local got = {}
	for _, x in ipairs(w:whispersTo(DAN)) do if x.text:find("summoning you to", 1, true) then got[#got + 1] = x.text end end
	eq(#got, 1, "one greeting")
	ok(got[1]:find("please open a trade with me when you land.", 1, true), got[1])
	T.clean(w)
end)
