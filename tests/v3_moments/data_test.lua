-- tests/v3_moments/data_test.lua: the cards of UI/Moments.lua as plain data and clicks, with no window and no card built, and the one
-- question all moments ask before they start (never in a fight, during a cast, a ride, or while the game itself asks something).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local V = dofile(T.dir .. "/lib/vig.lua")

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
	eq(d.title, W.MilestoneInfo("loyal").name .. " unlocked!", "its name")
	eq(d.line, d.title, "which is the line in the window")
	eq(d.tile .. " " .. d.icon, "ms_tile_extra ms_heart", "its picture")
	eq(d.sub, W.MilestoneInfo("loyal").desc, "what it was for")
	eq(d.gold, false, "in its own colour")
	d = M.Data({ view = "medal", id = "loyal", ids = { "loyal", "nightowl", "tier2", "explorer" } }, d)
	ok(d.sub:find("Plus 2 more milestones.", 1, true), "the others are counted, a level is no milestone: " .. d.sub)
	d = M.Data({ view = "medal", id = "tier2", ids = { "tier2" } }, d)
	eq(said(d), "- | You're a Silver rider! | Drivers now see you as a Silver rider.", "a level")
	eq(d.tile, "tier_silver", "its whole medal")
	eq(d.icon, nil, "and nothing left of the card before it")
	d = M.Data({ view = "medal", id = "not_known" }, d)
	eq(said(d), "- | not_known unlocked! | ", "one this version does not know")
	eq(W.UI.state.pop, nil, "no card was built")
	done(w)
end)

test("v3 moments data: a new title, the first fare", function()
	local w, _, W, M = settled()
	local d = M.Data({ view = "title", news = { kind = "title", rung = 2, n = 10, title = "Cabbie" } })
	eq(said(d), "New title | Cabbie | 10 verified summons", "a title")
	eq(d.line, "New title \194\183 Cabbie", "its line")
	eq(d.top, false, "in the theme's word colour")
	W.IsCreator = function() return true end
	d = M.Data({ view = "title", news = { kind = "title", rung = W.TOP_RANK_RUNG, n = 1000, title = "Literally Uber" } }, d)
	eq(d.top and d.founder, true, "a top title is gold, the founder has a crest of their own")
	d = M.Data({ view = "firstFare", news = { kind = "firstFare", copper = 5000, who = "Dan Miller", n = 1, rung = 1, title = "Learner", nextAt = 10, nextTitle = "Cabbie" } }, d)
	eq(said(d), "First fare! | 50s from Dan | Learner · 1 of 10 to Cabbie", "the first fare")
	eq(d.line, "First fare! \194\183 50s from Dan", "its line")
	eq(d.share, 0.1, "how far to the next title")
	eq(d.top, nil, "nothing left of the title")
	ok(d.shareTip:find("first Wuber fare", 1, true), "what a click posts")
	done(w)
end)

test("v3 moments data: the Pioneer Driver claim has a line only: the claim itself is the sheet of UI.Bug", function()
	local w, _, _, M = settled()
	local d = M.Data({ view = "claim", news = { kind = "claim", n = 420 } })
	eq(d.line, "You can claim a Pioneer Driver place.", "its line")
	eq(tostring(d.title) .. tostring(d.sub) .. tostring(d.claim), "nilnilnil", "no card")
	done(w)
end)

test("v3 moments data: the note about a driver opens that driver as the player's own pick", function()
	local w, _, W, M = settled()
	local d = { short = "Mia", price = 5000, dest = "Orgrimmar" }
	eq(M.OnlineNote("fav", d, 1), "Mia is online · 50s to Orgrimmar", "a favourite")
	eq(M.OnlineNote("fav", d, 3), "3 favourites online · Mia 50s to Orgrimmar", "three")
	eq(M.OnlineNote("watch", d, 1), "A driver to Orgrimmar is online · Mia 50s", "a watched place")
	eq(M.OnlineNote("watch", d, 2), "2 drivers to Orgrimmar are online · from 50s", "two")
	eq(M.OnlineNote("watch", d, 1, true), "Mia now summons to Orgrimmar · 50s.", "the bounty's place")
	local order = {}
	W.UI.Picked = function(slot) order[#order + 1] = "picked " .. slot return true end
	W.UI.Show = function(page, key) order[#order + 1] = page .. " " .. key end
	W.UI.Act(M, "driver", "mia runner")
	eq(table.concat(order, ", "), "picked request, confirm mia runner", "said before the page is drawn")
	done(w)
end)

test("v3 moments: what holds a card back, and what does not", function()
	local w, c, W, M = settled()
	eq(M.Held("line"), "shut", "the window is shut: nothing is said")
	W.UI.Toggle(true)
	w:advance(3)
	eq(M.Held("line"), nil, "free")
	local cast, channel
	c.env.UnitCastingInfo = function(u) if u == "player" then return cast end end
	c.env.UnitChannelInfo = function(u) if u == "player" then return channel end end
	for _, what in ipairs({ "line" }) do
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
	eq(M.Held("line"), "ride", "a ride on its way")
	W.ride = nil
	w:enterCombat(c)
	eq(M.Held("line"), "combat", "a fight")
	w:leaveCombat(c)
	done(w)
end)

test("v3 moments: a milestone earned during a cast comes when it is over", function()
	local w, c, W = settled()
	local cast = "Hearthstone"
	c.env.UnitCastingInfo = function(u) if u == "player" then return cast end end
	W.UI.Toggle(true)
	w:advance(3)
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
	d.W.UI.Toggle(true)
	w:advance(3)
	d.W.Fire("DRIVE_RANK", 10, 2, "Cabbie", true)
	w:advance(5)
	ok(not shown(d.W.UI.state.pop), "not while they summon")
	eq(d.W.Char().rank.cardSeen, nil, "and it is not marked as seen")
	cast = nil
	w:advance(2.5)
	ok(shown(d.W.UI.state.pop), "then it is said")
	eq(d.W.UI.state.pop.arg.view, "title")
	done(w)
end)

test("v3 moments: GLOW UP, BALLER MODE and the crown never start during a cast", function()
	local w, c, W = settled()
	local M, FX = W.Mod("FX.Moments"), W.FX
	local cast = "Hearthstone"
	c.env.UnitCastingInfo = function(u) if u == "player" then return cast end end
	FX.OnGlow({ side = "rider", tier = 3, wasTier = 2, up = true }, "Mia")
	FX.OnBaller()
	V.give(W)
	W.db.vigSeen = nil
	FX.OnVig()
	W.ride = { id = "t1", driver = "Mia Runner", driverKey = "mia runner", dest = "Undercity", price = 5000, state = "done", arrivedAt = 1 }
	W.Fire("RIDE", W.ride)
	w:advance(3)
	eq(M.GlowRun(), nil, "GLOW UP waits")
	eq(M.BallerRun(), nil, "BALLER MODE does not start")
	eq(W.db.vigSeen, nil, "the crown waits, and is not marked as seen")
	cast = nil
	w:advance(1.1)
	eq(#c:findText("Thanks for riding"), 0, "no thanks: the card after a ride is gone")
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
	eq(M.PLAY_IN_CALM, false, "as in 2.9")
	local want = { full = "full", light = "still", off = "off" }
	for _, level in ipairs({ "full", "light", "off" }) do
		W.db.fx = level
		eq(M.Motion(), want[level], level)
	end
	W.db.fx = "light"
	FX.OnBaller()
	eq(M.BallerRun().calm, true, "Calm: BALLER MODE keeps still")
	M.StopBaller()
	M.PLAY_IN_CALM = true
	eq(M.Motion(), "full", "the other answer: they play")
	FX.OnBaller()
	eq(M.BallerRun().calm, false, "BALLER MODE too")
	M.StopBaller()
	W.db.reduceMotion = true
	eq(M.Motion(), "still", "Reduce motion wins")
	W.db.reduceMotion = nil
	M.PLAY_IN_CALM = false
	done(w)
end)
