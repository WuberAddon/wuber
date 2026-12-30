-- Round 25 T1 (group A): the tip card (UI.Tips). Since 3.0.0 it comes only when the player asks for it (/wuber tips):
-- the next unseen eligible tip in order; Show me / Next tip; never in combat or during a ride; beside the window, folded and unfolded, at
-- several UI scales. The tip texts are group C's (UI.TipTexts): these tests put a fake list in its table so they run with or without it.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local FAKE = {
	{ id = "fly_or_summon", text = "Fly or summon? Wuber shows what flying costs and how long, before you book.", driver = false, screen = "home" },
	{ id = "world_view", text = "Click World to see every driver on the whole map, with flight routes and boats.", driver = false, screen = "world" },
	{ id = "drive_open", text = "Press Open and riders come to you. The big button always says the next click.", driver = true, screen = "drive" },
	{ id = "passphrase", text = "Drivers can show a two-word passphrase, so you know you've got the right Warlock, and so on and on.", driver = false, screen = "ride" },
}

local function fake(W)
	local m = W.Mod("UI.TipTexts")
	m.list = FAKE
	-- (round 32) the World tip waits for a window that can open the World view: these tests are about the order
	local Fold = W.UI and W.UI.Fold
	if Fold then Fold.RealFits = Fold.RealFits or Fold.Fits Fold.Fits = function() return true end end
	local shown = {}
	m.Show = function(tip) shown[#shown + 1] = tip.id return true end
	return shown
end

-- a reload in the game: PLAYER_ENTERING_WORLD(false, true) (the harness's reload says true, false)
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
	local shown = fake(c.W)
	if opts.realFits and c.W.UI and c.W.UI.Fold then c.W.UI.Fold.Fits = c.W.UI.Fold.RealFits end
	return c, c.W, c.W.Mod("UI.Tips"), shown
end

local function open(w, W)
	W.UI.Toggle(true)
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

local function relog(w, c)
	local saved = w:logout(c)
	return saved
end

-- (3.0.0) the words on the card: a tip's first sentence stands large, without its full stop, and the rest under it
local function said(card)
	local one, two = card.text:GetText() or "", card.line:GetText() or ""
	if two == "" then return one end
	return one .. (one:find("[%?!]$") and " " or ". ") .. two
end

-- (3.0.0) the card stands beside the window: whole on the screen, over no part of the window
local function beside(c, card, what)
	local a, b, s = H.rect(card), H.rect(c.env.WuberFrame), H.rect(c.env.UIParent)
	ok(a.l + a.w <= b.l + 0.5 or b.l + b.w <= a.l + 0.5 or a.b + a.h <= b.b + 0.5 or b.b + b.h <= a.b + 0.5, what .. ": not over the window")
	ok(a.l >= s.l - 0.5 and a.b >= s.b - 0.5 and a.l + a.w <= s.l + s.w + 0.5 and a.b + a.h <= s.b + s.h + 0.5, what .. ": whole on the screen")
end

-- (3.0.0) the player asks for a tip
local function ask(w, Mod, id)
	local shown, why = Mod.ShowNow(id)
	w:advance(3)
	return shown, why
end

test("r25 T1: no tip comes with the first open after a login; asked for, the first one shows beside the window", function()
	local w = T.newWorld()
	local c, W, Mod = login(w)
	eq(type(W.db.tipsSeen), "table", "tipsSeen saved")
	open(w, W)
	ok(not cardUp(Mod), "(3.0.0) no tip comes by itself")
	eq(next(W.db.tipsSeen), nil, "and none counts as seen")
	ok(ask(w, Mod), "asked for")
	local card = cardUp(Mod)
	ok(card, "the card shows")
	eq(said(card), FAKE[1].text, "the first tip")
	eq(W.db.tipsSeen.fly_or_summon, true, "marked seen when shown")
	eq(card:GetParent(), c.env.UIParent, "(3.0.0) a card of its own")
	beside(c, card, "the tip")
	shut(w, W)
	ok(not H.visible(card), "hidden with the window")
	open(w, W)
	ok(not H.visible(card), "and it does not come back with the window")
	T.clean(w)
end)

test("r25 T1: the next login goes on with the next unseen tip; driver tips only for drivers; after the last from the first again", function()
	local w = T.newWorld()
	local c, W, Mod = login(w)
	local got = {}
	for _ = 1, 4 do
		ask(w, Mod)
		local card = cardUp(Mod)
		got[#got + 1] = card and said(card) or "-"
		local saved = relog(w, c)
		c, W, Mod = login(w, saved)
	end
	eq(got[1], FAKE[1].text, "login 1")
	eq(got[2], FAKE[2].text, "login 2")
	eq(got[3], FAKE[4].text, "login 3 skips the driver tip (a Mage who never used Drive)")
	eq(got[4], FAKE[1].text, "every tip seen: asked for by hand it starts from the first again")
	eq(W.db.tipsSeen.world_view, nil, "and the others count as unseen again")
	T.clean(w)
end)

test("r25 T1: Warlocks and players who used Drive get the driver tips", function()
	local w = T.newWorld()
	local _, W, Mod = login(w, { Wuber = { coach = true, tipsSeen = { fly_or_summon = true, world_view = true } } }, { class = "WARLOCK" })
	ask(w, Mod)
	local card = cardUp(Mod)
	ok(card and said(card) == FAKE[3].text, "a Warlock gets the driver tip")
	T.clean(w)
	w = T.newWorld()
	local _, W2, Mod2 = login(w, { Wuber = { coach = true, tipsSeen = { fly_or_summon = true, world_view = true },
		chars = { ["someone else"] = { wizard = true } } } })
	eq(Mod2.UsedDrive(), true, "the Drive setup was finished on this account")
	ask(w, Mod2)
	card = cardUp(Mod2)
	ok(card and said(card) == FAKE[3].text, "a player who used Drive gets the driver tip")
	T.clean(w)
end)

test("r25 T1: no tip after a /reload, nor in a session whose login came before the coach marks were done", function()
	local w = T.newWorld()
	local _, W, Mod = login(w, nil, { prepare = asReload })
	open(w, W)
	ok(not cardUp(Mod), "a reload shows no tip")
	T.clean(w)
	w = T.newWorld()
	local _, W2, Mod2 = login(w, { Wuber = {} })
	W2.db.coach = true -- the coach marks done during this session
	open(w, W2)
	ok(not cardUp(Mod2), "tips start from the next login")
	eq(W2.db.tipsSeen.fly_or_summon, nil, "nothing marked seen")
	T.clean(w)
end)

test("r25 T1: never in combat or during a ride, also when asked for; a fight hides it unseen; the old switch off changes nothing", function()
	local w = T.newWorld()
	local c, W, Mod = login(w)
	open(w, W)
	w:enterCombat(c)
	local shown, why = ask(w, Mod)
	eq(shown, false) eq(why, "combat", "not in combat")
	ok(not cardUp(Mod), "no card in combat")
	w:leaveCombat(c)
	W.ride = { id = "r1", driver = "Anita Lift", state = "summoning", dest = "Undercity" }
	shown, why = ask(w, Mod)
	eq(shown, false) eq(why, "ride", "not during a ride")
	ok(not cardUp(Mod), "no card during a ride")
	eq(W.db.tipsSeen.fly_or_summon, nil, "nothing seen yet")
	W.ride = nil
	W.UI.Show("home")
	w:advance(1)
	ok(ask(w, Mod), "it comes after the ride")
	ok(cardUp(Mod), "the card")
	w:enterCombat(c)
	w:advance(0.5)
	ok(not cardUp(Mod), "combat hides it")
	eq(W.db.tipsSeen.fly_or_summon, nil, "and it is the next one again")
	w:leaveCombat(c)
	w:advance(30)
	ok(not cardUp(Mod), "it does not come back by itself")
	T.clean(w)
	w = T.newWorld()
	local _, W2, Mod2 = login(w, { Wuber = { coach = true, tipsOn = false, tipsPending = true } })
	open(w, W2)
	ok(not cardUp(Mod2), "old saved values: no card by itself")
	ok(ask(w, Mod2) and cardUp(Mod2), "and one that is asked for comes all the same")
	T.clean(w)
end)

test("r25 T1: Show me and Next tip; after the last one a line without buttons that goes by itself", function()
	local w = T.newWorld()
	local _, W, Mod, shown = login(w)
	open(w, W)
	ask(w, Mod)
	local card = cardUp(Mod)
	ok(card, "card")
	card.next:Click()
	eq(said(card), FAKE[2].text, "Next tip shows the next one now")
	eq(W.db.tipsSeen.world_view, true, "and marks it seen")
	card.show:Click()
	eq(shown[1], "world_view", "Show me opens that tip's screen (UI.TipTexts.Show)")
	ok(not H.visible(card), "and closes the card")
	ask(w, Mod)
	card = cardUp(Mod)
	ok(card, "ShowNow")
	eq(said(card), FAKE[4].text, "the next unseen")
	ok(card.never == nil, "(3.0.0) no Don't show again: a tip never comes unasked")
	card.next:Click()
	eq(said(card), Mod.DONE_LINE, "after the last one it says so")
	ok(said(card):find("/wuber tips", 1, true), "and where to see them again")
	ok(not H.visible(card.show) and not H.visible(card.next), "no buttons on that line")
	w:advance(9)
	ok(not H.visible(card), "the line closes by itself")
	T.clean(w)
end)

test("r25 T1: ShowNow opens the window; the first unseen, every tip seen: from the first; a given tip", function()
	local w = T.newWorld()
	local _, W, Mod = login(w, { Wuber = { coach = true, tipsSeen = { fly_or_summon = true } } })
	ok(not W.UI.IsShown(), "window shut")
	ok(ask(w, Mod), "ShowNow opens the phone")
	local card = cardUp(Mod)
	ok(W.UI.IsShown() and card, "phone open with the card")
	eq(said(card), FAKE[2].text, "the first unseen")
	eq(W.db.tipsSeen.fly_or_summon, true, "what was seen stays seen")
	Mod.Hide()
	ok(not H.visible(card), "hidden")
	W.db.tipsSeen = { fly_or_summon = true, world_view = true, passphrase = true }
	ok(ask(w, Mod), "every tip seen")
	eq(said(cardUp(Mod)), FAKE[1].text, "from the first")
	Mod.Hide()
	ok(Mod.ShowNow(Mod.Longest().id), "a given tip (the sweep's longest)")
	eq(said(card), FAKE[4].text, "the longest")
	T.clean(w)
end)

local function inside(a, b, what)
	ok(a.l >= b.l - 0.5 and a.b >= b.b - 0.5 and a.l + a.w <= b.l + b.w + 0.5 and a.b + a.h <= b.b + b.h + 0.5, what)
end

-- (3.0.0) the tip stands beside the window; where a wide window leaves no room it may lie over the window, never over a button that asks,
-- pays or summons. The two buttons stand side by side.
test("r25 T1: the tip stands beside the phone, folded and unfolded, at every UI scale", function()
	for _, sc in ipairs({ 0.64, 1, 1.4 }) do
		for _, wide in ipairs({ false, true }) do
			local w = T.newWorld()
			local c, W, Mod = login(w, nil, { realFits = true })
			c.wide = wide
			W.db.scale = sc
			open(w, W)
			if wide and not W.UI.Fold.IsUnfolded() then W.UI.Fold.Toggle() w:advance(2) end
			local tag = " at " .. sc .. (wide and " unfolded" or " folded")
			eq(W.UI.Fold.IsUnfolded(), wide, "fold state" .. tag)
			ok(not cardUp(Mod), "none by itself" .. tag)
			ok(ask(w, Mod), "one the player asks for comes" .. tag)
			local card = cardUp(Mod)
			ok(card, "card" .. tag)
			if not wide then beside(c, card, "the tip" .. tag) end
			inside(H.rect(card), H.rect(c.env.UIParent), "whole on the screen" .. tag)
			eq(W.Mod("UI.Coach").StandsOn(card, true), nil, "over no button that asks" .. tag)
			local cr = H.rect(card)
			for _, b in ipairs({ card.show, card.next, card.x }) do inside(H.rect(b), cr, "button inside the card" .. tag) end
			local a, b2 = H.rect(card.show), H.rect(card.next)
			ok(a.l + a.w <= b2.l + 0.5 or a.b >= b2.b + b2.h - 0.5, "Show me and Next tip do not touch" .. tag)
			T.clean(w)
		end
	end
end)
