-- Version 3, UI.InFlight: what it draws, as a player uses it: the realm question (a row on Ride home).
-- (3.0.0: the offer in the air, the Helper cards and the Mage tip came by themselves and are gone. 4.2.1: so is the Helper's address to
-- copy, a card from a click on the signal bars: the first four cases prove that nothing of it is left where it used to come.)
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local Row = assert(loadfile(T.dir .. "/ruleset/realm_row.lua"))()(T)

local function rider(o)
	o = o or {}
	o.screenW, o.screenH = o.screenW or 1365, o.screenH or 768
	local w = T.newWorld(o.world)
	o.world = nil
	local r = T.rider(w, T.TESTCHAR, o)
	T.settle(w)
	return w, r, r.W
end

-- no part lies over another, and every part is inside the card
local function tidy(c, parts, what)
	local card = H.rect(c)
	for i, a in ipairs(parts) do
		local ra = H.rect(a)
		ok(ra.l >= card.l - 0.5 and ra.l + ra.w <= card.l + card.w + 0.5 and ra.b >= card.b - 0.5 and ra.b + ra.h <= card.b + card.h + 0.5,
			what .. ": part " .. i .. " is inside the card")
		for j = i + 1, #parts do
			local rb = H.rect(parts[j])
			ok(ra.l + ra.w <= rb.l + 0.5 or rb.l + rb.w <= ra.l + 0.5 or ra.b + ra.h <= rb.b + 0.5 or rb.b + rb.h <= ra.b + 0.5,
				what .. ": parts " .. i .. " and " .. j .. " do not touch")
		end
	end
end

-- the card's frame, and what showed, handed out and hid it
local function noCopyBox(r, W, what)
	eq(r.env.WuberHelperCopyBox, nil, what .. ": no card with the address")
	eq(W.UI.ShowHelperCopy, nil, what .. ": nothing shows one") eq(W.UI.HelperCopyBox, nil, what .. ": nothing hands one out") eq(W.UI.HideHelperCopy, nil, what .. ": nothing hides one")
	eq(#r:findText("wuber.io/helper", true, true), 0, what .. ": the address stands in nothing Wuber made")
end
-- the click that used to open it, for a player without the Helper
local function clickBars(w, r, W, what)
	r:clickOn(W.UI.state.phone.signal)
	w:advance(1)
	ok(W.UI.HelpShown(), what .. ": the click on the signal bars opens Help")
	noCopyBox(r, W, what)
end

test("v3 inflight: the address to copy is gone: it never comes by itself, and the click that opened it opens Help", function()
	local w, r, W = rider()
	W.HelperStatus = function() return "none" end
	W.Char().helperSummons = 3
	W.UI.Toggle(true)
	w:advance(70)
	noCopyBox(r, W, "by itself, also for a player without the Helper")
	clickBars(w, r, W, "no Helper")
	W.HelperStatus = function() return "stale" end
	W.UI.CloseHelp(true)
	w:advance(1)
	clickBars(w, r, W, "a Helper that stopped")
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end)

test("v3 inflight: the address to copy is gone in every language: no card from the click, and none of the nine files holds its words", function()
	for _, loc in ipairs({ "deDE", "ruRU", "frFR", "koKR" }) do
		local w, r, W = rider({ locale = loc, screenW = 1024 })
		W.HelperStatus = function() return "none" end
		W.UI.Toggle(true)
		w:advance(3)
		clickBars(w, r, W, loc)
		T.clean(w)
	end
	for _, loc in ipairs({ "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
		local f = assert(io.open(H.root .. "/Wuber/Locales/" .. loc .. ".lua", "rb"))
		local s = f:read("*a")
		f:close()
		for _, gone in ipairs({ "Get Wuber Helper", "Press Ctrl+C to copy, then paste in your browser." }) do
			ok(not s:find('L["' .. gone .. '"]', 1, true), loc .. ": no line for '" .. gone .. "'")
		end
	end
end)

local function cinematic(w, r)
	r.env.UIParent:Hide()
	r:fire("CINEMATIC_START")
	w:advance(5)
	r:fire("CINEMATIC_STOP")
	r.env.UIParent:Show()
	w:advance(1)
end

test("v3 inflight: no address to copy after a cinematic either: the click still opens Help", function()
	local w, r, W = rider()
	W.HelperStatus = function() return "none" end
	W.UI.Toggle(true)
	w:advance(3)
	cinematic(w, r)
	if not W.UI.IsShown() then W.UI.Toggle(true) w:advance(1) end
	clickBars(w, r, W, "after a cinematic")
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end)

test("v3 inflight: a fight and another page find no address to put away, and the click opens Help there too", function()
	local w, r, W = rider()
	W.HelperStatus = function() return "none" end
	W.UI.Toggle(true)
	w:advance(3)
	w:enterCombat(r)
	w:advance(0.5)
	noCopyBox(r, W, "a fight")
	w:leaveCombat(r)
	w:advance(1)
	W.UI.SelectTab("Trips")
	w:advance(0.5)
	noCopyBox(r, W, "another page")
	clickBars(w, r, W, "on Trips")
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end)

-- a player whose server's type nobody knows, a minute after login, with the window open
local function asking(o)
	o = o or {}
	o.world, o.realm, o.allowMissing = { realm = "" }, "", true
	local w, r, W = rider(o)
	W.Ruleset = function() return nil end
	W.ServerId = function() return 77 end
	w:advance(65)
	W.UI.Toggle(true)
	w:advance(3)
	return w, r, W
end

test("v3 inflight: the realm question: the region stays on the row, one tap on a type answers, nothing else does", function()
	local w, r, W = asking()
	local set
	W.SetRuleset = function(rs) set = rs return true end
	local f = Row.unfold(w, r)
	local t = f.types
	tidy(f, { f.row, f.region, t.PvE, t.PvP, t.RP, t.RPPvP, t.HC, f.notNow }, "the realm question")
	Row.tap(w, r, "US")
	ok(Row.shows(r), "it stays") eq(set, nil, "the region alone is no answer")
	Row.tap(w, r, "RPPvP")
	eq(set, "US-RPPvP") ok(not Row.shows(r), "answered")
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end)

test("v3 inflight: the realm question waits for its answer: after a cinematic, with the window shut and opened, and after a reload", function()
	local w, r, W = asking()
	ok(Row.shows(r), "it asks")
	cinematic(w, r)
	if not W.UI.IsShown() then W.UI.Toggle(true) w:advance(1) end
	ok(Row.shows(r), "after a cinematic")
	W.UI.Toggle(false)
	w:advance(90)
	W.UI.Toggle(true)
	w:advance(1)
	ok(Row.shows(r), "opened again")
	r = w:reload(r)
	r.W.Ruleset = function() return nil end
	r.W.ServerId = function() return 77 end
	w:advance(65)
	r.W.UI.Toggle(true)
	w:advance(3)
	ok(Row.shows(r), "after a reload")
	Row.tap(w, r, "Not now")
	ok(not Row.shows(r), "Not now is an answer")
	r.W.UI.Toggle(false)
	w:advance(5)
	r.W.UI.Toggle(true)
	w:advance(5)
	ok(not Row.shows(r), "and it stays away")
	T.clean(w)
end)

test("v3 inflight: the realm question stands inside the window, whole, on a screen 1024 wide too", function()
	for _, loc in ipairs({ "enUS", "deDE", "ruRU" }) do
		for _, wide in ipairs({ 1024, 1365 }) do
			local w, r, W = asking({ screenW = wide, locale = loc })
			local what = loc .. " " .. wide
			local f = Row.unfold(w, r)
			local a, b = H.rect(f), H.rect(W.UI.state.phone or W.UI.state.win)
			ok(a.l >= b.l and a.l + a.w <= b.l + b.w + 0.5, what .. ": inside: " .. a.l .. ".." .. a.l + a.w .. ", window " .. b.l .. ".." .. b.l + b.w)
			local t = f.types
			tidy(f, { f.row, f.region, t.PvE, t.PvP, t.RP, t.RPPvP, t.HC, f.notNow }, what)
			T.clean(w)
		end
	end
end)
