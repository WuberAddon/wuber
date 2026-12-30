-- Group f of the 2.4 fix round: ING-07 (the empty Home's bold line wraps, never cut), HR-2 (Advanced: "Tell me
-- when one opens" above the bounty card too), HUNT-136 (the offline chip clear of the header buttons).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local parts = assert(loadfile(T.H.root .. "/tests/v3_home/parts.lua"))(T.H) -- (3.0.0: the parts by their old names)

local PLACE = "Feathermoon Stronghold"

local function setup(simple)
	local w = T.newWorld()
	-- (an Alliance rider: the longest place name is an Alliance town)
	local r = T.rider(w, T.TESTCHAR, { spot = "Stormwind", faction = "Alliance" })
	T.settle(w)
	if simple then r.W.Advanced = function() return false end end
	r.W.UI.Toggle(true) w:advance(2.5)
	r.W.UI.Show("home") w:advance(1)
	r.W.UI.SetSearch(PLACE) w:advance(1)
	r.W.UI.RefreshNow() w:advance(0.3)
	return w, r, r.W.UI.state.screens.home
end

test("fr f: ING-07 the empty Home's bold line wraps to two lines, whole, never cut", function()
	local w, r, s = setup()
	local t = parts(r.env)(s).title
	eq(t:GetText(), "Ask for a summon · " .. PLACE, "the whole sentence")
	eq(T.H.truncation(t), nil, "never cut")
	ok(t:CanWordWrap() and (tonumber(t.wuberMaxLines) or 2) ~= 1, "the line may take two lines")
	ok(t.wuberPx == t.wuberBase, "wrapped at full size")
	T.clean(w)
end)

test("fr f: HUNT-136 the Network offline chip stays clear of the header buttons (narrow Ride screen)", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", saved = { Wuber = { coach = true, advanced = true, tipsOn = false, mapView = "here" } } })
	r.wide = true -- (3.0.0: the map with that chip stands beside the list, in the wide window; the narrow page says it in its own words)
	r.W.net.cantSend = true -- (2.6.5: off the channel alone is no longer offline; the chip is for a client that can't whisper either)
	r.W.UI.Toggle(true) w:advance(2.5)
	r.W.UI.Show("home") w:advance(1)
	local ui = r.W.UI.state
	local net = ui.screens.home.map.net
	ok(net:IsVisible(), "the map of here shows")
	ok(net:IsShown(), "the chip shows while off the channel")
	for _, nm in ipairs({ "close", "gear" }) do
		local b = ui[nm]
		local clear = net:GetTop() <= b:GetBottom() + 0.5 or net:GetRight() <= b:GetLeft() or net:GetLeft() >= b:GetRight()
		ok(clear, "clear of the " .. nm .. " button: chip top " .. net:GetTop() .. ", button bottom " .. b:GetBottom())
	end
	T.clean(w)
end)

test("fr f: HR-2 Advanced: a place nobody serves shows the bounty card right under its heading, whole, and no bell", function()
	local w, r, s = setup()
	local e = parts(r.env)(s)
	ok(e.bounty:IsShown(), "the bounty card is up")
	-- (3.0.0: who asks is told when somebody goes there: the bell beside it was a second button for the same)
	ok(not (s.parts.bell and s.parts.bell:IsVisible()) and s.data.bell == nil, "no bell")
	ok(e.bounty.note:GetBottom() >= e.bounty.pin:GetTop() - 0.5 or e.bounty.note:GetBottom() >= s.clip:GetBottom(), "the card's note is not cut: note bottom " .. tostring(e.bounty.note:GetBottom()) .. ", pin top " .. tostring(e.bounty.pin:GetTop()))
	ok(e.bounty:GetTop() <= e.title:GetBottom() + 0.5, "and under the heading")
	T.clean(w)
end)

test("fr f: HR-2 in Simple the same: the card, and no bell; for the town the player stands in the bell is the big button", function()
	local w, r, s = setup(true)
	ok(parts(r.env)(s).bounty:IsShown() and s.data.bell == nil, "Simple")
	r.W.UI.SetSearch("Stormwind") w:advance(1)
	local on
	r.W.ToggleWatch = function(p) on = p return true end
	r:clickOn(s.main)
	eq(on, "Stormwind", "a click asks for a note about the place")
	T.clean(w)
end)
