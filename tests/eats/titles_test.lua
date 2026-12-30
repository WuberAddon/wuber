-- Wuber Eats E5, the Mage's lowly titles (Wuber/Eats/Titles.lua): the ladder at 0/1/5/15/30/60/120 verified deliveries;
-- each promotion toast once; the crew-rule twin (a delivery counts only for a buyer who ordered through Wuber, once per
-- buyer per day, never for the Mage's own group, guild or known alts); the beacon carries the rank number only (each
-- client shows the title in its own language); the rank 5 title wraps in the console in nine languages.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "eats titles"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER, THIRD = T.ANA, T.BEA, T.CAL

-- the O messages of one sub-letter a player sent (field lists: f[3] the sub-letter, f[5] the order id)
local function sent(w, from, sub)
	local out = {}
	for _, e in ipairs(T.msgs(w, "O", from)) do
		local f = T.fields(e)
		if f[3] == sub then out[#out + 1] = f end
	end
	return out
end

local function has(c, name)
	local Eats = c.W.Eats
	return type(Eats) == "table" and type(Eats[name]) == "function"
end

-- a Mage delivering (40 water, 20 food) and a buyer (a Warrior) that heard it; opts.mageSpot, opts.buyerSpot, opts.prepare
local function two(opts)
	opts = opts or {}
	local w = T.newWorld()
	local m = E.mage(w, MAGE, { spot = opts.mageSpot or { mapID = 1454, x = 0.2, y = 0.8, zone = "Orgrimmar", sub = "" }, prepare = opts.magePrepare, saved = opts.mageSaved })
	local b = T.rider(w, BUYER, { class = "WARRIOR", spot = opts.buyerSpot or "Orgrimmar", prepare = opts.buyerPrepare })
	T.settle(w)
	m:setBag(5350, 40)
	m:setBag(5349, 20)
	local Em = m.W.Eats
	if type(Em) == "table" and type(Em.SignUp) == "function" then
		Em.SignUp()
		Em.SetDelivering(true)
	end
	w:advance(3)
	return w, m, b
end

-- the buyer orders, the Mage accepts: the order id (nil when that failed)
local function accepted(w, m, b)
	local id = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	if not id then return nil end
	m.W.Eats.AcceptOrder(id)
	w:advance(1)
	return id
end

-- a spot on Durotar's map (1411)
local function durotar(x, y) return { mapID = 1411, x = x, y = y, zone = "Durotar", sub = "" } end

local LADDER = {
	{ 0, 0, "Unpaid Intern" }, { 1, 1, "Water Boy" }, { 5, 2, "Crumb Courier" }, { 15, 3, "Muffin Mule" },
	{ 30, 4, "Senior Water Boy" }, { 60, 5, "Assistant to the Regional Baker" }, { 120, 6, "Employee of the Month (Unpaid)" },
}
local TOASTS = { "Promoted to Water Boy. No raise.", "Crumb Courier. Your bag smells of bread now.", "Muffin Mule. Carry on.",
	"Senior Water Boy. Same job, longer name.", "Assistant to the Regional Baker. Not 'Assistant Regional Baker'.",
	"Employee of the Month. The plaque is conjured; it vanishes in 15 minutes." }

test("eats titles: contract (registered, deps, header, public names)", function()
	local W, w = T.contract("Eats.Titles", "tests/eats/titles_test.lua", {
		["W.Eats.TitleRank"] = "function", ["W.Eats.TitleName"] = "function", ["W.Eats.TitleCount"] = "function",
		["W.Eats.TitleToast"] = "function", ["W.Eats.TitleTip"] = "function", ["W.Eats.TITLE_STEPS"] = "table",
	})
	T.clean(w)
end)

test("eats titles: the ladder at 0/1/5/15/30/60/120 and its toasts", function()
	local w = T.newWorld()
	local m = E.mage(w, MAGE)
	T.settle(w)
	local Em = m.W.Eats
	if not has(m, "TitleRank") then ok(false, "Eats.TitleRank is there") T.clean(w) return end
	for _, step in ipairs(LADDER) do
		m.W.Char().eatsTitle = { n = step[1], seen = {}, toasted = 6 }
		eq(Em.TitleRank(), step[2], step[1] .. " deliveries: rank")
		eq(Em.TitleName(step[2]), step[3], "rank " .. step[2] .. ": its title")
		if step[1] > 0 then
			m.W.Char().eatsTitle = { n = step[1] - 1, seen = {}, toasted = 6 }
			eq(Em.TitleRank(), step[2] - 1, (step[1] - 1) .. " deliveries: the rank below")
		end
	end
	eq(Em.TitleToast(0), nil, "rank 0 has no toast")
	for r = 1, 6 do eq(Em.TitleToast(r), TOASTS[r], "rank " .. r .. ": its toast") end
	eq(Em.TitleTip(), "Counted by the Mage's own Wuber.", "the tooltip")
	eq(Em.TitleName(9), nil, "no title outside 0-6")
	T.clean(w)
end)

-- one whole order delivered: true when the Mage's count went up
local function deliver(w, m, b)
	local Em = m.W.Eats
	local before = Em.TitleCount()
	local id = accepted(w, m, b)
	if not id then return false end
	Em.MarkDelivered(id, "trade")
	w:advance(35)
	return Em.TitleCount() > before
end

test("eats titles: a delivery counts once per buyer per day; the promotion is said once, as a line in the open window", function()
	local w, m, b = two()
	if not has(m, "TitleCount") then ok(false, "Eats.TitleCount is there") T.clean(w) return end
	local UI, toasts = m.W.UI, 0
	local real = UI.Toast
	UI.Toast = function(text, ...)
		for _, words in ipairs(TOASTS) do if text == words then toasts = toasts + 1 end end
		return real(text, ...)
	end
	-- the line at the top of the open window, or nil
	local function line()
		UI.Toggle(true)
		w:advance(3)
		local f = UI.state.pop
		local words = f and H.visible(f) and E.text(f.words) or nil
		return words, f
	end
	eq(m.W.Eats.TitleCount(), 0, "none yet")
	ok(deliver(w, m, b), "the first delivery counts")
	eq(m.W.Eats.TitleRank(), 1, "Water Boy")
	eq(UI.state.pop, nil, "nothing over the game while the window is shut")
	local said, f = line()
	eq(said, TOASTS[1], "the promotion is said when the window opens")
	m:clickOn(f)
	w:advance(1)
	ok(m.W.Mod("UI.Eats.Card").page:IsOpen(), "a click on it opens the Mage's page")
	UI.Toggle(false)
	eq(#(m.W.db.milestoneNews or {}), 0, "said: it does not wait any more")
	ok(not deliver(w, m, b), "the same buyer again the same day: no count")
	eq(m.W.Eats.TitleCount(), 1, "still 1")
	-- the next day the same buyer counts again; a lost count back to rank 1 is never said twice
	w:advance(86400)
	m.W.Char().eatsTitle.n = 0
	ok(deliver(w, m, b), "the next day it counts")
	eq(line(), nil, "nothing is said again for Water Boy")
	eq(toasts, 0, "and never a toast")
	T.clean(w)
end)

test("eats titles: never for the Mage's own group, guild or known alts", function()
	-- own group
	local w, m, b = two()
	if not has(m, "TitleCount") then ok(false, "Eats.TitleCount is there") T.clean(w) return end
	w:group({ MAGE, BUYER })
	w:advance(2)
	ok(not deliver(w, m, b), "own group: no count")
	T.clean(w)
	-- own guild (the roster names the buyer)
	local guild = function(env)
		env.IsInGuild = function() return true end
		env.GetNumGuildMembers = function() return 2, 2 end
		env.GetGuildRosterInfo = function(i) if i == 1 then return "Bea Jones-Realm" elseif i == 2 then return "Ana Smith-Realm" end end
	end
	w, m, b = two({ magePrepare = guild })
	ok(not deliver(w, m, b), "own guild: no count")
	T.clean(w)
	-- a known alt (a character of the Mage's own saved data)
	w, m, b = two()
	m.W.db.chars = m.W.db.chars or {}
	m.W.db.chars[m.W.Key(BUYER)] = {}
	ok(not deliver(w, m, b), "own alt: no count")
	T.clean(w)
	-- a crew member
	w, m, b = two()
	local DR = m.W.Drive
	local real = DR.IsCrewKey
	DR.IsCrewKey = function(k) return k == m.W.Key(BUYER) or real(k) end
	ok(not deliver(w, m, b), "crew: no count")
	T.clean(w)
end)

test("eats titles: the beacon carries the rank number only", function()
	local w, m, b = two()
	if not has(m, "TitleCount") then ok(false, "Eats.TitleCount is there") T.clean(w) return end
	ok(deliver(w, m, b), "one delivery")
	w:advance(m.W.Eats.EATS.BEACON_EVERY + 2)
	local list = T.msgs(w, "E", MAGE)
	local f = T.fields(list[#list])
	eq(f[10], "1", "the rank number on the beacon")
	ok(not list[#list].text:find("Water", 1, true), "no title words on the wire")
	local row = nil
	for _, c in ipairs(b.W.Eats.Couriers()) do if c.key == b.W.Key(MAGE) then row = c end end
	eq(row and row.rank, 1, "the buyer heard rank 1")
	eq(b.W.Eats.TitleName(row and row.rank or 0), "Water Boy", "and shows the title in its own language")
	T.clean(w)
end)

local NINE = { "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }
test("eats titles: the rank 5 title wraps in the Mage's console in nine languages (nothing cut)", function()
	for _, loc in ipairs(NINE) do
		local w = T.newWorld()
		local m = E.mage(w, MAGE, { locale = loc, saved = { Wuber = { languageTest = true } },
			prepare = function(env) env.GetLocale = function() return loc end end })
		T.settle(w)
		local Em = m.W.Eats
		if not has(m, "TitleName") then ok(false, "Eats.TitleName is there") T.clean(w) return end
		Em.SignUp()
		m.W.Char().eatsTitle = { n = 60, seen = {}, toasted = 6 }
		local holder = m.env.CreateFrame("Frame", nil, m.env.UIParent)
		holder:SetSize(320, 600)
		holder:SetPoint("CENTER")
		local con = Em.Console(holder, 260)
		con:ClearAllPoints()
		con:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
		con.moreOpen = true -- (2.8.0, the V4 design: the title waits behind More)
		Em.RefreshConsole()
		local t = con.title
		ok(t and H.visible(t), loc .. ": console.title shows")
		local line = t and t.line
		ok(line and E.text(line) ~= "", loc .. ": the title line has words")
		if line then
			local okT, isT = pcall(line.IsTruncated, line)
			ok(not (okT and isT), loc .. ": the rank 5 title is not cut: " .. E.text(line))
			ok(E.text(line):find(Em.TitleName(5), 1, true) ~= nil, loc .. ": the whole title is there")
		end
		T.clean(w)
	end
end)
