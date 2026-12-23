-- tests/v3_moments/data_test.lua: the cards of UI/Moments.lua as plain data and clicks, with no window and no card built, and the one
-- question all moments ask before they start (never in a fight, during a cast, a ride, or while the game itself asks something).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function settled(name)
	local w = T.newWorld()
	local c = T.rider(w, name or T.TESTCHAR, { saved = { Wuber = { coach = true, newsSeen = "99.0.0" } } })
	w:advance(15)
	return w, c, c.W, c.W.Mod("UI.Moments")
end
local function done(w)
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end
-- what a card says, large to small
local function said(d) return table.concat({ d.kicker or "-", d.title or "-", d.sub or "-" }, " | ") end
local function shown(f) return f and H.visible(f) and true or false end

test("v3 moments data: a milestone, several at once, and a level", function()
	local w, _, W, M = settled()
	local d = M.Data({ view = "medal", id = "loyal", ids = { "loyal" } })
	eq(d.kicker .. " | " .. d.title, "Milestone | " .. W.MilestoneInfo("loyal").name .. " unlocked!", "its name")
	eq(d.tile .. " " .. d.icon, "ms_tile_extra ms_heart", "its picture")
	eq(d.sub, W.MilestoneInfo("loyal").desc, "what it was for")
	eq(d.gold, false, "in its own colour")
	d = M.Data({ view = "medal", id = "loyal", ids = { "loyal", "nightowl", "tier2", "explorer" } }, d)
	ok(d.sub:find("Plus 2 more milestones.", 1, true), "the others are counted, a level is no milestone: " .. d.sub)
	d = M.Data({ view = "medal", id = "tier2", ids = { "tier2" } }, d)
	eq(said(d), "Level up | You're a Silver rider! | Drivers now see you as a Silver rider.", "a level")
	eq(d.tile, "tier_silver", "its whole medal")
	eq(d.icon, nil, "and nothing left of the card before it")
	d = M.Data({ view = "medal", id = "not_known" }, d)
	eq(said(d), "Milestone | not_known unlocked! | ", "one this version does not know")
	eq(W.UI.state.pop, nil, "no card was built")
	done(w)
end)

test("v3 moments data: a new title, the first fare", function()
	local w, _, W, M = settled()
	local d = M.Data({ view = "title", news = { kind = "title", rung = 2, n = 10, title = "Cabbie" } })
	eq(said(d), "New title | Cabbie | 10 verified summons", "a title")
	eq(d.top, false, "in the theme's word colour")
	W.IsCreator = function() return true end
	d = M.Data({ view = "title", news = { kind = "title", rung = W.TOP_RANK_RUNG, n = 1000, title = "Literally Uber" } }, d)
	eq(d.top and d.founder, true, "a top title is gold, the founder has a crest of their own")
	d = M.Data({ view = "firstFare", news = { kind = "firstFare", copper = 5000, who = "Dan Miller", n = 1, rung = 1, title = "Learner", nextAt = 10, nextTitle = "Cabbie" } }, d)
	eq(said(d), "First fare! | 50s from Dan | Learner · 1 of 10 to Cabbie", "the first fare")
	eq(d.share, 0.1, "how far to the next title")
	eq(d.top, nil, "nothing left of the title")
	ok(d.shareTip:find("first Wuber fare", 1, true), "what a click posts")
	done(w)
end)

test("v3 moments data: the Pioneer Driver claim, closed, open and on a realm nobody knows", function()
	local w, c, W, M = settled()
	local news = { kind = "claim", n = 420 }
	local d = M.Data({ view = "claim", news = news })
	eq(said(d), "Pioneer Driver | 420 confirmed summons. | You can claim a Pioneer Driver place.", "the question")
	eq(d.claim.label .. " " .. d.claim.act, "Show my claim claim", "its button")
	W.Ruleset = function() return "EU-PvE" end
	c.env.date = function() return "2026-12-22" end
	d = M.Data({ view = "claim", news = news, open = true }, d)
	eq(table.concat({ d.title, d.ruleset, d.count, d.when }, " | "), W.myName .. " | Realm type: EU-PvE | Confirmed summons: 420 | 2026-12-22", "the claim")
	eq(d.claim, nil, "no button any more")
	W.Ruleset = function() return nil end
	eq(M.Data({ view = "claim", news = news, open = true }).ruleset, "Realm type: not known. Please write it in your post.", "unknown realm")
	done(w)
end)

test("v3 moments data: a raincheck in its four wordings, and its two buttons carry the offer that was drawn", function()
	local w, c, W, M = settled()
	local at = c.env.time() + 6 * 86400
	local day = W.UI.RaincheckDate(at)
	local function sub(cover, expires) return M.Data({ view = "raincheck", offer = { id = "r1", state = "offered", driver = "Mia Runner", cover = cover, expires = expires } }).sub end
	eq(sub(5000, at), "One summon at no charge, up to 50s, until " .. day .. ".", "both")
	eq(sub(5000), "One summon at no charge, up to 50s.", "no date")
	eq(sub(nil, at), "One summon at no charge, until " .. day .. ".", "no cover")
	eq(sub(), "One summon at no charge.", "neither")
	local d = M.Data({ view = "raincheck", offer = { id = "r1", state = "offered", service = "Mia's Rides" } })
	eq(d.title, "Mia's Rides offers a raincheck", "the service, when no driver is named")
	eq(M.Data({ view = "raincheck", offer = { id = "r2" } }).title, "Your driver offers a raincheck", "nobody named")

	local accepted, declined, sent = {}, {}, true
	W.Raincheck.Accept = function(id) accepted[#accepted + 1] = id return sent end
	W.Raincheck.Decline = function(id) declined[#declined + 1] = id return true end
	W.Raincheck.Mine = function() return { { id = "r1", state = "offered", driver = "Mia Runner" }, { id = "r0", state = "active" } } end
	eq(M.NextOffer().id, "r1", "the one that waits")
	sent = false
	local fine, why = W.UI.Act(M, d.yes.act, d.yes.arg)
	eq(tostring(fine) .. " " .. tostring(why), "false unsent", "an Accept that could not go says so")
	eq(M.NextOffer().id, "r1", "and the offer stays open")
	sent = true
	eq((W.UI.Act(M, d.yes.act, d.yes.arg)), true, "sent")
	eq(table.concat(accepted, ","), "r1,r1", "for the offer on the card")
	eq(W.UI.state.rcKept.r1, "Mia's Rides", "who gave it, for the note that follows")
	eq(M.NextOffer(), nil, "answered")
	W.Raincheck.Mine = function() return { { id = "r2", state = "offered" } } end
	local two = M.Data({ view = "raincheck", offer = M.NextOffer() })
	eq((W.UI.Act(M, two.no.act, two.no.arg)), true, "No thanks")
	eq(table.concat(declined, ","), "r2", "to its driver")
	eq(M.NextOffer(), nil, "and never again")
	eq((W.UI.Act(M, "accept", nil)), false, "an answer to nothing asks nobody")
	eq(#accepted, 2, "nothing went")
	done(w)
end)

test("v3 moments data: the note about a driver opens that driver as the player's own pick", function()
	local w, _, W, M = settled()
	local d = { short = "Mia", price = 5000, dest = "Orgrimmar" }
	eq(M.OnlineNote("fav", d, 1), "Mia is online · 50s to Orgrimmar", "a favourite")
	eq(M.OnlineNote("fav", d, 3), "3 favourites online · Mia 50s to Orgrimmar", "three")
	eq(M.OnlineNote("watch", d, 1), "A driver to Orgrimmar is online · Mia 50s", "a watched place")
	eq(M.OnlineNote("watch", d, 2), "2 drivers to Orgrimmar are online · from 50s", "two")
	eq(M.OnlineNote("watch", d, 1, true), "Mia now summons to Orgrimmar · 50s. Your bounty ended.", "the bounty's place")
	local order = {}
	W.UI.Picked = function(slot) order[#order + 1] = "picked " .. slot return true end
	W.UI.Show = function(page, key) order[#order + 1] = page .. " " .. key end
	W.UI.Act(M, "driver", "mia runner")
	eq(table.concat(order, ", "), "picked request, confirm mia runner", "said before the page is drawn")
	done(w)
end)

test("v3 moments: what holds a card back, and what does not", function()
	local w, c, W, M = settled()
	eq(M.Held("milestone"), nil, "free")
	eq(M.Held("rank"), nil, "free")
	local cast, channel
	c.env.UnitCastingInfo = function(u) if u == "player" then return cast end end
	c.env.UnitChannelInfo = function(u) if u == "player" then return channel end end
	for _, what in ipairs({ "milestone", "rank", "raincheck" }) do
		cast = "Hearthstone"
		eq(M.Held(what), "cast", what .. ": a cast")
		cast, channel = nil, "Ritual of Summoning"
		eq(M.Held(what), "cast", what .. ": a channel")
		channel = nil
		eq(M.Held(what), nil, what .. ": over")
		for _, name in ipairs({ "StaticPopup1", "TradeFrame", "SendMailFrame" }) do
			local was = c.env[name]
			c.env[name] = { IsVisible = function() return true end }
			eq(M.Held(what), "game", what .. ": the game's " .. name)
			c.env[name] = was
		end
	end
	W.ride = { id = "h1", driver = "Mia Runner", driverKey = "mia runner", dest = "Undercity", price = 5000, state = "accepted", at = c.env.GetTime(), service = "x" }
	eq(M.Held("milestone"), "ride", "a ride on its way")
	eq(M.Held("raincheck"), nil, "an offer is the answer to the rider's own ask")
	W.ride = nil
	w:enterCombat(c)
	eq(M.Held("raincheck"), "combat", "a fight")
	w:leaveCombat(c)
	done(w)
end)

test("v3 moments: a milestone earned during a cast comes when it is over", function()
	local w, c, W = settled()
	local cast = "Hearthstone"
	c.env.UnitCastingInfo = function(u) if u == "player" then return cast end end
	W.Fire("MILESTONE", "first", { "first" })
	w:advance(5)
	ok(not shown(W.UI.state.pop), "not during it")
	cast = nil
	w:advance(1.2)
	ok(shown(W.UI.state.pop), "after it")
	done(w)
end)

test("v3 moments: a new title waits for the driver's own summon to end", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w)
	d.W.Char().rank = { n = 10, seen = {} }
	local cast = "Ritual of Summoning"
	d.env.UnitChannelInfo = function(u) if u == "player" then return cast end end
	d.W.Fire("DRIVE_RANK", 10, 2, "Cabbie", true)
	w:advance(5)
	ok(not shown(d.W.UI.state.rankCard), "not while they summon")
	eq(d.W.Char().rank.cardSeen, nil, "and it is not marked as seen")
	cast = nil
	w:advance(2.5)
	ok(shown(d.W.UI.state.rankCard), "then it comes")
	done(w)
end)

test("v3 moments: GLOW UP, the thanks, BALLER MODE and the crown never start during a cast", function()
	local w, c, W = settled()
	local M, FX = W.Mod("FX.Moments"), W.FX
	local cast = "Hearthstone"
	c.env.UnitCastingInfo = function(u) if u == "player" then return cast end end
	FX.OnGlow({ side = "rider", tier = 3, wasTier = 2, up = true }, "Mia")
	FX.OnBaller()
	W.db.vig, W.db.vigSeen = true, nil
	FX.OnVig()
	W.ride = { id = "t1", driver = "Mia Runner", driverKey = "mia runner", dest = "Undercity", price = 5000, state = "done", arrivedAt = 1 }
	M.thanksWatch(W.ride)
	w:advance(3)
	eq(M.GlowRun(), nil, "GLOW UP waits")
	eq(M.BallerRun(), nil, "BALLER MODE does not start")
	eq(M.ThanksRun(), nil, "the thanks wait")
	eq(W.db.vigSeen, nil, "the crown waits, and is not marked as seen")
	cast = nil
	w:advance(1.1)
	ok(M.ThanksRun(), "the thanks play")
	eq(W.db.vigSeen, true, "the crown plays")
	w:advance(12)
	eq(M.GlowPending(), nil, "GLOW UP has played too")
	done(w)
end)

test("v3 moments: in Calm and with Reduce motion GLOW UP and BALLER MODE stand still for 3 s, and go at once for a fight or a cast", function()
	local w, c, W = settled()
	local M, FX = W.Mod("FX.Moments"), W.FX
	local show = {
		["GLOW UP"] = { function() FX.OnGlow({ side = "rider", tier = 2, up = true }, "Bob") end, function() return M.GlowRun(), M.GlowCard() end },
		["BALLER MODE"] = { FX.OnBaller, function() return M.BallerRun(), M.BallerCard() end },
	}
	local function places(f, out) -- where all of it stands
		out[#out + 1] = ("%.1f,%.1f"):format(f:GetLeft() or 0, f:GetBottom() or 0)
		for _, r in ipairs({ f:GetRegions() }) do if r:IsShown() then out[#out + 1] = ("%.1f,%.1f"):format(r:GetLeft() or 0, r:GetBottom() or 0) end end
		for _, k in ipairs({ f:GetChildren() }) do if k:IsShown() then places(k, out) end end
		return out
	end
	for _, how in ipairs({ "Calm", "Reduce motion" }) do
		W.db.fx, W.db.reduceMotion = how == "Calm" and "light" or "full", how ~= "Calm" or nil
		for name, m in pairs(show) do
			local what = how .. ", " .. name
			local function begin()
				w:advance(5)
				m[1]()
				w:advance(0.5)
				local run, card = m[2]()
				ok(run and run.calm and card:IsShown(), what .. ": it is up, and still")
				return card
			end
			local card = begin()
			local at = table.concat(places(card, {}), " ")
			w:advance(2)
			ok(card:IsShown(), what .. ": 2.5 s later it can still be read")
			eq(table.concat(places(card, {}), " "), at, what .. ": nothing of it has moved")
			w:advance(0.6)
			ok(not card:IsShown() and not m[2](), what .. ": gone after 3 s")
			begin()
			c:fire("UNIT_SPELLCAST_START", "party1", "Cast-1", 8690)
			ok(card:IsShown(), what .. ": somebody else's cast is nothing to it")
			c:fire("UNIT_SPELLCAST_START", "player", "Cast-2", 8690)
			ok(not card:IsShown() and not m[2](), what .. ": a cast")
			begin()
			c:fire("UNIT_SPELLCAST_CHANNEL_START", "player", "Cast-3", 698)
			ok(not card:IsShown() and not m[2](), what .. ": a channel")
			begin()
			w:enterCombat(c)
			ok(not card:IsShown() and not m[2](), what .. ": a fight")
			w:leaveCombat(c)
		end
	end
	W.db.fx, W.db.reduceMotion = "full", nil
	done(w)
end)

test("v3 moments: do big moments play in Calm? One value, and today it says no", function()
	local w, _, W = settled()
	local M, FX = W.Mod("FX.Moments"), W.FX
	local ride = { id = "c1", driver = "Mia Runner", price = 5000 }
	eq(M.PLAY_IN_CALM, false, "as in 2.9")
	local want = { full = { "full", false }, light = { "still", true }, off = { "off", nil } }
	for _, level in ipairs({ "full", "light", "off" }) do
		W.db.fx = level
		eq(M.Motion(), want[level][1], level)
		local run = FX.PlayThanks(ride, 1)
		eq(run and run.still, want[level][2], level .. ": the thanks")
		M.thanksStop()
	end
	W.db.fx = "light"
	FX.OnBaller()
	eq(M.BallerRun().calm, true, "Calm: BALLER MODE keeps still")
	M.StopBaller()
	M.PLAY_IN_CALM = true
	eq(M.Motion(), "full", "the other answer: they play")
	eq(FX.PlayThanks(ride, 1).still, false, "the thanks move")
	M.thanksStop()
	FX.OnBaller()
	eq(M.BallerRun().calm, false, "BALLER MODE too")
	M.StopBaller()
	W.db.reduceMotion = true
	eq(M.Motion(), "still", "Reduce motion wins")
	W.db.reduceMotion = nil
	M.PLAY_IN_CALM = false
	done(w)
end)
