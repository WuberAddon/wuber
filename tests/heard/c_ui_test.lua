-- Heard in chat (the block, the secure button, the switch): what the rider sees and what a real click sends. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local HEADING = "Heard in chat"
local NOTE = "Not Wuber drivers. Wuber can't check what they wrote in public chat."
local SWITCH = "Show sellers heard in chat"

local function world(on, withDriver)
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	r.W.db.coach = true -- (the first-open guide was read: its card lies over the Whisper buttons, and since 3.0.0 a click on it whispers nobody)
	if withDriver then T.goOnline(d) end
	if on == true then r.W.db.heardSellers = true elseif on == false then r.W.db.heardSellers = false end
	return w, d, r
end

local function has(r, needle)
	for _, t in ipairs(r:visibleTexts()) do
		if t:find(needle, 1, true) then return t end
	end
	return nil
end

local function open(w, r)
	r.W.UI.Toggle(true)
	w:advance(2.5)
end

local function say(w, who, text) w:chatFrom(who, text, "CHANNEL", "Trade") end

-- the mouse goes to what the list shows of a button
local function pointAt(r, b)
	local pill, view = T.H.rect(b), T.H.rect(r.W.UI.state.screens.home.clip)
	r:moveMouse(pill.l + pill.w / 2, (math.max(pill.b, view.b) + math.min(pill.b + pill.h, view.b + view.h)) / 2)
end

local function count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end

test("heard ui: the block is hidden with the switch off", function()
	local w, d, r = world(false, false)
	say(w, "Dan Seller", "WTS summons to Undercity 2g")
	open(w, r)
	w:advance(3)
	eq(has(r, HEADING), nil, "no heading")
	eq(has(r, "Whisper"), nil, "no whisper button")
	T.clean(w)
end)

test("heard ui: with the switch on the block shows when no Wuber driver is open and hides when one is", function()
	for _, withDriver in ipairs({ true, false }) do
		local w, d, r = world(true, withDriver)
		open(w, r)
		say(w, "Dan Seller", "WTS summons to Undercity 2g")
		say(w, "Bea Seller", "WTS summons to Stratholme")
		w:advance(3)
		if withDriver then
			eq(has(r, HEADING), nil, "hidden when a Wuber driver is open")
			eq(count(r.W.UI.state.cards), 1, "driver card shows")
		else
			ok(has(r, HEADING), "the heading when no driver is open")
			ok(has(r, NOTE), "the line that says they are not Wuber drivers")
			ok(has(r, "Dan Seller"), "the seller's name")
			ok(has(r, "Summon to Undercity\n2g \194\183 just now"), "the place, and under it the price and the time (" .. table.concat(r:visibleTexts(), " | ") .. ")")
			ok(has(r, "no price given"), "no price given")
			eq(count(r.W.UI.state.cards), 0, "a heard row is no driver card")
		end
		T.clean(w)
	end
end)

test("heard ui: turning the switch off takes the block and the rows away", function()
	local w, d, r = world(true, false)
	open(w, r)
	say(w, "Dan Seller", "WTS summons to Undercity 2g")
	w:advance(3)
	ok(has(r, HEADING), "the block shows")
	r.W.db.heardSellers = false
	r.W.Fire("SETTINGS", "heardSellers")
	w:advance(3)
	eq(has(r, HEADING), nil, "the block is gone")
	eq(#r.W.Heard.List(), 0, "the rows are gone")
	T.clean(w)
end)

test("heard ui: the secure button is made at login and holds no text until a click", function()
	local w, d, r = world(true, true)
	open(w, r)
	local b = r.env.WuberHeardButton
	ok(b ~= nil, "WuberHeardButton exists")
	if b then eq(b:GetAttribute("macrotext") or "", "", "no text before a click") end
	T.clean(w)
end)

test("heard ui: a real click sends exactly one whisper and the row says so", function()
	local w, d, r = world(true, false)
	w:addBot("Dan Seller", { class = "WARLOCK" })
	open(w, r)
	say(w, "Dan Seller", "WTS summons to Undercity 2g")
	w:advance(3)
	-- the block stands under the empty state, below the fold: the rider scrolls to it, and the overlay follows
	local row = r.W.UI.state.screens.home.heardPool[1]
	ok(r:scrollIntoView(row.button), "scrolled to the row")
	w:advance(1.5)
	r:clickText("Whisper")
	w:advance(1)
	eq(#w.whispers, 1, "one whisper")
	local m = w.whispers[1]
	eq(m.to, "Dan Seller", "to the seller")
	eq(m.text, "WTB summon to Undercity for 2g", "the request line")
	ok(has(r, "Whispered. Watch your chat for the answer."), "the row after the click")
	local b = r.env.WuberHeardButton
	eq(b and b:GetAttribute("macrotext") or "", "", "the text is emptied after the click")
	T.clean(w)
end)

test("heard ui: after three whispers in a minute the next Whisper button is off, says when, and works again by itself", function()
	local w, d, r = world(true, false)
	local names = { "Dan Seller", "Bea Seller", "Cal Seller", "Eve Seller" }
	for _, n in ipairs(names) do w:addBot(n, { class = "WARLOCK" }) end
	open(w, r)
	for _, n in ipairs(names) do say(w, n, "WTS summons to Undercity 2g") w:advance(0.5) end
	w:advance(3)
	local pool = r.W.UI.state.screens.home.heardPool
	local function press(row)
		ok(r:scrollIntoView(row.button), "scrolled to the row")
		w:advance(1.5)
		pointAt(r, row.button)
		w:advance(1)
		r:clickOn(row.button)
		w:advance(1)
	end
	for i = 1, 3 do
		eq(pool[i].button.inactive and true or false, false, "button " .. i .. " is on")
		press(pool[i])
	end
	eq(#w.whispers, 3, "three whispers")
	local last = pool[4]
	eq(last.button.inactive, true, "the fourth is off: a click would do nothing")
	eq(r.W.UI.HeardBlock.Target(), nil, "and has no secure button over it")
	press(last)
	eq(#w.whispers, 3, "nothing more is sent")
	-- its tooltip: later, and about how long
	local left = r.W.Heard.CapLeft()
	ok(left and left > 0 and left < 60, "seconds left: " .. tostring(left))
	local tip = last.button.wuberTip.text()
	ok(tip:find("Try again a little later.", 1, true), "says later: " .. tip)
	ok(tip:find("about " .. math.ceil(left) .. " sec", 1, true), "says how long: " .. tip)
	w:advance(left + 1.5)
	eq(r.W.Heard.CapLeft(), nil, "the minute is over")
	eq(last.button.inactive and true or false, false, "on again by itself")
	ok(not last.button.wuberTip.text():find("Try again", 1, true), "no such words now")
	press(last)
	eq(#w.whispers, 4, "and it sends")
	T.clean(w)
end)

test("heard ui: a pill the list's edge cuts, before anybody has scrolled: a click on what is seen of it whispers, at once and after a moment", function()
	for _, early in ipairs({ false, true }) do
		local w, d, r = world(true, false)
		local names = { "Dan Seller", "Bea Seller", "Cal Seller", "Eve Seller" }
		for _, n in ipairs(names) do w:addBot(n, { class = "WARLOCK" }) end
		r.env.IsInGuild = function() return true end -- ("Tell a Warlock" stands under the list then, and the list ends higher)
		open(w, r)
		for _, n in ipairs(names) do say(w, n, "WTS summons to Undercity 2g") w:advance(0.5) end
		w:advance(3)
		local s = r.W.UI.state.screens.home
		local view, cut = T.H.rect(s.clip), nil
		for _, row in ipairs(s.heardPool) do
			local p = row:IsShown() and T.H.rect(row.button)
			if p and p.b < view.b and p.b + p.h > view.b + 8 then cut = row end
		end
		ok(cut, "control: the edge cuts a pill as the page comes up")
		eq(r.W.UI.state.scroll, 0, "control: nobody has scrolled")
		pointAt(r, cut.button)
		-- (the join of 2.9.8's side: the part that is seen has its button from the first moment, so nothing has to move under the mouse first)
		if not early then w:advance(1.2) end
		eq(r:frameAt(r.mouseAt.x, r.mouseAt.y), r.env.WuberHeardButton, "its button is under the mouse")
		r:clickAt(r.mouseAt.x, r.mouseAt.y)
		w:advance(1)
		eq(#w.whispers, 1, "one whisper")
		eq(r.W.Key(w.whispers[1].to), cut.heardKey, "to that seller")
		T.clean(w)
	end
end)

test("heard ui: the limit ends in a fight: no protected change, and the button works after it", function()
	local w, d, r = world(true, false)
	local names = { "Dan Seller", "Bea Seller", "Cal Seller", "Eve Seller" }
	for _, n in ipairs(names) do w:addBot(n, { class = "WARLOCK" }) end
	open(w, r)
	for _, n in ipairs(names) do say(w, n, "WTS summons to Undercity 2g") w:advance(0.5) end
	w:advance(3)
	local pool = r.W.UI.state.screens.home.heardPool
	for i = 1, 3 do
		r:scrollIntoView(pool[i].button)
		w:advance(1.5)
		pointAt(r, pool[i].button)
		w:advance(1)
		r:clickOn(pool[i].button)
		w:advance(1)
	end
	eq(#w.whispers, 3)
	w:enterCombat(r)
	w:advance(65)
	eq(#w.violations, 0, "nothing protected was touched: " .. tostring(w.violations[1]))
	eq(#w.blocked, 0, "nothing was blocked: " .. tostring(w.blocked[1]))
	w:leaveCombat(r)
	w:advance(2)
	if not r.W.UI.state.win:IsShown() then r.W.UI.Toggle(true) w:advance(2.5) end
	r:scrollIntoView(pool[4].button)
	w:advance(1.5)
	r:clickOn(pool[4].button)
	w:advance(1)
	eq(#w.whispers, 4, "it sends after the fight")
	T.clean(w)
end)

test("heard ui: in combat the button sends nothing", function()
	local w, d, r = world(true, false)
	open(w, r)
	say(w, "Dan Seller", "WTS summons to Undercity 2g")
	w:advance(3)
	w:enterCombat(r)
	w:advance(1)
	pcall(function() r:clickText("Whisper") end)
	w:advance(1)
	eq(#w.whispers, 0, "no whisper in combat")
	w:leaveCombat(r)
	T.clean(w)
end)

test("heard settings: the switch is on the Riding page, on on a fresh install, and found by search", function()
	local w, d, r = world(nil, true)
	eq(r.W.db.heardSellers, true, "on on a fresh install")
	r.W.UI.Toggle(true)
	w:advance(1)
	r.W.UI.OpenSettings("riding")
	w:advance(1)
	ok(r.W.UI.settings.controls.heardSellers ~= nil, "the control exists")
	ok(has(r, SWITCH), "the switch's words show (" .. table.concat(r:visibleTexts(), " | ") .. ")")
	T.clean(w)
end)
