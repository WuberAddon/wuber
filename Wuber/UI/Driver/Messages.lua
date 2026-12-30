-- Module: UI.Driver.Messages
-- Purpose: the driver's Messages page: the list of what Wuber says for a driver, and the editor of one message with a preview that is
--   the line as it will go out; and the Blocked list. In the wide window the list stays in the page and the editor stands in a card
--   beside it (D.FOLD.messages). The editors of Greeting, Welcome, please pay and You're next hold the switch that sends the message
--   by itself (Drive.AutoLines). Simple: four lines as the rider reads them, a click types in one, and it saves itself; the rest
--   stands behind "More messages".
-- API: UI.ADVERT_TIP, D.screens.messages, D.screens.blocked, D.FOLD.messages; version 3: Mod.Data, Mod.Acts, Mod.page, Mod.Words,
--   Mod.Preview, Mod.TooSoon
-- Internals: Mod.OnClick; Mod.Redraw, Mod.ListAt (set by the page: an act asks for them)
-- Uses: UI.Driver.Screens
-- Later: UI.Driver.Console (D.ShowScreen, D.Refresh, D.CurrentScreen, run time), Theme.Stack, Theme.Forms, UI.Window (UI.Page)
-- Events: On GLOBAL_MOUSE_DOWN (Simple: a click beside the page is the end of the typing)
-- Standalone: no
-- Test: tests/v3_messages/easy_test.lua, tests/v3_messages/data_test.lua, tests/v3_messages/page_test.lua, tests/ui/driver/messages_test.lua
-- From: UI_Drive.lua 1121-1457 (Wuber 2.2.1); drawn anew in 3.0.0
--
local _, W = ...
local Mod = W.Module("UI.Driver.Messages", { "UI.Driver.Screens" })
local ScreensMod = W.Mod("UI.Driver.Screens")
local nameOf, st, toast = ScreensMod.nameOf, ScreensMod.st, ScreensMod.toast
local T, UI = W.Theme, W.UI
local DR, D = W.Drive, W.Driver
local S, N = W.Str, W.Num

-- each message: its name, and when it is sent (after "Sent ")
local MESSAGES = W.LWords(function() return {
	greet = { W.L["Greeting"], W.L["when you start their summon"] },
	price = { W.L["Price"], W.L["when someone asks what it costs"] },
	offer = { W.L["Offer"], W.L["to a buyer in public chat, with the invite"] },
	pay = { W.L["Welcome, please pay"], W.L["when they land"] },
	thanks = { W.L["Thanks"], W.L["when they have paid"] },
	tip = { W.L["Thanks for the tip"], W.L["when they pay more than your price"] },
	short = { W.L["Paid too little"], W.L["when the trade is short"] },
	busy = { W.L["Already in a group"], W.L["when they can't be invited"] },
	refuse = { W.L["Blocked"], W.L["to a blocked player who asks"] },
	-- 2.4: the big button's oops step (Drive.Careful's DR.Oops)
	oops = { W.L["Oops, wrong invite"], W.L["when you undo a wrong invite"] },
	advert = { W.L["My advert line"], W.L["in public chat when you click Advertise"] },
	-- 2.1: stations, summoners without Wuber, raid summons
	where = { W.L["Where to?"], W.L["when we don't know the place"] },
	callsum = { W.L["Ask a summoner"], W.L["chat, to a Warlock without Wuber"] },
	raidsum = { W.L["Raid: summon coming"], W.L["whisper to the raider"] },
	raidclick = { W.L["Raid: click the portal"], W.L["a raid chat line"] },
	-- round 9 (Y1): only when you pick "Get Wuber" for a rider without the app (Drive.Book): the row's pill
	getapp = { W.L["Get Wuber"], W.L["on your next big-button click after you pick it in a rider's Options"] },
	-- 2.4 (the decisions round): sent only by itself, with its switch on (Drive.AutoLines)
	next = { W.L["You're next"], W.L["to the first rider waiting in your line"] },
} end)

-- (the decisions round, the author's yes of 21 Nov 2026 22:28) the three messages that can go by themselves
-- (Drive.AutoLines, DR.LINE_KINDS): each has its own switch in its editor, off until the driver turns it on.
-- { the switch's label, the line under it, the tooltip's text }
local AUTO_WORDS = W.LWords(function() return {
	greet = { W.L["Send the greeting by itself"], W.L["Wuber whispers it to your rider without your click, when you start their summon."],
		W.L["Only to a rider who asked you and is in your group. Skipped when it cannot go, like in combat. Off: your click sends it."] },
	pay = { W.L["Send the pay reminder by itself"], W.L["Wuber whispers it to your rider without your click, 25 seconds after they land, once per ride."],
		W.L["Only to a rider who asked you and is in your group. When it cannot go by itself, for example in combat, it waits for your click as before. Off: your click sends it."] },
	next = { W.L["Send You're next by itself"], W.L["Wuber whispers it without your click to a rider without the app who is first in your line and has waited 10 seconds, once per ride."],
		W.L["Only to a rider who whispered you and waits for room. Skipped when it cannot go, such as in combat. Off: never sent."] },
} end)

W.LWords(function() UI.ADVERT_TIP = W.L["Typing your own adverts in Trade? Put Wuber in them: other Wuber players' addons hear it and add you, so riders find you."] end)

---------------------------------------------------------------------------
-- What the two pages say and offer, as plain data (version 3)
---------------------------------------------------------------------------
--   Mod.Data({ view = "messages", page = Mod.page }, out) -> out
--     title, back, groups = { { id, rows = { { id, title, icon, tip, picked } } } }
--     Simple (page.easy): lines = { { id, title, tip, line } } (the four a driver changes, each as it goes out), more (the button for
--       the other groups; nil once they show), groups: the others
--     editor (nil: the list alone) = { kind, title, when, previewHead, previewTip, preview, payee (why the preview has other
--       words than the box: a crew mate gets the gold), count, full, chipHead, chips, box, why, note, auto (the switch of a message that can go by itself), reset, save }
--   Mod.Data({ view = "blocked", query = }, out) -> out
--     title, count, back, intro, search, rows = { { id, title, who, sub, tip, offer } }, none, empty = { title, text }
--   Mod.page   made by Mod.Acts.open: kind (the message in the editor), text (what stands in the box), was (what stood in it when
--     it was opened), load (words the box must take), wide, refused = { text, why }, at (when the page last turned); easy (Simple),
--     more (the other messages show), direct (it was opened on one message: Back leaves the page), focus (the box takes the keyboard),
--     listAt (where Simple's list stood)
-- Mod.Preview(kind, text) -> the line as it would go out with these words saved, and how long it is by the engine's count.

-- [data]

local ItemAt, CutAfter = UI.ItemAt, UI.CutAfter

-- the list, in the order of a ride: what a driver says before it, about the gold, when it is no; then the public words and the raid's
local GROUPS = {
	{ id = "ride", "greet", "price", "offer", "next" },
	{ id = "gold", "pay", "thanks", "tip", "short" },
	{ id = "no", "busy", "refuse", "oops" },
	{ id = "public", "advert", "where", "getapp" },
	{ id = "raid", "callsum", "raidsum", "raidclick" },
}
local EASY = { "greet", "pay", "thanks", "advert" } -- what Simple shows at once
local isEasy = {}
for _, kind in ipairs(EASY) do isEasy[kind] = true end
local GLYPH = { greet = "summon", price = "question", offer = "chat", next = "clock", pay = "coin", thanks = "heart", tip = "gift",
	short = "coin", busy = "ride", refuse = "lock", oops = "note", advert = "speaker", where = "search", getapp = "phone_glyph",
	callsum = "bell", raidsum = "summon", raidclick = "click" }
-- DR.TemplateSpam's answers as a driver reads them (the engine's own words for a refused Save)
local SPAM = W.LWords(function() return {
	word = W.L["it has a word Wuber doesn't allow (gold selling, links)"],
	digits = W.L["it has a long number in it"],
	link = W.L["it has a web address in it"],
} end)
local BYTES = 255 -- the most of a message that is saved (DR.SetTemplate); of the advert line DR.ADVERT_MAX
local MOST = 100 -- blocked players drawn at once

local function advanced() return type(W.Advanced) ~= "function" or W.Advanced() == true end
local function blank(text) return type(text) ~= "string" or not text:find("%S") end

local function Button(o, label, act, arg, tip)
	o = o or {}
	o.label, o.act, o.arg, o.tip = label, act, arg, tip
	return o
end
local function Arg(o, a, av, b, bv) -- (an offer's own table, filled again)
	local arg = o and o.arg or {}
	arg[a], arg[b] = av, bv
	return arg
end

-- the driver's own words for this message, or nil while Wuber's are in use
local function ownWords(kind)
	local list = type(DR.db) == "table" and DR.db.templates
	local own = type(list) == "table" and list[kind] or nil
	return type(own) == "string" and own ~= "" and own or nil
end

-- The made-up rider every preview is written for. What they paid depends on the message: the fare, more for the tip, less for
-- "Paid too little" (S5). An advert is said to nobody.
local function rider(kind)
	if kind == "advert" then return nil end
	local price = DR.EffectivePrice()
	local paid = kind == "tip" and math.floor(price * 1.2) or kind == "short" and math.floor(price * 0.6) or price
	return { name = "Dan Rider", key = W.L["dan rider"], price = price, paid = paid, state = "arrived",
		reason = W.L["you left without paying last time"], summoner = S(W.Me()) }
end

-- Wuber's own words name who gets the gold as soon as that is known (DR.PAYTO_TEMPLATES, used by DR.Text only when it is given no
-- words): this is its rule.
local function sentWords(kind, c, words)
	return words == DR.TEMPLATES[kind] and DR.OwnTemplate(kind, c) or words
end
-- The advert Simple starts from. Wuber's own line has words that no driver may save ("Selling", DR.TemplateSpam), so one changed letter
-- of it would be refused: it is the same line without them, and the place and the fare in it follow the driver.
local function advertStart()
	local price = DR.EffectivePrice()
	local head, line = W.ADVERT_TAG .. " Selling summons, " .. W.Money(price), S(W.AdvertText("", price)) or ""
	if line:sub(1, #head) ~= head then return DR.TEMPLATES.advert end
	local words = blank(DR.Text("advert", nil, "{dest}")) and "Summons, {price}." or "Summons to {dest}, {price}."
	for sentence in line:sub(#head + 2):gmatch("[^.]+%.") do
		if not DR.TemplateSpam(sentence) then words = words .. sentence end
	end
	return words
end
local function easyPage() return Mod.page ~= nil and Mod.page.easy == true end

-- Wuber's words for it as the box shows them: the ones that go out now, so for who gets the gold, and in the language they are
-- sent in. English where the translation is too long to be sent, or has a word that Save refuses (Portuguese "com": nobody could
-- change a letter of it). The advert's are the line it really posts, place and fare filled in (3045 answer 4).
local function wuberWords(kind)
	if kind == "advert" then
		if easyPage() then return advertStart() end
		local line = S(DR.DefaultAdvertLine())
		if line and line ~= "" then return line end
	end
	if not DR.TEMPLATES[kind] then return "" end
	local c = rider(kind)
	local words = sentWords(kind, c, DR.TEMPLATES[kind])
	if kind == "advert" or DR.WritesEnglish() then return words end
	local own = S(W.L[words])
	if not own or own == words or DR.TemplateSpam(own) then return words end
	return DR.Text(kind, c, own) == DR.Text(kind, c, words) and own or words
end

function Mod.Words(kind) return ownWords(kind) or wuberWords(kind) end

-- the draft DR.Text gets for these words: Wuber's own go by their English, which the engine knows them by
local function draft(kind, text)
	return (blank(text) or text == wuberWords(kind)) and DR.TEMPLATES[kind] or W.Clean(text, BYTES)
end

-- the line that says why the preview has other words than the box: "Bea takes the gold, so Wuber uses its own words.", or nil
local function payeeNote(kind, text)
	if kind == "advert" or text == wuberWords(kind) then return nil end
	local c, words = rider(kind), draft(kind, text)
	if sentWords(kind, c, words) == words then return nil end
	-- (the driver by name too: "me takes the gold" is no sentence)
	local payee = DR.PayeeKey(c, kind)
	local who = (payee == W.myKey or W.StreamOn()) and DR.ShortShown(payee) -- (Streaming: hide names holds for the crew's too)
	return W.Lf("%s takes the gold, so Wuber uses its own words.", who or payee == W.myKey and W.Me() or DR.Text(kind, c, "{payto}"))
end

function Mod.Preview(kind, text)
	local c = rider(kind)
	if kind == "advert" then
		if text == nil then text = ownWords(kind) end
		local own = not blank(text) and W.Clean(text, DR.ADVERT_MAX) or nil
		local usual = S(DR.DefaultAdvertLine())
		local line = own and own ~= DR.TEMPLATES.advert and DR.Text(kind, nil, own) or usual and usual ~= "" and usual or DR.TEMPLATES.advert
		return W.AdvertOwnText(line) or W.ADVERT_TAG .. " " .. line, #line
	end
	if text == nil then text = Mod.Words(kind) end
	-- (HUNT-75) an emptied box: Save goes back to Wuber's words
	local line = DR.Text(kind, c, sentWords(kind, c, draft(kind, text)))
	return line, #line
end

-- Wuber's own words, not touched: they stay Wuber's (the place or the fare in its advert may have changed since the box was filled), and
-- they may say "Selling", which the spam check takes from nobody else.
local function untouched(page, text)
	return text == wuberWords(page.kind) or text == page.was and not ownWords(page.kind)
end

-- why these words can't be saved, or nil
local function refusal(kind, text)
	local why = DR.TemplateSpam(text)
	if not why and kind == "advert" then
		local line, bad, reason = W.AdvertOwnText(DR.Text(kind, nil, W.Clean(text, DR.ADVERT_MAX)))
		if not line and bad == "spam" then why = reason or "word" end
	end
	return why and W.Lf("The spam check would refuse this (%s). Change the words.", SPAM[why] or W.L["the spam filter refused it"]) or nil
end

-- the names in braces a driver can put in, and what each becomes
local CHIP = W.LWords(function() return {
	name = W.L["The rider's name"], price = W.L["Your price"], dest = W.L["Where you summon to"], service = W.L["The name riders see"],
	guild = W.L["Your guild's name"], keyword = W.L["The word riders whisper"], paid = W.L["What they paid"], due = W.L["What they still owe"],
	reason = W.L["Why they're blocked"], payto = W.L["Who they trade the gold to"], places = W.L["Every place your crew summons to"],
	summoner = W.L["The Warlock who summons them"], caster = W.L["Who summons"],
} end)
local function chipTip(kind, id)
	local becomes = S(DR.Text(kind, rider(kind), "{" .. id .. "}"))
	if becomes and becomes ~= "" then
		return W.Lf("%s. For example: %s.\nClick to put it where the cursor is.", CHIP[id] or id, becomes)
	end
	return W.Lf("%s.\nClick to put it where the cursor is.", CHIP[id] or id)
end

-- The box of Simple holds the line as the rider reads it. What Wuber fills in (a name, the fare, the place) stands there as real words
-- in the look's colour, and each is one piece: a letter taken from it takes the whole piece, so none can be broken, and no code is
-- to be learned. Saved, sent and given to Advanced are the words with their {places}, as always.
-- said = { kind, most, bytes (the most the rider reads, the most that is saved), plain (what stands there), pieces = { { id, a, b } }
-- (its letters are a + 1 to b), raw (plain with its colours, as the box has it) }

local function guildOnce(words) return (words:gsub("<{guild}>", "{guild}")) end -- (one pair of brackets, as the engine writes it)
-- words with {places} -> what stands in the box, and its pieces. A place that is empty now (no guild) keeps its code: it could not be seen
local function spell(kind, words)
	local plain, pieces, at, c = "", {}, 1, rider(kind)
	words = guildOnce(words)
	while true do
		local a, b, id = words:find("{(%a+)}", at)
		if not a then return plain .. words:sub(at), pieces end
		plain = plain .. words:sub(at, a - 1)
		local value = CHIP[id] and S(DR.Text(kind, c, "{" .. id .. "}"))
		if blank(value) then value = words:sub(a, b) end
		if CHIP[id] then pieces[#pieces + 1] = { id = id, a = #plain, b = #plain + #value } end
		plain, at = plain .. value, b + 1
	end
end
-- and back: the words with their {places}, up to the letter `upto` (nil: all)
local function unspell(plain, pieces, upto)
	local words, at = "", 0
	upto = upto or #plain
	for _, p in ipairs(pieces) do
		if p.b > upto then break end
		words, at = words .. plain:sub(at + 1, p.a) .. "{" .. p.id .. "}", p.b
	end
	return words .. plain:sub(at + 1, upto)
end
local function bare(raw) return (W.NoCodes(raw):gsub("|", ""):gsub("[\r\n\t]", " ")) end -- (a link dropped in keeps the words it shows)

local function inLetter(text, at) -- is this byte the rest of a letter
	local b = text:byte(at)
	return b ~= nil and b >= 128 and b < 192
end
-- what a player did to it: the letters from + 1 to `to` of what stood there are `put` now. From the cursor on nothing changed.
local function change(was, now, cursor)
	local tail, most = 0, math.min(#was, #now - (cursor or 0))
	while tail < most and was:byte(#was - tail) == now:byte(#now - tail) do tail = tail + 1 end
	while tail > 0 and inLetter(now, #now - tail + 1) do tail = tail - 1 end
	local from, room = 0, math.min(#was, #now) - tail
	while from < room and was:byte(from + 1) == now:byte(from + 1) do from = from + 1 end
	while from > 0 and (inLetter(was, from + 1) or inLetter(now, from + 1)) do from = from - 1 end
	return from, #was - tail, now:sub(from + 1, #now - tail)
end
-- said after that: a piece that lost a letter goes whole, letters typed into one go behind it, and what is too long is not taken.
-- -> where the cursor stands
local function retype(said, now, cursor, damaged)
	local was, pieces = said.plain, said.pieces
	local from, to, put = change(was, now, cursor)
	if damaged and now == was then -- (the backspace took the colour's end, not a letter: it was meant for the piece)
		for _, p in ipairs(pieces) do if p.b == cursor or p.a == cursor then from, to = p.a, p.b break end end
	end
	for _, p in ipairs(pieces) do
		if from == to and from > p.a and from < p.b then
			from, to = p.b, p.b
		elseif from < p.b and to > p.a then
			from, to = math.min(from, p.a), math.max(to, p.b)
		end
	end
	local function join()
		local kept, by = {}, #put - (to - from)
		for _, p in ipairs(pieces) do
			if p.b <= from then kept[#kept + 1] = p
			elseif p.a >= to then kept[#kept + 1] = { id = p.id, a = p.a + by, b = p.b + by } end
		end
		return was:sub(1, from) .. put .. was:sub(to + 1), kept
	end
	local plain, kept = join()
	local over = math.max(#plain - said.most, #unspell(plain, kept) - said.bytes)
	if over > 0 and #plain > #was then
		local n = math.max(0, #put - over)
		while n > 0 and inLetter(put, n + 1) do n = n - 1 end
		put = put:sub(1, n)
		plain, kept = join()
	end
	-- (a {place} somebody typed letter by letter becomes its word here)
	local left = unspell(plain, kept, from + #put)
	said.plain, said.pieces = spell(said.kind, unspell(plain, kept))
	return #(spell(said.kind, left))
end

-- The switch of a message that can go by itself (Drive.AutoLines): off until the driver turns it on.
local function autoData(it, kind)
	local words = AUTO_WORDS[kind]
	if not words then return nil end
	it = it or {}
	local on = DR.LineOn(kind) == true
	it.title, it.sub, it.tip = words[1], words[2], words[3]
	it.switch = Button(it.switch, words[1], "byItself", Arg(it.switch, "kind", kind, "on", not on), words[3])
	it.switch.on = on
	return it
end

-- what Simple offers for a line, by the word on the button: the rider's name (an advert is said to nobody), the fare, the place
local EASY_CHIPS = { "name", "price", "dest" }
local EASY_LABEL = W.LWords(function() return { name = W.L["+ Name"], price = W.L["+ Price"], paid = W.L["+ Price"], dest = W.L["+ Place"] } end)
-- (an advert has no rider: these would post nothing there, or "free" for a price)
local ABOUT_RIDER = { name = true, paid = true, due = true, reason = true, payto = true, summoner = true, caster = true }
local function chipsData(chips, kind, easy)
	local n = 0
	for _, id in ipairs(easy and EASY_CHIPS or DR.PLACEHOLDERS) do
		if easy and id == "price" and (kind == "thanks" or kind == "tip") then id = "paid" end -- (a thanks says what they gave)
		if not (kind == "advert" and ABOUT_RIDER[id]) then
			n = n + 1
			local chip = ItemAt(chips, n, id)
			if chip.kind ~= kind or chip.easy ~= easy then
				chip.kind, chip.easy, chip.code = kind, easy, "{" .. id .. "}"
				chip.label = easy and EASY_LABEL[id] or chip.code
				chip.tip = function() return chipTip(kind, id) end
			end
		end
	end
	CutAfter(chips, n)
end

local function editorData(e, page)
	e = e or { box = {}, chips = {} }
	local kind, text, easy = page.kind, page.text or "", page.easy == true
	e.easy = easy
	local m = MESSAGES[kind]
	e.kind, e.title = kind, m[1]
	e.when = kind == "advert" and W.Lf("Sent %s. Wuber adds %s in front.", m[2], W.ADVERT_TAG) or W.Lf("Sent %s.", m[2])
	local size
	e.previewHead = W.L["As the rider reads it"]
	e.previewTitle, e.previewTip = W.L["Preview"], W.L["Exactly what Wuber whispers, here for a made-up rider called Dan."]
	-- (the crew or the language changed since the box was filled: not touched is still Wuber's, and Save keeps it so)
	local said = kind ~= "advert" and untouched(page, text) and "" or text
	e.preview, size = Mod.Preview(kind, said)
	local most = kind == "advert" and DR.ADVERT_MAX or DR.TEXT_MAX
	e.count, e.full = size .. " / " .. most, size >= most - 20
	e.box.title = W.L["Your message"]
	e.box.tip = W.L["Type it as you'd say it. Click a chip below to put in the rider's name, your price and so on."]
	e.box.bytes, e.box.most = kind == "advert" and DR.ADVERT_MAX or BYTES, most
	e.chipHead = W.L["Click to add"]
	chipsData(e.chips, kind, easy)
	e.chipMost = #DR.PLACEHOLDERS
	local bad = not (blank(text) or untouched(page, text)) and refusal(kind, text) or nil
	local refused = page.refused
	e.why = bad or refused and refused.text == text and W.Lf("Not saved: %s", refused.why) or nil
	e.payee, e.note, e.hour = payeeNote(kind, text == wuberWords(kind) and text or said), nil, nil
	if kind == "advert" then
		e.note = UI.ADVERT_TIP
		-- (DR.AdvertText: at WUBER HOUR Wuber's own line goes out, whatever the driver wrote)
		if DR.WuberHourActive() == true and not blank(text) and not untouched(page, text) then
			e.hour = W.L["During WUBER HOUR Wuber posts its own line instead of yours."]
		end
	end
	e.auto = autoData(e.auto, kind)
	e.reset = Button(e.reset, W.L["Reset to default"], "reset", kind,
		W.L["Puts back Wuber's own wording for this message (your crew gets it too if you lead the crew)."])
	e.save = e.save or {}
	e.save.label, e.save.off = W.L["Save"], bad
	e.save.tip = W.L["Uses this message from now on. If you lead the crew, every window of your crew uses it too."]
	e.colours = nil
	if easy then
		-- one box, which is the line itself: no second one above it, no count while there is room, no switch that is off
		e.previewHead, e.box.title, e.chipHead, e.note = nil, nil, nil, nil
		e.count = e.full and e.count or nil
		e.auto = e.auto and e.auto.switch.on and e.auto or nil
		e.colours = text:find("{%a+}") and W.L["The coloured words fill themselves in."] or nil
		e.reset.label = W.L["Back to the usual words"]
		e.reset.gone = not ownWords(kind) and (blank(text) or untouched(page, text))
		e.save.label = W.L["Done"]
	else
		e.reset.gone = nil
	end
	return e
end

-- the four lines of Simple, each as it goes out now
local function linesData(lines)
	lines = lines or {}
	for i, kind in ipairs(EASY) do
		local it, m = ItemAt(lines, i, kind), MESSAGES[kind]
		it.title, it.line = m[1], (Mod.Preview(kind))
		it.tip = kind == "advert" and W.L["The public line the Advertise button posts. Change its words here."] or W.Lf("Sent %s.", m[2])
	end
	return lines
end

local function messagesData(out, page)
	out.title = W.L["Messages"]
	out.back = Button(out.back, W.L["Back"], "back", nil, W.L["Back to your driver console."])
	local easy = page.easy == true
	out.easy = easy
	out.lines = easy and linesData(out.lines) or nil
	out.more = easy and not page.more and Button(out.more, W.L["More messages"], "more") or nil
	out.groups = out.groups or {}
	for g, kinds in ipairs(GROUPS) do
		local group, n = ItemAt(out.groups, g, kinds.id), 0
		group.rows = group.rows or {}
		for _, kind in ipairs(kinds) do
			if not (easy and isEasy[kind]) then
				n = n + 1
				local it, m = ItemAt(group.rows, n, kind), MESSAGES[kind]
				it.title, it.icon = m[1], GLYPH[kind]
				it.tip = it.tip or function()
					return W.Lf("Sent %s. Click to change it.\n\n%s", MESSAGES[kind][2], (Mod.Preview(kind)))
				end
				it.picked = page.wide == true and page.kind == kind
			end
		end
		CutAfter(group.rows, n)
	end
	out.editor = page.kind and editorData(out.editor, page) or nil
	return out
end

local function shownDate(at)
	local n = N(at) or tonumber((S(at) or ""):match("^%d%d%d%d%d%d%d%d%d+$")) -- (DR.BlockEntry keeps a counted date as its digits)
	return n and (W.Locale.ShortDate(n) or date("%d %b", n)) or S(at)
end

-- May the name in the box go on the list? Two letters at least and no digits; nobody of the crew, not the player, nobody who is on it.
local function canAdd(name)
	name = S(name)
	if not name or name:gsub("[%-']", ""):find("[%d%c%p]") then return false end -- (a name has no other sign than - and ')
	local key = W.Key(name)
	if not key or #key < 2 then return false end
	return key ~= W.myKey and DR.IsCrewKey(key) ~= true and DR.BlockEntry(key) == nil
end

local function blockedData(out, query)
	local list = DR.BlockedList(query)
	local n = #list
	out.title = W.L["Blocked"]
	-- (a search without a hit keeps the room of the count, or the box would move under the letters)
	out.count = n > 0 and W.Plural(n, "%d player", "%d players") or not blank(query) and " " or nil
	out.back = Button(out.back, W.L["Back"], "back", nil, W.L["Back to your driver console."])
	out.intro = W.L["Players Wuber won't invite or summon. Your crew shares this list."]
	out.search = out.search or {}
	out.search.hint, out.search.title, out.search.tip = W.L["Type a name"], W.L["Search"], W.L["Type part of a name."]
	-- (the name in the box, blocked by a click on Block: nothing to click while it is no name, or on the list already)
	out.add = Button(out.add, W.L["Block"], "block", nil, W.L["They won't be invited or summoned again by your crew. Undo it in Blocked."])
	out.add.on = canAdd(query)
	out.rows, out.most = out.rows or {}, MOST
	for i, e in ipairs(list) do
		local it = ItemAt(out.rows, i, e.key)
		local reason, when = S(e.reason), shownDate(e.at)
		if reason == "" then reason = nil end
		it.title = W.ShowName(nameOf(S(e.name) or e.key), "rider", "as")
		it.who = it.title
		it.sub = (reason and W.L[reason] or W.L["blocked"]) .. (when and when ~= "" and " · " .. when or "")
		it.tip = W.Lf("Blocked: %s", reason and W.L[reason] or W.L["no reason given"])
		it.offer = Button(it.offer, W.L["Unblock"], "unblock", e.key, W.L["They can ask you for summons again. Your crew is told too."])
	end
	CutAfter(out.rows, n)
	out.none, out.empty = nil, nil
	if n == 0 and not blank(query) then
		out.none = W.L["Nobody by that name."]
	elseif n == 0 then
		out.empty = { title = W.L["Nobody blocked"], text = DR.Opt("autoBlock") == false
			and W.L["Type a name above and click Block. Riders who leave without paying are not blocked by themselves: that switch is off in Settings."]
			or W.L["Type a name above and click Block. Riders who leave without paying are blocked by themselves."] }
	end
	return out
end

function Mod.Data(arg, out)
	out, arg = out or {}, arg or {}
	if arg.view == "blocked" then return blockedData(out, arg.query) end
	return messagesData(out, arg.page or {})
end

-- [acts]

-- the window is unfolded, and the editor may stand beside the list
function Mod.Wide() return D.Wide("messages") == true end

-- For half a second after a page turned, or a row went, nothing under the mouse is what the player saw when he pressed: the second
-- click of a double click must not put a word in, take the driver's own words out or unblock the next player.
local SOON = 0.5
local function soon(at) return at ~= nil and GetTime() - at < SOON end
-- a click anywhere (the page asks for it once, when it is built)
function Mod.OnClick(fn) W.On("GLOBAL_MOUSE_DOWN", fn) end

function Mod.TooSoon() return soon(Mod.page and Mod.page.at) end

local Acts = {}
Mod.Acts = Acts

local function redraw(ok, why)
	if Mod.Redraw then Mod.Redraw() end
	if ok then return true end
	return false, why
end

-- the editor of this message, with the words it has now; nil: the list
local function take(kind)
	local p = Mod.page
	p.kind, p.refused = kind, nil
	p.was = kind and Mod.Words(kind) or nil
	p.text, p.load = p.was, p.was
end

-- a = { kind =, wide = }: the page opens on that message, else on the list; the wide one always shows a message
function Acts.open(a)
	local p = Mod.page or {}
	Acts.keep("quiet")
	Mod.page = p
	p.wide, p.at = a.wide == true, GetTime()
	p.easy, p.more, p.focus, p.listAt = not p.wide and not advanced(), nil, nil, nil
	p.direct = p.easy and MESSAGES[a.kind] ~= nil or nil
	take(MESSAGES[a.kind] and a.kind or p.wide and (p.kind or GROUPS[1][1]) or nil)
	return true
end

-- the window got wide or narrow: what is typed stays
function Acts.place(wide)
	local p = Mod.page
	p.wide = wide == true
	if p.wide and not p.kind then take(GROUPS[1][1]) end
	return true
end

function Acts.pick(kind)
	local p = Mod.page
	if soon(p.at) then return false, "soon" end
	if not MESSAGES[kind] then return false, "changed" end
	take(kind)
	p.focus = p.easy or nil
	p.listAt = p.easy and Mod.ListAt and Mod.ListAt() or nil -- (Simple: the list and the message share one page)
	if not p.wide then p.at = GetTime() end
	return redraw(true)
end

-- Simple: the other messages stand under the four
function Acts.more()
	Mod.page.more, Mod.page.at = true, GetTime()
	return redraw(true)
end

function Acts.typed(text)
	Mod.page.text = text
	return true
end

-- Simple saves by itself, as soon as the driver is done with the words: Enter, Escape, Done, Back, a click beside the page, the page put
-- away. (Never while they are being typed: half a sentence is no message.) Nothing in the box, or nothing a rider could read: the usual
-- words. One click on Undo gives back what stood there. how: "quiet" (the page is going: nothing is drawn).
function Acts.keep(how)
	local p = Mod.page
	if not (p and p.kind and p.easy) or p.text == p.was then return true end
	if p.refused and p.refused.text == p.text then return false, "refused" end -- (said once)
	local kind, own = p.kind, ownWords(p.kind)
	local words = W.Clean(p.text, BYTES)
	if blank(words) or blank(DR.Text(kind, rider(kind), words)) or guildOnce(words) == guildOnce(wuberWords(kind)) then words = nil end
	if words ~= own then
		local ok, why = DR.SetTemplate(kind, words)
		if not ok then
			p.refused = { text = p.text, why = S(why) or W.L["refused"] }
			toast(W.Lf("Not saved: %s", p.refused.why), "warn")
			return how ~= "quiet" and redraw(false, "refused") or false, "refused"
		end
		local now = ownWords(kind)
		local crew = (S((DR.char() or {}).captain) or "") == "" and (N(D.CrewCount()) or 0) > 0
		UI.UndoToast(not words and W.L["Back to Wuber's own words"] or crew and W.L["Saved · your crew uses it too"] or W.L["Saved"],
			function() UI.Act(Mod, "restore", { kind = kind, text = own, now = now }) end)
	end
	take(kind)
	return how == "quiet" or redraw(true)
end

function Acts.back()
	local p = Mod.page
	Acts.keep("quiet")
	-- (opened on one message, in Simple: the list was never seen, so Back leaves the page)
	if p and p.kind and not p.wide and not p.direct and (p.easy or advanced()) then
		take(nil)
		p.at = GetTime()
		return redraw(true)
	end
	return D.ShowScreen("console")
end

-- a = { kind =, text = }: what stood in the box when Save was clicked
function Acts.save(a)
	local p = Mod.page
	if soon(p.at) then return false, "soon" end
	if a.kind ~= p.kind then return redraw(false, "changed") end
	if p.easy then -- (Done)
		p.text, p.refused = a.text, nil
		if not Acts.keep("quiet") then return redraw(false, "refused") end
		if p.direct then return D.ShowScreen("console") end
		p.at = GetTime()
		take(nil)
		return redraw(true)
	end
	local ok, why = DR.SetTemplate(a.kind, not untouched(p, a.text) and a.text or nil)
	if not ok then
		-- (AUD-167) kept until the words change
		p.refused = { text = a.text, why = S(why) or W.L["refused"] }
		return redraw(false, "refused")
	end
	-- (HUNT-30) only the crew's captain shares it; a member's window keeps its own words
	local member = (S((DR.char() or {}).captain) or "") ~= ""
	toast(member and W.L["Saved"] or W.L["Saved · your crew uses it too"], "found")
	p.at = GetTime()
	take(p.wide and a.kind or nil)
	return redraw(true)
end

function Acts.reset(kind)
	local p = Mod.page
	if soon(p.at) then return false, "soon" end
	if kind ~= p.kind then return redraw(false, "changed") end
	local own = ownWords(kind)
	local ok, why = DR.SetTemplate(kind, nil)
	if not ok then
		toast(S(why) or W.L["Couldn't reset it"], "warn")
		return redraw(false, "failed")
	end
	-- one click takes the driver's own words away: they come back with one more
	if own then
		UI.UndoToast(W.L["Back to Wuber's own words"], function() UI.Act(Mod, "restore", { kind = kind, text = own }) end)
	else
		toast(W.L["Back to Wuber's own words"], "info")
	end
	take(kind)
	return redraw(true)
end

-- Undo of a reset, or of what Simple saved (a.now: the words that came in their place). Words saved since then are the newer ones: they stay.
function Acts.restore(a)
	if ownWords(a.kind) ~= a.now then return false, "changed" end
	local ok, why = DR.SetTemplate(a.kind, a.text)
	if not ok then
		toast(W.Lf("Not saved: %s", S(why) or W.L["refused"]), "warn")
		return false, "failed"
	end
	local p = Mod.page
	if p and p.kind == a.kind and p.text == p.was then take(a.kind) end
	return redraw(true)
end

-- a = { kind =, on = }: whether this message goes out without a click from now on
function Acts.byItself(a)
	local p = Mod.page
	if soon(p.at) or a.kind ~= p.kind then return false, "soon" end
	DR.SetLineOn(a.kind, a.on)
	return redraw((DR.LineOn(a.kind) == true) == a.on, "failed")
end

-- the way back from the Blocked list
function Acts.leave() return D.ShowScreen("console") end

local movedAt -- when the Blocked list opened, or its rows last moved: another player stands under the mouse then
function Acts.moved()
	movedAt = GetTime()
	return true
end
function Acts.unblock(key)
	if soon(movedAt) then return false, "soon" end
	if not DR.BlockEntry(key) then
		D.Refresh(true)
		return false, "changed"
	end
	local entry = DR.db.blocklist[key]
	local name = type(entry) == "table" and S(entry.name) or nameOf(key)
	DR.Unblock(key)
	movedAt = GetTime()
	toast(W.Lf("%s can ride with you again", W.ShowName(name, "rider", "as")), "info")
	D.Refresh(true)
	return true
end

-- the name in the box, put on the list by hand; the box is empty for the next one (true: it went on)
function Acts.block(name)
	if not canAdd(name) then return false, "changed" end
	local key = DR.Blacklist(name, "blocked by hand")
	if not key then return false, "failed" end
	toast(W.Lf("%s is blocked", W.ShowName(nameOf(key), "rider", "as")), "info")
	D.Refresh(true)
	return true
end

-- [draw]

local ROOM = { round = 6, card = 8, lines = 3, box = 104, easyBox = 128 } -- (air inside a card's round corners and under it; the least lines the bubble is high; the box)
local side -- the side pane of the wide window: its card, and the column in that (D.FOLD.messages)

-- A line of words in a column
local function Words(c, size, tone, justify, weight) return T.Text(c.body, size, tone, justify or "LEFT", weight or "regular") end

-- What a text says now; nil: it is not there
local function Say(text, words)
	if text.wuberText ~= (words or "") then text:SetText(words or "") end
	if (text:IsShown() and true or false) ~= (words ~= nil) then text:SetShown(words ~= nil) end
end

-- A place in a column for a list that scrolls by itself: it takes what the parts above it leave
local function buildHold(c, opts)
	local hold = c:Add(CreateFrame("Frame", nil, c.body), opts)
	function hold.Fit(self, width)
		self:SetWidth(width)
		return 1
	end
	return hold
end

-- a card for each group of messages, a row for each message in it: fn(card), and each row goes into rows
local function buildGroups(host, groups, rows, fn)
	for _, group in ipairs(groups) do
		local card = T.RowGroup(host, 300)
		for _, it in ipairs(group.rows) do
			local row = card:Row({ title = it.title, icon = it.icon, right = "chevron", tip = { body = it.tip },
				onClick = function(r) UI.Act(Mod, "pick", r.id) end })
			row.id = it.id
			rows[#rows + 1] = row
		end
		fn(card)
	end
end

-- The list of Advanced. It rests on whole rows, which are made when it first shows.
local function buildList(v)
	local hold = buildHold(v.column, { fill = true })
	hold:Hide()
	v.rows, v.groups, v.spans = {}, {}, {}
	return hold
end
local function fillList(v)
	local hold = v.cards
	if hold.scroll then return end
	local scroll = T.Scroll(hold, { snap = true, sleeps = true, barOn = hold }) -- (its bar stands beside the cards)
	scroll:SetAllPoints(hold)
	hold.scroll = scroll
	hold.cards = T.Column(scroll.content, { pad = 0, gap = "gap.big" })
	buildGroups(hold.cards.body, v.data.groups, v.rows, function(card)
		v.groups[#v.groups + 1] = card
		hold.cards:Add(card)
	end)
	for i in ipairs(v.rows) do v.spans[i] = {} end
end

-- Simple: one line as the rider reads it. A click anywhere on it types in it.
local function buildLine(host)
	local b = CreateFrame("Button", nil, host)
	local glass = T.Surface(b, "plain")
	b.title, b.line = T.Text(b, "sub", "quiet", "LEFT", "bold"), T.Text(b, "body", "white", "LEFT", "regular")
	b.sign = T.Icon(b, "note", 14, "accent", "ARTWORK")
	b.sign:SetPoint("TOPRIGHT", b, "TOPRIGHT", -T.Look("pad.card"), -T.Look("pad.card"))
	b:SetScript("OnEnter", function() glass:SetKind("picked") end)
	b:SetScript("OnLeave", function() glass:SetKind("plain") end)
	b:SetScript("OnHide", function() glass:SetKind("plain") end)
	b:SetScript("OnClick", function(self) UI.Act(Mod, "pick", self.id) end)
	T.Press(b)
	T.Tip(b, function() return b.titleText end, function() return b.tipText end)
	function b.Fit(self, width)
		local pad, gap = T.Look("pad.card"), T.Look("gap.small")
		local top = T.FitPart(self.title, width - 2 * pad - 22)
		self.title:SetPoint("TOPLEFT", self, "TOPLEFT", pad, -pad)
		local high = T.FitPart(self.line, width - 2 * pad)
		self.line:SetPoint("TOPLEFT", self, "TOPLEFT", pad, -pad - top - gap)
		high = pad + top + gap + high + pad
		self:SetSize(width, high)
		return high
	end
	return b
end

-- the list of Simple: the four lines, and under them one quiet button that brings the others
local function buildEasy(v)
	local easy = { lines = {}, groups = {}, rows = {} }
	for i in ipairs(v.data.lines) do easy.lines[i] = v.column:Add(buildLine(v.column.body)) end
	easy.more = v.column:Add(T.Pill(v.column.body, "", "ghost", 150, 34), { gap = "gap.usual" })
	return easy
end
local function paintEasy(v, show)
	local easy, d = v.easy, v.data
	if not easy then return end
	for i, b in ipairs(easy.lines) do
		b:SetShown(show)
		local it = show and d.lines[i]
		if it then
			b.id, b.titleText, b.tipText = it.id, it.title, it.tip
			Say(b.title, it.title)
			Say(b.line, it.line)
		end
	end
	easy.more:SetShown(show and d.more ~= nil)
	if show and d.more then easy.more:Offer(d.more, Mod) end
	if show and not d.more and #easy.groups == 0 then
		buildGroups(v.column.body, d.groups, easy.rows, function(card)
			easy.groups[#easy.groups + 1] = card
			v.column:Add(card, { gap = "gap.big" })
		end)
	end
	for _, card in ipairs(easy.groups) do card:SetShown(show and not d.more) end
end
local function paintList(v)
	local i = 0
	for _, group in ipairs(v.data.groups) do
		for _, it in ipairs(group.rows) do
			i = i + 1
			local row = v.rows[i]
			if row.titleText ~= it.title then row:SetTitle(it.title) end
			if (row.picked or false) ~= it.picked then
				row.picked = it.picked
				if it.picked then T.Surface(row, "picked") else row.wuberSurface:SetShown(false) end
			end
		end
	end
end
-- the rows at the width and height the page gave the list; show: this message's row comes into view
local function layList(v, show)
	local width, scroll = N(v.cards:GetWidth()) or 0, v.cards.scroll
	if width <= 1 then return end
	local high = T.FitPart(scroll.content, width)
	local y, i = 0, 0
	for _, card in ipairs(v.groups) do
		local top = y
		for _ in ipairs(card.rows) do
			i = i + 1
			local at = v.spans[i]
			at.top, at.bottom = top, top + v.rows[i]:GetHeight()
			top = at.bottom
		end
		y = top + T.Look("gap.big")
	end
	scroll:SetContentHeight(high)
	scroll:SetRows(v.spans)
	for k, row in ipairs(v.rows) do
		local at, view = v.spans[k], N(scroll:GetHeight()) or 0
		if row.id == show and (at.top < scroll.target or at.bottom > scroll.target + view) then scroll:ScrollTo(at.top, true) end
	end
end

-- The bubble a rider reads. It keeps the height of a few lines, so what is under it stands still while a driver types.
local function buildBubble(parent)
	local b = CreateFrame("Frame", nil, parent)
	T.Surface(b, "picked")
	b.text = T.Text(b, "body", "white", "LEFT", "regular")
	function b.Fit(self, width)
		local pad = T.Look("pad.card")
		local high = math.max(T.TextHeight(self.text, ROOM.lines), T.FitPart(self.text, width - 2 * pad))
		self.text:SetPoint("TOPLEFT", self, "TOPLEFT", pad, -pad)
		high = high + 2 * pad
		self:SetSize(width, high)
		return high
	end
	b:EnableMouse(true)
	return b
end

-- the line of Simple with its colours, and where the cursor stands in that
local function coloured(plain, pieces, cursor)
	local on, off, raw, at, to = T.Code("accent"), "|r", "", 0, cursor
	for _, p in ipairs(pieces) do
		raw = raw .. plain:sub(at + 1, p.a) .. on .. plain:sub(p.a + 1, p.b) .. off
		at = p.b
		if cursor and cursor >= p.b then to = to + #on + #off end
	end
	return raw .. plain:sub(at + 1), to
end
-- The box of Simple over T.Field's: with field.said it shows the line as the rider reads it, and Text and SetText speak of the words
-- with their {places}, as they do without it.
local function easyBox(field)
	local text, set, edit = field.Text, field.SetText, field.edit
	local function draw(said, cursor)
		local raw, at = coloured(said.plain, said.pieces, cursor)
		if raw == text(field) then
			said.raw = raw
			return
		end
		said.raw = raw
		set(field, raw)
		said.raw = text(field) -- (as the game gives it back)
		if cursor then T.Try(edit, "SetCursorPosition", at) end
		T.FaceFor(edit, said.plain) -- (a crew mate's name in letters the box's font lacks)
	end
	local function cursorIn(said)
		local at = tonumber((T.Try(edit, "GetCursorPosition")))
		local before = at and bare(text(field):sub(1, at))
		return before and said:sub(1, #before) == before and #before or nil
	end
	function field.Text(self)
		local said = self.said
		if not said then return text(self) end
		local raw = text(self)
		if said.raw and raw ~= said.raw then
			local now = bare(raw)
			draw(said, retype(said, now, cursorIn(now), #raw < #said.raw))
		end
		return unspell(said.plain or "", said.pieces or {})
	end
	function field.SetText(self, words)
		local said = self.said
		if not said then return set(self, words) end
		said.plain, said.pieces = spell(said.kind, words or "")
		draw(said)
	end
	-- what Wuber fills in may be another word by now: the place, the fare, who gets the gold
	function field.Renew(self)
		if not self.focused then self:SetText(self:Text()) end
	end
	T.OnTheme(edit, function(self) -- (in T.Field's place: the words, and the pieces in the new look's colour)
		self:SetTextColor(T.RGB("white"))
		local said = field.said
		if said and said.plain then
			field:Text()
			draw(said, cursorIn(said.plain))
		end
	end)
	-- one more piece where the cursor is, with the space a sentence wants; false: there is no room for it
	function field.Put(self, code)
		local said, words = self.said, self:Text()
		local at = cursorIn(said.plain) or #said.plain
		for _, p in ipairs(said.pieces) do if at > p.a and at < p.b then at = p.b end end
		local left = unspell(said.plain, said.pieces, at)
		local before, after = said.plain:sub(at, at):byte(), said.plain:sub(at + 1, at + 1)
		-- (letters of three bytes, as in Chinese, stand without spaces)
		local wide = at >= 3 and (said.plain:byte(at - 2) or 0) >= 224 and before >= 128
		local new = left .. (before and before > 32 and before ~= 40 and not wide and " " or "") .. code
		local plain, pieces = spell(said.kind, new .. (after:find("%w") and " " or "") .. words:sub(#left + 1))
		if #plain > said.most or #unspell(plain, pieces) > said.bytes then return false end
		said.plain, said.pieces = plain, pieces
		draw(said, #(spell(said.kind, new)))
		return true
	end
	return field
end

-- The editor of one message, one for both widths: v:Arrange puts it in the page or in the side pane's card
local function buildEditor(v, body)
	local d = v.data.editor
	local e = T.Column(body, { pad = 0, gap = "gap.usual" })
	e.title, e.when = Words(e, "heading", "white", "LEFT", "bold"), Words(e, "sub", "quiet")
	e:Add(e.title)
	e:Add(e.when, { gap = "gap.small" })
	e.head = e:Add(Words(e, "sub", "quiet", "LEFT", "bold"), { gap = "gap.big" })
	e.bubble = e:Add(buildBubble(e.body), { gap = "gap.small" })
	e.prev = e.bubble.text
	e.payee = e:Add(Words(e, "sub", "quiet"), { gap = "gap.small" })
	T.Tip(e.bubble, function() return v.data.editor and v.data.editor.previewTitle end, function() return v.data.editor and v.data.editor.previewTip end)

	e.boxHead = e:Add(Words(e, "sub", "quiet", "LEFT", "bold"), { gap = "gap.big" })
	-- (the most bytes are the message's: the box reads them from this table at each letter typed. Enter, Escape and a click elsewhere end
	-- the typing in Simple: enterCommits)
	local function keep() UI.Act(Mod, "keep") end
	v.box = { multi = true, max = BYTES, maxBytes = d.box.bytes, size = "body", onChange = function() v:Typed() end,
		onCommit = keep, onEscape = keep,
		onEnter = function(text) UI.Act(Mod, "save", { kind = Mod.page.kind, text = text }) end }
	e.field = e:Add(easyBox(T.Field(e.body, 300, ROOM.box, v.box)), { gap = "gap.small" })
	T.Tip(e.field.edit, function() return v.data.editor and v.data.editor.box.title end, function() return v.data.editor and v.data.editor.box.tip end)
	e.why, e.hour = Words(e, "sub", "warn", "LEFT", "medium"), Words(e, "sub", "warn", "LEFT", "medium")
	e.colours = Words(e, "sub", "quiet")
	e:Add(e.why, { gap = "gap.small" })
	e:Add(e.hour, { gap = "gap.small" })
	e:Add(e.colours, { gap = "gap.usual" })

	e.chipHead, e.meter = Words(e, "sub", "quiet", "LEFT", "bold"), Words(e, "sub", "quiet", "RIGHT", "medium")
	e:Row({ e.chipHead, e.meter }, { fill = e.chipHead })
	e.chips = {}
	for i = 1, d.chipMost do
		local b = T.Pill(e.body, "", "dark", nil, 28)
		b:SetScript("OnClick", function(self)
			if Mod.TooSoon() then return end
			local eb = e.field.edit
			if e.field.said then
				eb:SetFocus()
				if not e.field:Put(self.code) then return end
			else
				if #e.field:Text() + #self.code > v.box.maxBytes then return end -- (a full box takes no more, as when typing)
				eb:SetFocus()
				eb:Insert(self.code)
			end
			e.field.hint:Hide()
			v:Typed()
		end)
		e.chips[i] = b
	end
	e:Row(e.chips, { gap = "gap.small" })

	e.auto = e:Add(T.ItemRow(e.body, { right = { "switch" }, mod = Mod }), { gap = "gap.big" })
	e.tip = e:Add(Words(e, "sub", "quiet"), { gap = "gap.big" })
	e.under = e:Add(CreateFrame("Frame", nil, e.body), { gap = 0 }) -- (the page ends here: its edge would cut the tails of the last words)
	e.under:SetHeight(ROOM.round)

	e.reset = T.Pill(body, W.L["Reset to default"], "ghost", 150, 34) -- (the foot makes it as wide as Save)
	e.save = T.MainButton(body, "")
	e.save:SetScript("OnClick", function(self)
		if not self.inactive then UI.Act(Mod, "save", { kind = Mod.page.kind, text = e.field:Text() }) end
	end)
	return e
end

local function paintEditor(v, e, d)
	Say(e.title, Mod.page.wide and d.title or nil)
	Say(e.when, d.when)
	Say(e.head, d.previewHead)
	Say(e.prev, d.preview)
	e.bubble:SetShown(not d.easy)
	Say(e.payee, d.payee)
	Say(e.boxHead, d.box.title)
	Say(e.colours, d.colours)
	Say(e.why, d.why)
	Say(e.hour, d.hour)
	Say(e.chipHead, d.chipHead)
	Say(e.meter, d.count)
	if e.full ~= d.full then
		e.full = d.full
		e.meter:SetTextColor(T.RGB(d.full and "warn" or "quiet"))
	end
	for i, b in ipairs(e.chips) do
		local chip = d.chips[i]
		b:SetShown(chip ~= nil)
		b.code = chip and chip.code
		if chip then b:Offer(chip) end
	end
	e.auto:SetShown(d.auto ~= nil)
	if d.auto then e.auto:Set(d.auto) end
	e.auto.toggle = e.auto.controls[1].frame -- (what the tests call it)
	Say(e.tip, d.note)
	e.under:SetShown(d.note ~= nil)
	e.reset:Offer(d.reset, Mod)
	e.reset:SetShown(not d.reset.gone)
	e.save:Offer(d.save)
end

-- the box as the page wants it: a message's most letters, and in Simple the line itself in it (easyBox)
local function dressBox(v, e, d)
	local eb = e.field.edit
	v.box.maxBytes, v.box.enterCommits = not d.easy and d.box.bytes or nil, d.easy
	e.field.said = d.easy and { kind = d.kind, most = d.box.most, bytes = d.box.bytes } or nil
	T.Try(eb, "SetMaxLetters", d.easy and 0 or BYTES) -- (0: no end. The colours count too, so the box counts for itself)
	e.field.ownH = d.easy and ROOM.easyBox or ROOM.box
	e.field:SetHeight(e.field.ownH)
end

local function isWide() return side ~= nil and Mod.Wide() end

local View = {}

function View.Typed(v)
	UI.Act(Mod, "typed", v.editor.field:Text())
	v.update()
end

-- where the editor stands: in the page, or in the card beside the list
function View.Arrange(v)
	local e, wide = v.editor, Mod.page.wide
	if not e or v.wide == wide then return end
	v.wide = wide
	local c = wide and side.column or v.column
	c:Add(e)
	c:Foot(e.reset)
	c:Foot(e.save, { gap = "gap.small" })
end

function View.Draw(v)
	local p, e = Mod.page, v.editor
	if e and p.kind and p.kind == v.kind and not p.load then p.text = e.field:Text() end -- (what stands in the box is what counts)
	local easy = not p.wide and not advanced()
	if p.easy ~= easy then -- (Simple was switched on or off while the page stood there: the words stay)
		local same = p.text == p.was
		p.easy, p.direct = easy, nil
		if p.kind and same then p.was = Mod.Words(p.kind) p.text = p.was end
		p.load = p.kind and p.text or nil
	end
	local d = Mod.Data({ view = "messages", page = p }, v.data)
	local ed = d.editor
	v.data = d
	if ed and not e then
		e = buildEditor(v, v.column.body)
		v.editor = e
	end
	v:Arrange()
	local list, title = p.wide or not ed, not p.wide and ed and ed.title or d.title
	if v.title.wuberText ~= title then v:SetTitle(title) end
	local plainList = list and d.easy
	if plainList and not v.easy then v.easy = buildEasy(v) end
	paintEasy(v, plainList)
	list = list and not plainList
	if list then fillList(v) end
	if v.cards:IsShown() ~= list then v.cards:SetShown(list) end
	if list then paintList(v) end
	if e then
		for _, part in ipairs({ e, e.reset, e.save }) do part:SetShown(ed ~= nil) end
		if ed then
			if p.load then
				dressBox(v, e, ed)
				e.field:SetText(p.load)
				p.load = nil
				if ed.easy and p.text == p.was then p.was = e.field:Text() p.text = p.was end -- (as the box gives them back)
			elseif ed.easy then
				e.field:Renew()
			end
			paintEditor(v, e, ed)
			if p.focus then
				p.focus = nil
				e.field.edit:ClearFocus() -- (a box made on an open page has the keyboard from the start, and its field was never told)
				e.field.edit:SetFocus()
			end
		else
			e.field.edit:ClearFocus()
		end
	end
	v.column:Layout()
	if list then layList(v, v.kind ~= p.kind and p.kind or nil) end
	if side then
		side.card:SetShown(p.wide and ed ~= nil)
		if p.wide then side.column:Layout() end
	end
	if v.kind ~= p.kind then -- (another message begins at its top; the list stays where the player left it)
		v.kind = p.kind;
		(p.wide and side.column or v.column).scroll:ScrollTo(plainList and p.listAt or 0, true)
	end
	if ed and ed.why and v.why ~= ed.why then e:Reveal(e.why) end
	v.why = ed and ed.why
end

local function buildMessages(parent)
	local v = UI.Page(parent, { title = W.L["Messages"], foot = true, tip = { W.L["Back"], W.L["Back to your driver console."] },
		onBack = function()
			UI.Act(Mod, "back")
			return true -- (D.ShowScreen puts the page away)
		end })
	for k, f in pairs(View) do v[k] = f end
	st.screens.messages, v.scroll = v, v.column.scroll
	v.frame:HookScript("OnHide", function() UI.Act(Mod, "keep", "quiet") end)
	UI.Act(Mod, "open", { wide = isWide() })
	v.data = Mod.Data({ view = "messages", page = Mod.page })
	v.cards = buildList(v)
	v.isWide = isWide
	v.enter = function(kind) UI.Act(Mod, "open", { kind = S(kind), wide = isWide() }) end
	-- (the game leaves the keyboard with the box when a player clicks into the world: Simple gives it back, and keeps the words)
	Mod.OnClick(function()
		local field = v.editor and v.editor.field
		if field and field.focused and field.said and not v.frame:IsMouseOver() then field.edit:ClearFocus() end
	end)
	v.update = function() v:Draw() end
	-- by these the photo tour opens a message and goes back to the list, without a click
	function v.edit(kind)
		v.enter(kind)
		Mod.page.at = nil
		v:Draw()
	end
	v.list, v.preview = v.edit, function()
		v:Typed()
		return v.data.editor and v.data.editor.preview
	end
	function Mod.ListAt() return v.kind == nil and v.scroll.target or nil end
	function Mod.Redraw()
		local p = Mod.page
		if p.wide or (v.kind == nil) == (p.kind == nil) then return v:Draw() end
		v:Turn(p.kind ~= nil, function() v:Draw() end)
	end
	return v
end

-- the side pane's card, made when the window is first wide
local function buildSide(holder)
	if side then return end
	local card = CreateFrame("Frame", nil, holder)
	card:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -T.Look("pad.page")) -- (as high as the list's first card)
	card:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", -T.Look("pad.page"), ROOM.card)
	T.Surface(card, "plain")
	local under = CreateFrame("Frame", nil, card)
	under:SetPoint("TOPLEFT", card, "TOPLEFT", 0, -ROOM.round)
	under:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", 0, ROOM.round)
	side = { holder = holder, card = card, column = T.Column(under, { scroll = true, foot = true, pad = "pad.card" }) }
end

---------------------------------------------------------------------------
-- Blocked
---------------------------------------------------------------------------

local PLAYER = { "title", "who", "sub", "tip", "offer" }

local function buildNobody(parent)
	local card = CreateFrame("Frame", nil, parent)
	T.Surface(card, "plain")
	local c = T.Column(card, { pad = "pad.page", gap = "gap.usual" })
	local sign = CreateFrame("Frame", nil, c.body)
	sign:SetHeight(48)
	local lock = T.Icon(sign, "lock", 40, "quiet", "ARTWORK")
	lock:SetPoint("CENTER", sign, "CENTER", 0, 0)
	c:Add(sign)
	card.title, card.text = Words(c, "title", "white", "CENTER", "bold"), Words(c, "sub", "quiet", "CENTER")
	c:Add(card.title)
	c:Add(card.text)
	return card
end

local function buildBlocked(parent)
	local v = UI.Page(parent, { title = W.L["Blocked"], tip = { W.L["Back"], W.L["Back to your driver console."] },
		onBack = function() return UI.Act(Mod, "leave") end })
	st.screens.blocked = v
	local c = v.column
	v.data = Mod.Data({ view = "blocked" })
	v.intro = c:Add(Words(c, "sub", "quiet"))
	v.search = T.Field(c.body, 200, T.Look("pill.h"), { max = 40, placeholder = v.data.search.hint, onChange = function() v.update() end })
	v.add = T.Pill(c.body, v.data.add.label, "danger")
	v.add:SetScript("OnClick", function(self)
		if self.inactive then return end
		if UI.Act(Mod, "block", v.search:Text()) then v.search:SetText("") end
	end)
	T.Tip(v.add, function() return v.data.add.label end, function() return v.data.add.tip end)
	c:Add(c:Row({ v.search, v.add }, { fill = v.search, gap = "gap.usual" }))
	T.Tip(v.search.edit, function() return v.data.search.title end, function() return v.data.search.tip end)
	v.noMatch = c:Add(Words(c, "body", "quiet"), { gap = "gap.big" })
	v.empty = c:Add(buildNobody(c.body), { gap = "gap.big" })
	-- the names scroll under the box, which stays
	v.hold = buildHold(c, { fill = true })
	v.rows = T.List(v.hold, {
		gap = "gap.usual", max = MOST, fields = PLAYER,
		build = function(host)
			local row = T.ItemRow(host, { left = "avatar", right = { "button" }, mod = Mod })
			row.name, row.why = row.title, row.sub
			return row
		end,
		paint = function(row, it)
			row:Set(it)
			row.btn = row.controls[1].frame
		end,
		more = function(n, cut)
			if cut then return W.Lf("%d more: search by name", n) end
			return W.Lf("Scroll for %d more", n)
		end,
	})
	v.rows:SetAllPoints(v.hold)
	v.rows.list, v.ids = v.rows.order, {}
	v.update = function()
		local query = v.search:Text()
		local d = Mod.Data({ view = "blocked", query = query }, v.data)
		local top, count = v.stageTop, not d.none and d.count or ""
		if v.title.wuberText ~= d.title or v.small.wuberText ~= count then v:SetTitle(d.title, count) end
		-- (without a hit the title stands alone, level with the buttons: the room the count had goes over the words, so the box stays)
		if not d.none then c.over = nil elseif v.stageTop ~= top then c.over = v.pad + top - v.stageTop end
		Say(v.intro, d.intro)
		if v.addOn ~= d.add.on then
			v.addOn = d.add.on
			v.add:SetActive(d.add.on)
		end
		Say(v.noMatch, d.none)
		v.empty:SetShown(d.empty ~= nil)
		if d.empty then
			Say(v.empty.title, d.empty.title)
			Say(v.empty.text, d.empty.text)
		end
		v.hold:SetShown(#d.rows > 0)
		c:Layout()
		local typed, moved = v.query ~= query, #v.ids ~= #d.rows
		for i, it in ipairs(d.rows) do
			moved = moved or v.ids[i] ~= it.id
			v.ids[i] = it.id
		end
		for i = #v.ids, #d.rows + 1, -1 do v.ids[i] = nil end
		v.rows:Set(d.rows)
		if typed then -- (the hand is at the keyboard)
			v.query = query
			v.rows.scroll:ScrollTo(0, true)
		elseif moved then
			UI.Act(Mod, "moved")
		end
	end
	v.enter = function() UI.Act(Mod, "moved") end
	return v
end

-- [end]

D.screens.messages, D.screens.blocked = buildMessages, buildBlocked

-- (2.3) the wide window: the list stays in the page and the editor stands beside it
D.FOLD.messages = {
	build = buildSide,
	layout = function(unfolded)
		D.wide.messages = unfolded == true
		local v = st.screens.messages
		-- (leaving the page it slides out for 0.18 s: it is not laid out again on its way)
		if not v or D.CurrentScreen() ~= "messages" then return end
		UI.Act(Mod, "place", unfolded == true)
		v.update()
	end,
}
