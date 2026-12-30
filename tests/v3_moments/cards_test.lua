-- tests/v3_moments/cards_test.lua: what UI/Moments.lua draws and the moments of FX/Moments.lua: when they leave the screen and come
-- again, that a click does what was said, that nothing with words is scaled and that no word stands in the open. (3.0.0) What the player
-- earned is a line in the window they open; a click on the driver's news brings its card.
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
-- the window open and past its first moments
local function open(w, c)
	c.W.UI.Toggle(true)
	w:advance(3)
end
-- the line in the window, or nil
local function line(c) local l = c.W.UI.state.pop return up(l) and l or nil end
local function claimDue(c)
	local ch = c.W.Char()
	c.W.PIONEER_LEFT = 50
	ch.rank = { n = 420, seen = {}, cardSeen = 99 }
	ch.firstFareSeen, ch.pioneerClaimSeen = true, nil
	c.W.UI.RankCard()
end

test("v3 moments cards: what was earned waits, saved, for the window: nothing over the game, not after a fight, not after a reload", function()
	local w, c, W, UI = settled()
	W.Fire("MILESTONE", "first", { "first" })
	titleDue(c)
	w:advance(30)
	eq(line(c), nil, "nothing with the window shut")
	ok(not up(rawget(c.env, "WuberTitleCard")), "no card either")
	w:enterCombat(c)
	w:advance(5)
	w:leaveCombat(c)
	w:advance(5)
	eq(line(c), nil, "nor after a fight")
	c = w:reload(c)
	w:advance(20)
	eq(line(c), nil, "nor after a reload")
	open(w, c)
	ok(line(c), "the window is opened: it is said there")
	eq(line(c).arg.id, "first", "the milestone first")
	w:advance(12)
	eq(line(c) and line(c).arg.view, "title", "then the title")
	eq(#c.W.db.milestoneNews, 0, "the milestone was shown")
	done(w)
end)

test("v3 moments cards: a fight puts each away, not seen, and it comes again after it", function()
	local w, c, W, UI = settled()
	open(w, c)
	-- a milestone
	W.Fire("MILESTONE", "first", { "first" })
	w:advance(1)
	ok(line(c), "the milestone is said")
	w:enterCombat(c)
	w:advance(0.5)
	ok(not H.visible(UI.state.pop), "gone in the fight")
	w:advance(10)
	eq(#W.db.milestoneNews, 1, "it waits")
	w:leaveCombat(c)
	w:advance(2)
	if not UI.IsShown() then open(w, c) end
	ok(line(c), "back")
	w:advance(5)
	ok(line(c), "for its whole eight seconds")
	w:advance(6)
	eq(line(c), nil, "then it goes")
	eq(#W.db.milestoneNews, 0, "and was shown")
	-- the driver's title: the line, and its card from a click
	titleDue(c)
	w:advance(1.5)
	ok(line(c), "the title is said")
	eq(W.Char().rank.cardSeen, nil, "not seen before the click")
	c:clickOn(line(c))
	w:advance(1)
	local card = UI.state.rankCard
	ok(up(card), "the click brings the card")
	eq(W.Char().rank.cardSeen, 2, "seen")
	w:enterCombat(c)
	w:advance(0.5)
	ok(not H.visible(card), "gone in the fight")
	eq(W.Char().rank.cardSeen, nil, "and not seen")
	w:leaveCombat(c)
	w:advance(3)
	if not UI.IsShown() then open(w, c) end
	ok(not up(card), "the card does not come back by itself")
	ok(line(c), "its line does")
	c:clickOn(line(c))
	w:advance(1)
	ok(up(card), "and brings it again")
	card:Close(true)
	w:advance(1)
	eq(W.Char().rank.cardSeen, 2, "closed by the player: seen")
	done(w)
end)

test("v3 moments cards: nothing is said while the game itself asks something, and it comes after it; the card of a title steps aside", function()
	local w, c, W, UI = settled()
	local asks = true
	c.env.StaticPopup1 = { IsVisible = function() return asks end }
	open(w, c)
	W.Fire("MILESTONE", "first", { "first" })
	w:advance(3)
	eq(line(c), nil, "Accept summon is on the screen: the line is not")
	asks = false
	w:advance(2.5)
	ok(line(c), "then it is")
	w:advance(12)
	titleDue(c)
	w:advance(1)
	c:clickOn(line(c))
	w:advance(1)
	local card = UI.state.rankCard
	ok(up(card), "the title's card")
	asks = true
	w:advance(1)
	ok(not H.visible(card), "goes when the game asks")
	asks = false
	w:advance(2.5)
	ok(line(c), "and is said again")
	done(w)
end)

test("v3 moments cards: the milestone's line is one button to the Trips page; its x only puts it away", function()
	local w, c, W, UI = settled()
	open(w, c)
	W.Fire("MILESTONE", "first", { "first" })
	w:advance(1)
	c:clickOn(line(c))
	w:advance(1)
	ok(UI.IsShown() and UI.state.tab == "Trips", "Wuber on Trips")
	eq(line(c), nil, "the line went")
	UI.SelectTab("Ride")
	W.Fire("MILESTONE", "loyal", { "loyal" })
	w:advance(1)
	c:clickOn(line(c).x)
	w:advance(1)
	eq(line(c), nil, "closed")
	eq(UI.state.tab, "Ride", "and nothing else happened")
	eq(#W.db.milestoneNews, 0, "it is not said again")
	done(w)
end)

test("v3 moments cards: Tell the guild can't be pressed in the card's first half second", function()
	local w, c, W, UI = settled()
	c.env.IsInGuild = function() return true end
	titleDue(c)
	local card = UI.RankCard()
	w:advance(0.1)
	ok(up(card) and card.pill:IsShown(), "the title with its pill")
	eq(UI.Share.Target(), nil, "the button that posts has no target yet")
	w:advance(0.7)
	ok(UI.Share.Target() == card.pill, "now it has")
	done(w)
end)

test("v3 moments cards: a new title is said before the claim, which comes after it; the claim opens on its own click only", function()
	local w, c, W, UI = settled()
	claimDue(c)
	w:advance(1)
	ok(UI.Bug.ClaimShown(), "the claim is up")
	UI.Bug.CloseClaim(true)
	w:advance(1)
	W.Char().pioneerClaimSeen = nil
	W.Char().rank.cardSeen = nil
	W.Fire("DRIVE_RANK", 420, 4, "Chauffeur", true)
	open(w, c)
	eq(line(c) and line(c).arg.view, "title", "the title is said first")
	c:clickOn(line(c))
	w:advance(1.5)
	local card = UI.state.rankCard
	eq(card.view, "title", "the title came")
	eq(W.Char().pioneerClaimSeen, nil, "the claim is not seen")
	card:Close(true)
	w:advance(2)
	eq(line(c) and line(c).arg.view, "claim", "then the claim is said")
	c:clickOn(line(c))
	w:advance(1)
	ok(UI.Bug.ClaimShown() and not up(card), "the claim again, in its sheet")
	eq(W.Char().pioneerClaimSeen, true, "said")
	done(w)
end)

test("v3 moments cards: only the picture pops, never a word; with Reduce motion all of it stands there at once", function()
	local w, c, W, UI = settled()
	local function wordsIn(top)
		for _, o in ipairs(c.widgets) do
			if S[o].otype == "FontString" and (S[o].text or "") ~= "" and inside(o:GetParent(), top) then return S[o].text end
		end
	end
	titleDue(c)
	local pop = UI.RankCard()
	w:advance(0.2)
	eq(wordsIn(pop.hero), nil, "the part that pops has no words")
	eq(wordsIn(pop.portal), nil, "nor has the portal")
	eq(pop:GetScale(), 1, "the card itself is not scaled")
	pop:Close(true)
	w:advance(1)
	W.db.reduceMotion = true
	W.Fire("SETTINGS", "reduceMotion")
	W.Char().rank.cardSeen = nil
	ok(UI.RankCard() == pop, "again")
	w:advance(0.5)
	eq(pop.portal.v.open, 1, "the portal is open")
	eq(pop.hero:GetAlpha(), 1, "the emblem is there")
	eq(W.FX.Stats().playing, 0, "no light plays")
	done(w)
end)

test("v3 moments: every word of GLOW UP, BALLER MODE and the crown stands on its plate, and none takes a click", function()
	local w, c, W = settled()
	local M, FX = W.Mod("FX.Moments"), W.FX
	local plays = {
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

test("v3 moments cards: a line of two lines of words is inside the window's edge and off the page's buttons, in every look", function()
	local before = H.textMetrics
	H.textMetrics = dofile(T.dir .. "/../tools/preview/textlayout.lua") -- (words wrap as in the game)
	local fine, why = pcall(function() for _, look in ipairs({ "mix", "phone", "glass" }) do
		local w, c, W, UI = settled()
		W.Theme.SetLook(look)
		open(w, c)
		UI.Toggle(false)
		w:advance(1)
		local one
		for _, news in ipairs({ { id = "loyal", ids = { "loyal" } }, { mage = 6 } }) do
			W.db.milestoneNews = { news }
			open(w, c)
			local l = line(c)
			ok(l, look .. ": control: the line is there")
			local r = H.rect(l)
			if news.mage then
				ok(r.h > one.h + 1, look .. (": control: two lines of words: %s, %.1f, %.1f"):format(l.words:GetText(), r.h, one.h))
				ok(math.abs(r.b + r.h - one.b - one.h) < 0.1, look .. ": the same top edge as with one line")
				for _, b in ipairs({ UI.state.gear, UI.state.close }) do
					local at = H.rect(b)
					ok(at.b + at.h <= r.b, look .. (": off the page's buttons (%.1f)"):format(r.b - at.b - at.h))
				end
			end
			one = r
			UI.Toggle(false)
			w:advance(1)
		end
		done(w)
	end end)
	H.textMetrics = before
	if not fine then error(why, 0) end
end)
