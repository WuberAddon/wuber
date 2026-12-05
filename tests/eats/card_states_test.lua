-- Wuber Eats E1, the Ride home card's three non-working states (design "Answer 1" B and A) in English and the nine other
-- languages: unavailable (greyed: "Wuber Eats is unavailable on this client", one plain reason, a Details line with the
-- probe result), unavailable after errors ("... (it hit an error)"), off ("Wuber Eats is off (Settings)") and hidden (the
-- card setting WuberDB.eatsCard = false: no card). The text model is the layout check's (tools/preview/textlayout.lua, as
-- tests/locale/fit_handbuilt_test.lua uses it): every line wraps inside the card, none is cut, none runs out of the card,
-- the card grows to hold them, and the nine languages show their own words (machine translated), not the English.
-- lua tests/run.lua "eats card"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)

local NINE = { "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }
local WIDTH = 300 -- the narrow window's card

local TL = dofile(H.root .. "/tools/preview/textlayout.lua")
local FitKnown = assert(loadfile(H.root .. "/tools/layout-check.lua"))("--fit-lib")
local function sweepText(loc)
	local was = { H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH }
	H.textMetrics = TL
	TL.PX = 1080 / 768
	TL.SNAP, TL.SIZE_SNAP = "round", "round"
	TL.STRETCH = loc and FitKnown.STRETCH[loc] and (1 + FitKnown.STRETCH[loc] / 100) or 1
	if loc then TL.LF.installCaseModel() end
	return function()
		H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH = was[1], was[2], was[3], was[4], was[5]
		TL.LF.removeCaseModel()
	end
end

-- a Mage whose game and Wuber are in loc (nil: English), the layout check's window
local function client(w, loc, saved)
	local opts = { saved = { Wuber = saved or {} }, screenW = 1920 / 1080 * 768, screenH = 768, physW = 1920, physH = 1080 }
	if loc then
		w:setLocale(loc)
		opts.locale = loc
		opts.saved.Wuber.languageTest = true
		opts.prepare = function(env) env.GetLocale = function() return loc end end
	end
	local c = E.mage(w, "Magale", opts)
	return c
end

-- every shown line of the card: not cut, inside the card (left, right, bottom)
local function checkCard(c, card, what)
	ok(card and H.visible(card), what .. ": the card shows")
	if not card then return end
	local cr = H.rect(card)
	for _, key in ipairs({ "title", "reason", "detailsLabel", "details" }) do
		local fs = card[key]
		if fs and H.visible(fs) and E.text(fs) ~= "" then
			-- cut: the layout check's own rule (tests/layout/engine.lua, as tests/locale/fit_handbuilt_test.lua reads it): the game says
			-- the string is cut short (and Wuber did not cut it on purpose), or it was laid out before its font loaded
			local okT, isT = pcall(fs.IsTruncated, fs)
			local tr = H.truncation(fs)
			local cut = (tr and tr.stale) or (okT and isT and not rawget(fs, "wuberEllipsis"))
			ok(not cut, what .. " " .. key .. " is cut: " .. E.text(fs) .. " [" .. (tr and tr.stale and "stale " or "")
				.. "lines " .. tostring(fs.paraLines) .. ", height " .. tostring(fs:GetHeight()) .. ", game lines " .. tostring(fs:GetNumLines())
				.. ", room " .. tostring(H.textRoom(fs)) .. ", truncated " .. tostring(isT) .. "]")
			local r = H.rect(fs)
			ok(r and cr and r.l >= cr.l - 0.5 and r.l + r.w <= cr.l + cr.w + 0.5, what .. " " .. key .. " stays inside the card's sides")
			ok(r and cr and r.b >= cr.b - 0.5, what .. " " .. key .. " stays above the card's bottom")
		end
	end
end

local function states(loc)
	local restore = sweepText(loc)
	local okRun, err = pcall(function()
		local L
		-- unavailable (a core call missing at the probe)
		local w = T.newWorld()
		local c = client(w, loc)
		L = c.W.L
		c:probeFail("UnitClass", "missing")
		w:advance(6)
		c:probeFail("UnitClass", nil)
		ok(type(c.W.Eats) == "table", "W.Eats is there")
		if type(c.W.Eats) ~= "table" then return end
		local card = E.card(c, WIDTH)
		w:advance(0.5)
		checkCard(c, card, tostring(loc) .. " unavailable")
		eq(card and E.text(card.title), L["Wuber Eats is unavailable on this client"], "unavailable title")
		if loc then
			ok(card and E.text(card.title) ~= "Wuber Eats is unavailable on this client", loc .. ": the title is translated")
			ok(card and E.text(card.reason) ~= "The game didn't answer a class check.", loc .. ": the reason is translated")
			ok(card and E.text(card.detailsLabel) ~= "Details", loc .. ": Details is translated")
		end
		-- after three errors
		local Eats = c.W.Eats
		for i = 1, 3 do Eats.Safe("card test", function() error("eats card test " .. i) end) end
		w:advance(0.5)
		checkCard(c, card, tostring(loc) .. " error")
		eq(card and E.text(card.title), L["Wuber Eats is unavailable on this client (it hit an error)"], "error title")
		if loc then ok(card and E.text(card.title) ~= "Wuber Eats is unavailable on this client (it hit an error)", loc .. ": translated") end
		w.errors = {}
		c.W.lastError = nil
		T.clean(w)
		-- off
		local w2 = T.newWorld()
		local c2 = client(w2, loc, { eatsOff = true })
		T.settle(w2)
		local card2 = E.card(c2, WIDTH)
		w2:advance(0.5)
		checkCard(c2, card2, tostring(loc) .. " off")
		eq(card2 and E.text(card2.title), c2.W.L["Wuber Eats is off (Settings)"], "off title")
		if loc then ok(card2 and E.text(card2.title) ~= "Wuber Eats is off (Settings)", loc .. ": translated") end
		-- hidden (the card setting)
		c2.W.db.eatsCard = false
		c2.W.Eats.RefreshCard()
		w2:advance(0.5)
		ok(card2 and not H.visible(card2), tostring(loc) .. " hidden: no card")
		eq(c2.W.Eats.CardState(), "hidden", "hidden state")
		T.clean(w2)
	end)
	restore()
	if not okRun then error(err, 0) end
end

test("eats card: the states in English wrap inside the card", function() states(nil) end)
for _, loc in ipairs(NINE) do
	test("eats card: the states in " .. loc .. " are translated and wrap inside the card, never cut", function() states(loc) end)
end
