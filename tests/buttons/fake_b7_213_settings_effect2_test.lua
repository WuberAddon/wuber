-- Issue 213 (fake game audit, settings): Settings rows whose only probe checked the saved value, given a probe of their
-- EFFECT, each clicked through the topmost frame (Client:scrollIntoView + Client:clickOn, never OnClick by hand):
--   clickersBoard (2.5.0) "Show the Clickers board": the Clickers tab leaves the bar and the board keeps no row
--   showEnglish (2.5.0)   "Show Wuber in English": after a /reload a German client shows English, and German again
--   starter               "List me in Wuber's starter list": another Wuber hears the driver as unlisted, then listed
--   drive.acceptUnder     "Count a smaller payment as paid": a payment under the price counts as paid only when on
-- Loaded by tests/run.lua with its helper table T. Prefix "fake b7 213" (the issue's proof command "fake b7" selects it).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local GOLD = 10000

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- open the window, then Settings at a section; adv: Advanced mode on or off first
local function openSection(c, w, sec, adv)
	local W = c.W
	if adv ~= nil then W.SetAdvanced(adv and true or false) end
	if not W.UI.IsShown() then
		W.UI.Toggle(true)
		w:advance(3)
	end
	W.UI.OpenSettings(sec)
	w:advance(1)
	return W.UI.settings
end

-- a click on a switch the way a player makes it: scrolled into view, then the frame on top at its centre
local function click(c, w, ctl, what)
	ok(ctl, what .. ": the switch is built")
	ok(c:scrollIntoView(ctl), what .. ": the switch scrolls into view")
	c:clickOn(ctl)
	w:advance(0.5)
end

---------------------------------------------------------------------------
-- clickersBoard
---------------------------------------------------------------------------

-- the Clickers tab's button, shown or not
local function clickersTabShown(c)
	local ui = c.W.Mod("UI.Kit").ui
	for _, tab in ipairs(ui.tabs or {}) do
		if tab.name == "Clickers" then return tab.button:IsShown() == true end
	end
	return false
end

test("fake b7 213 settings effect: Show the Clickers board off takes the tab away and drops the board's rows; on brings the tab back", function()
	local ANA, BEA, CAL, DAN = "Ana Smith", "Bea Jones", "Cal Brown", "Dan Clicker"
	local w = T.newWorld()
	local crew = { { name = BEA, role = "helper", app = false }, { name = CAL, role = "helper", app = false } }
	local a = w:addClient(ANA, { spot = "Undercity", class = "WARLOCK",
		saved = { Wuber = { chars = { [key(ANA)] = { captain = "", wizard = true, crew = crew } } } } })
	a.crewRule = true
	local d = w:addClient(DAN, { spot = "Orgrimmar", class = "MAGE" })
	for _, n in ipairs({ BEA, CAL }) do w:addBot(n, { spot = "Undercity", class = "MAGE" }) end
	T.settle(w)
	w:group({ ANA, BEA })
	w:advance(2)
	a.W.Clickers.Ask(true)
	w:advance(2)
	eq(#d.W.Clickers.List(), 1, "control: the asking Warlock is on Dan's board")
	local st = openSection(d, w, "riding", false)
	ok(clickersTabShown(d), "control: the Clickers tab shows (on by default)")
	local sw = st.controls.clickersBoard
	eq(sw and sw.on, true, "control: the switch starts on")
	click(d, w, sw, "clickersBoard off")
	eq(sw.on, false, "the switch is off")
	ok(not clickersTabShown(d), "off: the Clickers tab is gone from the bar")
	eq(#d.W.Clickers.List(), 0, "off: the board keeps no row")
	click(d, w, sw, "clickersBoard on")
	eq(sw.on, true, "the switch is on again")
	ok(clickersTabShown(d), "on: the Clickers tab is back")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

---------------------------------------------------------------------------
-- showEnglish
---------------------------------------------------------------------------

-- a client whose game is in German (the fake's GetLocale says so before Wuber loads)
local function prepareLocale(locale) return function(env) env.GetLocale = function() return locale end end end

-- a /reload of the same character that keeps the client's language (World:reload starts a client without
-- opts.prepare, so the window after it would be English whatever Wuber saved)
local function reloadKeep(w, c, locale)
	local p = c.player
	c:fire("PLAYER_LOGOUT")
	local saved = {}
	for _, addon in ipairs(c.allAddons or c.addons) do
		local sv = addon == "Wuber" and "WuberDB" or (addon .. "DB")
		local v = rawget(c.env, sv)
		if v == nil then v = c.saved[addon] end
		saved[addon] = v
	end
	w:closeClient(c, false)
	p.online = true
	local n = w:addClient(p.name, { saved = saved, addons = c.allAddons or c.addons, class = p.class, reload = true,
		keepChannels = true, realm = c.realm, allowMissing = true, prepare = prepareLocale(locale) })
	T.settle(w)
	return n
end

test("fake b7 213 settings effect: Show Wuber in English, clicked on a German client, shows English after a /reload and German after the next", function()
	local w = T.newWorld()
	local c = w:addClient("Lockale", { spot = "Orgrimmar", class = "MAGE", allowMissing = not T.HAVE_UI, prepare = prepareLocale("deDE") })
	T.settle(w)
	eq(c.W.Locale.Code(), "deDE", "control: a German client shows German")
	local st = openSection(c, w, "window", false)
	local sw = st.controls.showEnglish
	eq(sw and sw.on, false, "control: the switch starts off")
	click(c, w, sw, "showEnglish on")
	eq(sw.on, true, "the switch is on")
	eq(c.W.Locale.Code(), "deDE", "the words change at the /reload, not half-way")
	c = reloadKeep(w, c, "deDE")
	eq(c.W.Locale.Code(), "enUS", "after the /reload Wuber shows English")
	eq(c.W.Locale.Active(), false, "and is no translated client now")
	st = openSection(c, w, "window", false)
	sw = st.controls.showEnglish
	eq(sw and sw.on, true, "the switch is there, on, in English")
	click(c, w, sw, "showEnglish off")
	eq(sw.on, false, "the switch is off")
	c = reloadKeep(w, c, "deDE")
	eq(c.W.Locale.Code(), "deDE", "after the next /reload Wuber shows German again")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

---------------------------------------------------------------------------
-- starter
---------------------------------------------------------------------------

test("fake b7 213 settings effect: List me in Wuber's starter list off makes other Wubers hear the driver as unlisted; on lists him again", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA)
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	T.goOnline(a)
	w:advance(3)
	local ak = key(T.ANITA)
	local function heard() return r.W.drivers[ak] end
	ok(heard(), "control: the rider hears the driver")
	eq(heard().unlisted, nil, "control: listed by default")
	local st = openSection(a, w, "driving", true)
	local sw = st.controls.starter
	eq(sw and sw.on, true, "control: the switch starts on")
	click(a, w, sw, "starter off")
	w:advance(3)
	eq(sw.on, false, "the switch is off")
	eq(heard() and heard().unlisted, true, "off: the rider hears the driver as unlisted (out of the starter list)")
	click(a, w, sw, "starter on")
	w:advance(3)
	eq(sw.on, true, "the switch is on again")
	eq(heard() and heard().unlisted, nil, "on: listed again")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

---------------------------------------------------------------------------
-- drive.acceptUnder
---------------------------------------------------------------------------

test("fake b7 213 settings effect: Count a smaller payment as paid, clicked on, makes a payment under the price count as paid", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)
	local DR = a.W.Drive
	DR.char().price = GOLD
	ok(DR.SetOpen(true), "control: driving")
	w:advance(3)
	local function rider(name)
		w:addBot(name, { spot = "Ratchet", acceptsInvites = false })
		DR.Request(name, "manual", "summon to undercity")
		local c = DR.customers[key(name)]
		ok(c, "control: " .. name .. " is on the list")
		return c
	end
	local st = openSection(a, w, "driving", true)
	local sw = st.controls["drive.acceptUnder"]
	eq(sw and sw.on, false, "control: the switch starts off")
	local pat = rider("Pat Rider")
	DR.Do("PAID", pat.name, 6000)
	ok(pat.state ~= "paid", "off: 60s of 1g is not paid")
	eq(pat.short, true, "off: the rest is due")
	click(a, w, sw, "acceptUnder on")
	eq(sw.on, true, "the switch is on")
	local quin = rider("Quin Rider")
	DR.Do("PAID", quin.name, 6000)
	eq(quin.state, "paid", "on: 60s of 1g counts as paid")
	eq(quin.short, nil, "on: nothing is due")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)
