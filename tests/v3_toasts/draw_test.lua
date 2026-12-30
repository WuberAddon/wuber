-- tests/v3_toasts/draw_test.lua: how a toast is drawn (UI/Toasts.lua): nothing of the toast before is left on it, one main button, words
-- never cut or outside the card, the portal, the colours of the theme in force; and the minimap button (UI/Minimap.lua). Run through
-- tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function rider(opts)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, opts)
	T.settle(w)
	r.W.db.coach = true
	return w, r, r.W
end
local function noop() end
local function inside(card, part, what)
	local c, p = H.rect(card), H.rect(part)
	ok(p.l >= c.l - 0.5 and p.b >= c.b - 0.5 and p.l + p.w <= c.l + c.w + 0.5 and p.b + p.h <= c.b + c.h + 0.5, what .. " stands inside the card")
end

test("toast drawing: a toast that is used again shows nothing of the one before", function()
	local w, _, W = rider()
	local stay = W.UI.Toast("Stay a minute for the next portal?", "stay", nil, true, { { label = "Stay", fn = noop }, { label = "Leave", fn = noop } })
	w:advance(0.5)
	local tall = stay:GetHeight()
	eq(#stay.pills, 2, "two buttons")
	ok(stay.portal and H.visible(stay.portal) and not stay.icon:IsShown(), "the portal stands in the medal's place")
	w:advance(20)
	ok(not H.visible(stay), "gone by itself")
	local note = W.UI.Toast("Hello", "info")
	w:advance(0.5)
	eq(note, stay, "the same frame again")
	eq(#note.pills, 0, "no buttons")
	for i, b in ipairs(note.actions) do ok(not b:IsShown() and b.fn == nil, "button " .. i .. " is away and does nothing") end
	ok(note.icon:IsShown() and note.glyph:IsShown() and not note.portal:IsShown(), "a medal, no portal")
	ok(not note.life:IsShown(), "no line at the foot")
	ok(note:GetHeight() < tall and note:GetHeight() == 56 and note:GetWidth() == 320, "its own size")
	T.clean(w)
end)

test("toast drawing: one main button; the words and every button inside the card, in every look and three languages", function()
	for _, code in ipairs({ "enUS", "deDE", "ruRU" }) do
		local w, r, W = rider({ locale = code })
		for _, look in ipairs(W.Theme.LOOK_ORDER or { "mix" }) do
			W.Theme.SetLook(look)
			local t = W.UI.Toast(W.L["Stay a minute for the next portal?"] .. " " .. look, "stay", nil, true,
				{ { label = W.L["Stay"], fn = noop }, { label = W.L["Leave"], fn = noop } })
			w:advance(0.6)
			local main = 0
			for _, b in ipairs(t.pills) do
				inside(t, b, code .. " " .. look .. ": a button")
				if b.style == "primary" then main = main + 1 end
			end
			eq(main, 1, code .. " " .. look .. ": main buttons")
			local card, words = H.rect(t), H.rect(t.text)
			ok(words.l >= card.l and words.l + words.w <= card.l + card.w and words.b + words.h - t.text:GetStringHeight() >= card.b + 8,
				code .. " " .. look .. ": the words stand inside the card")
			ok(not t.text:IsTruncated(), "all the words")
			for i, a in ipairs(t.pills) do for j = i + 1, #t.pills do
				local p, q = H.rect(a), H.rect(t.pills[j])
				ok(p.l + p.w <= q.l + 0.5 or p.b >= q.b + q.h - 0.5, code .. " " .. look .. ": the buttons stand apart")
			end end
			w:advance(20)
		end
		T.clean(w)
	end
end)

test("toast drawing: a change of theme while it is up paints it again", function()
	local w, _, W = rider()
	local t = W.UI.Toast("Paid", "paid")
	for _, theme in ipairs({ "daylight_deluxe", "frost", "classic" }) do
		W.Theme.SetTheme(theme)
		local r, g, b = t.icon:GetVertexColor()
		local want = { W.Theme.RGB("gold") }
		ok(math.abs(r - want[1]) < 0.01 and math.abs(g - want[2]) < 0.01 and math.abs(b - want[3]) < 0.01, theme .. ": the medal has its colour")
		local sign = { t.glyph:GetVertexColor() }
		ok(W.Theme.Contrast(sign, { r, g, b }) >= 4, theme .. ": the picture on it reads: " .. W.Theme.Contrast(sign, { r, g, b }))
	end
	T.clean(w)
end)

test("toast drawing: the line at the foot runs out with the time, and Reduce motion takes it away", function()
	local w, _, W = rider()
	local t = W.UI.Toast("Mia drives now", "favonline", noop, true, { label = "Ride", fn = noop })
	w:advance(1)
	ok(t.life:IsShown(), "a toast with a button has it")
	local wide = t.life:GetWidth()
	w:advance(4)
	ok(t.life:GetWidth() < wide * 0.7 and t.life:GetWidth() > 1, "shorter: " .. t.life:GetWidth() .. " of " .. wide)
	w:advance(12)
	W.db.reduceMotion = true
	t = W.UI.Toast("Mia drives again", "favonline", noop, true, { label = "Ride", fn = noop })
	local y = H.rect(t).b
	w:advance(0.5)
	ok(not t.life:IsShown(), "none with Reduce motion")
	eq(H.rect(t).b, y, "and it does not slide in")
	T.clean(w)
end)

test("minimap drawing: the portal turns only under the mouse or while the button calls the player", function()
	local w, r, W = rider()
	W.UI.Toggle(false)
	w:advance(1)
	local b = r.env.WuberMinimapButton
	ok(b.portal and H.visible(b.portal), "the face is a portal")
	ok(b.portal.stopped, "at rest it stands still")
	r:moveMouse(b:GetCenter())
	w:advance(0.2)
	ok(not b.portal.stopped, "it turns under the mouse")
	r:moveMouse(5, 5)
	w:advance(0.2)
	ok(b.portal.stopped, "and stands again")
	W.UI.FlashMinimap(true)
	ok(not b.portal.stopped, "it turns while the summon is up")
	eq(b.portal.role, "magenta", "in the pulse's colour")
	W.UI.FlashMinimap(false)
	ok(b.portal.stopped, "and stands when the call is over")
	eq(b.portal.role, "accent", "in the theme's colour")
	eq(r:topAt(b), b, "nothing on the face takes the click")
	T.clean(w)
end)

test("minimap drawing: what it shows comes from its data half", function()
	local w, r, W = rider()
	local M = W.Mod("UI.Minimap")
	local d = M.Data()
	eq(d.open, false, "nobody drives")
	eq(d.count, 0, "none to a usual place")
	eq(d.pulse, nil, "no pulse")
	for i, name in ipairs({ "Mia", "Bob" }) do
		W.drivers[name:lower()] = { key = name:lower(), name = name, dest = "Undercity", price = 4000 + i, state = "open", heard = r.env.GetTime() }
	end
	for i = 1, 3 do W.db.rides[i] = { driver = "Mia", driverKey = "mia", dest = "Undercity", price = 4001, at = i } end
	d = M.Data()
	eq(d.open, true, "somebody drives")
	eq(d.count, 2, "two to her usual place")
	W.UI.RefreshMinimap()
	local b = r.env.WuberMinimapButton
	eq(b.count:GetText(), "2", "the number")
	ok(b.badge:IsShown() and b.badgeRim:IsShown() and b.countRim:IsShown(), "the lights with their rims")
	W.ride = { id = "r1", driver = "Mia", driverKey = "mia", dest = "Undercity", price = 4001, state = "portal", at = r.env.GetTime() }
	W.UI.Toggle(false)
	eq(M.Data().pulse, "magenta", "the summon is up and the window is shut")
	W.UI.Toggle(true)
	eq(M.Data().pulse, nil, "the window is open")
	T.clean(w)
end)

test("v3 toasts: a very long note takes the next smaller letters and stays low; the next toast in the same card is large again", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", locale = "ruRU" })
	w:advance(15)
	local W = r.W
	local t = W.UI.Toast(W.Lf("%s accepts summons for you. To check the fare first, switch that off: %s", "Naowh Forever",
		"/naowh > Dungeons & Groups > Group Tools > Accept Summons"), "autosummon")
	local small = select(2, t.text:GetFont())
	T.ok(t:GetHeight() <= 160, "its height " .. t:GetHeight())
	T.ok(t.text:IsVisible() and t.text:GetText() == t.message, "its words are there")
	w:advance(30)
	T.ok(not t:IsShown(), "control: it is gone")
	local u = W.UI.Toast("Ok", "info")
	T.eq(u, t, "control: the same card again")
	T.ok(select(2, u.text:GetFont()) > small, "large letters again")
	T.eq(u.text:GetText(), "Ok")
	T.ok(not u.small:IsVisible(), "the long words are gone")
	T.eq(u:GetHeight(), 56, "and it is as low as any")
	T.clean(w)
end)

test("toast drawing: Chinese has no spaces: a long line goes on to a next one, the notice is no wider for it and every word is whole", function()
	for _, code in ipairs({ "zhCN", "zhTW" }) do
		local w, _, W = rider({ locale = code })
		local words = W.L["%s isn't your driver or their crew. Cancel this trade and wait for %s."]
		ok(words:find("[\227-\233]"), code .. ": control: these words are Chinese")
		local t = W.UI.Toast(words:format("Zoé", "Mia"), "error")
		w:advance(0.6)
		eq(t:GetWidth(), 320, code .. ": as wide as in English")
		ok(not t.text:IsTruncated(), code .. ": all the words")
		inside(t, t.text, code .. ": the words")
		local lines = H.textLines(t.text)
		ok(lines > 1, code .. ": on more than one line (" .. lines .. ")")
		ok(t:GetHeight() >= lines * W.Theme.DrawnSize("body") + 12, code .. ": and the card is tall enough for them")
		-- a name that is wider than the notice's room still makes it wider: a name is never broken
		local name = ("Wam"):rep(14)
		t = W.UI.Toast(words:format(name, "Mia"), "error")
		w:advance(0.6)
		ok(t.text:GetWidth() >= W.Theme.FitWidth(t.text, name) - 1, code .. ": a long name has its room")
		ok(not t.text:IsTruncated(), code .. ": all of it")
		T.clean(w)
	end
end)
