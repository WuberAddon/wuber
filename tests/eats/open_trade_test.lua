-- Wuber Eats E4, Open trade on proven builds only (design U5, U6; Wuber/Core/Runtime.lua W.Try / W.IsProven,
-- Wuber/UI/Eats/Handover.lua): on a build where InitiateTrade has not been proven the button is never shown and
-- InitiateTrade is never called on any path (also not from a timer); W.Try records a call that returned with no block
-- (WuberDB.provenBuild[build][cap]) and never a blocked one (a late block clears it); on a proven build the button shows, lights for the order's
-- buyer as the target ("Get close first" while the range is not plainly known), and calls InitiateTrade only inside its
-- own click; a block hides it again; in combat it says "After combat".
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "eats open trade"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER = T.ANA, T.BEA

-- a spy on the Mage's InitiateTrade: calls and whether each came inside a hardware click
local function spy(w, m)
	local s = { n = 0, clicks = 0 }
	local orig = m.env.InitiateTrade
	m.env.InitiateTrade = function(unit)
		s.n = s.n + 1
		if w.hardware == m then s.clicks = s.clicks + 1 end
		s.unit = unit
		return orig(unit)
	end
	return s
end

local function handover(m)
	local con = E.console(m)
	return con and con.handover and con.handover.wuberHandover, con
end

test("eats open trade: W.Try records a call that returned with no block; never a blocked one", function()
	local w = T.newWorld()
	local r = T.rider(w, MAGE)
	T.settle(w)
	local W = r.W
	ok(type(W.IsProven) == "function", "W.IsProven is there")
	if type(W.IsProven) ~= "function" then T.clean(w) return end
	local build = W.Build()
	eq(W.IsProven("e4-cap"), false, "not proven before")
	eq((W.Try("e4-cap", function() return 1 end)), true, "the call ran")
	eq(W.IsProven("e4-cap"), true, "proven after a call with no block")
	eq(W.db.provenBuild[build]["e4-cap"], true, "saved per build")
	W.Try("e4-blocked", function() r:fire("ADDON_ACTION_BLOCKED", "Wuber", "InitiateTrade()") end)
	eq(W.IsProven("e4-blocked"), false, "a blocked call proves nothing")
	eq(W.IsBlocked("e4-blocked"), true, "and is blocked")
	W.Try("e4-error", function() error("boom") end)
	eq(W.IsProven("e4-error"), false, "an error proves nothing")
	W.RetryBlocked()
	eq(W.IsProven("e4-cap"), true, "Retry blocked actions keeps what was proven")
	T.clean(w)
end)

test("eats open trade: a block that arrives just after W.Try returned never leaves the build proven", function()
	local w = T.newWorld()
	local r = T.rider(w, MAGE)
	T.settle(w)
	local W = r.W
	if type(W.IsProven) ~= "function" then ok(false, "W.IsProven is there") T.clean(w) return end
	eq((W.Try("e4-late", function() return 1 end)), true, "the call returned with no block")
	eq(W.IsProven("e4-late"), true, "proven for the moment")
	-- the game names the block a moment later, outside the guard (within 0.5 s)
	r:fire("ADDON_ACTION_BLOCKED", "Wuber", "UNKNOWN()")
	eq(W.IsBlocked("e4-late"), true, "the late block is noted")
	W.RetryBlocked()
	eq(W.IsBlocked("e4-late"), false, "Retry blocked actions forgets the block")
	eq(W.IsProven("e4-late"), false, "and the build is not proven: the late block cleared it")
	T.clean(w)
end)

test("eats open trade: on an unproven build the button never shows and InitiateTrade is never called", function()
	local w, m, b, id = E.accepted()
	if not id then ok(false, "an accepted order") T.clean(w) return end
	local Em = m.W.Eats
	ok(type(Em.TradeOpenable) == "function", "Eats.TradeOpenable is there")
	local s = spy(w, m)
	m.player.target = b.player
	m:fire("PLAYER_TARGET_CHANGED")
	eq(Em.TradeOpenable and Em.TradeOpenable(), false, "not openable on this build")
	if T.HAVE_UI then
		local h = handover(m)
		ok(h ~= nil, "the hand-over is drawn")
		ok(h and not (h.open and H.visible(h.open)), "no Open trade button")
		eq(#m:findText(m.W.L["Open trade"], false, true), 0, "no Open trade anywhere")
	end
	w:advance(30) -- (timers, beacons, refreshes: none may open a trade)
	eq(s.n, 0, "InitiateTrade never called")
	eq(m.player.trade, nil, "no trade opened")
	T.clean(w)
end)

test("eats open trade: on a proven build the button shows, lights for the buyer, calls only inside its click", function()
	local w, m, b, id = E.accepted()
	if not (id and T.HAVE_UI and type(m.W.Eats.TradeOpenable) == "function") then ok(T.HAVE_UI ~= true or false, "Eats.TradeOpenable is there") T.clean(w) return end
	local Em, W = m.W.Eats, m.W
	W.db.provenBuild = W.db.provenBuild or {}
	W.db.provenBuild[W.Build()] = { ["trade-open"] = true }
	local s = spy(w, m)
	eq(Em.TradeOpenable(), true, "openable on a proven build")
	local h = handover(m)
	ok(h and h.open and H.visible(h.open), "Open trade shows")
	eq(h and h.lit, false, "not lit: no target")
	-- a click with no target (or someone else) opens nothing
	if h and h.open then m:click(h.open) end -- direct-click: the console/card is built in a bare test holder (stacked copies at CENTER); the test pins the button's own OnClick
	eq(s.n, 0, "no target: nothing called")
	m.player.target = b.player
	m:fire("PLAYER_TARGET_CHANGED")
	w:advance(0.1)
	h = handover(m)
	eq(h and h.lit, true, "lit: the order's buyer is the target")
	w:advance(20)
	eq(s.n, 0, "never from a timer or event")
	if h and h.open then m:click(h.open) end -- direct-click: the console/card is built in a bare test holder (stacked copies at CENTER); the test pins the button's own OnClick
	eq(s.n, 1, "InitiateTrade once, from the click")
	eq(s.clicks, 1, "inside the hardware click")
	eq(s.unit, "target", "on the target")
	ok(m.player.trade ~= nil, "the trade window opened")
	T.clean(w)
end)

test("eats open trade: range not plainly known -> 'Get close first', the button stays", function()
	local w, m, b, id = E.accepted()
	if not (id and T.HAVE_UI and type(m.W.Eats.TradeOpenable) == "function") then ok(T.HAVE_UI ~= true or false, "Eats.TradeOpenable is there") T.clean(w) return end
	local W = m.W
	W.db.provenBuild = W.db.provenBuild or {}
	W.db.provenBuild[W.Build()] = { ["trade-open"] = true }
	m.player.target = b.player
	for _, how in ipairs({ "nil", "error", "secret" }) do
		m:probeFail("CheckInteractDistance", how)
		m:fire("PLAYER_TARGET_CHANGED")
		local h, con = handover(m)
		ok(h and h.open and H.visible(h.open), how .. ": Open trade still shows")
		ok(con and E.says(con.handover, W.L["Get close first"]), how .. ": Get close first")
	end
	m:probeFail("CheckInteractDistance", nil)
	m:fire("PLAYER_TARGET_CHANGED")
	local h, con = handover(m)
	ok(con and not E.says(con.handover, W.L["Get close first"]), "in range: no line")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("eats open trade: a block hides the button again; in combat 'After combat'", function()
	local w, m, b, id = E.accepted()
	if not (id and T.HAVE_UI and type(m.W.Eats.TradeOpenable) == "function") then ok(T.HAVE_UI ~= true or false, "Eats.TradeOpenable is there") T.clean(w) return end
	local Em, W = m.W.Eats, m.W
	W.db.provenBuild = W.db.provenBuild or {}
	W.db.provenBuild[W.Build()] = { ["trade-open"] = true }
	m.player.target = b.player
	m:fire("PLAYER_TARGET_CHANGED")
	-- combat first: refused with the line, nothing called
	local s = spy(w, m)
	w:enterCombat(m)
	local h, con = handover(m)
	if h and h.open then m:click(h.open) end -- direct-click: the console/card is built in a bare test holder (stacked copies at CENTER); the test pins the button's own OnClick
	eq(s.n, 0, "nothing called in combat")
	ok(con and E.says(con.handover, W.L["After combat"]), "After combat (on the console that was clicked)")
	w:leaveCombat(m)
	ok(con and not E.says(con.handover, W.L["After combat"]), "the line goes when combat ends")
	-- the game blocks it: hidden from then on
	m.env.InitiateTrade = function() m:fire("ADDON_ACTION_BLOCKED", "Wuber", "InitiateTrade()") end
	h = handover(m)
	if h and h.open then m:click(h.open) end -- direct-click: the console/card is built in a bare test holder (stacked copies at CENTER); the test pins the button's own OnClick
	eq(W.IsBlocked("trade-open"), true, "blocked on this build")
	eq(Em.TradeOpenable(), false, "not openable any more")
	h = handover(m)
	ok(h and not (h.open and H.visible(h.open)), "the button is hidden again")
	ok(E.says(con.handover, W.Lf("Right-click %s's portrait, then Trade.", BUYER)), "the by-hand line stands")
	T.clean(w)
end)
