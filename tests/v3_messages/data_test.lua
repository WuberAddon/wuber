-- Version 3, UI.Driver.Messages: what the Messages page and the Blocked list say, and what their acts do. The window is never
-- built here. The preview is compared with the line the engine really sends. Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function has(text, part, what) ok(type(text) == "string" and text:find(part, 1, true), (what or part) .. ": " .. tostring(text)) end

local function driver(o)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W = a.W
	W.db.advanced = not (o and o.simple)
	local Mod, toasts = W.Mod("UI.Driver.Messages"), {}
	W.UI.Toast = function(text) toasts[#toasts + 1] = text end
	W.UI.UndoToast = function(text, undo) toasts[#toasts + 1], toasts.undo = text, undo end
	return w, a, W, W.Drive, Mod, toasts
end
local function open(w, Mod, kind, wide)
	Mod.Acts.open({ kind = kind, wide = wide })
	w:advance(1)
	return Mod.page
end
local function data(Mod) return Mod.Data({ view = "messages", page = Mod.page }) end
local function save(Mod, text)
	Mod.Acts.typed(text)
	return Mod.Acts.save({ kind = Mod.page.kind, text = text })
end

test("v3 messages data: the list has every message once, in the order the engine knows, each with a picture and its words", function()
	local w, _, W, DR, Mod = driver()
	open(w, Mod)
	local d = data(Mod)
	eq(d.title, "Messages") eq(d.editor, nil, "narrow: the list alone") eq(#d.groups, 5)
	local seen, n = {}, 0
	for _, g in ipairs(d.groups) do
		for _, it in ipairs(g.rows) do
			ok(not seen[it.id], it.id .. " twice")
			ok(DR.TEMPLATES[it.id], it.id .. " is a message")
			ok(W.Theme.ATLAS[it.icon], it.id .. " has a picture")
			has(it.tip(), "Click to change it.") has(it.tip(), (Mod.Preview(it.id)), it.id)
			eq(it.picked, false)
			seen[it.id], n = true, n + 1
		end
	end
	eq(n, #DR.TEMPLATE_ORDER)
	local again = data(Mod)
	eq(again.groups[1].rows[1].title, "Greeting")
	T.clean(w)
end)

test("v3 messages data: the editor opens with the driver's own words, or with Wuber's", function()
	local w, _, _, DR, Mod = driver()
	DR.SetTemplate("thanks", "Cheers {name}, see you!")
	local p = open(w, Mod, "thanks")
	eq(p.text, "Cheers {name}, see you!") eq(p.load, p.text)
	local e = data(Mod).editor
	eq(e.title, "Thanks") eq(e.when, "Sent when they have paid.")
	eq(e.preview, "Cheers Dan, see you!") eq(e.count, "20 / 190") eq(e.full, false) eq(e.why, nil) eq(e.save.off, nil)
	eq(#e.chips, #DR.PLACEHOLDERS) eq(e.chips[1].label, "{name}") has(e.chips[1].tip(), "The rider's name. For example: Dan.")
	eq(e.auto, nil, "no switch: it never goes by itself")
	p = open(w, Mod, "busy")
	eq(p.text, DR.TEMPLATES.busy)
	T.clean(w)
end)

test("v3 messages data: every preview is the line the engine writes, with Wuber's words and with the driver's own", function()
	local w, _, W, DR, Mod = driver()
	for _, kind in ipairs(DR.TEMPLATE_ORDER) do
		if kind ~= "advert" then
			local price = DR.EffectivePrice()
			local c = { name = "Dan Rider", key = "dan rider", price = price, state = "arrived", reason = "you left without paying last time",
				summoner = W.Me(), paid = kind == "tip" and math.floor(price * 1.2) or kind == "short" and math.floor(price * 0.6) or price }
			eq((Mod.Preview(kind)), DR.Text(kind, c), kind .. ", Wuber's words")
			local own = "Hey {name},   {service} here: {price} to {dest}, ask {payto}"
			local before = Mod.Preview(kind, own)
			ok(DR.SetTemplate(kind, own))
			eq(before, DR.Text(kind, c), kind .. ", own words, before they were saved")
		end
	end
	T.clean(w)
end)

test("v3 messages data: a crew mate who gets the gold is named in the preview, as in the whisper", function()
	local w, _, W, DR, Mod = driver()
	local payee = DR.PayeeKey
	DR.PayeeKey = function() return "bea jones" end
	local line = Mod.Preview("pay")
	has(line, "Bea") eq(line, DR.Text("pay", { name = "Dan Rider", key = "dan rider", price = DR.EffectivePrice(), paid = DR.EffectivePrice() }))
	eq((Mod.Preview("pay", "Pay {name}")), "Pay Dan", "the driver's own words go out as written")
	-- (3.0.0) the box has the words that go out, so there is nothing to explain; Wuber's other words in it do need the line
	open(w, Mod, "pay")
	eq(Mod.page.text, DR.PAYTO_TEMPLATES.pay, "the box") eq(data(Mod).editor.preview, line) eq(data(Mod).editor.payee, nil)
	Mod.Acts.typed(DR.TEMPLATES.pay)
	eq(data(Mod).editor.payee, "Bea takes the gold, so Wuber uses its own words.")
	W.db.streamHide = true
	Mod.Acts.typed(DR.TEMPLATES.pay)
	local hidden = data(Mod).editor.payee
	ok(hidden and not hidden:find("Bea", 1, true), "Streaming: hide names holds for this line too: " .. tostring(hidden))
	eq(hidden, W.Lf("%s takes the gold, so Wuber uses its own words.", DR.ShortShown("bea jones")))
	W.db.streamHide = nil
	Mod.Acts.typed("Pay {name}")
	eq(data(Mod).editor.payee, nil, "not beside the driver's own words: they go out as written")
	DR.PayeeKey = payee
	open(w, Mod, "pay")
	eq(data(Mod).editor.payee, nil, "nor when the gold is my own")
	T.clean(w)
end)

test("v3 messages data: the advert's preview is the line a click on Advertise posts, tag and all", function()
	local w, _, W, DR, Mod = driver()
	local function posted() return (W.AdvertOwnText(DR.AdvertText())) end
	local p = open(w, Mod, "advert")
	local e = data(Mod).editor
	eq(e.when, "Sent in public chat when you click Advertise. Wuber adds [Wuber] in front.")
	eq(e.preview, posted(), "Wuber's own line") eq(p.text, DR.DefaultAdvertLine())
	eq(e.why, nil, "Wuber's own line is never refused") eq(e.save.off, nil)
	eq(e.box.bytes, 200) has(e.note, "Typing your own adverts in Trade?")
	eq((Mod.Preview("advert", "   ")), posted(), "an emptied box goes back to Wuber's line")
	local own = "{service}: summons to {dest} for {price}, ask {name}"
	local before = Mod.Preview("advert", own)
	ok(DR.SetTemplate("advert", own))
	eq(before, posted(), "own words: nobody is meant, so {name} is empty, as in chat")
	has(before, "[Wuber] ")
	-- WUBER HOUR: the engine posts its own line whatever the driver wrote, and the page says so
	eq(data(Mod).editor.hour, nil)
	local active = DR.WuberHourActive
	DR.WuberHourActive = function() return true end
	open(w, Mod, "advert")
	eq(data(Mod).editor.hour, "During WUBER HOUR Wuber posts its own line instead of yours.")
	eq(Mod.page.text, own, "the driver's own line is still in the box")
	DR.WuberHourActive = active
	T.clean(w)
end)

test("v3 messages data: too long, refused by the spam check, and refused by Save", function()
	local w, _, _, DR, Mod, toasts = driver()
	open(w, Mod, "greet")
	Mod.Acts.typed("gold at www.example.com")
	local e = data(Mod).editor
	has(e.why, "The spam check would refuse this (it has ") ok(not e.why:find("(link)", 1, true), "a sentence, not the engine's word")
	eq(e.save.off, e.why, "Save says why")
	local long = ("summon time "):rep(17)
	Mod.Acts.typed(long)
	e = data(Mod).editor
	eq(e.count, #long - 1 .. " / 190") eq(e.full, true) eq(e.why, nil)
	local fine, why = save(Mod, long)
	eq(fine, false) eq(why, "refused") eq(DR.db.templates.greet, nil, "nothing saved") eq(#toasts, 0)
	has(data(Mod).editor.why, "Not saved: it is ")
	eq(Mod.page.text, long, "the words stay in the box")
	Mod.Acts.typed("short")
	eq(data(Mod).editor.why, nil, "other words: the old answer is gone")
	T.clean(w)
end)

test("v3 messages data: only three messages have a switch; it is off, and a click turns on what was drawn", function()
	local w, _, W, DR, Mod = driver()
	local n = 0
	for _, kind in ipairs(DR.TEMPLATE_ORDER) do
		open(w, Mod, kind)
		local auto = data(Mod).editor.auto
		if auto then
			n = n + 1
			eq(auto.switch.on, false, kind) eq(auto.switch.arg.kind, kind) eq(auto.switch.arg.on, true)
			eq(DR.LineOn(kind), false, "looking turns nothing on")
			eq(Mod.Acts.byItself({ kind = kind == "greet" and "pay" or "greet", on = true }), false, "another message's switch")
			eq(DR.LineOn("greet") or DR.LineOn("pay") or DR.LineOn("next"), false)
			ok(Mod.Acts.byItself(auto.switch.arg)) eq(DR.LineOn(kind), true)
			auto = data(Mod).editor.auto
			eq(auto.switch.on, true)
			ok(Mod.Acts.byItself(auto.switch.arg)) eq(DR.LineOn(kind), false)
		end
	end
	eq(n, #DR.LINE_KINDS)
	T.clean(w)
end)

test("v3 messages acts: Save keeps the words exactly, also long ones with many names in braces", function()
	local w, _, _, DR, Mod, toasts = driver()
	local own = ("{name} {dest} "):rep(17) .. "end" -- 241 letters as written, fewer than 190 as read
	own = own:gsub("{dest}", "{keyword}", 1)
	open(w, Mod, "greet")
	local short = Mod.Preview("greet", own)
	if #short > 190 then own = ("{name} "):rep(33) .. "end" end
	ok(#own > 230, "longer than the old box took")
	ok(save(Mod, own)) eq(DR.db.templates.greet, own) eq(toasts[1], "Saved · your crew uses it too")
	eq(Mod.page.kind, nil, "narrow: back to the list")
	open(w, Mod, "greet")
	eq(Mod.page.load, own, "the box gets every letter")
	ok(save(Mod, own)) eq(DR.db.templates.greet, own, "saved again: the same words")
	ok(data(Mod))
	T.clean(w)
end)

test("v3 messages acts: opening, looking and going back change no saved word", function()
	local w, _, _, DR, Mod = driver()
	DR.SetTemplate("thanks", "Cheers {name}")
	DR.SetTemplate("advert", "Summons here, {price}")
	for _, kind in ipairs(DR.TEMPLATE_ORDER) do
		open(w, Mod, kind)
		Mod.Acts.typed("half a sen")
		data(Mod)
		Mod.Acts.place(true) Mod.Acts.place(false)
		eq(Mod.page.text, "half a sen", "the window's width leaves the words alone")
		eq(Mod.page.kind, kind)
		Mod.Acts.back()
	end
	eq(DR.db.templates.thanks, "Cheers {name}") eq(DR.db.templates.advert, "Summons here, {price}")
	local n = 0
	for _ in pairs(DR.db.templates) do n = n + 1 end
	eq(n, 2)
	T.clean(w)
end)

test("v3 messages acts: Wuber's advert saved untouched stays Wuber's, also when the fare changed while the page was open", function()
	local w, _, W, DR, Mod = driver()
	open(w, Mod, "advert")
	local shown = Mod.page.text
	W.Char().price = 23000
	ok(DR.DefaultAdvertLine() ~= shown, "the line has another fare now")
	ok(Mod.Acts.save({ kind = "advert", text = shown }))
	eq(DR.db.templates.advert, nil, "the old fare is not frozen into the driver's own line")
	-- typed back to Wuber's line by hand: it is Wuber's again
	DR.SetTemplate("advert", "Summons here")
	open(w, Mod, "advert")
	ok(save(Mod, DR.DefaultAdvertLine())) eq(DR.db.templates.advert, nil)
	T.clean(w)
end)

test("v3 messages acts: Reset gives Wuber's words back, and Undo the driver's own, letter for letter", function()
	local w, _, _, DR, Mod, toasts = driver()
	local own = "Cheers {name}, mind the {dest} guards"
	DR.SetTemplate("thanks", own)
	open(w, Mod, "thanks")
	ok(Mod.Acts.reset("thanks"))
	eq(DR.db.templates.thanks, nil) eq(toasts[1], "Back to Wuber's own words") eq(Mod.page.load, DR.TEMPLATES.thanks)
	toasts.undo()
	eq(DR.db.templates.thanks, own) eq(Mod.page.load, own, "the box shows them again")
	-- newer words are never overwritten by an old Undo, and what is being typed stays
	Mod.Acts.reset("thanks")
	Mod.Acts.typed("new wor")
	local undo = toasts.undo
	undo()
	eq(DR.db.templates.thanks, own) eq(Mod.page.text, "new wor")
	Mod.Acts.reset("thanks")
	DR.SetTemplate("thanks", "Newer")
	toasts.undo()
	eq(DR.db.templates.thanks, "Newer")
	T.clean(w)
end)

test("v3 messages acts: the second click of a double click does nothing on the page that came under the mouse", function()
	local w, _, _, DR, Mod = driver()
	DR.SetTemplate("greet", "Mine") DR.SetTemplate("pay", "Mine too")
	open(w, Mod)
	ok(Mod.Acts.pick("greet"))
	w:advance(0.2)
	eq(Mod.TooSoon(), true)
	eq(Mod.Acts.reset("greet"), false) eq(Mod.Acts.byItself({ kind = "greet", on = true }), false)
	eq(Mod.Acts.save({ kind = "greet", text = "x" }), false)
	eq(DR.db.templates.greet, "Mine") eq(DR.LineOn("greet"), false)
	w:advance(0.5)
	eq(Mod.TooSoon(), false)
	ok(Mod.Acts.save({ kind = "greet", text = "Mine still" }))
	w:advance(0.2)
	eq(Mod.Acts.pick("pay"), false, "the list came back under the mouse")
	eq(Mod.page.kind, nil)
	-- a Save that was drawn for another message is not this one's
	w:advance(1)
	Mod.Acts.pick("pay") w:advance(1)
	eq(Mod.Acts.save({ kind = "greet", text = "wrong" }), false)
	eq(DR.db.templates.pay, "Mine too") eq(DR.db.templates.greet, "Mine still")
	T.clean(w)
end)

test("v3 messages acts: wide, a message is always open and Save stays on it; Simple leaves the page", function()
	local w, _, W, DR, Mod = driver()
	open(w, Mod, nil, true)
	eq(Mod.page.kind, "greet") eq(data(Mod).groups[1].rows[1].picked, true)
	ok(Mod.Acts.pick("price")) ok(Mod.Acts.pick("offer"), "wide: nothing moves under the mouse, the next pick counts at once")
	eq(Mod.page.kind, "offer")
	ok(save(Mod, "Hop in, {name}")) eq(Mod.page.kind, "offer") eq(Mod.page.load, "Hop in, {name}")
	w:advance(1)
	local went
	W.Driver.ShowScreen = function(name) went = name return true end
	Mod.Acts.back() eq(went, "console")
	W.db.advanced, went = false, nil
	open(w, Mod, "advert")
	ok(save(Mod, "Summons, {price}")) eq(went, "console")
	went = nil
	open(w, Mod, "advert")
	Mod.Acts.back() eq(went, "console", "Simple: never the list")
	T.clean(w)
end)

test("v3 messages acts: a crew member's Save says nothing about the crew", function()
	local w, _, _, DR, Mod, toasts = driver()
	local char = DR.char
	DR.char = function() return setmetatable({ captain = "bea jones" }, { __index = char() }) end
	open(w, Mod, "thanks")
	save(Mod, "Ta {name}")
	eq(toasts[1], "Saved")
	DR.char = char
	T.clean(w)
end)

test("v3 blocked data: nobody, both notes, a search without a hit", function()
	local w, _, _, DR, Mod = driver()
	local d = Mod.Data({ view = "blocked" })
	eq(d.title, "Blocked") eq(d.count, nil) eq(#d.rows, 0) eq(d.none, nil) eq(d.empty.title, "Nobody blocked")
	has(d.empty.text, "Riders who leave without paying are blocked by themselves.")
	DR.SetOpt("autoBlock", false)
	has(Mod.Data({ view = "blocked", query = " " }, d).empty.text, "that switch is off in Settings.")
	d = Mod.Data({ view = "blocked", query = "zed" }, d)
	eq(d.none, "Nobody by that name.") eq(d.empty, nil) eq(d.count, " ", "no count, and the header keeps its height while a player types")
	T.clean(w)
end)

test("v3 blocked data: newest first, with reason and date; Unblock takes the one that was drawn, and no second one at once", function()
	local w, a, _, DR, Mod, toasts = driver()
	local now = a.env.time()
	DR.db.blocklist["dan rider"] = { reason = "didn't pay", at = now - 200000 }
	DR.db.blocklist["eve night"] = { reason = "", at = now - 100 }
	DR.db.blocklist["cal brown"] = { reason = "blocked by hand", at = now - 90000 }
	local d = Mod.Data({ view = "blocked" })
	eq(d.count, "3 players")
	eq(d.rows[1].title, "Eve Night") eq(d.rows[2].title, "Cal Brown") eq(d.rows[3].title, "Dan Rider")
	has(d.rows[1].sub, "blocked · ") eq(d.rows[1].tip, "Blocked: no reason given")
	local again = Mod.Data({ view = "blocked" })
	for i, r in ipairs(again.rows) do
		eq(r.sub, d.rows[i].sub, "the second look says the same")
		ok(not r.sub:find("%d%d%d"), "a date a player can read: " .. r.sub)
	end
	has(d.rows[3].sub, "didn't pay · ") eq(d.rows[3].tip, "Blocked: didn't pay")
	local eve = d.rows[1].offer.arg
	ok(Mod.Acts.unblock(eve)) eq(toasts[1], "Eve Night can ride with you again")
	eq(DR.BlockEntry("eve night"), nil)
	d = Mod.Data({ view = "blocked" }, d)
	eq(d.rows[1].id, "cal brown", "the next one stands there now")
	w:advance(0.2)
	eq(Mod.Acts.unblock(d.rows[1].offer.arg), false) ok(DR.BlockEntry("cal brown"))
	w:advance(0.5)
	eq(Mod.Acts.unblock(eve), false, "gone already") eq(#toasts, 1)
	ok(Mod.Acts.unblock(d.rows[1].offer.arg)) ok(DR.BlockEntry("dan rider"))
	T.clean(w)
end)
