-- Version 3, UI.Driver.Rows: where a row's parts stand, at every width, in the languages with the longest and the shortest words.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local TL = dofile((T.root or H.root or ((T.dir or "tests"):gsub("/+$", "") .. "/..")) .. "/tools/preview/textlayout.lua")

-- the letters as wide as the game draws them on a usual screen
local function measured(fn)
	local was = { H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH }
	H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH = TL, 1, "round", "round", 1
	local ran, err = pcall(fn)
	H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH = was[1], was[2], was[3], was[4], was[5]
	if not ran then error(err, 0) end
end

local function world(locale)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity", locale = locale, languageOn = locale ~= nil })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	W.SetAdvanced(true)
	DR.GetAppState = function(c) return c.ask or "none" end
	DR.ManualReplyState = function(c) return c.replyIs end
	DR.ReplyStatus = function(c) return c.told and "sent" or nil end
	-- the Gift button: every ride of theirs can be given away; Eve's rows glow (12 rides), one is given a moment ago
	DR.CanGift = function(c) return c.state ~= "lead" and c.state ~= "paid" and not c.gifted end
	DR.GiftDue = function(c) if c.name == "Eve Night" then return 12, false end end
	DR.RideCount = function(name) return name == "Eve Night" and 11 or name == "Zep Ashrender" and 1 or 0 end
	W.Driver.Stations = function() return { "Undercity", "Orgrimmar" } end
	-- (3.0.4) "Clicker" and "Add rider", on the rows that say so
	DR.CanBeClicker = function(c) return c.clicks == true end
	W.Driver.CanAddRider = function(c) return c.adds == true end
	local parent = a.env.CreateFrame("Frame", nil, a.env.UIParent)
	parent:SetSize(500, 700)
	parent:SetPoint("CENTER")
	parent:Show()
	return w, a, W, DR, parent
end

local RIDERS = {
	{ name = "Gus Hill", state = "queued" },
	{ name = "Zep Ashrender", state = "lead", source = "public", msg = "Any summons to loch modan?", askedFor = "Loch Modan", ask = "ok", replyIs = "live" },
	{ name = "Eve Night", state = "lead", wantsPrice = true, ask = "queued", replyIs = "grey", told = true },
	{ name = "Eve Night", state = "joined", source = "wuber", station = "Undercity" },
	{ name = "Dan Rider", state = "joined", heardVia = "mia runner", summonFailed = true },
	{ name = "Dan Rider", state = "waiting", source = "wuber" },
	{ name = "Averylongnam Hill", state = "arrived", baller = true, price = 1255500 },
	{ name = "Eve Night", state = "arrived", price = 25000, paid = 2000 },
	{ name = "Averylongnam Hill", state = "arrived", gifted = true, giftHeld = {}, price = 1255500 },
	{ name = "Dan Rider", state = "waiting", source = "wuber", gifted = true, giftHeld = {}, price = 25000 },
	{ name = "Zep Ashrender", state = "joined", source = "wuber", gifted = true, price = 25000, station = "Undercity" },
	{ name = "Eve Night", state = "paid", paid = 5000 },
	{ name = "Gus Hill", state = "joined", source = "group", clicks = true },
	{ name = "Averylongnam Hill", state = "joined", source = "group", station = "Undercity", clicks = true },
	{ name = "Eve Night", state = "arrived", walked = true, source = "group", clicks = true },
}
local PARTS = { "disc", "name", "what", "right", "more", "give", "given", "heard", "reply", "station", "again", "pass", "addBtn", "clickBtn", "replyBtn", "getapp" }

local function shown(r)
	local out = {}
	for _, key in ipairs(PARTS) do
		local x = r[key]
		-- (a button's words are its label's: its own GetText is empty, and it must be looked at all the same)
		local words = x and (x.label or x.GetStringWidth and x)
		if x and x:IsShown() and not (words and (words:GetText() or "") == "") then out[#out + 1] = { key, x } end
	end
	return out
end
local function hit(a, b)
	return a:GetLeft() < b:GetRight() - 0.5 and b:GetLeft() < a:GetRight() - 0.5 and a:GetBottom() < b:GetTop() - 0.5 and b:GetBottom() < a:GetTop() - 0.5
end

for _, locale in ipairs({ "enUS", "deDE", "ruRU", "koKR" }) do
	test("v3 queue rows: " .. locale .. ": nothing lies on anything else or outside the row, nothing is cut, at any width", function() measured(function()
		local w, _, W, _, parent = world(locale)
		local D, bad = W.Driver, {}
		for _, base in ipairs({ 44, 52 }) do
			for wdt = 280, 420, 20 do
				local r = D.Row(parent, wdt)
				r:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
				for i, o in ipairs(RIDERS) do
					local c = { source = "whisper", at = 955, price = 5000, paid = 0, order = 1, key = o.name:lower() }
					for k, v in pairs(o) do c[k] = v end
					r:SetHeight(base)
					D.PaintRow(r, c, 1000)
					local tag = ("%d/%d rider %d: "):format(wdt, base, i)
					local all = shown(r)
					for n, a in ipairs(all) do
						local x = a[2]
						if x:GetLeft() < r:GetLeft() - 0.5 or x:GetRight() > r:GetRight() + 0.5 or x:GetTop() > r:GetTop() + 0.5 or x:GetBottom() < r:GetBottom() - 0.5 then
							bad[#bad + 1] = tag .. a[1] .. " outside"
						end
						local words = x.label or x.GetStringWidth and x
						if words and words:IsTruncated() then bad[#bad + 1] = tag .. a[1] .. " cut: " .. tostring(words:GetText()) end
						for m = n + 1, #all do
							if hit(x, all[m][2]) then bad[#bad + 1] = tag .. a[1] .. " on " .. all[m][1] end
						end
					end
				end
				r:Hide()
			end
		end
		eq(#bad, 0, #bad .. " problems: " .. table.concat(bad, "; ", 1, math.min(#bad, 8)))
		T.clean(w)
	end) end)
end

-- (without it a driver summons to the wrong place)
test("v3 queue rows: with two places every rider's row says theirs, whole, at any width, beside a gift, a long fare or neither", function() measured(function()
	local plain, gone, grown = 0, 0, 0
	for _, locale in ipairs({ "enUS", "deDE", "frFR", "ruRU", "koKR", "zhCN" }) do
		local w, _, W, DR, parent = world(locale)
		for _, simple in ipairs({ false, true }) do
			W.SetAdvanced(not simple)
			for _, base in ipairs({ 44, 52 }) do
				for wdt = 260, 420, 20 do
					local r = W.Driver.Row(parent, wdt)
					r:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
					for _, station in ipairs({ "Undercity", "Light's Hope Chapel" }) do
						for i, o in ipairs({
							{ state = "queued" }, { state = "invited" }, { state = "joined" }, { state = "joined", ask = "ok" }, { state = "summoning", caster = "bea jones" },
							{ state = "waiting" }, { state = "arrived", price = 125000 }, { state = "arrived", price = 125000, name = "Averylongnam Hill" },
							{ state = "arrived", price = 125000, gifted = true, giftHeld = {} }, { state = "joined", price = 125000, gifted = true, giftHeld = {} },
							{ state = "lead", helperOf = "Eve Night", source = "group" }, { state = "lead", helperOf = "Eve Night", source = "group", clicks = true, adds = true },
							{ state = "joined", source = "group", clicks = true },
						}) do
							local c = { name = "Eve Night", source = "whisper", at = 955, price = 5000, paid = 0, order = 1, station = station }
							for k, v in pairs(o) do c[k] = v end
							c.key = c.name:lower()
							r:SetHeight(base)
							W.Driver.PaintRow(r, c, 1000)
							local where = ("%s, %s, %d wide, %d high, rider %d, %s: "):format(locale, simple and "Simple" or "Advanced", wdt, base, i, station)
							local s = r.station
							ok(s and s:IsShown(), where .. "the place is there")
							ok(s.label:GetText():find(W.PlaceLabel(station), 1, true) and not s.label:IsTruncated(), where .. "and whole: " .. tostring(s.label:GetText()))
							ok(s:GetRight() <= r:GetRight() + 0.5 and s:GetBottom() >= r:GetBottom() - 0.5, where .. "on the row")
							for _, part in ipairs(shown(r)) do ok(part[2] == s or not hit(s, part[2]), where .. "clear of " .. part[1]) end
							local has = r.give and r.give:IsShown() or r.given and r.given:IsShown()
							if c.state ~= "lead" then
								if has then plain = plain + 1 else
									gone = gone + 1
									eq(base, 44, where .. "only a small row goes without the gift")
								end
							end
							if base == 44 and r:GetHeight() > 48 then grown = grown + 1 end
						end
					end
					r:Hide()
				end
			end
		end
		T.clean(w)
	end
	ok(plain > gone and gone > 0 and grown > 0, ("control: with the gift %d, without %d, a line higher %d"):format(plain, gone, grown))
end) end)

test("v3 queue rows: a small row stays 44 high for what its tooltip and Options say as well, and says it there", function()
	local w, a, W, _, parent = world()
	local D = W.Driver
	local r = D.Row(parent, 284)
	r:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
	r:SetHeight(44)
	D.PaintRow(r, { name = "Eve Night", key = "eve night", state = "joined", source = "public", at = 955, price = 5000, paid = 0, station = "Undercity", ask = "ok" }, 1000)
	eq(r:GetHeight(), 44, "its height")
	ok(not (r.getapp and r.getapp:IsShown()), "no invite button: Options has it")
	a:hoverOn(r)
	local tip = table.concat(T.S[a.env.GameTooltip].tipLines or {}, "\n")
	ok(tip:find("12th ride with you", 1, true), "the tooltip has the rides: " .. tip)
	eq(r.more:GetHeight(), 22, "Options is 22 high")
	eq((r.more:GetTop() + r.more:GetBottom()) / 2, (r:GetTop() + r:GetBottom()) / 2, "and stands in the middle")
	T.clean(w)
end)

test("v3 queue rows: a click in the middle of a row is the row's, whatever it holds", function()
	local w, a, W, DR, parent = world()
	local D = W.Driver
	local r = D.Row(parent, 340)
	r:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
	local clicks = 0
	D.RowClick = function() clicks = clicks + 1 end
	for i, o in ipairs(RIDERS) do
		local c = { source = "whisper", at = 955, price = 5000, paid = 0, order = 1, key = o.name:lower() }
		for k, v in pairs(o) do c[k] = v end
		for _, base in ipairs({ 44, 52 }) do
			r:SetHeight(base)
			D.PaintRow(r, c, 1000)
			clicks = 0
			r.newAt = nil -- (read: moved_test asks for the half second without a click after another rider came into a row)
			a:clickOn(r)
			eq(clicks, 1, "rider " .. i .. ", " .. base .. " high")
		end
	end
	T.clean(w)
end)

test("v3 queue rows: a click means what the row said when it was pressed", function()
	local w, a, W, DR, parent = world()
	local D = W.Driver
	local r = D.Row(parent, 340)
	r:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
	local dan = { name = "Dan Rider", key = "dan rider", state = "lead", source = "whisper", at = 955, price = 5000, paid = 0, order = 1 }
	DR.customers = { [dan.key] = dan }
	local did = {}
	D.RowAction = function(_, what) did[#did + 1] = what return true end
	D.PaintRow(r, dan, 1000)
	a:clickOn(r)
	eq(table.concat(did, ","), "invite", "a lead is invited")
	dan.state = "joined" -- (the row is not drawn again yet)
	did = {}
	a:clickOn(r)
	eq(#did, 0, "they joined meanwhile: nobody is moved up by a click that meant an invite")
	D.PaintRow(r, dan, 1000)
	a:clickOn(r)
	eq(table.concat(did, ","), "next", "drawn again: next")
	T.clean(w)
end)

test("v3 queue rows: the same rows in a shared list, each row stays with its rider", function()
	local w, a, W, DR, parent = world()
	local Rows = W.Mod("UI.Driver.Rows")
	local cs = {}
	for i, name in ipairs({ "Dan Rider", "Eve Night", "Gus Hill" }) do
		cs[i] = { name = name, key = name:lower(), state = "joined", source = "whisper", at = 955, price = 5000, paid = 0, order = i }
		DR.customers[cs[i].key] = cs[i]
	end
	local list = W.Theme.List(parent, { build = Rows.NewRow, paint = Rows.Paint, fields = Rows.FIELDS, scroll = false, gap = "gap.small" })
	list:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
	list:SetSize(340, 400)
	local out = Rows.Data({ view = "queue", list = cs, at = 1000 })
	list:Set(out.rows)
	list:Fit(340)
	local dan = list:Row("dan rider")
	eq(dan.name:GetText(), "Dan", "Dan's row")
	Rows.Data({ view = "queue", list = { cs[3], cs[1] }, at = 1000 }, out)
	list:Set(out.rows)
	list:Fit(340)
	ok(list:Row("dan rider") == dan and list:Row("eve night") == nil, "Dan keeps the row, Eve's went")
	local menu
	W.Driver.OpenMenu = function(c) menu = c end
	a:clickOn(dan.more)
	eq(menu, cs[1], "Options is about Dan")
	T.clean(w)
end)

test("v3 queue rows: a row has a card of its own only where no list gives it one, also when nothing it says changed", function()
	local w, _, W, _, parent = world()
	local D = W.Driver
	local c = { name = "Dan Rider", key = "dan rider", state = "joined", source = "whisper", at = 955, price = 5000, paid = 0 }
	local r = D.Row(parent, 340)
	local function card() return r.surface ~= nil and r.surface.fill.parts.TL:IsShown() == true end
	D.FlatRow(r)
	D.PaintRow(r, c, 1000)
	ok(not card(), "in the list's card: none of its own")
	D.FlatRow(r, false)
	D.PaintRow(r, c, 1000)
	ok(card(), "out of it: its own")
	D.FlatRow(r)
	ok(not card(), "back in: gone")
	T.clean(w)
end)

test("v3 queue rows: the row knows the size it was given and the one it grew to, without asking the game", function()
	local w, _, W, DR, parent = world()
	local D = W.Driver
	local r = D.Row(parent, 340)
	local c = { name = "Dan Rider", key = "dan rider", state = "lead", source = "public", msg = "summon to loch modan?", askedFor = "Loch Modan", at = 955, ask = "queued", replyIs = "live" }
	r:SetHeight(44)
	D.PaintRow(r, c, 1000)
	ok(r:GetHeight() > 44, "two buttons: it grew")
	eq(r.paintH, r:GetHeight(), "and says so")
	c.ask, c.replyIs = nil, nil
	D.PaintRow(r, c, 1000)
	eq(r:GetHeight(), 44, "without them: the height it was given")
	r:SetWidth(300)
	r:SetHeight(52)
	D.PaintRow(r, c, 1000)
	eq(r:GetHeight(), 52, "given another height")
	eq(r.laid.width, 300, "and width")
	T.clean(w)
end)

test("v3 queue rows: pressed on Dan, Dan leaves, let go: nothing is done to Eve, by the row, its buttons or a long press", function()
	local w, a, W, DR, parent = world()
	local D = W.Driver
	local r = D.Row(parent, 340)
	r:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
	r:SetHeight(52) -- (the console's: both buttons have room)
	local function lead(name)
		local c = { name = name, key = name:lower(), state = "lead", wantsPrice = true, source = "whisper", at = 955, price = 5000, paid = 0, order = 1, ask = "queued", replyIs = "live" }
		DR.customers[c.key] = c
		return c
	end
	local dan, eve = lead("Dan Rider"), lead("Eve Night")
	local did = {}
	local function note(what) return function(c) did[#did + 1] = what .. " " .. tostring(type(c) == "table" and c.name or c) return true end end
	D.RowClick, D.RaidRowClick, D.OpenMenu, D.ToggleGetApp, DR.ManualReply = note("click"), note("raid"), note("menu"), note("invite"), note("reply")
	W.Mod("UI.Driver.Rows").Acts.reply = note("reply")
	W.Mod("UI.Driver.Rows").Acts.invite = note("invite")
	local function press(part, between)
		did = {}
		D.PaintRow(r, dan, 1000)
		r.newAt = nil -- (read)
		H.runScript(part(), "OnMouseDown", "LeftButton")
		between()
		H.runScript(part(), "OnMouseUp", "LeftButton")
		H.runScript(part(), "OnClick", "LeftButton")
		return table.concat(did, ",")
	end
	local function stay() end
	local function leave()
		D.PaintRow(r, eve, 1000)
		r.newAt = nil -- (held for longer than the half second of moved_test: still nothing)
	end
	for id, part in pairs({ row = function() return r end, options = function() return r.more end, reply = function() return r.replyBtn end, invite = function() return r.getapp end }) do
		D.PaintRow(r, dan, 1000)
		ok(part():IsShown(), id .. " is there")
		ok(press(part, stay) ~= "", id .. ": Dan stays, it is done")
		eq(press(part, leave), "", id .. ": Dan left, nothing is done")
		leave()
		H.runScript(part(), "OnMouseDown", "LeftButton")
		H.runScript(part(), "OnMouseUp", "LeftButton")
		H.runScript(part(), "OnClick", "LeftButton")
		ok(#did == 1, id .. ": the next press on Eve is Eve's")
	end
	-- held long enough for the menu, over another rider
	did = {}
	D.PaintRow(r, dan, 1000)
	H.runScript(r, "OnMouseDown", "LeftButton")
	leave()
	w:advance(1)
	r:holdTick()
	H.runScript(r, "OnMouseUp", "LeftButton")
	H.runScript(r, "OnClick", "LeftButton")
	eq(#did, 0, "a long press opens no menu about Eve")
	T.clean(w)
end)

test("v3 queue rows: the buttons keep clear of the words above them, of each other and of the row's edge", function() measured(function()
	for _, locale in ipairs({ "enUS", "deDE", "ruRU" }) do
		local w, _, W, _, parent = world(locale)
		local D = W.Driver
		local r = D.Row(parent, 340)
		r:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
		for i, o in ipairs(RIDERS) do
			local c = { source = "whisper", at = 955, price = 5000, paid = 0, order = 1, key = o.name:lower() }
			for k, v in pairs(o) do c[k] = v end
			for _, size in ipairs({ { 268, 44 }, { 340, 52 } }) do
				r:SetWidth(size[1])
				r:SetHeight(size[2])
				D.PaintRow(r, c, 1000)
				local where = locale .. ", rider " .. i .. ", " .. size[1] .. ": "
				for _, field in ipairs({ "addBtn", "clickBtn", "replyBtn", "getapp" }) do
					local b = r[field]
					if b and b:IsShown() then
						ok(b:GetBottom() - r:GetBottom() >= 2.9, where .. field .. " over the edge by " .. (b:GetBottom() - r:GetBottom()))
						if b:GetTop() < r.what:GetBottom() then ok(r.what:GetBottom() - b:GetTop() >= 4.9, where .. field .. " under the words by " .. (r.what:GetBottom() - b:GetTop())) end
						ok(b:GetHeight() >= 20, where .. field .. " is high enough to hit")
					end
				end
			end
		end
		T.clean(w)
	end
end) end)

-- (3.0.0) "Get Wuber" is asked for in Options. The row has a button for it only while it waits for the next click, to take it back
test("v3 queue rows: no Invite to Wuber on a row; Next click sends stands beside the words where it fits, clear of every other part", function() measured(function()
	for _, locale in ipairs({ "enUS", "deDE", "koKR", "ruRU" }) do
		local w, _, W, DR, parent = world(locale)
		local beside, under = 0, 0
		for wdt = 280, 500, 20 do
			for i, o in ipairs(RIDERS) do
				local c = { source = "whisper", at = 955, price = 5000, paid = 0, order = 1, key = o.name:lower() }
				for k, v in pairs(o) do c[k] = v end
				c.ask = nil
				local r = W.Driver.Row(parent, wdt)
				r:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
				for _, ask in ipairs({ "ok", "queued", "ok" }) do
					DR.GetAppState = function() return ask end
					r:SetHeight(52)
					W.Driver.PaintRow(r, c, 1000)
					local where = ("%s, %s, %d wide, rider %d: "):format(locale, ask, wdt, i)
					local b = r.getapp
					eq(b ~= nil and b:IsShown(), ask == "queued", where .. "the button is there only while it waits")
					if ask == "queued" then
						ok(b:GetBottom() - r:GetBottom() >= 2.9 and b:GetRight() <= r:GetRight() + 0.5, where .. "inside the row")
						for _, part in ipairs(shown(r)) do ok(part[2] == b or not hit(b, part[2]), where .. "clear of " .. part[1]) end
						if b:GetLeft() >= r.what:GetLeft() + r.what:GetStringWidth() then beside = beside + 1 else under = under + 1 end
					end
				end
				r:Hide()
			end
		end
		ok(beside > 10, locale .. ": beside the words in many rows: " .. beside .. " (under: " .. under .. ")")
		T.clean(w)
	end
end) end)

test("v3 queue rows: the click that takes Get Wuber back does nothing else, a double click neither", function()
	local w, a, W, DR, parent = world()
	local asked = true
	DR.GetAppState = function() return asked and "queued" or "ok" end
	local Rows = W.Mod("UI.Driver.Rows")
	local calls = {}
	for _, name in ipairs({ "invite", "next", "menu" }) do Rows.Acts[name] = function() calls[#calls + 1] = name asked = false return true end end
	local r = W.Driver.Row(parent, 340)
	r:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
	local c = { name = "Dan Rider", key = "dan rider", state = "joined", source = "whisper", at = 955, price = 5000, paid = 0 }
	W.Driver.PaintRow(r, c, 1000)
	a:clickOn(r.getapp)
	W.Driver.PaintRow(r, c, 1000)
	ok(not r.getapp:IsShown(), "the button went with the click")
	a:clickOn(r)
	eq(table.concat(calls, " "), "invite", "the second click of a double click asks for nothing")
	T.clean(w)
end)

test("v3 queue rows: a rider seen before who has no Wuber: Options is clear of every word and button, on the page and in the small console", function() measured(function()
	for _, locale in ipairs({ "enUS", "deDE", "ruRU" }) do
		local w, _, W, DR, parent = world(locale)
		DR.GetAppState = function() return "queued" end
		DR.RideCount = function() return 1 end
		for _, size in ipairs({ { 340, 52 }, { 340, 44 }, { 268, 44 } }) do
			local r = W.Driver.Row(parent, size[1])
			r:SetHeight(size[2])
			r:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
			DR.GetAppState = function() return size[2] == 52 and "queued" or "ok" end
			W.Driver.PaintRow(r, { name = "Dan Rider", state = "joined", source = "whisper", at = 1000 }, 1000)
			local where = ("%s, %d wide, %d high: "):format(locale, size[1], size[2])
			ok(r.more:IsShown(), where .. "Options is there")
			if size[2] == 52 then ok(r.getapp and r.getapp:IsShown(), where .. "setup: and Next click sends with it") end
			for _, part in ipairs(shown(r)) do
				local x = part[2]
				if x ~= r.more then
					local beside = x:GetRight() <= r.more:GetLeft() + 0.5
					local apart = math.max(r.more:GetBottom() - x:GetTop(), x:GetBottom() - r.more:GetTop())
					ok(beside or apart >= 1.9, where .. part[1] .. " is beside Options or 2 clear of it, not " .. apart)
				end
			end
			ok(r:GetTop() - r.more:GetTop() >= 3.9 and r.more:GetBottom() - r:GetBottom() >= 3.9, where .. "Options keeps 4 to the row's edges")
			if size[1] == 340 and size[2] == 44 then eq(r:GetHeight(), 44, where .. "the small row stays as high as it was given") end
			r:Hide()
		end
		T.clean(w)
	end
end) end)

-- (a rider with the summon window up made it 83 high in English, and one ready to summon in German: words of two lines, and then the
-- invite and the rides on a third, which Options and the tooltip have as well)
test("v3 queue rows: a small row whose words take two lines grows for those words, and for nothing else", function() measured(function()
	local two = 0
	for _, locale in ipairs({ "enUS", "deDE", "ruRU", "frFR", "esES", "ptBR", "koKR", "zhCN" }) do
		local w, _, W, DR, parent = world(locale)
		DR.GetAppState = function() return "ok" end
		for _, rides in ipairs({ 0, 1 }) do
			DR.RideCount = function() return rides end
			for _, state in ipairs({ "joined", "queued", "invited", "waiting" }) do
				for _, width in ipairs({ 268, 284, 324 }) do
					local r = W.Driver.Row(parent, width)
					r:SetHeight(44)
					r:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
					W.Driver.PaintRow(r, { name = "Dan Rider", state = state, source = "whisper", at = 1000 }, 1000)
					local words = r.name:GetStringHeight() + 2 + r.what:GetStringHeight() + 8
					if words > 48 then two = two + 1 end
					local most = math.max(48, math.ceil(words))
					ok(r:GetHeight() <= most, ("%s, %s, %d wide, %d rides: %d high, and its words need %d"):format(locale, state, width, rides, r:GetHeight(), most))
					r:Hide()
				end
			end
		end
		T.clean(w)
	end
	ok(two >= 10, "control: rows with words of two lines: " .. two)
end) end)

-- (seen in the pictures: each row had its button at another place, and Options jumped with it)
test("v3 queue rows: on the page the buttons end where Options ends, in every row, and Options stands equally high beside a button", function() measured(function()
	for _, locale in ipairs({ "enUS", "deDE", "zhCN" }) do
		local w, _, W, DR, parent = world(locale)
		DR.GetAppState = function() return "queued" end
		local seen, high = 0, nil
		for i, o in ipairs(RIDERS) do
			local c = { source = "whisper", at = 955, price = 5000, paid = 0, order = 1, key = o.name:lower() }
			for k, v in pairs(o) do c[k] = v end
			local r = W.Driver.Row(parent, 478)
			r:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
			r:SetHeight(52)
			W.Driver.PaintRow(r, c, 1000)
			local last = nil
			for _, key in ipairs({ "addBtn", "clickBtn", "replyBtn", "getapp" }) do
				local b = r[key]
				if b and b:IsShown() and (not last or b:GetRight() > last:GetRight()) then last = b end
			end
			if last then
				seen = seen + 1
				ok(math.abs(last:GetRight() - r.more:GetRight()) < 0.6, ("%s, rider %d: ends at %.1f, Options at %.1f"):format(locale, i, last:GetRight(), r.more:GetRight()))
				ok(last:GetBottom() - r:GetBottom() >= 3.9, locale .. ", rider " .. i .. ": clear of the card's edge")
				if last:GetTop() > r.what:GetBottom() then -- (beside the words)
					local up = r:GetTop() - r.more:GetTop()
					high = high or up
					ok(math.abs(up - high) < 0.6, ("%s, rider %d: Options %.1f under the row's top, before %.1f"):format(locale, i, up, high))
				end
			end
			r:Hide()
		end
		ok(seen >= 8, "control: rows with a button: " .. seen)
		T.clean(w)
	end
end) end)
