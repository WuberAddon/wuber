-- Version 3, the driver's pages: two riders with one first name, the colour of "!", the air in a tall row, the Whisper back chip.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local TL = dofile((T.root or H.root or ((T.dir or "tests"):gsub("/+$", "") .. "/..")) .. "/tools/preview/textlayout.lua")

local function world()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	a.W.SetAdvanced(true)
	local parent = a.env.CreateFrame("Frame", nil, a.env.UIParent)
	parent:SetSize(500, 700)
	parent:SetPoint("CENTER")
	parent:Show()
	return w, a, a.W, a.W.Drive, parent
end
local function rider(name) return { name = name, key = name:lower(), state = "queued", source = "whisper", at = 955, price = 5000, paid = 0, order = 1 } end

test("v3 driver polish: two riders with one first name are shown by their whole names, everybody else by the first", function()
	local w, _, W, DR = world()
	local short = W.Mod("UI.Driver.State").short
	eq(W.Mod("UI.Driver.Screens").short, short, "the small window says the same name")
	local queue, raid = DR.customers, DR.raidRows
	DR.customers = { a = rider("Dan Hill") }
	eq(short("Dan Hill"), "Dan", "one rider")
	DR.customers = { a = rider("Dan Hill"), b = rider("Dan Hale"), c = rider("Eve Night") }
	w:advance(0.1)
	eq(short("Dan Hill"), "Dan Hill", "the first Dan")
	eq(short("Dan Hale"), "Dan Hale", "the second")
	eq(short("Eve Night"), "Eve", "nobody else is called Eve")
	DR.customers.b = nil
	W.Fire("DRIVE_REMOVED", rider("Dan Hale"), "drop")
	eq(short("Dan Hill"), "Dan", "in the same moment the other one left")
	-- one in the queue, one in the raid's list; the same person in both is no pair
	DR.customers, DR.raidRows = { a = rider("Dan Hill") }, { a = { name = "Dan Hill", key = "dan hill" } }
	w:advance(0.1)
	eq(short("Dan Hill"), "Dan", "one person in both lists")
	DR.raidRows = { a = { name = "Dan Hale", key = "dan hale" } }
	w:advance(0.1)
	eq(short("Dan Hill"), "Dan Hill", "the raid's list counts too")
	W.db.streamHide = true
	ok(not short("Dan Hill"):find("Dan", 1, true), "a hidden name stays hidden: " .. short("Dan Hill"))
	W.db.streamHide = nil
	DR.customers, DR.raidRows = queue, raid
	T.clean(w)
end)

-- how far a colour is from grey: nearly white has next to none
local function strong(r, g, b) return math.max(r, g, b) - math.min(r, g, b) end
test("v3 driver polish: a problem's sign is red or amber in the dark look, not nearly white", function()
	local w, _, W = world()
	local seen = W.Mod("UI.Driver.Reach").SignRGB
	for _, tone in ipairs({ "warn", "caution" }) do
		local r, g, b = seen(tone)
		ok(strong(r, g, b) > 0.35, ("%s: %.2f %.2f %.2f"):format(tone, r, g, b))
		eq(select(4, seen(tone, 0.22)), 0.22, tone .. ": its disc is as faint as asked")
	end
	T.clean(w)
end)

test("v3 driver polish: a row with words of two lines has air above and below them", function()
	local was = { H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH } -- (the letters as wide as the game draws them)
	H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH = TL, 1, "round", "round", 1
	local ran, err = pcall(function()
	local w, _, W, _, parent = world()
	local D, two = W.Driver, 0
	for _, state in ipairs({ "arrived", "waiting" }) do
		for width = 200, 284, 12 do
			local r = D.Row(parent, width)
			r:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
			r:SetHeight(52)
			local c = rider("Wolfeschlegelst Rider")
			c.state, c.baller = state, true
			D.PaintRow(r, c, 1000)
			if r.what:GetStringHeight() > 24 then
				two = two + 1
				local where = state .. ", " .. width .. " wide: "
				ok(r:GetTop() - r.name:GetTop() >= 7, where .. "above " .. (r:GetTop() - r.name:GetTop()))
				ok(r.what:GetBottom() - r:GetBottom() >= 7, where .. "below " .. (r.what:GetBottom() - r:GetBottom()))
			end
			r:Hide()
		end
	end
	ok(two >= 3, "control: rows with words of two lines: " .. two)
	T.clean(w)
	end)
	H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH = was[1], was[2], was[3], was[4], was[5]
	if not ran then error(err, 0) end
end)

test("v3 driver polish: the words of the Whisper back chip stand in its middle", function()
	local w, _, W, _, parent = world()
	local T2, D = W.Theme, W.Driver
	local b = D.ReplyChip(parent)
	b:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
	b:Paint()
	local left = b.tick:GetLeft() - b:GetLeft()
	local right = b:GetRight() - (b.label:GetLeft() + T2.TextWidth(b.label, b.label:GetText()))
	ok(math.abs(left - right) <= 4, ("left %.1f, right %.1f"):format(left, right))
	T.clean(w)
end)

-- a real raid: three with one first name ask, each has to be told from the others on the list and in Options
test("v3 driver polish: raiders with one first name who asked are told apart on the raid's list", function()
	local X = dofile(T.dir .. "/v3_slots_console/setup.lua")(T)
	local w = T.newWorld()
	w:addBot("Lea Dorn", { spot = "Blackrock Mountain", class = "WARRIOR" })
	local d = w:addClient(T.CAL, { spot = "Blackrock Mountain", class = "WARLOCK", shards = 20 })
	local names = { "Lea Dorn", T.CAL }
	for i = 1, 6 do
		names[#names + 1] = "Raider R" .. string.char(96 + i)
		w:addBot(names[#names], { spot = i <= 2 and "Orgrimmar" or "Blackrock Mountain", class = "WARRIOR" })
	end
	w:group(names)
	w:setAssist(T.CAL, true)
	T.settle(w)
	d.W.db.coach, d.W.db.sizeAsked = true, true
	d.W.Char().wizard, d.W.Char().frontDoor = true, true
	ok(d.W.Drive.SetMode("raid") and d.W.Drive.RaidPick(d.player.name, true) and d.W.Drive.SetOpen(true), "control: raid summons run")
	w:advance(2)
	T.openDrive(d)
	d.W.UI.ShowDrive("console")
	w:groupSay("Raider Ra", "123")
	w:advance(1)
	w:groupSay("Raider Rb", "123")
	w:advance(3)
	eq(#d.W.Drive.RaidQueue(), 2, "control: both asked")
	d.W.Driver.RefreshNow()
	for _, name in ipairs({ "Raider Ra", "Raider Rb" }) do ok(X.P.says(d, name), "the page says " .. name) end
	T.clean(w)
end)

test("v3 driver polish: long whole names stand whole in their rows, clear of Options, at every width", function()
	local was = { H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH }
	H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH = TL, 1, "round", "round", 1
	local ran, err = pcall(function()
		local w, _, W, DR, parent = world()
		local queue = DR.customers
		DR.customers = { a = rider("Averylongnam Featherhill"), b = rider("Averylongnam Winterbourn") }
		DR.customers.b.state, DR.customers.b.price = "arrived", 1255500
		w:advance(0.1)
		for _, base in ipairs({ 44, 52 }) do
			for width = 268, 420, 19 do
				for _, c in pairs(DR.customers) do
					local r = W.Driver.Row(parent, width)
					r:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
					r:SetHeight(base)
					W.Driver.PaintRow(r, c, 1000)
					local where = ("%s, %d wide, %d high: "):format(c.name, width, base)
					eq((r.name:GetText():gsub("%s+", " ")), c.name, where .. "its name")
					ok(not r.name:IsTruncated(), where .. "cut")
					ok(r.name:GetRight() <= r.more:GetLeft() + 0.5, where .. "under Options")
					ok(r.name:GetTop() <= r:GetTop() + 0.5 and r.what:GetBottom() >= r:GetBottom() - 0.5, where .. "out of the row")
					ok(r.name:GetBottom() >= r.what:GetTop() - 0.5, where .. "on the words under it")
					r:Hide()
				end
			end
		end
		DR.customers = queue
		T.clean(w)
	end)
	H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH = was[1], was[2], was[3], was[4], was[5]
	if not ran then error(err, 0) end
end)

test("v3 driver polish: how far a request of the old addon is, in the player's language", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity", locale = "deDE", languageOn = true })
	w:advance(5)
	local W = a.W
	W.incoming = {}
	for i, state in ipairs({ "accepted", "invited", "summoning", "arrived", "new" }) do
		W.incoming[i] = { id = "r" .. i, at = 100 - i, buyer = "Dan Hill", dest = "Undercity", price = 5000, state = state }
	end
	local d = W.Mod("UI.Driver.Draw").Data({ view = "provider" })
	for i, word in ipairs({ "Accepted", "Invited", "Summoning", "Arrived", "New" }) do
		ok(W.L[word] ~= word, "control: " .. word .. " has a German word")
		ok(d.rows[i].sub:find(W.L[word], 1, true), d.rows[i].sub .. " says " .. W.L[word])
	end
	T.clean(w)
end)
