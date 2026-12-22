-- tests/v3_moments/cards_test.lua: the drawn cards of UI/Moments.lua and the moments of FX/Moments.lua: when they leave the screen and
-- come again, that a click does what the card said, that nothing with words is scaled and that no word stands in the open.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local S = H.state

local function settled()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { saved = { Wuber = { coach = true, newsSeen = "99.0.0" } } })
	w:advance(15)
	return w, c, c.W, c.W.UI
end
local function done(w)
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end
local function up(f) return f ~= nil and f.open == true and H.visible(f) and true or false end
local function inside(f, top)
	while f do
		if f == top then return true end
		f = f:GetParent()
	end
	return false
end
-- the driver's saved count, with one piece of news that waits
local function titleDue(c)
	c.W.Char().rank = { n = 10, seen = {} }
	c.W.Fire("DRIVE_RANK", 10, 2, "Cabbie", true)
end
local function claimDue(c)
	local ch = c.W.Char()
	c.W.PIONEER_LEFT = 50
	ch.rank = { n = 420, seen = {}, cardSeen = 99 }
	ch.firstFareSeen, ch.pioneerClaimSeen = true, nil
	c.W.UI.RankCard()
end
local function offer(c, id, who)
	c.W.Raincheck.Mine = function() return { { id = id, state = "offered", driver = who, cover = 5000 } } end
	return c.W.UI.RaincheckOffer()
end

test("v3 moments cards: a fight puts each card away, not seen, and it comes again after it", function()
	local w, c, W, UI = settled()
	-- a milestone
	W.Fire("MILESTONE", "first", { "first" })
	w:advance(1)
	ok(up(UI.state.pop), "the milestone is up")
	w:enterCombat(c)
	w:advance(0.5)
	ok(not H.visible(UI.state.pop), "gone in the fight")
	w:advance(10)
	eq(W.Mod("UI.Moments").popCount(), 1, "it waits")
	w:leaveCombat(c)
	w:advance(2)
	ok(up(UI.state.pop), "back")
	w:advance(5)
	ok(up(UI.state.pop), "for its whole seven seconds")
	UI.state.pop:Close(true)
	w:advance(1)
	-- the driver's title
	titleDue(c)
	w:advance(1.5)
	local card = UI.state.rankCard
	ok(up(card), "the title is up")
	eq(W.Char().rank.cardSeen, 2, "seen")
	w:enterCombat(c)
	w:advance(0.5)
	ok(not H.visible(card), "gone in the fight")
	eq(W.Char().rank.cardSeen, nil, "and not seen")
	w:leaveCombat(c)
	w:advance(3)
	ok(up(card), "back")
	card:Close(true)
	w:advance(1)
	-- a raincheck, with the window shut
	local f = offer(c, "r1", "Mia Runner")
	w:advance(1)
	ok(up(f), "the offer is up")
	w:enterCombat(c)
	w:advance(0.5)
	ok(not H.visible(f), "gone in the fight")
	w:leaveCombat(c)
	w:advance(3)
	ok(up(f), "back: it was not answered")
	done(w)
end)

test("v3 moments cards: they step aside when the game itself asks something, and come again after it", function()
	local w, c, W, UI = settled()
	local asks = false
	c.env.StaticPopup1 = { IsVisible = function() return asks end }
	W.Fire("MILESTONE", "first", { "first" })
	w:advance(1)
	ok(up(UI.state.pop), "up")
	asks = true
	w:advance(1)
	ok(not H.visible(UI.state.pop), "Accept summon is on the screen: the card is not")
	asks = false
	w:advance(2.5)
	ok(up(UI.state.pop), "back")
	done(w)
end)

test("v3 moments cards: the milestone card is one button, but not for the click that was on its way when it came", function()
	local w, c, W, UI = settled()
	W.Fire("MILESTONE", "first", { "first" })
	local pop = UI.state.pop
	w:advance(0.3)
	c:clickOn(pop)
	w:advance(0.3)
	ok(up(pop), "still there")
	ok(not UI.IsShown(), "nothing opened")
	c:clickOn(pop)
	w:advance(1)
	ok(UI.IsShown() and UI.state.tab == "Trips", "Wuber on Trips")
	ok(not H.visible(pop), "the card went")
	done(w)
end)

test("v3 moments cards: a newer raincheck on the open card: Accept answers the one that is drawn", function()
	local w, c, W, UI = settled()
	local sent = {}
	W.Raincheck.Accept = function(id) sent[#sent + 1] = id return true end
	local f = offer(c, "r1", "Mia Runner")
	w:advance(1)
	ok(f.head:GetText():find("^Mia"), "Mia's")
	offer(c, "r2", "Anita Lift")
	w:advance(1)
	ok(f.head:GetText():find("^Anita"), "now Anita's")
	c:clickOn(f.yes)
	eq(table.concat(sent, ","), "r2", "hers is accepted")
	w:advance(1)
	ok(not H.visible(f), "and the card goes")
	done(w)
end)

test("v3 moments cards: a click that was on its way presses no answer, on the card, on the sheet and on a newer offer", function()
	local w, c, W, UI = settled()
	local sent = {}
	W.Raincheck.Accept = function(id) sent[#sent + 1] = "yes " .. id return true end
	W.Raincheck.Decline = function(id) sent[#sent + 1] = "no " .. id return true end
	local function said() return table.concat(sent, ", ") end
	local f = offer(c, "r1", "Mia Runner")
	w:advance(0.1)
	c:clickOn(f.yes)
	c:clickOn(f.no)
	eq(said(), "", "the card has just come: nothing is answered")
	ok(up(f), "and it stays")
	w:advance(1)
	offer(c, "r2", "Anita Lift")
	w:advance(0.1)
	c:clickOn(f.yes)
	eq(said(), "", "another offer under the mouse: not answered either")
	w:advance(0.6)
	c:clickOn(f.no)
	eq(said(), "no r2", "after half a second it is")
	w:advance(1)
	-- the sheet in the open window: first where its button ends up, then another offer with clicks on that place while it rises
	UI.Show("Ride")
	w:advance(1)
	local s = offer(c, "r3", "Dan")
	ok(s ~= f and s.open, "the sheet is up")
	w:advance(1)
	local r, tab = H.rect(s.yes), UI.state.tab
	c:clickOn(s.close)
	w:advance(1)
	ok(not s.open, "closed")
	offer(c, "r4", "Dan")
	for _ = 1, 4 do
		c:clickAt(r.l + r.w / 2, r.b + r.h / 2)
		w:advance(0.1)
	end
	eq(said(), "no r2", "nothing yet")
	eq(UI.state.tab, tab, "no tab was hit")
	ok(s.open and H.visible(s.yes), "and no click beside the rising sheet has put it away")
	w:advance(0.6)
	c:clickOn(s.yes)
	eq(said(), "no r2, yes r4", "then the click counts")
	done(w)
end)

test("v3 moments cards: Tell the guild can't be pressed in the card's first half second", function()
	local w, c, W, UI = settled()
	c.env.IsInGuild = function() return true end
	titleDue(c)
	local card = UI.state.rankCard
	w:advance(0.1)
	ok(up(card) and card.pill:IsShown(), "the title with its pill")
	eq(UI.Share.Target(), nil, "the button that posts has no target yet")
	w:advance(0.7)
	ok(UI.Share.Target() == card.pill, "now it has")
	done(w)
end)

test("v3 moments cards: a new title takes the place of the claim, which comes again; the claim opens on its own click only", function()
	local w, c, W, UI = settled()
	claimDue(c)
	w:advance(1)
	local card = UI.state.rankCard
	ok(up(card) and card.view == "claim", "the claim is up")
	W.Char().rank.cardSeen = nil
	W.Fire("DRIVE_RANK", 420, 4, "Chauffeur", true)
	w:advance(1.5)
	eq(card.view, "title", "the title came")
	eq(W.Char().pioneerClaimSeen, nil, "the claim is not seen")
	card:showDetails()
	eq(card.view .. " " .. tostring(card.opened), "title nil", "a title has no second page")
	card:Close(true)
	w:advance(2)
	ok(up(card) and card.view == "claim", "the claim again")
	c:clickOn(card.claimBtn)
	w:advance(0.5)
	eq(card.head:GetText(), W.myName, "whose claim it is")
	ok(card.count:GetText():find("420", 1, true), "and how many")
	ok(not card.claimBtn:IsShown(), "no button in the picture")
	done(w)
end)

test("v3 moments cards: only the picture pops, never a word; with Reduce motion all of it stands there at once", function()
	local w, c, W, UI = settled()
	local function wordsIn(top)
		for _, o in ipairs(c.widgets) do
			if S[o].otype == "FontString" and (S[o].text or "") ~= "" and inside(o:GetParent(), top) then return S[o].text end
		end
	end
	W.Fire("MILESTONE", "first", { "first" })
	w:advance(0.2)
	local pop = UI.state.pop
	eq(wordsIn(pop.hero), nil, "the part that pops has no words")
	eq(wordsIn(pop.portal), nil, "nor has the portal")
	eq(pop:GetScale(), 1, "the card itself is not scaled")
	pop:Close(true)
	w:advance(1)
	W.db.reduceMotion = true
	W.Fire("SETTINGS", "reduceMotion")
	W.Fire("MILESTONE", "loyal", { "loyal" })
	w:advance(0.5)
	eq(pop.portal.v.open, 1, "the portal is open")
	eq(pop.hero:GetAlpha(), 1, "the medal is there")
	eq(W.FX.Stats().playing, 0, "no light plays")
	done(w)
end)

test("v3 moments: every word of the thanks, GLOW UP, BALLER MODE and the crown stands on its plate, and none takes a click", function()
	local w, c, W = settled()
	local M, FX = W.Mod("FX.Moments"), W.FX
	local plays = {
		{ "the thanks", M.ThanksCard, "plate", function() FX.PlayThanks({ id = "g1", driver = "Mia Runner", price = 5000 }, 1) end, M.thanksStop },
		{ "GLOW UP", M.GlowCard, "panel", function() FX.OnGlow({ side = "rider", tier = 3, wasTier = 2, up = true }, "Mia") end, M.StopGlow },
		{ "BALLER MODE", M.BallerCard, "plate", function() FX.OnBaller() end, M.StopBaller },
		{ "the crown", M.VigCard, "plate", function() FX.OnVig(true) end, M.StopVig },
	}
	for _, play in ipairs(plays) do
		local name, get, plate, start, stop = play[1], play[2], play[3], play[4], play[5]
		start()
		w:advance(1.5)
		local card = get()
		ok(card and H.visible(card), name .. " plays")
		eq(card:GetFrameStrata(), "LOW", name .. ": under every window")
		local on, n = H.rect(card[plate]), 0
		for _, o in ipairs(c.widgets) do
			if S[o].otype == "FontString" and (S[o].text or "") ~= "" and H.visible(o) and inside(o:GetParent(), card) then
				local r = H.rect(o)
				n = n + 1
				ok(r.l >= on.l and r.l + r.w <= on.l + on.w and r.b >= on.b and r.b + r.h <= on.b + on.h, name .. ": " .. S[o].text .. " is on the plate")
			end
			if S[o].kind == "frame" and inside(o, card) then ok(not S[o].mouse, name .. ": takes no click") end
		end
		eq(n, 2, name .. ": its words")
		stop()
		ok(not H.visible(card), name .. ": stopped at once")
	end
	done(w)
end)
