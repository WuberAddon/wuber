-- Version 3, Messages in Simple: the four lines as the rider reads them, one click to type in one, saved by itself. The box shows real
-- words where the saved text has {places}; it is typed in here as the game's own box is: a cursor, a backspace that takes a letter and
-- leaves the colour codes. Loaded by tests/run.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function has(text, part, what) ok(type(text) == "string" and text:find(part, 1, true), (what or part) .. ": " .. tostring(text)) end

-- the game's edit box as far as this page needs it: raw text with codes, a cursor in it
local function keyboard(edit)
	local s, k = H.state[edit], {}
	local at = #(s.text or "")
	local setText = edit.SetText
	edit.SetText = function(self, t)
		at = #tostring(t or "")
		setText(self, t)
	end
	edit.SetCursorPosition = function(_, n) at = math.max(0, math.min(n, #s.text)) end
	edit.GetCursorPosition = function() return at end
	local function changed() s.scripts.OnTextChanged(edit, true) end
	-- where the letter before `n` begins, over any colour codes; and where codes end that begin at n
	local function skipBack(n)
		while true do
			local text = s.text:sub(1, n)
			local cut = text:match("()|c%x%x%x%x%x%x%x%x$") or text:match("()|r$")
			if not cut then return n end
			n = cut - 1
		end
	end
	function k.type(words)
		for ch in words:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
			ch = ch == "|" and "||" or ch
			s.text, at = s.text:sub(1, at) .. ch .. s.text:sub(at + 1), at + #ch
			changed()
		end
	end
	function k.paste(words)
		s.text, at = s.text:sub(1, at) .. words .. s.text:sub(at + 1), at + #words
		changed()
	end
	function k.back(times)
		for _ = 1, times or 1 do
			local to = skipBack(at)
			if to == 0 then return end
			local from = to - 1
			while from > 0 and s.text:byte(from + 1) >= 128 and s.text:byte(from + 1) < 192 do from = from - 1 end
			s.text = s.text:sub(1, from) .. s.text:sub(to + 1)
			at = from
			changed()
		end
	end
	-- the cursor behind (or before) these words as a player sees them
	function k.to(words, before)
		local i = 1
		while i <= #s.text do
			local seen = s.text:sub(i):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
			if seen:sub(1, #words) == words then
				if before then at = i - 1 return end
				local left, j = #words, i
				while left > 0 do
					local code = s.text:match("^|c%x%x%x%x%x%x%x%x", j) or s.text:match("^|r", j)
					if code then j = j + #code else j, left = j + 1, left - 1 end
				end
				at = j - 1
				return
			end
			i = i + 1
		end
		error("not in the box: " .. words)
	end
	-- every place the cursor can stand: between two letters, never in a colour code
	function k.spots()
		local list, i = { 0 }, 1
		while i <= #s.text do
			local code = s.text:match("^|c%x%x%x%x%x%x%x%x", i) or s.text:match("^|r", i)
			i = i + #(code or s.text:match("^[%z\1-\127\194-\244][\128-\191]*", i))
			list[#list + 1] = i - 1
		end
		return list
	end
	function k.put(n) at = n end
	function k.all() s.text, at = "", 0 end -- (all of it marked: the next letter takes its place)
	function k.raw() return s.text end
	function k.seen() return (s.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
	return k
end

local function open(o)
	o = o or {}
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity", locale = o.lang, languageOn = o.lang and true or nil })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	W.SetAdvanced(false)
	W.db.coach, W.db.sizeAsked, W.Char().wizard = true, true, true
	if o.console then W.Char().crew = { { name = T.BEA, role = "helper", app = false }, { name = "Cal Brown", role = "helper", app = false } } end
	for kind, words in pairs(o.own or {}) do ok(DR.SetTemplate(kind, words), kind) end
	T.openDrive(a)
	w:advance(1)
	if o.console then
		W.UI.ShowDrive("console") w:advance(2)
		W.Driver.RefreshNow() w:advance(1)
		return w, a, W, DR
	end
	W.Driver.ShowScreen("messages", o.arg)
	w:advance(1.5)
	return w, a, W, DR, W.Driver.ui.subs.messages
end
local function line(v, kind) for _, b in ipairs(v.easy.lines) do if b.id == kind then return b end end end
local function pick(w, a, v, kind)
	a:clickOn(line(v, kind)) w:advance(1)
	return keyboard(v.editor.field.edit)
end
local function chip(v, code) for _, b in ipairs(v.editor.chips) do if b.code == code and H.visible(b) then return b end end end
local function rider(DR, W, kind)
	local price = DR.EffectivePrice()
	return { name = "Dan Rider", key = "dan rider", price = price, paid = price, state = "arrived", summoner = W.Me() }, kind
end
local function sent(DR, W, kind) return DR.Text(kind, (rider(DR, W, kind))) end
local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end

test("v3 easy messages: from the Drive page, two clicks and the words: the thank-you is changed", function()
	local w, a, W, DR = open({ console = true })
	local link = W.Driver.ui.console.links.messages
	a:scrollIntoView(link)
	ok(H.visible(link), "Simple has the Messages row")
	a:clickOn(link) w:advance(1.5)
	local v = W.Driver.ui.subs.messages
	a:clickOn(line(v, "thanks")) w:advance(1)
	ok(v.editor.field.focused, "the keyboard is in the box already")
	local k = keyboard(v.editor.field.edit)
	k.type(" See you!")
	eq(DR.db.templates.thanks, nil, "half a sentence is no message: nothing is saved while it is typed")
	W.Driver.ShowScreen("console") w:advance(1)
	eq(DR.db.templates.thanks, DR.TEMPLATES.thanks .. " See you!")
	has(sent(DR, W, "thanks"), "Thank you, Dan! Enjoy ")
	done(w)
end)

test("v3 easy messages: Simple shows four lines, each word for word as it goes out, and one button for the rest", function()
	local w, a, W, DR, v = open({ own = { greet = "Hop in, {name}!" } })
	eq(v.title:GetText(), "Messages") eq(#v.easy.lines, 4)
	for i, kind in ipairs({ "greet", "pay", "thanks" }) do
		eq(v.easy.lines[i].id, kind) ok(H.visible(v.easy.lines[i]))
		eq(v.easy.lines[i].line.wuberText, sent(DR, W, kind), kind)
	end
	eq(v.easy.lines[1].line.wuberText, "Hop in, Dan!")
	eq(v.easy.lines[4].id, "advert") eq(v.easy.lines[4].line.wuberText, DR.AdvertText())
	ok(not H.visible(v.cards), "not Advanced's list") eq(#v.easy.rows, 0)
	a:scrollIntoView(v.easy.more) a:clickOn(v.easy.more) w:advance(1)
	ok(not v.easy.more:IsShown()) eq(#v.easy.rows, #DR.TEMPLATE_ORDER - 4, "every other message, once")
	local seen = {}
	for _, r in ipairs(v.easy.rows) do
		ok(DR.TEMPLATES[r.id] and not seen[r.id] and not line(v, r.id), r.id)
		seen[r.id] = true
	end
	a:scrollIntoView(v.easy.rows[1]) w:advance(1) a:clickOn(v.easy.rows[1]) w:advance(1)
	eq(v.kind, "price") ok(H.visible(v.editor.field))
	a:clickOn(v.back) w:advance(1)
	eq(v.kind, nil) ok(H.visible(line(v, "greet")), "back on the four, with the others still there") ok(v.easy.rows[1]:IsShown())
	a:clickOn(v.back) w:advance(1)
	eq(W.Driver.CurrentScreen(), "console")
	done(w)
end)

test("v3 easy messages: the box is the line itself, no code in it, and it is what goes out", function()
	local w, a, W, DR, v = open()
	for _, kind in ipairs({ "greet", "pay", "thanks" }) do
		local k = pick(w, a, v, kind)
		eq(k.seen(), sent(DR, W, kind), kind) ok(not k.seen():find("[{}]"), "no code: " .. k.seen())
		has(k.raw(), W.Theme.Code("accent") .. (kind == "pay" and "1g" or "Undercity") .. "|r", "what fills itself in, in colour")
		ok(H.visible(v.editor.colours) and not v.editor.bubble:IsShown() and not v.editor.meter:IsShown() and not v.editor.auto:IsShown())
		ok(not v.editor.reset:IsShown(), "nothing to go back from")
		k.type("x") w:advance(0.1)
		ok(v.editor.reset:IsShown())
		eq(k.seen(), v.editor.prev.wuberText, "typed: still the line as it goes out")
		k.back() a:clickOn(v.editor.save) w:advance(1)
		eq(DR.db.templates[kind], nil, "typed and taken away again: the usual words stay Wuber's")
	end
	done(w)
end)

test("v3 easy messages: a letter taken from the name, the fare or the place takes that word whole; one typed into it goes behind it", function()
	local w, a, _, DR, v = open({ own = { thanks = "Hi {name}, {paid} for {dest}. Bye" } })
	local k = pick(w, a, v, "thanks")
	local field = v.editor.field
	eq(k.seen(), "Hi Dan, 1g for Undercity. Bye")
	k.to("Undercity") k.back()
	eq(k.seen(), "Hi Dan, 1g for . Bye") eq(field:Text(), "Hi {name}, {paid} for . Bye")
	a:clickOn(chip(v, "{dest}")) w:advance(0.2)
	eq(field:Text(), "Hi {name}, {paid} for {dest}. Bye", "one click puts it back where it was, with no space too many")
	k.type("!") eq(field:Text(), "Hi {name}, {paid} for {dest}!. Bye", "the cursor stands behind it")
	k.to("Da") k.type("X")
	eq(field:Text(), "Hi {name}X, {paid} for {dest}!. Bye", "never into it") eq(k.seen(), "Hi DanX, 1g for Undercity!. Bye")
	k.to("Hi Dan") k.back(2)
	eq(field:Text(), "HiX, {paid} for {dest}!. Bye", "the word, the space before it, and the rest stays")
	k.to(" for ", true) k.type(" ok")
	eq(field:Text(), "HiX, {paid} ok for {dest}!. Bye")
	done(w)
end)

test("v3 easy messages: a backspace that only takes the colour's end still takes the word", function()
	local w, a, _, _, v = open({ own = { thanks = "Hi {name} there" } })
	local k = pick(w, a, v, "thanks")
	local s = H.state[v.editor.field.edit]
	local cut = s.text:find("|r", 1, true)
	s.text = s.text:sub(1, cut) .. s.text:sub(cut + 2)
	v.editor.field.edit:SetCursorPosition(cut)
	s.scripts.OnTextChanged(v.editor.field.edit, true)
	eq(v.editor.field:Text(), "Hi  there") eq(k.seen(), "Hi  there")
	done(w)
end)

test("v3 easy messages: the buttons put in the name, the fare and the place; an advert has no name", function()
	local w, a, _, _, v = open()
	local k = pick(w, a, v, "thanks")
	k.all() k.type("Ta")
	for _, code in ipairs({ "{name}", "{paid}", "{dest}" }) do a:clickOn(chip(v, code)) w:advance(0.1) end
	eq(v.editor.field:Text(), "Ta {name} {paid} {dest}") eq(k.seen(), "Ta Dan 1g Undercity")
	eq(chip(v, "{name}").label:GetText(), "+ Name") eq(chip(v, "{paid}").label:GetText(), "+ Price") eq(chip(v, "{dest}").label:GetText(), "+ Place")
	local n = 0
	for _, b in ipairs(v.editor.chips) do if b:IsShown() then n = n + 1 end end
	eq(n, 3)
	a:clickOn(v.back) w:advance(1)
	pick(w, a, v, "advert")
	ok(not chip(v, "{name}"), "an advert is said to nobody") ok(chip(v, "{price}") and chip(v, "{dest}"))
	done(w)
end)

test("v3 easy messages: Enter, Escape, Back, Done, a click beside the window and the closed window all keep the words", function()
	local ways = {
		Enter = function(_, e) H.state[e.field.edit].scripts.OnEnterPressed(e.field.edit) end,
		Escape = function(_, e) H.state[e.field.edit].scripts.OnEscapePressed(e.field.edit) end,
		Back = function(a, _, v) a:clickOn(v.back) end,
		Done = function(a, e) a:clickOn(e.save) end,
		beside = function(a, _, v)
			v.frame.IsMouseOver = function() return false end
			a:fire("GLOBAL_MOUSE_DOWN", "LeftButton")
		end,
		window = function(a) a.W.UI.Toggle(false) end,
		tab = function(a) a.W.UI.SelectTab("Ride") end,
	}
	for how, go in pairs(ways) do
		local w, a, _, DR, v = open()
		local k = pick(w, a, v, "thanks")
		k.all() k.type("Cheers, see you around")
		w:advance(5)
		eq(DR.db.templates.thanks, nil, how .. ": not before")
		go(a, v.editor, v) w:advance(1.5)
		eq(DR.db.templates.thanks, "Cheers, see you around", how)
		done(w)
	end
end)

test("v3 easy messages: an empty box means the usual words, and so does one with nothing to read in it", function()
	for _, words in ipairs({ "", "   ", "{guild}" }) do
		local w, a, W, DR, v = open({ own = { thanks = "Cheers {name}" } })
		local k = pick(w, a, v, "thanks")
		k.all() k.back() k.paste(words)
		a:clickOn(v.editor.save) w:advance(1)
		eq(DR.db.templates.thanks, nil, "'" .. words .. "'")
		has(sent(DR, W, "thanks"), "Thank you, Dan!") eq(line(v, "thanks").line.wuberText, sent(DR, W, "thanks"))
		done(w)
	end
end)

test("v3 easy messages: Back to the usual words is one click; Undo gives the driver's own back, but never over newer ones", function()
	local w, a, W, DR, v = open({ own = { thanks = "Cheers {name}" } })
	local undo
	W.UI.UndoToast = function(_, fn) undo = fn end
	local k = pick(w, a, v, "thanks")
	ok(H.visible(v.editor.reset)) eq(v.editor.reset.label:GetText(), "Back to the usual words")
	a:clickOn(v.editor.reset) w:advance(1)
	eq(DR.db.templates.thanks, nil) eq(v.editor.field:Text(), DR.TEMPLATES.thanks) ok(not v.editor.reset:IsShown())
	undo() w:advance(0.2)
	eq(DR.db.templates.thanks, "Cheers {name}") eq(k.seen(), "Cheers Dan")
	-- what was saved by itself can be taken back too
	k.type("!!") a:clickOn(v.editor.save) w:advance(1)
	eq(DR.db.templates.thanks, "Cheers {name}!!")
	local old = undo
	undo() eq(DR.db.templates.thanks, "Cheers {name}")
	DR.SetTemplate("thanks", "Newer")
	old() eq(DR.db.templates.thanks, "Newer")
	done(w)
end)

test("v3 easy messages: looking changes nothing: every saved message, switch and own word is as it was, and nothing goes to the crew", function()
	local own = { greet = "<{guild}> says hi, {name}", pay = "Pay {payto} {price}  please", thanks = "Ta {name} {reason}", advert = "WTS summons to {dest}, {price}",
		price = "{price}, whisper {keyword}", busy = "Busy {foo}" }
	local w, a, W, DR, v = open({ own = own })
	DR.SetLineOn("greet", true) DR.SetLineOn("next", true)
	local before, sends = {}, 0
	for k, text in pairs(DR.db.templates) do before[k] = text end
	local send, toasts = DR.Send, 0
	DR.Send = function(what, ...) if what == "TPL" then sends = sends + 1 end return send(what, ...) end
	W.UI.UndoToast, W.UI.Toast = function() toasts = toasts + 1 end, function() toasts = toasts + 1 end
	for _, kind in ipairs({ "greet", "pay", "thanks", "advert" }) do
		pick(w, a, v, kind)
		a:clickOn(chip(v, "{dest}") and v.editor.save or v.back) w:advance(1)
	end
	a:scrollIntoView(v.easy.more) a:clickOn(v.easy.more) w:advance(1)
	for _, r in ipairs(v.easy.rows) do
		v.column:Reveal(r) w:advance(1)
		a:clickOn(r) w:advance(1)
		eq(v.kind, r.id, "its page")
		a:clickOn(v.back) w:advance(1)
	end
	for _, kind in ipairs(DR.TEMPLATE_ORDER) do eq(DR.db.templates[kind], before[kind], kind) end
	eq(DR.LineOn("greet"), true) eq(DR.LineOn("pay"), false) eq(DR.LineOn("next"), true)
	eq(sends, 0, "nothing is shared with the crew") eq(toasts, 0)
	done(w)
end)

test("v3 easy messages: a switch that is on can be seen and turned off; one that is off is not offered", function()
	local w, a, _, DR, v = open()
	pick(w, a, v, "greet") ok(not v.editor.auto:IsShown()) a:clickOn(v.back) w:advance(1)
	DR.SetLineOn("greet", true)
	pick(w, a, v, "greet") ok(v.editor.auto:IsShown())
	v.editor:Reveal(v.editor.auto) w:advance(1)
	a:clickOn(v.editor.auto.toggle) w:advance(0.5)
	eq(DR.LineOn("greet"), false)
	done(w)
end)

test("v3 easy messages: the advert starts from words that may be saved, follows the fare and the place, and posts what it shows", function()
	local w, a, W, DR, v = open()
	local k = pick(w, a, v, "advert")
	has(k.seen(), "Summons to Undercity, 1g. ") has(v.editor.field:Text(), "Summons to {dest}, {price}. ")
	a:clickOn(v.editor.save) w:advance(1)
	eq(DR.db.templates.advert, nil, "not touched: Wuber's line")
	k = pick(w, a, v, "advert")
	k.type(" Fast!") w:advance(0.1)
	eq(v.editor.why:IsShown(), false, "one more word is not refused: " .. tostring(v.editor.why:GetText()))
	a:clickOn(v.editor.save) w:advance(1)
	has(DR.db.templates.advert, " Fast!")
	eq(DR.AdvertText(), W.Drive.Text("advert")) has(DR.AdvertText(), "Summons to Undercity, 1g. ")
	W.Char().price = 23000
	has(DR.AdvertText(), "Summons to Undercity, 2g 30s. ", "a new fare is in it at once")
	done(w)
end)

test("v3 easy messages: too long is not taken, refused words say why and never go out, and Back still leaves", function()
	local w, a, W, DR, v = open()
	local k = pick(w, a, v, "thanks")
	k.all() k.paste(("your summon is on its way "):rep(12))
	ok(#k.seen() <= DR.TEXT_MAX and #k.seen() > DR.TEXT_MAX - 10, "cut to what a whisper holds: " .. #k.seen())
	ok(H.visible(v.editor.meter), "the count shows once it is nearly full")
	local full = k.seen()
	k.type("abc") eq(k.seen(), full)
	k.all() k.type("see www.example.com") w:advance(0.2)
	ok(H.visible(v.editor.why)) ok(v.editor.save.inactive)
	local said
	W.UI.Toast = function(text) said = text end
	a:clickOn(v.back) w:advance(1)
	eq(v.kind, nil, "Back leaves") eq(DR.db.templates.thanks, nil) has(said, "Not saved: ")
	done(w)
end)

test("v3 easy messages: letters with marks and other alphabets, a typed bar and a dropped link come out as plain words", function()
	local w, a, W, DR, v = open()
	local k = pick(w, a, v, "thanks")
	k.all() k.type("Grüße, Дан 谢谢") k.back() eq(v.editor.field:Text(), "Grüße, Дан 谢")
	k.to("Gr") k.type("ü") k.to("Grü") k.back() eq(v.editor.field:Text(), "Grüße, Дан 谢")
	k.to("谢") k.type(" a|b") k.paste(" |cffffffff|Hitem:1::|h[Bread]|h|r")
	local text = v.editor.field:Text()
	ok(not text:find("|", 1, true), "no code of the game's: " .. text) has(text, "[Bread]")
	a:clickOn(v.editor.save) w:advance(1)
	ok(not (sent(DR, W, "thanks")):find("|", 1, true)) has(sent(DR, W, "thanks"), "[Bread]")
	done(w)
end)

test("v3 easy messages: a code typed by somebody who knows them becomes the word, and one that means nothing stays", function()
	local w, a, _, _, v = open()
	local k = pick(w, a, v, "thanks")
	k.all() k.type("Hi {name}, {foo}")
	eq(k.seen(), "Hi Dan, {foo}") eq(v.editor.field:Text(), "Hi {name}, {foo}")
	done(w)
end)

test("v3 easy messages: the page follows the fare while it is open, never the hand that types", function()
	local w, a, W, _, v = open({ own = { thanks = "That was {price}" } })
	local k = pick(w, a, v, "thanks")
	W.Char().price = 23000
	W.Driver.Refresh(true) w:advance(1)
	eq(k.seen(), "That was 1g", "somebody types")
	v.editor.field.edit:ClearFocus() W.Driver.Refresh(true) w:advance(1)
	eq(k.seen(), "That was 2g 30s")
	done(w)
end)

test("v3 easy messages: opened on one message, Back and Done leave the page; Advanced has its own editor, with the words kept", function()
	local w, a, W, DR, v = open({ arg = "advert" })
	a:clickOn(v.back) w:advance(1) eq(W.Driver.CurrentScreen(), "console")
	W.Driver.ShowScreen("messages") w:advance(1)
	local k = pick(w, a, v, "thanks")
	k.type(" Bye")
	W.SetAdvanced(true) W.Driver.Refresh(true) w:advance(1)
	eq(v.editor.field.edit:GetText(), DR.TEMPLATES.thanks .. " Bye", "with its codes")
	ok(v.editor.bubble:IsShown() and v.editor.meter:IsShown())
	eq(v.editor.save.label:GetText(), "Save")
	a:clickOn(v.back) w:advance(1) ok(H.visible(v.cards)) eq(#v.rows, #DR.TEMPLATE_ORDER)
	done(w)
end)

test("v3 easy messages: in every language the box is the line, one other letter is one other letter, and no words are kept by looking", function()
	for _, lang in ipairs({ "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }) do
		local w, a, W, DR, v = open({ lang = lang })
		for _, kind in ipairs({ "greet", "pay", "thanks" }) do
			local shown = line(v, kind).line.wuberText
			eq(shown, sent(DR, W, kind), lang .. ", " .. kind .. ": the list")
			local k = pick(w, a, v, kind)
			-- (Portuguese "com" is refused in any text, so there the box starts in English: tests/v3_messages/box_words_test.lua)
			if lang ~= "ptBR" then eq(k.seen(), shown, lang .. ", " .. kind .. ": the box") end
			local was = k.seen()
			k.type("!") w:advance(0.1)
			a:clickOn(v.editor.save) w:advance(1)
			eq(sent(DR, W, kind), was .. "!", lang .. ", " .. kind)
			DR.SetTemplate(kind, nil)
		end
		done(w)
	end
end)

test("v3 easy messages: a crew mate who gets the gold is named in the box, and the name stays one piece", function()
	local w, a, W, DR, v = open()
	DR.PayeeKey = function() return "bea jones" end
	W.Driver.Refresh(true) w:advance(1)
	local k = pick(w, a, v, "pay")
	eq(k.seen(), sent(DR, W, "pay")) has(v.editor.field:Text(), "{payto}")
	k.type(" Ta!") a:clickOn(v.editor.save) w:advance(1)
	has(DR.db.templates.pay, "{payto}") has(sent(DR, W, "pay"), "Bea")
	local said = 0
	for _ in sent(DR, W, "pay"):gmatch("1g") do said = said + 1 end
	eq(said, 1, "the fare once")
	done(w)
end)

test("v3 easy messages: in every look the coloured words can be read on the box, and they change with the look while somebody types", function()
	local w, a, W, _, v = open()
	local k, Th = pick(w, a, v, "thanks"), W.Theme
	k.type(" Bye")
	for _, id in ipairs(Th.THEME_ORDER) do
		Th.ApplyTheme(id)
		for _, on in ipairs({ "well", "panel" }) do
			local ratio = Th.Contrast("accent", on)
			ok(ratio >= 4.5, id .. ": " .. ratio .. " on " .. on)
		end
		has(k.raw(), Th.Code("accent") .. "Undercity|r", id)
		has(k.seen(), " Bye", id)
	end
	k.type("!") has(v.editor.field:Text(), " Bye!", "the cursor stood where it was")
	done(w)
end)

test("v3 easy messages: three hundred random edits leave no broken word: the box is always the line that would go out", function()
	local w, a, W, DR, v = open()
	local k, field = pick(w, a, v, "thanks"), v.editor.field
	local seed = 7
	local function any(n) seed = (seed * 1103515245 + 12345) % 2147483648 return math.floor(seed / 65536) % n + 1 end
	local WORDS = { "a", " ", "é", "Д", "谢", "!", "{", "}", "|", "{name}", "Dan", "see you soon " }
	for i = 1, 300 do
		local spots = k.spots()
		k.put(spots[any(#spots)])
		local what = any(10)
		if what <= 4 then k.back(any(3))
		elseif what <= 8 then k.type(WORDS[any(#WORDS)])
		elseif what == 9 then k.paste(WORDS[any(#WORDS)] .. "|cffff0000red|r" .. WORDS[any(#WORDS)])
		else field:Put(({ "{name}", "{paid}", "{dest}" })[any(3)]) v:Typed() end
		local words = field:Text()
		ok(#k.seen() <= DR.TEXT_MAX, i .. ": too long")
		ok(not k.seen():find("|", 1, true), i .. ": a bar: " .. k.raw())
		ok(not words:find("[\128-\191]", 1) or words:gsub("[%z\1-\127]", ""):gsub("[\194-\244][\128-\191]+", "") == "", i .. ": half a letter")
		-- what the words say is what stands there, and each coloured word is whole
		local said = words:gsub("{name}", "Dan"):gsub("{paid}", "1g"):gsub("{dest}", "Undercity"):gsub("{service}", (DR.Text("thanks", (rider(DR, W, "thanks")), "{service}")))
		eq(k.seen(), said, i .. ": " .. words)
		for piece in k.raw():gmatch("|c%x%x%x%x%x%x%x%x(.-)|r") do
			ok(piece == "Dan" or piece == "1g" or piece == "Undercity" or piece == W.Me():match("^[^-]+"), i .. ": a piece of a word: " .. piece)
		end
	end
	done(w)
end)
