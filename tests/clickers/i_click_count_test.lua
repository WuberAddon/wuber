-- Click count (2.6.4 step 05a): W.db.clicker.all counts every portal click this character really made
-- (DRIVE_RITUAL "h" with helper == me and caster ~= me, once per summon), starting from n on old saved data.
-- W.ClickTotal() reads it; the Clickers tab and the "I can click" tooltip show "You have clicked N portals."
-- (singular at 1, hidden at 0). Loaded by tests/run.lua with T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local ANA, BEA, DAN = "Ana Smith", "Bea Jones", "Dan Clicker"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function openClickers(w, c)
	c.W.UI.Toggle(true)
	w:advance(0.5)
	ok(c.W.UI.SelectTab("Clickers"), "Clickers tab opens")
	w:advance(0.5)
	return c.W.UI.ClickersBoard.Board()
end

test("click count: board click raises both; non-board click raises total only; caster cast neither; same summon once", function()
	local w = T.newWorld()
	local d = w:addClient(DAN, { spot = "Orgrimmar", class = "MAGE" })
	local a = w:addClient(ANA, { spot = "Orgrimmar", class = "WARLOCK" })
	local b = w:addClient(BEA, { spot = "Orgrimmar", class = "WARLOCK" })
	T.settle(w)

	eq(type(d.W.ClickTotal), "function", "W.ClickTotal exists")
	eq(d.W.ClickTotal(), 0, "starts at 0")

	-- Offer to ANA through the Clickers board so ANA is in via
	local bea = w:addBot("Bea Bot", { spot = "Orgrimmar", class = "MAGE" })
	local cal = w:addBot("Cal Bot", { spot = "Orgrimmar", class = "MAGE" })
	a.W.db.chars = a.W.db.chars or {}
	a.W.db.chars[key(ANA)] = { captain = "", wizard = true, crew = {
		{ name = "Bea Bot", role = "helper", app = false },
		{ name = "Cal Bot", role = "helper", app = false },
	} }
	a.crewRule = true
	w:group({ ANA, "Bea Bot" })
	w:advance(1)
	a.W.Clickers.Ask(true)
	w:advance(2)
	ok(d.W.Clickers.Offer(key(ANA)), "offered to board Warlock ANA")

	-- 1. Click for board Warlock ANA -> raises both n and all
	d.W.Fire("DRIVE_RITUAL", "Rider One", "h", { helper = key(DAN), caster = key(ANA), ride = "r1" })
	eq(d.W.ClickTotal(), 1, "board click raises total to 1")
	eq(d.W.Stats().clicks, 1, "board click raises board count n to 1")

	-- 2. Second report for the same summon -> counts once
	d.W.Fire("DRIVE_RITUAL", "Rider One", "h", { helper = key(DAN), caster = key(ANA), ride = "r1" })
	eq(d.W.ClickTotal(), 1, "duplicate summon report counts once (total)")
	eq(d.W.Stats().clicks, 1, "duplicate summon report counts once (n)")

	-- 3. Click for Warlock BEA (never offered to through the board) -> raises total only
	d.W.Fire("DRIVE_RITUAL", "Rider Two", "h", { helper = key(DAN), caster = key(BEA), ride = "r2" })
	eq(d.W.ClickTotal(), 2, "non-board click raises total to 2")
	eq(d.W.Stats().clicks, 1, "non-board click leaves board count n at 1")

	-- 4. Caster's own cast -> raises neither
	a.W.Fire("DRIVE_RITUAL", "Rider Three", "h", { helper = key(ANA), caster = key(ANA), ride = "r3" })
	eq(a.W.ClickTotal(), 0, "caster's own cast raises total for nobody")
	eq(a.W.Stats().clicks, 0, "caster's own cast raises n for nobody")

	T.clean(w)
end)

test("click count: old saved data n=12 without all reads 12; medals still read n both ways", function()
	local w = T.newWorld()
	local d = w:addClient(DAN, {
		spot = "Orgrimmar",
		class = "MAGE",
		saved = { Wuber = { clicker = { n = 12, via = {} } } },
	})
	T.settle(w)

	eq(d.W.ClickTotal(), 12, "old saved data with n=12 and no all reads 12")
	eq(d.W.Stats().clicks, 12, "Stats().clicks still reads n=12")
	d.W.CheckMilestones()
	ok(d.W.db.milestones and d.W.db.milestones.click10 ~= nil, "10 Clicks medal earned at n=12")
	eq(d.W.db.milestones.click50, nil, "50 Clicks medal not earned at n=12")

	-- Non-board clicks bring total to 50 while n stays 12: 50 Clicks medal must still stay unearned
	for i = 1, 38 do
		d.W.Fire("DRIVE_RITUAL", "Rider", "h", { helper = key(DAN), caster = key(BEA), ride = "nb" .. i })
	end
	eq(d.W.ClickTotal(), 50, "total reaches 50 after 38 non-board clicks")
	eq(d.W.Stats().clicks, 12, "n stays 12")
	d.W.CheckMilestones()
	eq(d.W.db.milestones.click50, nil, "medals still read n (50 Clicks not earned from non-board clicks)")

	T.clean(w)
end)

local function tipText(w, c, frame, reset)
	if reset then
		c:hoverOn(reset)
		w:advance(0.1)
	end
	c:hoverOn(frame)
	w:advance(0.5)
	local card = c.env.WuberTip
	if not (card and card:IsShown()) then return "" end
	local out = {}
	for _, l in ipairs(card.lines or {}) do
		local t = l:IsShown() and l:GetText()
		if type(t) == "string" and t ~= "" then out[#out + 1] = t end
	end
	return table.concat(out, "\n")
end

test("click count: Clickers page and tooltip show total, singular at 1, hidden at 0", function()
	local w = T.newWorld()
	local d = w:addClient(DAN, { spot = "Orgrimmar", class = "MAGE" })
	T.settle(w)

	-- 0 clicks: hidden on page and absent from tooltip
	local b = openClickers(w, d)
	ok(not (b.clickCount and b.clickCount:IsShown()), "count line hidden at 0")
	local texts0 = H.drawnTextSet and H.drawnTextSet(d) or {}
	ok(not texts0["You have clicked 0 portals."], "0 portals text not drawn")

	local tipOff0 = tipText(w, d, b.can.btn, b.title)
	ok(not tipOff0:find("You have clicked", 1, true), "tooltip at 0 has no click count line")

	-- 1 click: singular "You have clicked 1 portal." on page and in tooltip
	d.W.Fire("DRIVE_RITUAL", "Rider 1", "h", { helper = key(DAN), caster = key(ANA), ride = "s1" })
	d.W.UI.ClickersBoard.Update()
	w:advance(0.2)
	ok(b.clickCount and b.clickCount:IsShown(), "count line shown at 1")
	eq(b.clickCount:GetText(), "You have clicked 1 portal.", "singular at 1")
	local tipOff1 = tipText(w, d, b.can.btn, b.title)
	ok(tipOff1:find("You have clicked 1 portal.", 1, true), "button tooltip shows singular at 1")

	-- 2 clicks + "I can click" toggled on: plural "You have clicked 2 portals." on page and in toggle tooltip
	d.W.Fire("DRIVE_RITUAL", "Rider 2", "h", { helper = key(DAN), caster = key(ANA), ride = "s2" })
	d:clickOn(b.can.btn)
	w:advance(0.2)
	eq(b.clickCount:GetText(), "You have clicked 2 portals.", "plural at 2")
	local tipOn2 = tipText(w, d, b.can.toggle, b.title)
	ok(tipOn2:find("You have clicked 2 portals.", 1, true), "toggle tooltip shows plural at 2")

	T.clean(w)
end)
