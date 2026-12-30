-- 2.8.2: "Whisper to riders already in a group" (busyWhisper) and "Whisper about paying by mail" (mailWhisper):
-- Everyone (the default, as before) / Wuber users only / Nobody. Only the whisper is filtered: the lead, the ride, the
-- debt, the mail list and the block stay exactly as they were. Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA, CAL, DAN = "Ana Smith", "Bea Jones", "Cal Brown", "Dan Miller"
local SPOT = "Undercity"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

---------------------------------------------------------------------------
-- the saved options
---------------------------------------------------------------------------

test("whisper wuber only: both options default to Everyone, and a bad saved value falls back to Everyone", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANA)
	T.settle(w)
	local DR = d.W.Drive
	eq(DR.Opt("busyWhisper"), "all", "busy default")
	eq(DR.Opt("mailWhisper"), "all", "mail default")
	eq(DR.WhisperChoice("busyWhisper"), "all", "choice reads the default")
	DR.SetOpt("busyWhisper", "wuber")
	eq(DR.WhisperChoice("busyWhisper"), "wuber", "Wuber users only is kept")
	DR.SetOpt("busyWhisper", "none")
	eq(DR.WhisperChoice("busyWhisper"), "none", "Nobody is kept")
	DR.SetOpt("busyWhisper", "banana")
	eq(DR.WhisperChoice("busyWhisper"), "all", "a value that is none of the three is Everyone")
	DR.opts().mailWhisper = 42
	eq(DR.WhisperChoice("mailWhisper"), "all", "a number saved by hand is Everyone")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- "Already in a group"
---------------------------------------------------------------------------

-- A driver (Ana) with one lead, Dan, who asked by whisper and is marked busy (as the sniped-lead tests do).
-- wuber = true: Wuber knows Dan runs Wuber (he booked through the app: his lead says so).
local function busyLead(choice, wuber)
	local w = T.newWorld()
	local d = T.driver(w, T.ANA)
	T.settle(w)
	local DR = d.W.Drive
	if choice then DR.SetOpt("busyWhisper", choice) end
	DR.opts().autoInvite = false
	ok(DR.SetOpen(true), "the driver is open for riders")
	w:advance(2)
	w:addBot(DAN, { spot = "Orgrimmar" })
	w:botWhisper(DAN, d, "summon pls")
	w:advance(1)
	local c = DR.customers[key(DAN)]
	ok(c, "Dan is on the driver list")
	c.state, c.busy, c.heardBy, c.busyTold = "lead", true, d.W.myKey, nil
	c.wantsPrice, c.priceTold = nil, nil
	if wuber then c.wuberVer = "2.8.0" end
	return w, d, DR, c
end

local function busyTold(w)
	local n = 0
	for _, x in ipairs(w:whispersTo(DAN)) do
		if x.text:find("you are already in a group", 1, true) then n = n + 1 end
	end
	return n
end

local function owesBusy(DR)
	for _, p in ipairs(DR.Pending()) do
		if p.kind == "busy" then return true end
	end
	return false
end

-- the lead is whole after the click: still a busy lead, still on the list, nothing else changed
local function leadUnchanged(DR, c)
	eq(DR.customers[key(DAN)], c, "Dan is still on the driver list")
	eq(c.state, "lead", "still a lead")
	eq(c.busy, true, "still marked busy")
end

local function clickAndCount(w, d)
	local b = d.env.WuberDriveButton
	ok(T.H.visible(b), "the big button is on screen")
	d.W.Drive.Button.Refresh() -- (its words first: a click does only what they say)
	d:clickOn(b)
	w:advance(1)
	return busyTold(w)
end

test("whisper wuber only: Everyone (the default) tells a rider who does not run Wuber and one who does", function()
	local w, d, DR, c = busyLead(nil, false)
	ok(owesBusy(DR), "the whisper is owed")
	eq(clickAndCount(w, d), 1, "told once")
	eq(c.busyTold, true, "marked told")
	leadUnchanged(DR, c)
	T.clean(w)
	w, d, DR, c = busyLead("all", true)
	ok(owesBusy(DR), "owed to a Wuber user too")
	eq(clickAndCount(w, d), 1, "told once")
	T.clean(w)
end)

test("whisper wuber only: Wuber users only tells a rider who runs Wuber and keeps quiet for one who does not", function()
	local w, d, DR, c = busyLead("wuber", true)
	ok(owesBusy(DR), "owed to a Wuber user")
	eq(clickAndCount(w, d), 1, "a Wuber user is told once")
	T.clean(w)
	w, d, DR, c = busyLead("wuber", false)
	ok(not owesBusy(DR), "not owed to a rider Wuber does not know runs Wuber")
	eq(clickAndCount(w, d), 0, "he is not told")
	eq(c.busyTold, nil, "not marked told: nothing was sent")
	leadUnchanged(DR, c)
	-- the same rider is told as soon as Wuber learns he runs Wuber (the no is asked again after a few seconds)
	c.wuberVer = "2.8.0"
	w:advance(6)
	ok(owesBusy(DR), "owed once Wuber knows he runs Wuber")
	T.clean(w)
end)

test("whisper wuber only: Nobody tells nobody, and the lead stays as it was", function()
	local w, d, DR, c = busyLead("none", true)
	ok(not owesBusy(DR), "not owed to a Wuber user")
	eq(clickAndCount(w, d), 0, "a Wuber user is not told")
	leadUnchanged(DR, c)
	T.clean(w)
	w, d, DR, c = busyLead("none", false)
	ok(not owesBusy(DR), "not owed to anyone else")
	eq(clickAndCount(w, d), 0, "nobody is told")
	leadUnchanged(DR, c)
	-- going back to Everyone owes it again: nothing was lost
	DR.SetOpt("busyWhisper", "all")
	ok(owesBusy(DR), "owed again under Everyone")
	T.clean(w)
end)

-- (review) DR.Pending runs on every button refresh (each DRIVE signal: chat lines, roster changes) and once a second:
-- under Wuber users only the answer for a busy lead is worked out once (a yes is kept for the ride; a no is asked
-- again at most every few seconds, so a rider Wuber learns about is still told), and Everyone / Nobody never ask.
local function countHasWuber(DR)
	local real, n = DR.HasWuber, { 0 }
	DR.HasWuber = function(...) n[1] = n[1] + 1 return real(...) end
	return n, function() DR.HasWuber = real end
end

test("whisper wuber only: Wuber users only asks DR.HasWuber once per busy lead across many Pending passes", function()
	for _, side in ipairs({ { false, "a rider Wuber does not know" }, { true, "a Wuber user" } }) do
		local w, d, DR, c = busyLead("wuber", side[1])
		local n, undo = countHasWuber(DR)
		for _ = 1, 6 do owesBusy(DR) end
		undo()
		eq(n[1], 1, side[2] .. ": HasWuber asked once over six passes")
		eq(owesBusy(DR), side[1], side[2] .. ": the answer is the same as before")
		T.clean(w)
	end
	-- a no is asked again a few seconds later: Wuber learning he runs Wuber still owes the whisper
	local w, d, DR, c = busyLead("wuber", false)
	ok(not owesBusy(DR), "not owed yet")
	c.wuberVer = "2.8.0"
	w:advance(6)
	ok(owesBusy(DR), "owed once Wuber knows he runs Wuber")
	T.clean(w)
end)

test("whisper wuber only: Everyone and Nobody never ask DR.HasWuber for a busy lead", function()
	for _, choice in ipairs({ "all", "none" }) do
		local w, d, DR, c = busyLead(choice, false)
		local n, undo = countHasWuber(DR)
		for _ = 1, 4 do owesBusy(DR) end
		undo()
		eq(n[1], 0, choice .. ": HasWuber never asked")
		T.clean(w)
	end
end)

test("whisper wuber only: the busy choice leaves the other whispers alone (a price question is still answered)", function()
	local w, d, DR, c = busyLead("none", false)
	c.busy = nil
	c.wantsPrice, c.priceTold = true, nil
	local owes = false
	for _, p in ipairs(DR.Pending()) do
		if p.kind == "price" then owes = true end
	end
	ok(owes, "the price whisper is owed under Nobody")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- "You can still pay by mail"
---------------------------------------------------------------------------

local function crewSaved(me, names, captain)
	local crew = {}
	for _, n in ipairs(names) do
		if n ~= me then crew[#crew + 1] = { name = n, role = "lock", app = true } end
	end
	return { chars = { [key(me)] = { crew = crew, captain = (me == captain) and "" or captain, wizard = true } } }
end

local function team()
	local w = H.NewWorld({})
	local names = { ANA, BEA, CAL }
	local cs = {}
	for i, n in ipairs(names) do
		cs[i] = w:addClient(n, { spot = SPOT, class = "WARLOCK", saved = { Wuber = crewSaved(n, names, ANA) } })
	end
	w:group(names)
	w:advance(1)
	cs[1].W.Drive.SetOpen(true)
	w:advance(2)
	return w, cs[1], cs[2], cs[3]
end

local function press(c)
	local b = c.env.WuberDriveButton
	ok(b and H.visible(b), c.player.name .. ": the big button shows")
	return c:clickOn(b)
end

-- Dan asks, is summoned, lands and walks out without paying; Ana's window decides it after the grace.
local function walkOut(w, ana, bea, cal)
	if not w:player(DAN) then w:addBot(DAN) end
	w:botWhisper(DAN, ana, "summon pls")
	w:advance(3)
	press(ana)
	w:advance(3)
	ok(w:clickPortal(bea), "the first helper clicks the portal")
	ok(w:clickPortal(cal), "the second helper clicks the portal")
	w:advance(1.5)
	w:advance(8)
	w:tradeCancel(w:player(DAN))
	w:leave(DAN)
	w:advance(3 + ana.W.Drive.OWING_GRACE)
end

local function mailWhispers(w)
	local n = 0
	for _, x in ipairs(w:whispersTo(DAN)) do
		if tostring(x.text or x.msg or ""):find("by mail", 1, true) then n = n + 1 end
	end
	return n
end

local function owesMail(DR)
	for _, p in ipairs(DR.Pending()) do
		if p.kind == "mailpay" then return true end
	end
	return false
end

-- Ana's window with the choice set; wuber = Wuber knows Dan runs Wuber.
local function mailWorld(choice, wuber)
	local w, ana, bea, cal = team()
	if choice then ana.W.Drive.SetOpt("mailWhisper", choice) end
	if wuber then
		-- a Wuber addon message from Dan reached this window: Drive.Book remembers that he runs Wuber
		ana:fire("CHAT_MSG_ADDON", ana.W.PREFIX, "ping", "WHISPER", DAN)
	end
	walkOut(w, ana, bea, cal)
	return w, ana
end

-- payment tracking and the list are as they always were, whoever is whispered
local function tracking(DR)
	ok(DR.BlockEntry("dan miller"), "blocked as before")
	local rec = DR.MailRecord(DAN)
	ok(rec, "on the mail list")
	eq(rec.due, 10000, "what he owes")
	eq(rec.payto, ANA, "who he was summoned by")
	ok(DR.MailList()[key(DAN)], "in the whole list")
	ok(DR.owing and true, "owing is still there")
end

test("whisper wuber only: Everyone sends the mail whisper to a rider who does not run Wuber, once, with the driver's click", function()
	local w, ana = mailWorld(nil, false)
	local DR = ana.W.Drive
	tracking(DR)
	ok(owesMail(DR), "the mail whisper is owed")
	press(ana)
	w:advance(1)
	eq(mailWhispers(w), 1, "sent once")
	ok(DR.MailRecord(DAN).told, "marked told")
	T.clean(w)
end)

test("whisper wuber only: Wuber users only sends the mail whisper to a Wuber user and not to anyone else; the list is the same", function()
	local w, ana = mailWorld("wuber", true)
	local DR = ana.W.Drive
	tracking(DR)
	ok(owesMail(DR), "owed to a Wuber user")
	press(ana)
	w:advance(1)
	eq(mailWhispers(w), 1, "a Wuber user is told once")
	T.clean(w)
	w, ana = mailWorld("wuber", false)
	DR = ana.W.Drive
	tracking(DR)
	ok(not owesMail(DR), "not owed to a rider Wuber does not know runs Wuber")
	press(ana)
	w:advance(1)
	eq(mailWhispers(w), 0, "he is not told")
	eq(DR.MailRecord(DAN).told, nil, "the list does not say he was told")
	-- Everyone again: the whisper is still there to send (the offer was kept)
	DR.SetOpt("mailWhisper", "all")
	ok(owesMail(DR), "owed again under Everyone")
	T.clean(w)
end)

test("whisper wuber only: Nobody sends no mail whisper, and what he owes is still on the list", function()
	local w, ana = mailWorld("none", true)
	local DR = ana.W.Drive
	tracking(DR)
	ok(not owesMail(DR), "not owed to a Wuber user")
	press(ana)
	w:advance(1)
	eq(mailWhispers(w), 0, "nobody is told")
	tracking(DR)
	T.clean(w)
	w, ana = mailWorld("none", false)
	DR = ana.W.Drive
	tracking(DR)
	ok(not owesMail(DR), "not owed to anyone else")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- the settings rows and the command
---------------------------------------------------------------------------

local function openDriving(w, d)
	d.W.UI.Toggle(true)
	w:advance(3)
	d.W.UI.OpenSettings("driving")
	w:advance(1)
	return d.W.UI.settings
end

-- (review: the hosted German layout pass) the scene that shows the two new rows also shows two older rows of the same
-- card: a switch whose German name starts with one word wider than the room beside the switch, and the shard slider
-- whose German value ("3 Seelensplitter") is wider than the slider's fixed 60 for its value. Both are whole now.
test("whisper wuber only: in German the scroll-abuser switch name and the shard slider value are not cut", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB, { locale = "deDE" })
	T.settle(w)
	local st = openDriving(w, d)
	local sw = st.controls["drive.scrollProtection"]
	ok(sw and sw.row and sw.row.title, "the scroll-abuser switch row")
	ok(not sw.row.title:IsTruncated(), "switch name cut: " .. tostring(sw.row.title:GetText()))
	local sl = st.controls["drive.lowShards"]
	ok(sl and sl.label, "the shard slider")
	ok(not sl.label:IsTruncated(), "slider value cut: " .. tostring(sl.label:GetText()))
	-- (3.0.0) the row says itself where the switch stands: beside the words when they fit there, else under them. Never over them.
	local t, s = T.H.rect(sw.row.title), T.H.rect(sw)
	ok(sw.row.under and s.b + s.h <= t.b + 0.5 or not sw.row.under and s.l >= t.l + t.w - 0.5, "German: the switch stands clear of the words")
	T.clean(w)
	-- English: the name fits beside the switch, so the row is as it always was
	w = T.newWorld()
	d = T.driver(w, T.BOB)
	T.settle(w)
	st = openDriving(w, d)
	sw = st.controls["drive.scrollProtection"]
	eq(sw:GetParent(), sw.row, "English: the switch is the row's own control at the right")
	ok(not sw.row.title:IsTruncated(), "English name whole")
	T.clean(w)
end)

test("whisper wuber only: the Settings rows show the saved choice and a click saves it", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local DR = d.W.Drive
	local st = openDriving(w, d)
	for _, row in ipairs({ { "drive.busyWhisper", "busyWhisper" }, { "drive.mailWhisper", "mailWhisper" } }) do
		local seg = st.controls[row[1]]
		ok(seg, row[1] .. " segmented control")
		eq(seg.value, "all", row[1] .. " starts on Everyone")
		seg.buttons[2]:Click() -- direct-click: a segment of the settings page, which scrolls; its saved value is what is proved here
		eq(DR.opts()[row[2]], "wuber", row[1] .. " Wuber users only is saved")
		seg.buttons[3]:Click() -- direct-click: same segment, next choice
		eq(DR.opts()[row[2]], "none", row[1] .. " Nobody is saved")
		seg.buttons[1]:Click() -- direct-click: same segment, first choice
		eq(DR.opts()[row[2]], "all", row[1] .. " Everyone is saved")
	end
	-- a typed command moves the row, too
	d:slash("/wuber drive busywhisper wuber")
	eq(DR.opts().busyWhisper, "wuber", "the command saved it")
	d.W.UI.UpdateSettings()
	eq(st.controls["drive.busyWhisper"].value, "wuber", "the row follows the command")
	T.clean(w)
end)

test("whisper wuber only: /wuber drive busywhisper and mailwhisper take everyone, wuber and nobody and say what is set", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANA)
	T.settle(w)
	local DR = d.W.Drive
	for _, c in ipairs({ { "busywhisper", "busyWhisper" }, { "mailwhisper", "mailWhisper" } }) do
		d:slash("/wuber drive " .. c[1] .. " nobody")
		eq(DR.opts()[c[2]], "none", c[1] .. " nobody")
		d:slash("/wuber drive " .. c[1] .. " wuber")
		eq(DR.opts()[c[2]], "wuber", c[1] .. " wuber")
		d:slash("/wuber drive " .. c[1] .. " everyone")
		eq(DR.opts()[c[2]], "all", c[1] .. " everyone")
		d:slash("/wuber drive " .. c[1] .. " banana")
		eq(DR.opts()[c[2]], "all", c[1] .. " a word that is none of the three changes nothing")
	end
	T.clean(w)
end)

-- the two new rows fit their card with every label whole, in English and the eight other languages, at three window sizes
test("whisper wuber only: the two three-choice rows fit their card in every language and size", function()
	local locales = { "enUS", "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }
	local scales = { 0.8, 1.0, 1.5 }
	local bad = {}
	for _, loc in ipairs(locales) do
		local w = T.newWorld()
		local d = T.driver(w, T.BOB, { locale = loc ~= "enUS" and loc or nil })
		T.settle(w)
		local Measure = d.W.Theme.MeasureText
		for _, sc in ipairs(scales) do
			d.W.db.winScale = sc
			if d.W.UI.ApplyScale then d.W.UI.ApplyScale() end
			local st = openDriving(w, d)
			for _, id in ipairs({ "drive.busyWhisper", "drive.mailWhisper" }) do
				local seg = st.controls[id]
				local row = seg and seg:GetParent()
				if not (seg and row) then
					bad[#bad + 1] = loc .. "@" .. sc .. ": missing " .. id
				else
					local rowR = row:GetRight() or 0
					if (seg:GetRight() or 0) > rowR - 4 then
						bad[#bad + 1] = ("%s@%s %s: control right %.1f > card right %.1f"):format(loc, tostring(sc), id, seg:GetRight() or 0, rowR)
					end
					for i, b in ipairs(seg.buttons or {}) do
						local txt = b.label and b.label:GetText() or ""
						local need = (Measure(txt, b.label.wuberPx or "sub", b.label.wuberWeight or "medium") or 0) * 1.05
						local have = b.label and b.label:GetWidth() or 0
						if have < need then
							bad[#bad + 1] = ("%s@%s %s[%d] %q: label %.1f < need %.1f"):format(loc, tostring(sc), id, i, txt, have, need)
						end
					end
				end
			end
		end
		T.clean(w)
	end
	eq(#bad, 0, "overflow or cut:\n  " .. table.concat(bad, "\n  "))
end)
