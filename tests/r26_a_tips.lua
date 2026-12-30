-- Round 26 item 1 (group A): since 3.0.0 no tip comes at a login, after a /reload or with the window, whatever an older Wuber saved. A tip
-- that is asked for comes on Ride's Home from every tab, Show me rings the thing it is about, and ShowAgain (the Help row, /wuber tips)
-- brings the same tip back in the same session. Uses the real tip texts (UI.TipTexts).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

-- a reload in the game: PLAYER_ENTERING_WORLD(false, true) (the harness's new client says true, false)
local function asReload(_, client)
	local orig = client.fire
	client.fire = function(self, ev, ...)
		if ev == "PLAYER_ENTERING_WORLD" then return orig(self, ev, false, true) end
		return orig(self, ev, ...)
	end
end

local function login(w, saved, opts)
	opts = opts or {}
	local c = T.rider(w, T.TESTCHAR, { saved = saved or { Wuber = { coach = true } }, class = opts.class, prepare = opts.prepare })
	w:advance(2)
	return c, c.W, c.W.Mod("UI.Tips")
end

-- opens the phone; tab: the tab it opens on (selected before the tip's first look)
local function open(w, W, tab)
	W.UI.Toggle(true)
	if tab then W.UI.SelectTab(tab) end
	w:advance(5)
end

local function shut(w, W)
	W.UI.Toggle(false)
	w:advance(1)
end

local function cardUp(Mod)
	local c = Mod.Card()
	return c and H.visible(c) and c or nil
end

local function count(t)
	local n = 0
	for _ in pairs(t or {}) do n = n + 1 end
	return n
end

local function onHome(W)
	local ui = W.Mod("UI.Kit").ui
	return ui.tab == "Ride" and ui.screen == "home"
end

test("r26 A: a tip an older Wuber had saved as due comes neither at the login nor after a /reload, and the window stays on its tab", function()
	local w = T.newWorld()
	local c, W, Mod = login(w, { Wuber = { coach = true, tipsPending = true } }, { class = "WARLOCK" })
	open(w, W, "Drive")
	ok(not cardUp(Mod), "none at the login")
	eq(W.Mod("UI.Kit").ui.tab, "Drive", "and nothing moves the window to Ride")
	shut(w, W)
	local saved = w:logout(c)
	local _, W2, Mod2 = login(w, saved, { class = "WARLOCK", prepare = asReload })
	for _, tab in ipairs({ "Drive", "Trips", "Ride" }) do
		open(w, W2, tab)
		ok(not cardUp(Mod2), "none after the /reload, on " .. tab)
		eq(W2.Mod("UI.Kit").ui.tab, tab, "the window stays on its tab")
		shut(w, W2)
	end
	eq(count(W2.db.tipsSeen), 0, "none counts as seen")
	T.clean(w)
end)

test("r26 A: asked for from Drive the tip comes on Ride's Home, once; another open brings nothing", function()
	local w = T.newWorld()
	local _, W, Mod = login(w, nil, { class = "WARLOCK" })
	open(w, W, "Drive")
	ok(Mod.ShowNow(), "asked for")
	w:advance(2)
	local card = cardUp(Mod)
	ok(card, "the tip")
	ok(onHome(W), "on the Ride tab's Home")
	eq(card.text:GetText() .. " " .. card.line:GetText(), W.Mod("UI.TipTexts").list[1].text, "the first tip") -- (3.0.0: its first sentence is the card's title)
	eq(count(W.db.tipsSeen), 1, "one seen")
	shut(w, W)
	open(w, W, "Drive")
	ok(not cardUp(Mod), "second open: nothing")
	eq(W.Mod("UI.Kit").ui.tab, "Drive", "and the phone stays on the tab it opened on")
	shut(w, W)
	open(w, W)
	ok(not cardUp(Mod), "third open on Home: nothing")
	eq(count(W.db.tipsSeen), 1, "still one seen")
	T.clean(w)
end)

test("r26 A: Show me rings the tip's target for about 3 s; ShowAgain brings the same tip back", function()
	local w = T.newWorld()
	local c, W, Mod = login(w)
	open(w, W)
	ok(Mod.ShowNow(), "asked for")
	w:advance(1)
	local card = cardUp(Mod)
	ok(card, "card")
	local id = Mod.state.current.id
	eq(id, "fly_or_summon", "the first tip (Home)")
	local target = W.Mod("UI.TipTexts").Target(id)
	ok(target and H.visible(target), "its target shows")
	card.show:Click()
	ok(not H.visible(card), "Show me closes the card")
	w:advance(1)
	ok(onHome(W), "on the tip's screen")
	local ring = Mod.state.ring
	ok(ring and H.visible(ring) and ring:GetAlpha() > 0, "a gold ring shows")
	local rr, tr = H.rect(ring), H.rect(target)
	ok(rr.l <= tr.l and rr.b <= tr.b and rr.l + rr.w >= tr.l + tr.w and rr.b + rr.h >= tr.b + tr.h, "round the target")
	w:advance(4)
	ok(not H.visible(ring), "gone after about 3 s")
	ok(Mod.ShowAgain(), "ShowAgain")
	w:advance(1)
	card = cardUp(Mod)
	ok(card, "the card is back")
	eq(Mod.state.current.id, id, "the same tip again")
	-- /wuber tips brings it back too
	card.close:Click()
	w:advance(1)
	ok(not cardUp(Mod), "closed")
	W.SlashCommand("tips")
	w:advance(1)
	ok(cardUp(Mod), "/wuber tips brings it back")
	eq(Mod.state.current.id, id, "the same tip")
	T.clean(w)
end)

test("r26 A: every tip has a Show me target", function()
	local w = T.newWorld()
	local _, W = login(w)
	for _, tip in ipairs(W.Mod("UI.TipTexts").list) do
		ok(type(tip.target) == "string" and tip.target ~= "", "target for " .. tip.id)
	end
	T.clean(w)
end)
