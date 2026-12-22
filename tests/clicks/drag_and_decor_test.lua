-- The rest of what can come between a drawn button and its invisible one: a drag of the window that ends, or whose end never comes (attack 5); the
-- nine themes' own frames (attack 8: decoration must never take the mouse); one Request button for a list of drivers (attack 9).
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local O = dofile(T.dir .. "/lib/overlays.lua")
local red = dofile(T.dir .. "/lib/known_red.lua")(T)

local function drive()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	local W = d.W
	W.db.coach, W.db.sizeAsked = true, true
	W.Char().wizard = true
	W.Driver.AdvertPlan = function() return { channel = "1. General", macro = "/1 [Wuber] Summons to Orgrimmar 50s", text = "[Wuber] Summons to Orgrimmar 50s" } end
	W.UI.Toggle(true)
	w:advance(1)
	W.UI.SelectTab("Drive")
	w:advance(1.5)
	W.Driver.SetOnline(true)
	w:advance(1.5)
	local v = W.Driver.ui.console
	local function whole(when)
		for _, p in ipairs({ { "the big button", v.slot, d.env.WuberDriveButton }, { "the advert button", v.advert, d.env.WuberAdvertButton } }) do
			local all, got = O.reach(d, p[2], p[3])
			ok(all > 0 and got == all, when .. ": " .. p[1] .. " takes the click at " .. got .. " of " .. all .. " points")
		end
		local f = O.faults(d)
		ok(#f == 0, when .. ": " .. table.concat(f, "; "))
	end
	whole("before")
	return w, d, W, whole
end

-- the bar the window is dragged by: a child of the window, across its whole width, that is registered for drag
local function bar(c)
	local win = c.W.UI.state.win
	for _, f in ipairs(c.widgets) do
		local s = H.state[f]
		if s.parent == win and s.drag and s.scripts and s.scripts.OnDragStart and H.visible(f) and H.rect(f).h > 40 then return f end
	end
	error("the window has no bar to drag it by")
end
local function run(f, script) H.state[f].scripts[script](f, "LeftButton") end

-- every part of the window the player can take it by, with a point where the mouse really gets it: { frame, { x, y } }
local function grips(c)
	local out, win = {}, c.W.UI.state.win
	for _, f in ipairs(c.widgets) do
		local s = H.state[f]
		if s.drag and #s.drag > 0 and s.scripts and s.scripts.OnDragStart and O.isUnder(f, win) and H.visible(f) then
			for _, p in ipairs(O.points(f)) do
				if c:frameAt(p[1], p[2]) == f then out[#out + 1] = { f, p } break end
			end
		end
	end
	return out
end

test("clicks drag: the window is dragged and dropped by each of its grips: every invisible button is on its drawn one again at once, and after a tab switch", function()
	local w, d, W, whole = drive()
	local n = #grips(d)
	ok(n >= 2, "the phone's top bar and the header are grips (" .. n .. ")")
	for i = 1, n do
		local g, before = grips(d)[i], H.rect(W.UI.state.win).l
		local by, when = i % 2 == 1 and -120 or 120, "grip " .. i
		d:drag(g[1], by, 20, g[2])
		ok(math.abs(H.rect(W.UI.state.win).l - before) > 50, when .. ": the window did move")
		whole(when .. ", dropped")
		w:advance(1.2)
		whole(when .. ", a second later")
		-- (a drag that did not end shows now: nothing is laid again while the window counts as held)
		W.UI.SelectTab("Ride")
		w:advance(1.5)
		W.UI.SelectTab("Drive")
		w:advance(1.5)
		whole(when .. ", to another tab and back")
	end
	T.clean(w)
end)

test("clicks drag: a fight starts while the window is held: nothing invisible takes a click, and all is in place after the fight", function()
	local w, d, W, whole = drive()
	local b = bar(d)
	run(b, "OnDragStart")
	w:advance(0.3)
	w:enterCombat(d)
	w:advance(1)
	local f = O.faults(d)
	ok(#f == 0, "held in a fight: " .. table.concat(f, "; "))
	run(b, "OnDragStop")
	w:advance(1)
	w:leaveCombat(d)
	w:advance(1.5)
	whole("after the fight")
	eq(#w.violations, 0, "nothing blocked")
	T.clean(w)
end)

test("clicks drag: the window is shut while it is held: the drag is over, all is in place when it opens again", function()
	local w, d, W, whole = drive()
	run(bar(d), "OnDragStart")
	w:advance(0.3)
	W.UI.Toggle(false)
	w:advance(1)
	W.UI.Toggle(true)
	w:advance(1)
	W.UI.SelectTab("Drive")
	w:advance(1.5)
	whole("open again")
	T.clean(w)
end)

-- Request mends itself on the click that missed (UI.RequestMissed: "a drag left hanging"); nothing does that for the others.
red("clicks drag: a drag whose end never comes: the driver switches tabs and the big button still summons",
	{ fails = "after two tab switches: the big button takes the click at 0 of 29", turns = "when a drag left hanging is ended for every button, not only by UI.RequestMissed" }, function()
	local w, d, W, whole = drive()
	run(bar(d), "OnDragStart")
	w:advance(3)
	W.UI.SelectTab("Ride")
	w:advance(1.5)
	W.UI.SelectTab("Drive")
	w:advance(3)
	whole("after two tab switches")
	T.clean(w)
end)

test("clicks decor: in every theme each point of Request reaches the invisible button, and nothing invisible is left anywhere else", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local c = T.rider(w, T.TESTCHAR)
	T.settle(w)
	T.goOnline(d)
	c.W.db.coach, c.W.db.sizeAsked = true, true
	T.openConfirm(c, "anita lift")
	w:advance(1.5)
	local Th, n = c.W.Theme, 0
	for _, id in ipairs(Th.THEME_ORDER) do
		Th.SetTheme(id)
		w:advance(1.2)
		eq(Th.current or c.W.db.theme or id, id, "the theme is on")
		local all, got = O.reach(c, c.W.UI.state.screens.confirm.request, c.env.WuberRequestButton)
		ok(all == O.ALL and got == O.ALL, id .. ": Request takes the click at " .. got .. " of " .. all .. " points")
		local f = O.faults(c)
		ok(#f == 0, id .. ": " .. table.concat(f, "; "))
		n = n + 1
	end
	ok(n >= 9, "all themes were tried (" .. n .. ")")
	T.clean(w)
end)

test("clicks decor: in every theme the big button and the advert button take the click all over", function()
	local w, d, W, whole = drive()
	for _, id in ipairs(W.Theme.THEME_ORDER) do
		W.Theme.SetTheme(id)
		w:advance(1.2)
		whole(id)
	end
	T.clean(w)
end)

test("clicks rows: two drivers in the list: a row opens its own driver's card, one click on Request asks and whispers to that one only", function()
	for _, who in ipairs({ T.ANITA, T.BOB }) do
		local w = T.newWorld()
		local a = T.driver(w, T.ANITA)
		local b = T.driver(w, T.BOB, { spot = "Orgrimmar" })
		local r = T.rider(w, T.TESTCHAR, { spot = { mapID = 1411, x = 0.5, y = 0.5, zone = "Durotar", sub = "" } })
		T.settle(w)
		T.goOnline(a)
		T.goOnline(b)
		r.W.db.coach, r.W.db.sizeAsked = true, true
		w:advance(8)
		r.W.UI.Toggle(true)
		w:advance(3)
		local key = r.W.Key(who)
		local card = r.W.UI.state.cards[key]
		ok(card and H.visible(card), who .. " is in the list")
		ok(r:scrollIntoView(card) or r:onScreen(card), "the row is in view")
		w:advance(1)
		local over = O.faults(r)
		ok(#over == 0, "the list: " .. table.concat(over, "; "))
		ok(not r.env.WuberRequestButton:IsShown(), "no invisible Request button lies on the list")
		r:clickOn(card)
		w:advance(1.5)
		eq(r.W.UI.state.confirmKey, key, "the row's own driver's card")
		local all, got = O.reach(r, r.W.UI.state.screens.confirm.request, r.env.WuberRequestButton)
		ok(all == O.ALL and got == O.ALL, "Request takes the click all over (" .. got .. " of " .. all .. ")")
		r:clickOn(r.W.UI.state.screens.confirm.request)
		w:advance(1)
		eq(#T.msgs(w, "R", T.TESTCHAR), 1, "one request")
		eq(#w.whispers, 1, "one whisper")
		eq(w.whispers[1].to, who, "to the driver of that row")
		T.clean(w)
	end
end)
