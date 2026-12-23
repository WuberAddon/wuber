-- The Settings pages of UI.Settings.Rows on the screen, as a player uses them: Riding, Map, Sound and effects, Check my game.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function open(where, opts)
	opts = opts or {}
	local w = T.newWorld()
	local c = T.rider(w, T.BEA, { class = "WARRIOR" })
	T.settle(w)
	c.W.db.coach = true
	if opts.before then opts.before(c) end
	if opts.advanced then c.W.SetAdvanced(true) end
	c.W.UI.Toggle(true)
	w:advance(3)
	c.W.UI.OpenSettings(where)
	w:advance(1)
	return w, c, c.W.UI.settings, c.W.Mod("UI.Settings.Rows")
end

test("setrows screen: Riding has one big thing, the price limit, in gold; it moves with the slider and is saved", function()
	local w, c, st, Rows = open("riding")
	local s, T3 = st.controls.bookMaxGold, c.W.Theme
	eq(s.big:GetText(), "10g") eq(s.big.wuberPx, T3.SIZE.display, "big")
	local r, g, b = s.big:GetTextColor()
	local R, G, B = T3.RGB("fare")
	ok(math.abs(r - R) + math.abs(g - G) + math.abs(b - B) < 0.01, "in the colour of a fare")
	c:scrollIntoView(s)
	c:clickOn(s) -- (the fake game's click does not move a slider: it is taken, and nothing changes. Was a row of tests/buttons/effects.lua)
	eq(s.big:GetText(), "10g", "a click changes nothing")
	s:SetValue(15)
	eq(s.big:GetText(), "15g", "at once")
	w:advance(1)
	eq(c.W.db.bookMaxGold, 15, "saved when it rests")
	for _, box in ipairs(Rows.Shown("riding").order) do
		ok(box:IsShown() and #box.rows <= 8, "no wall of rows: " .. box.id .. " has " .. #box.rows)
	end
	T.clean(w)
end)

test("setrows screen: air between the cards, headings big and calm, everything inside its card, folded and unfolded", function()
	local w, c, st, Rows = open("riding", { advanced = true })
	for _, wide in ipairs({ false, true }) do
		c.wide = wide
		c.W.db.fold = (not wide) and { v = 1, pages = {}, narrow = true } or nil
		c.W.UI.Fold.Apply()
		w:advance(1)
		for _, arg in ipairs({ "riding", "ridingAdv", "map", "sound", "check" }) do
			local p, last = Rows.Shown(arg), nil
			for _, box in ipairs(p.order) do
				if box:IsShown() and box:GetTop() then
					if last then ok(last - box:GetTop() >= 24 - 0.01, arg .. "." .. box.id .. ": air over it") end
					last = box:GetBottom()
					if box.head then
						eq(box.head.wuberPx, c.W.Theme.SIZE.heading, "the heading's size")
						ok(box.head:GetBottom() >= box:GetTop() + 4, "it stands clear over its card")
					end
				end
			end
			eq(p.frame.baseH, p.arg == "check" and st.winBase + 6 or p.height, arg .. ": the page is as tall as its rows")
		end
	end
	T.clean(w)
end)

test("setrows screen: hidden drivers have a row only while there are any, and Show all brings them back", function()
	local w, c, st = open("riding", { before = function(c) c.W.HideDriver("Bob") end })
	local b, tall = st.controls.hidden, st.riding.baseH
	ok(st.hiddenRowFrame:IsShown(), "one is hidden: the row is there")
	c:scrollIntoView(b)
	c:clickOn(b)
	w:advance(0.5)
	eq(next(c.W.db.hidden), nil, "shown again")
	ok(not st.hiddenRowFrame:IsShown() and st.riding.baseH < tall, "and the row is gone, the page closes up")
	T.clean(w)
end)

test("setrows screen: the button for friendly nameplates stands in the row that needs them, while they are off", function()
	local plates = "0"
	local w, c, st = open("sound", { before = function(c)
		c.env.C_CVar = { GetCVar = function(name) if name == "nameplateShowFriends" then return plates end end }
		c.W.Plates.TurnOnFriendlyPlates = function() plates = "1" return true end
	end })
	local b = st.controls.nameplates
	ok(b.row == st.controls.plates.row, "in the row of the badges over heads")
	c:scrollIntoView(b)
	ok(H.visible(b), "nameplates off: the button is there")
	c:clickOn(b)
	w:advance(0.5)
	ok(not b:IsShown(), "on: it is gone")
	T.clean(w)
end)

test("setrows screen: a page left and opened again, and a value changed elsewhere", function()
	local w, c, st = open("sound")
	c:clickOn(st.controls.driverSounds.buttons[2])
	eq(c.W.db.driverSounds, "fares")
	c.W.db.driverSounds, c.W.db.sound, c.W.db.reduceMotion = "off", false, true
	c.W.UI.CloseSettings()
	w:advance(1)
	c.W.UI.OpenSettings("sound")
	w:advance(1)
	eq(st.controls.driverSounds.value, "off") eq(st.controls.sound.on, false) eq(st.controls.reduceMotion.on, true)
	T.clean(w)
end)

test("setrows screen: links into the page land on their row, in view", function()
	local w, c, st = open("eats")
	ok(H.visible(st.controls.eatsOff), "Wuber Eats")
	c.W.UI.OpenSettings("worth")
	w:advance(1)
	ok(H.visible(st.controls.timeValue), "My time is worth, also in the simple view")
	T.clean(w)
end)

test("setrows screen: Check my game shows every line whole under its head, and again the second time", function()
	local long = "the game's map did not answer in time, so pins may be missing until you log in again, and the next line must stand clear under this one"
	local w, c, st = open("window", { before = function(c) c.W.SelfTest = function()
		return { { name = "Drawing", ok = true }, { name = "World map", ok = false, detail = long }, { name = "Sounds", ok = true } }
	end end })
	for _ = 1, 2 do
		c:scrollIntoView(st.controls.check)
		c:clickOn(st.controls.check)
		w:advance(1)
		local res = st.results
		eq(res.head:GetText(), "2 passed, 1 not working (Wuber works around them)")
		local under = res.head:GetBottom()
		for i = 1, 3 do
			local l = res.lines[i]
			ok(l:IsShown() and l:GetTop() <= under + 0.5, "line " .. i .. " is under what stands over it")
			ok(l.text:GetBottom() >= l:GetBottom() - 0.5, "and whole")
			under = l:GetBottom()
		end
		ok(under >= res:GetBottom(), "all inside the card")
		ok(res:GetBottom() >= st.winFoot:GetTop() - 0.5, "the footer is under the card")
	end
	-- fewer lines the next time: the old ones are gone
	c.W.SelfTest = function() return { { name = "Drawing", ok = true } } end
	c:clickOn(st.controls.check)
	eq(st.results.lines[2]:IsShown(), false) eq(st.results.head:GetText(), "All 1 checks passed. Your game runs Wuber fully.")
	T.clean(w)
end)
