-- Tests of the Wuber Eats mark beside the minimap button (2.7.7): while a Mage is open for Wuber Eats, with its count, its tip, its click and
-- its switch, never over the minimap or another addon's button, and nothing sent. (3.0.0) No card offers food, water or Wuber Eats itself:
-- not when a player sits down to eat, not after a fight, not when the first Mage opens.
-- Loaded by tests/run.lua with its helper table T; lua5.1 tests/run.lua "eats offer"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER = T.ANA, T.BEA

local function offer(c) return c.W.Mod("UI.Eats.Offer") end
local function mark(c)
	local m = offer(c)
	return type(m) == "table" and type(m.Mark) == "function" and m.Mark() or nil
end
local function markUp(c)
	local f = mark(c)
	return f ~= nil and H.visible(f)
end

-- a Mage who delivers (water and food in the bags unless opts say other), heard by the buyer
local function openMage(w, m, opts)
	opts = opts or {}
	if opts.water ~= false then m:setBag(5350, 40) end
	if opts.food ~= false then m:setBag(5349, 20) end
	local Em = m.W.Eats
	Em.SignUp()
	Em.SetDelivering(true)
	w:advance(3)
end

-- a world with a Mage (open unless opts.closed) and a buyer (opts.class, default a Warrior)
local function world(opts)
	opts = opts or {}
	local w = T.newWorld()
	local m = E.mage(w, MAGE)
	local b = T.rider(w, BUYER, { class = opts.class or "WARRIOR", locale = opts.locale, screenW = opts.screenW, screenH = opts.screenH })
	T.settle(w)
	if not opts.closed then openMage(w, m, opts) end
	w:advance(5)
	return w, m, b
end

local function sit(b, what)
	b:setBuffs({ { name = what or "Food", spellId = (what == "Drink") and 430 or 433 } })
end
local function stand(b)
	b:setBuffs({})
end

local function overlaps(a, b)
	local al, ar, at, ab = a:GetLeft(), a:GetRight(), a:GetTop(), a:GetBottom()
	local bl, br, bt, bb = b:GetLeft(), b:GetRight(), b:GetTop(), b:GetBottom()
	if not (al and bl) then return false end
	return al < br and bl < ar and ab < bt and bb < at
end

-- the Ride home Eats card of a client (inside the window)
local homeCard = E.home

-- what of Wuber's stands on the game's own screen now
local function onScreen(c)
	local out = {}
	for _, kid in ipairs({ c.env.UIParent:GetChildren() }) do
		if H.visible(kid) then out[#out + 1] = tostring(kid:GetName() or "a frame without a name") end
	end
	table.sort(out)
	return table.concat(out, ", ")
end

test("eats offer: no card comes when a hungry or thirsty player sits down, after a fight, or when a Mage opens for the first time", function()
	if not T.HAVE_UI then return end
	for _, class in ipairs({ "WARRIOR", "PRIEST" }) do
		local w, m, b = world({ closed = true, class = class })
		w:advance(60)
		local before = onScreen(b)
		openMage(w, m)
		w:advance(30)
		ok(b.W.Eats.OpenCourierCount() == 1, "the Mage is heard")
		eq(onScreen(b), before, class .. ": the first Mage opens: nothing comes up")
		sit(b, class == "PRIEST" and "Drink" or "Food")
		w:advance(20)
		eq(onScreen(b), before, class .. ": sitting down: nothing comes up")
		stand(b)
		b.env.UnitHealth, b.env.UnitHealthMax = function() return 20 end, function() return 100 end
		b.env.UnitPower, b.env.UnitPowerMax = function() return 5 end, function() return 100 end
		b:fire("PLAYER_REGEN_DISABLED")
		w:advance(1)
		b:fire("PLAYER_REGEN_ENABLED")
		w:advance(20)
		eq(onScreen(b), before, class .. ": low after a fight: nothing comes up")
		eq(#w.errors, 0, "no Lua errors")
		T.clean(w)
	end
end)

test("eats offer: a Mage who could deliver gets no tip; the Eats tab has Start delivering for them", function()
	if not T.HAVE_UI then return end
	local w = T.newWorld()
	local m = E.mage(w, MAGE, { level = 60, spells = { 5504 } })
	T.settle(w)
	local before = onScreen(m)
	for _ = 1, 12 do
		w:advance(60)
		eq(onScreen(m), before, "nothing comes up in the first minutes after login")
	end
	m.W.UI.Show("home")
	w:advance(1)
	m:clickOn(E.tab(m))
	w:advance(2)
	local hc = homeCard(m)
	ok(hc and H.visible(hc) and #m:findText("Start delivering", false, true) > 0, "Start delivering is in the Eats tab")
	T.clean(w)
end)

test("eats offer: the mark's switch is under Wuber Eats, on by default; off: no mark; the offers' own switch is gone", function()
	if not T.HAVE_UI then return end
	local w, m, b = world()
	ok(markUp(b), "the mark shows")
	b.W.UI.OpenSettings("eats")
	w:advance(0.5)
	local st = b.W.UI.settings
	-- (3.0.0) the mark's row stands for who switched it off in an older version: Wuber Eats off takes the mark away for everybody else
	ok(not (st.controls.eatsMark and H.visible(st.controls.eatsMark)), "no second row under Wuber Eats")
	b.W.UI.CloseSettings(true)
	b.W.db.eatsMark = false
	b.W.UI.OpenSettings("eats")
	w:advance(0.5)
	local marks = st and st.controls and st.controls.eatsMark
	ok(marks ~= nil and H.visible(marks), "Show when Mages are delivering is in Settings")
	if not marks then T.clean(w) return end
	eq(st.controls.eatsOffers, nil, "nothing to switch off: the cards are gone")
	local eatsSw = st.controls.eatsOff
	ok(eatsSw and marks:GetTop() <= eatsSw:GetBottom(), "under Wuber Eats")
	eq(marks.on, false, "off, as it was saved")
	b:scrollIntoView(marks)
	w:advance(0.2)
	b:clickOn(marks)
	w:advance(0.5)
	eq(b.W.db.eatsMark, true, "on again")
	b:clickOn(marks)
	w:advance(0.5)
	eq(b.W.db.eatsMark, false, "the mark off (saved)")
	b.W.UI.CloseSettings(true)
	b.W.UI.Toggle(false)
	w:advance(1)
	ok(not markUp(b), "no mark with its setting off")
	T.clean(w)
end)

test("eats offer: the mark sends nothing to anyone, no chat line, no whisper, no sound", function()
	if not T.HAVE_UI then return end
	local w, m, b = world({ closed = true })
	w:advance(2)
	local sends, sounds = 0, 0
	local env = b.env
	local CLICK = 856 -- the game's own button click, played on the player's own click of any Wuber button
	local function wrap(tbl, name, sound)
		if type(tbl) == "table" and type(tbl[name]) == "function" then
			local o = tbl[name]
			tbl[name] = function(...)
				if not sound then sends = sends + 1 elseif (...) ~= CLICK then sounds = sounds + 1 end
				return o(...)
			end
		end
	end
	wrap(env.C_ChatInfo, "SendAddonMessage")
	wrap(env, "SendAddonMessage")
	wrap(env, "SendChatMessage")
	wrap(env, "PlaySound", true)
	wrap(env, "PlaySoundFile", true)
	local whispers0, chat0 = #w.whispers, #(w.chatPosts or {})
	-- (shown in one frame, so nothing else of Wuber's runs in between)
	b.W.Eats.OpenCourierCount = function() return 1 end
	offer(b).RefreshMark()
	ok(markUp(b), "shown")
	eq(sends, 0, "no addon message or chat line")
	eq(sounds, 0, "no sound")
	eq(#w.whispers, whispers0, "no whisper")
	eq(#(w.chatPosts or {}), chat0, "no chat post")
	T.clean(w)
end)

test("eats offer: the Wuber Eats mark beside the minimap button while a Mage is open, with its count, tip and click", function()
	if not T.HAVE_UI then return end
	local w, m, b = world({ closed = true })
	w:advance(2)
	ok(not markUp(b), "no mark with no Mage open")
	openMage(w, m)
	w:advance(2)
	ok(markUp(b), "the mark while a Mage is open")
	local mk = mark(b)
	if not mk then T.clean(w) return end
	eq(E.text(mk.count), "1", "the number of Mages")
	local btn = b.env.WuberMinimapButton
	local mm = b.env.Minimap
	ok(btn and H.visible(btn), "the minimap button shows")
	ok(not overlaps(mk, btn), "beside the button, not over it")
	-- never over the minimap (its round face)
	local mx, my = mm:GetCenter()
	local kx, ky = mk:GetCenter()
	local r = mm:GetWidth() / 2
	local d = math.sqrt((kx - mx) ^ 2 + (ky - my) ^ 2)
	ok(d >= r + mk:GetWidth() / 2 - 0.5, "never over the minimap")
	ok(math.abs(kx) < 1e6 and kx - mk:GetWidth() / 2 >= 0 and kx + mk:GetWidth() / 2 <= b.env.UIParent:GetWidth() + 0.5, "on the screen")
	-- the tip
	eq(offer(b).MarkTip(), b.W.Plural(1, "Wuber Eats: %d Mage delivering. Click to order.", "Wuber Eats: %d Mages delivering. Click to order."), "its tip")
	-- a click opens the order screen
	b:clickOn(mk)
	w:advance(0.5)
	ok(b.W.UI.IsShown(), "a click opens the window")
	local hc = homeCard(b)
	ok(hc and hc.isOpen == true, "on the Eats order screen")
	-- the Mage stops: it goes
	m.W.Eats.SetDelivering(false)
	w:advance(200)
	ok(not markUp(b), "gone when no Mage is open")
	T.clean(w)
end)

test("eats offer: the mark keeps clear of another addon's minimap button", function()
	if not T.HAVE_UI then return end
	local w, m, b = world()
	w:advance(2)
	local mk = mark(b)
	ok(mk and markUp(b), "shown")
	if not mk then T.clean(w) return end
	-- another addon's button exactly where the mark is
	local other = b.env.CreateFrame("Button", "LibDBIcon10_Other", b.env.Minimap)
	other:SetSize(31, 31)
	local x, y = mk:GetCenter()
	local mx, my = b.env.Minimap:GetCenter()
	other:SetPoint("CENTER", b.env.Minimap, "CENTER", x - mx, y - my)
	other:Show()
	offer(b).RefreshMark()
	w:advance(1)
	ok(not (H.visible(mk) and overlaps(mk, other)), "never over another addon's button")
	T.clean(w)
end)
