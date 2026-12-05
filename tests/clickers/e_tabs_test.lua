-- Clickers wanted (2.5.0): the Clickers tab. On by default: a fourth tab; switched off in Settings, or with the build
-- switch off, the tab bar is the one from before (the same tabs, widths and places). Ride and Trips are untouched.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local ANA, BEA, CAL, DAN = "Ana Smith", "Bea Jones", "Cal Brown", "Dan Clicker"
local SPOT = "Undercity"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- the build switch off in a client's copy of Net/Clickers.lua (the hotfix line)
local function buildOff(addon, file, text)
	if addon == "Wuber" and file:gsub("\\", "/") == "Net/Clickers.lua" then
		local out, n = text:gsub("local BUILD_ON = true", "local BUILD_ON = false")
		assert(n == 1, "the build switch line is in Net/Clickers.lua")
		return out
	end
	return text
end

-- A Warlock driver ANA whose crew is short (BEA and CAL on the list, only BEA in the group: 2 of 3) and a Wuber
-- player DAN (a Mage) elsewhere. opts.anaOff / opts.danOff: that client's build switch is off.
local function setup(opts)
	opts = opts or {}
	local crew = { { name = BEA, role = "helper", app = false }, { name = CAL, role = "helper", app = false } }
	local w = T.newWorld()
	local chars = { [key(ANA)] = { captain = "", wizard = true, crew = crew } }
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", saved = { Wuber = { chars = chars } }, rewrite = opts.anaOff and buildOff or nil })
	a.crewRule = true
	local d = w:addClient(DAN, { spot = "Orgrimmar", class = "MAGE", rewrite = opts.danOff and buildOff or nil })
	for _, n in ipairs({ BEA, CAL }) do w:addBot(n, { spot = SPOT, class = "MAGE" }) end
	T.settle(w)
	w:group({ ANA, BEA })
	w:advance(2)
	return w, a, d
end

-- the H messages a player sent over the channel (the community copy aside), as field lists
local function hs(w, from, chat)
	local out = {}
	for _, e in ipairs(T.msgs(w, "H", from, chat or "CHANNEL")) do
		if e.target == nil or type(e.target) == "number" or chat == "WHISPER" then out[#out + 1] = T.fields(e) end
	end
	return out
end

local function bar(c)
	local ui = c.W.Mod("UI.Kit").ui
	local out = {}
	for _, tab in ipairs(ui.tabs or {}) do
		local b = tab.button
		if b:IsShown() then
			local _, _, _, x = b:GetPoint(1)
			out[#out + 1] = tab.name .. ":" .. math.floor((b:GetWidth() or 0) + 0.5) .. "@" .. math.floor((x or 0) + 0.5)
		end
	end
	return table.concat(out, " ")
end

test("clickers tabs: on by default the Clickers tab shows; off in Settings the bar is the bar of a build without it", function()
	local w = T.newWorld()
	local on = w:addClient(DAN, { spot = "Orgrimmar", class = "MAGE" })
	local off = w:addClient("Old Build", { spot = "Orgrimmar", class = "MAGE", rewrite = buildOff })
	T.settle(w)
	on.W.UI.Toggle(true)
	off.W.UI.Toggle(true)
	w:advance(1)
	local withTab, without = bar(on), bar(off)
	ok(withTab:find("Clickers:", 1, true), "the tab shows: " .. withTab)
	ok(not without:find("Clickers", 1, true), "a build without it has no tab: " .. without)
	eq(off.W.UI.GetTab("Clickers"), nil, "no tab body at all with the build switch off")
	on.W.db.clickersBoard = false
	on.W.Fire("SETTINGS", "clickersBoard")
	w:advance(1)
	eq(bar(on), without, "switched off: the same tabs, widths and places as without the feature")
	on.W.db.clickersBoard = true
	on.W.Fire("SETTINGS", "clickersBoard")
	w:advance(1)
	eq(bar(on), withTab, "back on")
	ok(on.W.UI.SelectTab("Clickers"), "the tab opens")
	w:advance(1)
	local body = on.W.UI.GetTab("Clickers")
	ok(body and body:IsVisible(), "its body shows")
	local texts = H.drawnTextSet and H.drawnTextSet(on) or {}
	ok(texts["No Warlock is asking for clickers right now. Warlocks: press I need clickers above."], "the empty board says so")
	T.clean(w)
end)

test("clickers tabs: the board lists the asking Warlock with an Offer to click button that sends the offer", function()
	local w, a, d = setup()
	d.W.UI.Toggle(true)
	a.W.Clickers.Ask(true)
	w:advance(2)
	ok(d.W.UI.SelectTab("Clickers"), "the tab opens")
	w:advance(1)
	local b = d.W.UI.ClickersBoard.Board()
	local row = b and b.rows[1]
	ok(row and row:IsVisible(), "a row shows")
	ok(row and row.button and row.button:IsVisible(), "with its button")
	d:clickOn(row.button)
	w:advance(2)
	eq(#T.msgs(w, "H", DAN, "WHISPER"), 1, "the click sent one offer")
	eq(#a.W.Clickers.Offers(), 1, "the Warlock has it")
	T.clean(w)
end)

test("clickers tabs: the Crew page shows Ask for clickers only while the crew is short; the switch asks", function()
	local w, a = setup()
	a.W.UI.Toggle(true)
	T.openDrive(a)
	a.W.Driver.ShowScreen("crew")
	w:advance(1)
	local s = a.W.Driver.ui and a.W.Driver.ui.screens and a.W.Driver.ui.screens.crew
	s = s or (a.W.Mod("UI.Driver.Screens").st.screens.crew)
	if s and s.update then s.update() end
	local card = s and s.clickersCard
	ok(card and card:IsVisible(), "the card shows while short")
	a:clickOn(card.toggle)
	w:advance(2)
	eq(a.W.Clickers.Asking(), true, "the switch asks")
	w:group({ ANA, BEA, CAL })
	w:advance(3)
	if s.update then s.update() end
	ok(not card:IsVisible(), "the crew is complete: the card is gone")
	T.clean(w)
end)
