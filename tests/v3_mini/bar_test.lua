-- Version 3, UI.Driver.Mini: the small console as a player uses it, the main window shut from login on. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local DRIVER = "Ana Smith"

local function world(o)
	o = o or {}
	local w = T.newWorld()
	local d = w:addClient(DRIVER, { spot = "Undercity", class = "WARLOCK", shards = 10, locale = o.locale, languageOn = o.locale and true or nil })
	w:advance(10)
	local W = d.W
	W.db.dragTipSeen = true
	W.SetAdvanced(o.simple ~= true)
	W.Drive.SetOpen(true)
	w:advance(5)
	ok(not (d.env.WuberFrame and d.env.WuberFrame:IsShown()), "control: the window is shut")
	return w, d, W.Drive, W
end
local function whisperer(w, d, DR, name)
	DR.opts().autoInvite = false
	w:addBot(name, { spot = "Ratchet", class = "MAGE" })
	w:botWhisper(name, d, "summon pls")
	w:advance(2)
	return assert(DR.customers[d.W.Key(name)], name .. " is on the list")
end
local function mini(d)
	local m = d.env.WuberDriveMini
	m.dirty = true
	d.W.Driver.UpdateMini()
	return m
end
-- the toasts said from now on
local function toasts(d)
	local said, was = {}, d.W.UI.Toast
	d.W.UI.Toast = function(text, ...) said[#said + 1] = tostring(text) return was(text, ...) end
	return said
end
local function rectOf(f) return { l = f:GetLeft(), r = f:GetRight(), t = f:GetTop(), b = f:GetBottom() } end

for _, simple in ipairs({ true, false }) do
	local mode = simple and "Simple" or "Advanced"
	test("mini bar: Skip and Gift ride never leave the bar and it never moves, " .. mode, function()
		local w, d, DR = world({ simple = simple })
		local m = mini(d)
		ok(m:IsVisible() and m.skip:IsVisible() and m.gift:IsVisible(), "there with nobody on the list")
		eq(m.skip.inactive, true, "Skip is off")
		eq(m.gift.inactive, true, "Gift ride is off")
		eq(m.skip.label:GetText(), "Skip", "with its word")
		eq(m.gift.label:GetText(), "Gift ride", "with its words")
		local said = toasts(d)
		d:clickOn(m.skip)
		d:clickOn(m.gift)
		eq(table.concat(said, "|"), "Nobody waiting|Nobody waiting", "a click says why")
		local main, skip = m.main:GetWidth(), m.skip:GetWidth()
		local c = whisperer(w, d, DR, "Dan Miller")
		mini(d)
		ok(not m.skip.inactive and not m.gift.inactive, "a rider who only whispered: both are on")
		eq(m.main:GetWidth(), main, "Main window keeps its width")
		eq(m.skip:GetWidth(), skip, "and Skip")
		d:clickOn(m.gift)
		eq(c.gifted, true, "a gift, in one click")
		eq(m.gift.inactive, true, "Gift ride is off now")
		d:clickOn(m.gift)
		eq(said[#said], "Dan's ride is a gift", "and says so")
		d:clickOn(m.skip)
		eq(DR.customers[c.key], nil, "skipped")
		eq(m.skip.inactive, true, "and nobody is left")
		eq(#(w.violations or {}), 0, "nothing blocked")
		T.clean(w)
	end)
end

for _, which in ipairs({ "skip", "gift" }) do
test("mini bar: the rider in front changes under the mouse: the click on " .. which .. " does nothing", function()
	local w, d, DR = world()
	local dan = whisperer(w, d, DR, "Dan Miller")
	local eve = whisperer(w, d, DR, "Eve Long")
	local m = mini(d)
	local first = DR.SkipTarget()
	local second = first == dan and eve or dan
	-- (nothing is drawn again meanwhile: the button still names the first)
	local was = DR.SkipTarget
	DR.SkipTarget = function() return second, second.state end
	H.runScript(m[which], "OnMouseDown", "LeftButton")
	H.runScript(m[which], "OnClick", "LeftButton")
	DR.SkipTarget = was
	ok(DR.customers[dan.key] == dan and DR.customers[eve.key] == eve, "both are still on the list")
	ok(not dan.gifted and not eve.gifted, "and nobody got a gift")
	T.clean(w)
end)
end

-- (the same with one rider on each side of the change: the button is about them alone, with no list of names between)
for _, which in ipairs({ "skip", "gift" }) do
test("mini bar: the only rider goes and another one comes under the mouse: the click on " .. which .. " does nothing", function()
	local w, d, DR = world()
	local dan = whisperer(w, d, DR, "Dan Miller")
	local eve = whisperer(w, d, DR, "Eve Long")
	DR.customers[eve.key] = nil
	DR.Button.Refresh()
	local m = mini(d)
	w:advance(1)
	-- (nothing is drawn again meanwhile: the button still names Dan)
	DR.customers[dan.key], DR.customers[eve.key] = nil, eve
	H.runScript(m[which], "OnMouseDown", "LeftButton")
	H.runScript(m[which], "OnClick", "LeftButton")
	ok(DR.customers[eve.key] == eve, "Eve is still on the list")
	ok(not dan.gifted and not eve.gifted, "and nobody got a gift")
	T.clean(w)
end)
end

test("mini bar: the portal is up: Skip says so and takes nobody", function()
	local w, d, DR = world()
	local c = whisperer(w, d, DR, "Dan Miller")
	c.state, c.castAt, c.tries = "summoning", d.env.GetTime(), 1
	DR.Changed()
	DR.Button.Refresh()
	local m = mini(d)
	local said = toasts(d)
	eq(m.skip.inactive, true, "off")
	d:clickOn(m.skip)
	eq(said[1], "Skip works again when this ride is done.", "why")
	ok(DR.customers[c.key] == c, "still on the list")
	T.clean(w)
end)

test("mini bar: a full group is said in the place of YOU ARE OPEN, no rider moves, and a click opens the checks", function()
	local w, d, DR, W = world()
	whisperer(w, d, DR, "Dan Miller")
	local facts = { open = true, listed = true, bstate = "open", seats = 3, groupSize = 2, maxGroup = 5, live = "WuberA", joinedLive = true, echoLive = true, rider = 10, age = 600 }
	W.Driver.ReachFacts = function() return facts end
	w:advance(6)
	local m = mini(d)
	ok(m.openHeader:IsVisible() and not (m.note and m.note:IsVisible()), "seats left: YOU ARE OPEN")
	local top = m.rows[1]:GetTop()
	facts.seats, facts.groupSize = 0, 5
	w:advance(6)
	mini(d)
	ok(m.note:IsVisible() and not m.openHeader:IsVisible(), "full: the other line")
	eq(m.note.title:GetText(), 'Riders see "Group full"', "its words")
	ok(math.abs(m.rows[1]:GetTop() - top) < 1.5, "the rider under it stays: " .. (m.rows[1]:GetTop() - top))
	d:clickOn(m.note)
	w:advance(1)
	local s = W.UI.drive.screens.reach
	ok(s and s.frame:IsVisible(), "Can riders see you?")
	T.clean(w)
end)

test("mini bar: nothing is measured, set or placed again while nothing changed", function()
	local w, d, DR, W = world()
	whisperer(w, d, DR, "Dan Miller")
	mini(d)
	w:advance(1)
	local m = mini(d)
	local n = 0
	for _, f in ipairs({ m.pause, m.close, m.main, m.skip, m.gift, m.grip, m.fuel, m.openHeader, m.reply }) do
		for _, name in ipairs({ "SetPoint", "ClearAllPoints", "SetWidth", "SetHeight", "SetSize" }) do
			local was = f[name]
			f[name] = function(...) n = n + 1 return was(...) end
		end
	end
	for _, b in ipairs({ m.pause, m.close, m.main, m.skip, m.gift, m.reply }) do
		local was = b.label.SetText
		b.label.SetText = function(...) n = n + 1 return was(...) end
	end
	for _ = 1, 3 do mini(d) end
	eq(n, 0, "three more redraws of the same")
	T.clean(w)
end)

for _, loc in ipairs({ "enUS", "deDE", "ruRU", "frFR", "esES", "ptBR", "koKR", "zhCN", "zhTW" }) do
	test("mini bar: " .. loc .. ": at its narrowest the foot stands in line, whole and apart", function()
		local w, d, DR, W = world({ locale = loc ~= "enUS" and loc or nil })
		local m = mini(d)
		for _, base in ipairs({ 240, 280, 340, 425 }) do
			-- (stub: the button at that width; its own sizes are tests/v3_slots')
			local b = DR.button
			b:SetWidth(base)
			m.placed = nil
			mini(d)
			local what = loc .. " " .. base
			local parts = { m.grip, m.main, m.skip, m.gift }
			local box = rectOf(m)
			for i, p in ipairs(parts) do
				local r = rectOf(p)
				ok(p:IsVisible() and r.l >= box.l + 7.9 and r.r <= box.r - 7.9 and r.b >= box.b + 7.9, what .. ": inside, part " .. i)
				if i > 1 then ok(math.abs(r.l - rectOf(parts[i - 1]).r - 4) < 0.6, what .. ": 4 apart, part " .. i .. ": " .. (r.l - rectOf(parts[i - 1]).r)) end
				if p.label then ok(p.label:IsTruncated() ~= true, what .. ": whole words, part " .. i) end
			end
			ok(m.skip:GetWidth() >= 24 and m.gift:GetWidth() >= 24, what .. ": wide enough to hit")
			ok((m.skip.label:GetText() or "") ~= "" or m.skip.icon:IsVisible(), what .. ": a word or a picture")
			ok(math.abs(rectOf(m.pause).l - box.l - 8) < 0.1 and math.abs(box.r - rectOf(m.close).r - 8) < 0.1, what .. ": the upper line has the same edges")
		end
		T.clean(w)
	end)
end

test("mini offer: another captain's offer under the pressed mouse is not answered", function()
	local w, d, DR, W = world()
	local answers = {}
	DR.AnswerOffer = function(who, yes) answers[#answers + 1] = who .. " " .. tostring(yes) end
	W.UI.CrewOffer("Mia Runner")
	local f = d.env.WuberCrewOffer
	H.runScript(f.yes, "OnMouseDown", "LeftButton")
	W.UI.CrewOffer("Nia Walker")
	H.runScript(f.yes, "OnClick", "LeftButton")
	eq(#answers, 0, "nobody was answered")
	eq(f.from, "Nia Walker", "the new offer still waits")
	w:advance(0.5) -- (it has just come: nobody has read it yet)
	H.runScript(f.yes, "OnMouseDown", "LeftButton")
	H.runScript(f.yes, "OnClick", "LeftButton")
	eq(table.concat(answers, ","), "Nia Walker true", "now it is")
	T.clean(w)
end)

for _, gap in ipairs({ 0.1, 0.2, 0.35 }) do
	-- (three riders: Skip shows their names, and the double click is on a name)
	test("mini bar: a double click on Skip takes one rider, " .. gap .. " s apart", function()
		local w, d, DR = world()
		for _, name in ipairs({ "Dan Miller", "Eve Long", "Fay Moss" }) do whisperer(w, d, DR, name) end
		w:advance(6)
		local m, n, was = d.env.WuberDriveMini, 0, DR.Skip
		DR.Skip = function(...) n = n + 1 return was(...) end
		d:clickOn(m.skip) w:advance(gap) d:clickOn(m.skip)
		eq(n, 0, "the button skips nobody by itself")
		local row = d.env.WuberNames.rows[1]
		local s = row:GetEffectiveScale()
		local x, y = (row:GetLeft() + row:GetRight()) / 2 * s, (row:GetTop() + row:GetBottom()) / 2 * s
		d:clickOn(row) w:advance(gap) d:clickAt(x, y)
		eq(n, 1, "one skipped")
		w:advance(0.5) d:clickOn(m.skip) d:clickOn(d.env.WuberNames.rows[1])
		eq(n, 2, "and the next one when it is meant")
		T.clean(w)
	end)
end
for _, which in ipairs({ "skip", "gift" }) do
	test("mini bar: the rider in front leaves just before the click: " .. which .. " takes nobody else", function()
		local w, d, DR = world()
		local dan, eve = whisperer(w, d, DR, "Dan Miller"), whisperer(w, d, DR, "Eve Long")
		w:advance(6)
		local first = DR.SkipTarget()
		local other = first == dan and eve or dan
		DR.Do("DROP", first.name) w:advance(0.1)
		d:clickOn(d.env.WuberDriveMini[which])
		eq(DR.customers[other.key], other, "still on the list")
		ok(not other.gifted, "and no gift")
		T.clean(w)
	end)
end

for _, which in ipairs({ "yes", "no", "never" }) do
	test("mini offer: a click just after the card came under the mouse answers nothing: " .. which, function()
		local w, d, DR, W = world()
		local n = 0
		DR.AnswerOffer = function() n = n + 1 end
		W.UI.CrewOffer("Mia Runner") w:advance(3)
		local f = d.env.WuberCrewOffer
		W.UI.CrewOffer("Nia Walker") w:advance(0.1)
		d:clickOn(f[which])
		eq(n, 0, "nobody was answered") eq(f.from, "Nia Walker", "the offer still waits")
		eq(W.db.hidden["nia walker"], nil, "nor hidden")
		w:advance(0.5) d:clickOn(f[which])
		eq(n, 1, "now it counts")
		T.clean(w)
	end)
end

test("mini bar: in a raid Skip and Gift ride never say that nobody waits while raiders do", function()
	local w, d, DR, W = world()
	local queue = { { name = "Dan Miller", key = "dan miller", at = 1, order = 1 } }
	W.Driver.kit.RaidMode = function() return true end
	DR.Mode = function() return "raid" end
	DR.RaidQueue = function() return queue end
	DR.SkipTarget = function() return nil end
	local m, said = mini(d), toasts(d)
	d:clickOn(m.skip) w:advance(0.5) d:clickOn(m.gift)
	eq(table.concat(said, "|"), "Dan · not now|Raid summon · no charge", "their reasons")
	queue[1] = nil
	m = mini(d)
	d:clickOn(m.skip)
	eq(said[#said], "Nobody waiting", "an empty list")
	T.clean(w)
end)

test("mini bar: raid summons stopped: Start stands in the middle", function()
	local w, d, DR, W = world()
	DR.SetOpen(false)
	W.Driver.kit.RaidMode = function() return true end
	DR.Mode = function() return "raid" end
	DR.RaidQueue = function() return {} end
	DR.Button.KeepClosed(true)
	W.Driver.RaidSummoners = function() return {} end -- (no summoner's shard count known: no gauge)
	local m = mini(d)
	eq(m.close.label.wuberText, "Start", "control: stopped")
	ok(not m.fuel:IsShown(), "control: no gauge")
	ok(math.abs((m.close:GetLeft() - m:GetLeft()) - (m:GetRight() - m.close:GetRight())) < 0.6, "as far from the left edge as from the right")
	T.clean(w)
end)
