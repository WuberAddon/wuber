-- The shared parts of version 3, all on a few pages: every card kind, row, list, pill style, box, sheet, floating card and portal, with
-- long words, in the looks and themes asked for. It is no screen of Wuber's and players never see it: here a part that looks flat,
-- uneven, cramped or unreadable shows before thirty screens are built on it.
--   python tools/gallery.py --parts [cards,rows] [--languages deDE] [--looks all] [--themes classic,daylight,molten]
-- which runs  lua5.1 tests/gallery/parts.lua <folder> <pages|all> <looks> <themes> <language or -> <screen>  and draws what that writes:
-- the scenes of tests/gallery/scene.lua and pictures.tsv in the words of tools/layout-check.lua. Every word on the pages must be readable.
local folder, wanted, looks, themes, lang, screen = arg[1], arg[2] or "all", arg[3] or "mix", arg[4] or "classic", arg[5] or "-", arg[6] or "1920x1080@1"
assert(folder, "name a folder")
local root = "."
package.path = root .. "/tests/?.lua;" .. package.path
arg = { [0] = root .. "/tests/run.lua" }
local H = require("harness")
local E = assert(loadfile(root .. "/tests/layout/engine.lua"))(H)
E.tag({ Wuber = H.ADDONS.Wuber })
local Scene = assert(loadfile(root .. "/tests/gallery/scene.lua"))(H, E)
local Wear = dofile(root .. "/tests/gallery/wear.lua")
local TL = dofile(root .. "/tools/preview/textlayout.lua")

local function list(s) local out = {} for x in s:gmatch("[^,]+") do out[#out + 1] = x end return out end
local pw, ph, scale = screen:match("^(%d+)x(%d+)@([%d.]+)")
pw, ph, scale = tonumber(pw), tonumber(ph), tonumber(scale)

-- the words. Long German ones, because that is where a part breaks; an English page shows the usual lengths
local DE = lang ~= "-" and lang ~= "enUS"
local function say(en, de) return DE and de or en end

local w, c, W, T, UI, FX, new -- the game of this run

---------------------------------------------------------------------------
-- The glass the parts stand on: the numbers of the look table, drawn plainly (the window itself is UI/Window.lua's)
---------------------------------------------------------------------------

local host
local function pane(x, wide, tall, title)
	local p = new("Frame", nil, host)
	p:SetPoint("TOPLEFT", host, "TOPLEFT", x, 0)
	p:SetSize(wide, tall)
	local g = T.Card(p, nil, nil, { kind = "sheet" })
	g:SetAllPoints()
	g:SetFrameLevel(p:GetFrameLevel() + 1)
	g.surface.fill:Fade(T.Look("win.top"), T.Look("win.low"))
	g.border:SetShown(false)
	T.Edge(g, T.Look("win.edge"), nil, "BACKGROUND", 3, math.min(3, math.max(1, T.Look("frame"))))
	local body = new("Frame", nil, p)
	body:SetFrameLevel(p:GetFrameLevel() + 3)
	body:SetPoint("TOPLEFT", 18, -18) body:SetPoint("BOTTOMRIGHT", -18, 18)
	body.wide = wide - 36
	if title then
		local t = T.Text(body, "display", "white", "LEFT", "bold")
		t:SetPoint("TOPLEFT") t:SetText(title)
	end
	return body, p
end
-- parts one under the other, each asked how tall it is
local function pile(body, from)
	local y = from or 44
	return function(part, gap)
		part:ClearAllPoints()
		part:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -y)
		local h = part.Fit and part:Fit(body.wide) or part:GetHeight()
		y = y + h + (gap or 8)
		return part
	end
end
local function two(card, a, b, tone, subTone)
	local t = T.Text(card, "body", tone or "white", "LEFT", "medium")
	t:SetPoint("TOPLEFT", 14, -9) t:SetText(a)
	local s = T.Text(card, "sub", subTone or "quiet", "LEFT", "regular")
	s:SetPoint("TOPLEFT", 14, -29) s:SetText(b)
end

---------------------------------------------------------------------------
-- The pages
---------------------------------------------------------------------------

local Page = {}
local ORDER = { "cards", "rows", "buttons", "boxes", "sheet", "tall", "wide", "float", "portal" }

function Page.cards()
	local b = pane(0, 360, 620, say("Card kinds", "Kartenarten"))
	local y = 44
	for _, kind in ipairs({ "plain", "picked", "raised", "gold", "vig", "founder", "warn", "alert", "sheet", "float" }) do
		if T.IsKind(kind) then
			local card = T.Card(b, b.wide, 46, { kind = kind })
			card:SetPoint("TOPLEFT", 0, -y)
			two(card, kind, say("Its second line, in quiet words", "Die zweite Zeile, in ruhigen Worten"), kind .. ".text" and T.Look(kind .. ".text"))
			local price = T.Text(card, "body", "fare", "RIGHT", "bold")
			price:SetPoint("RIGHT", -14, 0) price:SetText("1g 50s")
			y = y + 54
		end
	end
	b = pane(400, 360, 620, say("Older cards", "Ältere Karten"))
	y = 44
	local function add(part, h) part:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -y) y = y + (h or part:GetHeight()) + 10 return part end
	local flat = new("Frame", nil, b) flat:SetSize(b.wide, 50)
	flat.bg = T.Rounded(flat, "panel", T.CORNER.radius, "BACKGROUND", 0)
	T.FlatCard(flat) two(flat, "T.FlatCard", say("the older flat card", "die ältere flache Karte")) add(flat)
	local alert = T.AlertCard(b, b.wide, 62) alert:SetAlert(say("Danger nearby", "Gefahr in der Nähe"), say("Someone near you attacks", "Jemand in deiner Nähe greift an")) add(alert)
	local old = T.Card(b, b.wide, 50, { colour = "card", border = "line" }) two(old, "T.Card", say("typed colours", "getippte Farben")) add(old)
	local shaded = T.Card(b, b.wide, 50, { colour = "card", border = "accent", shadow = true }) two(shaded, "T.Card", say("with a shadow", "mit einem Schatten")) add(shaded)
	local x = 0
	for _, t in ipairs({ { say("New", "Neu"), "accent" }, { "x2", "gold" }, { say("Danger", "Gefahr"), "red" } }) do
		local chip = T.Chip(b, t[1], t[2]) chip:SetPoint("TOPLEFT", x, -y) x = x + chip:GetWidth() + 8
	end
	y, x = y + 34, 0
	for _, t in ipairs({ { "Neu", "accent" }, { "12", "gold" }, { "PvP", "red" } }) do
		local badge = T.Badge(b, t[1], t[2]) badge:SetPoint("TOPLEFT", x, -y) x = x + badge:GetWidth() + 8
	end
	y, x = y + 34, 0
	for _, t in ipairs({ { say("Verified", "Geprüft"), "check" }, { say("Warlock 60", "Hexenmeister 60"), "ride" } }) do
		local tag = T.Tag(b, t[1], { icon = t[2] }) tag:SetPoint("TOPLEFT", x, -y) x = x + tag:GetWidth() + 8
	end
	y = y + 36
	for i, k in ipairs({ 0.25, 0.7, 1 }) do
		local bar = T.Bar(b, b.wide, 8, i == 2 and "gold" or "accent") bar:SetPoint("TOPLEFT", 0, -y) bar:SetValue(k) y = y + 18
	end
	for i, n in ipairs({ "white", "quiet", "fare", "good", "warn", "owed", "crossing", "coupon", "link", "waiting", "danger1", "danger2" }) do
		local t = T.Text(b, "body", n, "LEFT", "medium")
		t:SetPoint("TOPLEFT", ((i - 1) % 3) * 108, -y - math.floor((i - 1) / 3) * 20) t:SetText(n)
	end
	y = y + 90
	for i, n in ipairs({ "white", "accent", "gold", "red" }) do
		local icon = T.Icon(b, i == 1 and "back" or "ride", 20, n) icon:SetPoint("TOPLEFT", (i - 1) * 34, -y)
	end
	x = 0
	for _, t in ipairs({ { say("Flight", "Flug"), "accent", "line" }, { say("Driver", "Fahrer"), "accent" }, { say("Bounty", "Prämie"), T.Look("map.coin"), "coin" }, { say("Busy", "Viel los"), "gold", "bar" } }) do
		local l = T.Legend(b, t[1], t[2], t[3]) l:SetPoint("TOPLEFT", x, -y - 30) x = x + l:GetWidth() + 14
	end
end

function Page.rows()
	local b = pane(0, 360, 680, say("Drivers", "Fahrerinnen"))
	local add = pile(b)
	local function item(set, opts)
		local r = T.ItemRow(b, opts or { left = "avatar", right = { "price", "heart", "chevron" } })
		r:Set(set) return add(r, 6)
	end
	item({ title = "Grimwick", who = "Grimwick", sub = say("Undercity Express", "Unterstadt-Express"), price = 5000, fav = true, dot = "good" })
	item({ title = "Millicent Hexenmeisterin", who = "Millicent", sub = say("4 open seats · 12 minutes", "4 freie Plätze · 12 Minuten Wartezeit"), price = 25000, picked = true, dot = "waiting" })
	item({ kind = "vig", title = "Zul'jara", who = "Zul", sub = say("WUBER HOUR", "WUBER-STUNDE"), price = 15000,
		chips = { { id = "a", text = "VIG", tone = "vig" }, { id = "b", text = say("Danger nearby", "Gefahr in der Nähe"), tone = "warn" }, { id = "c", text = "x2", tone = "good" } } })
	item({ kind = "warn", title = "Tobi", who = "Tobi", sub = say("Not in range, move closer", "Außer Reichweite, geh näher heran"), subTone = "warn", price = 5000 })
	item({ title = "Morgana", who = "Morgana", sub = say("Offline since 21:47", "Offline seit 21:47 Uhr"), price = 7000, off = say("She is offline", "Sie ist offline") })
	item({ title = say("Ratchet", "Ratschet"), icon = "pin", sub = say("Rated 4 of 5", "Bewertet mit 4 von 5"), stars = 4, offer = { label = say("Again", "Noch einmal"), act = "x" } },
		{ left = "icon", right = { "stars", "button" } })
	item({ title = say("Take the next rider", "Die nächste Mitfahrerin annehmen"), icon = "ride", sub = say("After each summon", "Nach jeder Beschwörung"), on = true, switch = { act = "x", on = true } },
		{ left = "icon", right = { "switch" } })

	b = pane(400, 360, 680, say("Settings", "Einstellungen"))
	add = pile(b)
	local g = T.RowGroup(b, b.wide)
	g:Row({ icon = "ride", title = say("Riding", "Mitfahren"), sub = say("Auto-accept on, your time 10g an hour", "Automatisch annehmen an, deine Zeit 10g in der Stunde"), right = "chevron", onClick = function() end })
	g:Row({ icon = "pin", title = say("Drivers on the world map", "Fahrerinnen auf der Weltkarte"), right = "switch", on = true, onChange = function() end })
	g:Row({ icon = "check", title = say("Sounds", "Geräusche"), right = "switch", on = false, onChange = function() end })
	g:Row({ title = say("Language", "Sprache"), right = "value", value = say("English", "Deutsch"), chevron = true, onClick = function() end })
	g:Row({ title = say("Fare", "Fahrpreis"), sub = say("To Orgrimmar", "Nach Orgrimmar"), right = "price", value = "1g 50s" })
	g:Row({ title = say("Your looks", "Dein Aussehen"), right = "button", value = say("Save", "Speichern"), onClick = function() end })
	g:Layout()
	T.RowHeading(b, say("Riding and driving", "Mitfahren und Fahren"), g)
	add(new("Frame", nil, b), 0):SetSize(1, 1)
	add = pile(b, 68)
	add(g, 14)
	local btn = T.ListButton(b, b.wide, 52, say("Report a bug", "Einen Fehler melden"), say("Opens a text to copy", "Öffnet einen Text zum Kopieren"), "check")
	add(btn, 8)
	btn = T.ListButton(b, b.wide, 52, say("The picked one", "Die gewählte Zeile"), "", "ride") btn:SetPicked(true)
	add(btn, 8)

	b = pane(800, 360, 680, say("A list", "Eine Liste"))
	local l = T.List(b, { build = function(p) return T.ItemRow(p, { left = "badge", right = { "price", "chevron" } }) end, fields = { "id", "title" },
		paint = function(r, it) r:Set({ title = it.title, sub = it.sub, icon = it.icon, price = it.price }) end,
		more = function(n) return DE and ("%d weitere"):format(n) or ("%d more"):format(n) end })
	l:SetPoint("TOPLEFT", 0, -44) l:SetPoint("BOTTOMRIGHT")
	l:SetWidth(b.wide) l:SetHeight(600)
	local items = {}
	for i = 1, 16 do items[i] = { id = i, title = ({ "Grimwick", "Hildegard", "Zul'jara", "Millicent" })[i % 4 + 1] .. " " .. i, sub = say("3 open", "3 freie Plätze"), price = 2500 * i, icon = "crown" } end
	l:Set(items)
end

function Page.buttons()
	local b = pane(0, 360, 620, say("Buttons", "Knöpfe"))
	local add = pile(b)
	local main = T.MainButton(b, "")
	main:Offer({ label = say("Request a ride", "Mitfahrt anfragen"), foot = say("up to 3g", "bis zu 3g"), act = "x" }, {})
	add(main, 10)
	add(T.MainButton(b, say("Send", "Absenden")), 10):SetOff(say("Type something first.", "Schreib zuerst etwas."))
	local y = 172
	for i, style in ipairs({ "primary", "dark", "ghost", "danger", "violet" }) do
		local x = 0
		for _, h in ipairs({ 40, 26 }) do
			local p = T.Pill(b, ({ say("Thank the driver", "Fahrerin danken"), say("Not now", "Jetzt nicht"), say("More", "Mehr anzeigen"), say("Cancel ride", "Fahrt abbrechen"), say("Chosen", "Gewählt") })[i], style, 156, h)
			p:Fit(h == 40 and 180 or 134)
			p:SetPoint("TOPLEFT", x, -y - (44 - h) / 2) x = x + 190
		end
		y = y + 52
	end
	for i, style in ipairs({ "dark", "primary" }) do
		local p = T.Pill(b, say("After combat", "Nach dem Kampf"), style, 156, 44) p:SetActive(false)
		p:SetPoint("TOPLEFT", (i - 1) * 168, -y) p:Fit(156)
	end
	y = y + 60
	local tight = T.Pill(b, say("Ask every driver in your guild", "Alle Fahrerinnen deiner Gilde fragen"), "dark", 156, 44) tight:Fit(156)
	tight:SetPoint("TOPLEFT", 0, -y)
	for i, g in ipairs({ "back", "close", "check", "heart" }) do
		local r = T.RoundButton(b, g, 32) r:SetPoint("TOPLEFT", 176 + (i - 1) * 40, -y - 6)
	end
	local signs = {}
	for i, x in ipairs({ { "primary", 44, say("Saved", "Gespeichert"), "check" }, { "dark", 30, say("Gifted", "Verschenkt"), "heart" } }) do
		signs[i] = T.Pill(b, x[3], x[1], 156, x[2]) signs[i]:SetSign(x[4])
	end

	b = pane(400, 360, 620, say("Controls", "Regler"))
	local seg = T.Segmented(b, { { value = "a", label = say("Off", "Aus") }, { value = "b", label = say("Calm", "Ruhig") }, { value = "c", label = say("Full", "Voll") } }, "b", function() end, b.wide, 36)
	seg:SetPoint("TOPLEFT", 0, -44)
	seg = T.Segmented(b, { { value = "a", label = say("Everyone near you", "Alle in deiner Nähe") }, { value = "b", label = say("Only friends", "Nur Freundinnen") } }, "a", function() end, b.wide, 36, { quiet = true })
	seg:SetPoint("TOPLEFT", 0, -96) seg:Fit(b.wide)
	for i, on in ipairs({ true, false }) do local t = T.Toggle(b, on, function() end) t:SetPoint("TOPLEFT", (i - 1) * 70, -176) end
	local s = T.Slider(b, b.wide, { min = 0, max = 100, step = 5, value = 40, label = say("Glass", "Durchsicht"), format = function(v) return v .. " %" end })
	s = s.holder or s s:SetPoint("TOPLEFT", 0, -222)
	local paras = pile(b, 300)
	for i, x in ipairs({ { "display", "white", "bold", say("A title", "Ein Titel") }, { "title", "white", "bold", say("A smaller title", "Ein kleinerer Titel") }, { "heading", "white", "bold", say("A label over a box", "Eine Beschriftung") },
		{ "body", "white", "medium", say("The words of a page, in the usual size.", "Die Worte einer Seite, in der üblichen Größe.") }, { "body", "quiet", "regular", say("Quiet words under them.", "Ruhige Worte darunter.") },
		{ "sub", "quiet", "regular", say("The smaller ones, under a row's title.", "Die kleineren, unter dem Titel einer Zeile.") } }) do
		local t = T.Text(b, x[1], x[2], "LEFT", x[3]) t:SetText(x[4]) paras(t, 6)
	end
	for i, p in ipairs(signs) do p:SetParent(b) p:SetPoint("BOTTOMLEFT", (i - 1) * 168, i * 7 + 12) end
end

local REPORT = "Wuber bug report\nWuber 3.0.0\nWindow: open, folded\nRole: rider\nRide: none\n\nWhat happened:\n(not filled in)"
function Page.boxes()
	local b = pane(0, 360, 620, say("Boxes", "Textfelder"))
	local y = 44
	local function field(h, opts, text, focus)
		local f = T.Field(b, b.wide, h, opts)
		f:SetPoint("TOPLEFT", 0, -y) y = y + h + 10
		if text then f:SetText(text) end
		if focus then f.edit:SetFocus() end
		return f
	end
	field(36, { placeholder = say("Search a place", "Einen Ort suchen") })
	field(36, { placeholder = "" }, "Orgrimmar")
	field(30, { placeholder = "" }, "1g 50s")
	field(76, { multi = true, max = 500, placeholder = say("What did you do, and what went wrong?", "Was hast du getan, und was ging schief?") })
	field(76, { multi = true, max = 500 }, say("The map was open and the button did nothing. Then I closed the map and it worked again.", "Die Karte war offen und der Knopf tat nichts. Dann schloss ich die Karte und es ging wieder."), true)
	field(180, { multi = true, max = 5000, size = "sub" }, REPORT)
	local g = T.Card(b, b.wide, 56, { kind = "raised" }) g:SetPoint("TOPLEFT", 0, -y)
	local f = T.Field(g, b.wide - 24, 32, { placeholder = say("In a card", "In einer Karte") }) f:SetPoint("CENTER")
end

-- a page to put a sheet over
local under = {} -- (its words lie under the dim: they need not be readable)
local function behind(x, wide, tall, below) -- below: a page that begins that far down, under the header
	local b, p = pane(x, wide, tall, say("Where to?", "Wohin?"))
	under[#under + 1] = b
	local sub = T.Text(b, "body", "quiet", "LEFT", "regular") sub:SetPoint("TOPLEFT", 0, -36) sub:SetText(say("12 drivers open near you", "12 Fahrerinnen in deiner Nähe"))
	local add = pile(b, 62)
	for i, n in ipairs({ "Orgrimmar", "Booty Bay", "Ratchet", "Thunder Bluff" }) do
		local r = T.ItemRow(b, { right = { "price" } }) r:Set({ title = n, price = 5000 * i }) add(r, 6)
	end
	local on = new("Frame", nil, p) on:SetPoint("TOPLEFT", 0, -(below or 0)) on:SetPoint("BOTTOMRIGHT") on:SetFrameLevel(p:GetFrameLevel() + 5)
	return on
end
function Page.sheet()
	local s = T.Sheet(behind(0, 360, 620), nil, say("Pay 50s to Grimwick", "Grimwick 50s bezahlen"), { head = 44 })
	s:SetBadge(say("Blocked", "Blockiert"), "warn")
	local col = s.column
	local t = T.Text(col.body, "body", "quiet", "LEFT", "regular") t:SetText(say("Pay by trade when you land.", "Bezahle über das Handelsfenster, wenn du ankommst.")) col:Add(t)
	local cells = {}
	for i, n in ipairs({ "50s", "1g", "2g" }) do cells[i] = T.Pill(col.body, n, i == 1 and "violet" or "dark", 96, 40) end
	col:Grid(cells, { cols = 3 })
	s:MainButton(say("Ask for a summon", "Um eine Beschwörung bitten"), function() end)
	s:Open()

	s = T.Sheet(behind(400, 360, 620), nil, say("Report a bug", "Einen Fehler melden"), { head = 44 })
	col = s.column
	t = T.Text(col.body, "body", "quiet", "LEFT", "regular") t:SetText(say("Copy this (Select all, Ctrl+C) and paste it in the comments. Nothing is sent; players' names are left out.",
		"Kopiere das (Alles auswählen, Strg+C) und füge es in die Kommentare ein. Es wird nichts verschickt; Namen fehlen darin.")) col:Add(t)
	t = T.Text(col.body, "body", "white", "LEFT", "bold") t:SetText(say("What happened?", "Was ist passiert?")) col:Add(t, { gap = "gap.big" })
	local f = T.Field(col.body, 324, 64, { multi = true, max = 500, placeholder = say("What did you do, and what went wrong?", "Was hast du getan, und was ging schief?") }) col:Add(f)
	t = T.Text(col.body, "body", "white", "LEFT", "bold") t:SetText(say("Your report", "Dein Bericht")) col:Add(t, { gap = "gap.big" })
	f = T.Field(col.body, 324, 180, { multi = true, max = 5000, size = "sub" }) f:SetText(REPORT) col:Add(f)
	s:MainButton(say("Select all", "Alles auswählen"), function() end)
	s:Open()
	f.edit:SetFocus()

	s = T.Sheet(behind(800, 360, 620), nil, say("Leave your crew for good and lose your place in it?", "Deine Mannschaft für immer verlassen und deinen Platz darin verlieren?"), { head = 44 })
	t = T.Text(s.column.body, "body", "quiet", "LEFT", "regular") t:SetText(say("You can ask to join again later.", "Du kannst später wieder um Aufnahme bitten.")) s.column:Add(t)
	local leave, stay = T.Pill(s.column.body, say("Leave", "Verlassen"), "danger", 150, 44), T.Pill(s.column.body, say("Stay", "Bleiben"), "dark", 150, 44)
	s.column:Grid({ leave, stay }, { cols = 2 })
	s:Open()
end

-- taller than its page: the column scrolls between soft edges
function Page.tall()
	local s = T.Sheet(behind(0, 360, 620), nil, say("Requests Wuber was unsure about", "Anfragen, bei denen Wuber unsicher war"), { head = 44 })
	for i = 1, 14 do
		local r = T.ItemRow(s.column.body, { left = "badge", right = { "price" } })
		r:Set({ title = "Hildegard " .. i, sub = say("any lock in kargath? need a lift", "Hexenmeister in Kargath? Brauche eine Mitfahrt"), icon = "crown", price = 2500 * i }) s.column:Add(r)
	end
	s:MainButton(say("Select all", "Alles auswählen"), function() end)
	s.column.cue = true
	s:Open()
	s = T.Sheet(behind(400, 360, 620, 44), 300, say("The older way", "Auf die ältere Art"))
	local t = T.Text(s.body, "body", "quiet", "LEFT", "regular") t:SetPoint("TOPLEFT", 18, -4) t:SetText(say("A height of its own", "Mit fester Höhe"))
	s:MainButton(say("Fine", "In Ordnung"), function() end)
	s:Link(say("Not now", "Jetzt nicht"), function() end)
	s:Open()
end

function Page.wide()
	local s = T.Sheet(behind(0, 900, 620), nil, say("Send feedback", "Rückmeldung senden"), { head = 44, width = 520 })
	local t = T.Text(s.column.body, "body", "white", "LEFT", "bold") t:SetText(say("What would make Wuber better?", "Was würde Wuber besser machen?")) s.column:Add(t)
	local f = T.Field(s.column.body, 324, 110, { multi = true, max = 500 }) s.column:Add(f)
	t = T.Text(s.column.body, "body", "quiet", "LEFT", "regular")
	t:SetText(say("The Wuber Helper sends it after you log out or /reload. Only your words and your Wuber version are sent.", "Der Wuber Helper schickt es, nachdem du dich ausgeloggt hast. Nur deine Worte und deine Wuber-Version werden gesendet."))
	s.column:Add(t)
	s:MainButton(say("Send", "Absenden")):SetOff(say("Type something first.", "Schreib zuerst etwas."))
	s:Open()
	f.edit:SetFocus()
end

function Page.float()
	local p = FX.Portal(host, 76, { ring = true })
	local function card(name, at, title, fill)
		local f = UI.Float(name, { width = 340, title = title, at = function() return at[1], at[2] end })
		fill(f.column) f:Open(true)
		return f
	end
	p:SetPoint("TOPLEFT", 860, -20) p:Set({ open = 1, hot = 1 })
	card("WuberPartsOne", { 60, 380 }, say("Your summon is ready", "Deine Beschwörung ist bereit"), function(col)
		local t = T.Text(col.body, "body", "quiet", "LEFT", "regular") t:SetText(say("Accept it when the game asks.", "Nimm sie an, wenn das Spiel fragt.")) col:Add(t)
		col:Row({ T.Pill(col.body, say("Thank the driver", "Fahrerin danken"), "primary", 170, 40), T.Pill(col.body, say("Not now", "Jetzt nicht"), "dark", 110, 40) }, { breaks = true })
	end)
	card("WuberPartsTwo", { 460, 330 }, "WUBER HOUR", function(col)
		local gold = T.Card(col.body, 300, 52, { kind = "gold" }) two(gold, say("Fares are lower now", "Fahrten sind jetzt günstiger"), say("Until 22:00", "Bis 22:00 Uhr")) col:Add(gold, { h = 52 })
		local t = T.Text(col.body, "body", "quiet", "LEFT", "regular") t:SetText(say("Your own price today. Wuber asks again tomorrow.", "Dein eigener Preis für heute. Wuber fragt morgen wieder.")) col:Add(t)
		col:Add(T.MainButton(col.body, say("Set my price", "Meinen Preis festlegen")))
	end)
	local sheet = T.SheetCard(host, 320, 210, say("A card of its own", "Eine Karte für sich"))
	sheet:SetPoint("TOPLEFT", 40, -400)
	sheet:MainButton(say("Fine", "In Ordnung"), function() end)
	sheet:Open()
	local owner = new("Frame", nil, host) owner:SetPoint("TOPLEFT", 840, -300) owner:SetSize(10, 10)
	T.TipShow(owner, say("Danger nearby", "Gefahr in der Nähe"), { say("Riders are warned before they accept your summon.", "Mitfahrerinnen werden gewarnt, bevor sie deine Beschwörung annehmen.") })
end

function Page.portal()
	local b = pane(0, 1100, 460)
	for i, o in ipairs({ { 220, { ring = true, turn = true, dots = 2 }, { open = 1, dots = 1, of = 2 } }, { 220, { ring = true }, { open = 0.4 } }, { 220, { ring = true }, { open = 1, hot = 1, colour = "founder" } } }) do
		local p = FX.Portal(b, o[1], o[2]) p:SetPoint("TOPLEFT", (i - 1) * 300, -30) p:Set(o[3])
	end
	for i, size in ipairs({ 120, 76, 48, 32, 24 }) do
		local p = FX.Portal(b, size, { ring = size > 40 }) p:SetPoint("CENTER", b, "TOPLEFT", 80 + (i - 1) * 130, -350) p:Set({ open = 1 })
	end
end

---------------------------------------------------------------------------
-- The run
---------------------------------------------------------------------------

local function start()
	local locale = lang ~= "-" and lang or nil
	H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP = TL, ph / 768, "round", "round"
	w = H.NewWorld({})
	w.oneKeyboard = true -- (tests/gallery/scene.lua)
	c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK", locale = locale, languageOn = locale ~= nil, addons = { "Wuber" },
		screenW = pw / ph * 768, screenH = 768, physW = pw, physH = ph, saved = { Wuber = { coach = true } } })
	w:advance(15)
	W, T, UI, FX, new = c.W, c.W.Theme, c.W.UI, c.W.FX, c.env.CreateFrame
	assert(T.HasArt(), "the new pictures are there")
	W.db.fx = "full"
	W.Fire("SETTINGS", "fx")
	for _, f in ipairs({ c.env.WuberNewsCard or false }) do if f then f:Hide() end end
	T.GlassWindow(true)
end

local rows, n = {}, 0
local run = wanted == "all" and ORDER or list(wanted)
for _, id in ipairs(run) do assert(Page[id], "no page of parts is called " .. id .. " (" .. table.concat(ORDER, ", ") .. ")") end
for _, id in ipairs(run) do
	start() -- (each page in a game of its own: what is drawn once is there for good)
	local lookIds, themeIds = looks == "all" and { "mix", "phone", "glass", "slab" } or list(looks), themes == "all" and Wear.themes(W) or list(themes)
	local built
	for _, look in ipairs(lookIds) do
		for _, theme in ipairs(themeIds) do
			if built and id == "float" then start() built = nil end -- (a floating card is made once in a game)
			Wear.put(W, { look = look, theme = theme })
			if built then built:Hide() end
			host = new("Frame", nil, c.env.UIParent)
			built = host
			host:SetFrameStrata("HIGH") host:SetScale(scale) host:SetPoint("TOPLEFT", c.env.UIParent, "TOPLEFT", 40, -40) host:SetSize(10, 10)
			Page[id]()
			w:advance(2)
			for _, e in ipairs(w.errors or {}) do error(tostring(e)) end
			local scene = assert(Scene.take(c))
			local mine, box = {}, nil
			for _, name in ipairs({ "WuberPartsOne", "WuberPartsTwo", "WuberTip" }) do mine[#mine + 1] = c.env[name] end
			mine[#mine + 1] = host
			local drawn = {}
			for obj, it in pairs(scene.of) do
				for _, f in ipairs(mine) do if E.isAncestor(f, obj) then drawn[it] = true end end
				local b, k = it.box, it.clip or it.box
				if drawn[it] and it.a > 0.03 and k[3] > k[1] and k[4] > k[2] then
					local l, d, r, t = math.max(b[1], k[1]), math.max(b[2], k[2]), math.min(b[3], k[3]), math.min(b[4], k[4])
					if r > l and t > d then box = box and { math.min(box[1], l), math.min(box[2], d), math.max(box[3], r), math.max(box[4], t) } or { l, d, r, t } end
				end
				local must = it.k == "text"
				for _, page in ipairs(under) do must = must and not E.isAncestor(page, obj) end
				if must and it.clip and it.box[2] < it.clip[2] + 24 and id == "tall" then must = false end -- (the soft edge of a column that scrolls)
				it.must = must and it.text or nil
			end
			for i = #scene.items, 1, -1 do if not drawn[scene.items[i]] then table.remove(scene.items, i) end end -- (the chat, the minimap)
			scene.crop = { math.max(0, box[1] - 20), math.max(0, box[2] - 20), math.min(scene.screen[1], box[3] + 20), math.min(scene.screen[2], box[4] + 20) }
			n = n + 1
			local file = ("p%03d.json"):format(n)
			Scene.write(folder .. "/" .. file, scene)
			rows[#rows + 1] = table.concat({ "PICTURE", screen, lang ~= "-" and lang or "", "parts." .. id .. "/", theme, look, file }, "\t")
		end
	end
end
local fh = assert(io.open(folder .. "/pictures.tsv", "wb"))
fh:write(table.concat(rows, "\n"), "\n")
fh:close()
print(n .. " scenes")
