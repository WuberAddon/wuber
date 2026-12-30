-- "Ask hop fee" on the driver's card about a Mage who hopped along with a scroll opens the trade with that very player. When the button
-- can not find them it only shows a line, which looks as if it had done its work.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("gaps 300: Ask hop fee opens the trade with the player the card names", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	for _, name in ipairs({ "Other Mage", "Hop Mage" }) do w:addBot(name, { spot = "Ratchet", class = "MAGE" }) end
	T.settle(w)
	w:group({ T.BOB, "Other Mage", "Hop Mage" })
	T.openDrive(d)
	d.W.UI.ShowDrive("console")
	w:advance(1)
	local DR, key = d.W.Drive, d.W.Key("Hop Mage")
	ok(DR.units[key], "the driver's Wuber knows the Mage's place in the group")
	DR.scrollAbuse[key] = { key = key, name = "Hop Mage", status = "hopped with a scroll", hopFeeDue = 5000, at = d.env.GetTime() }
	d.W.Driver.RefreshNow()
	w:advance(0.2)
	-- (3.0.0: the card is the kit's, its button is found by its words)
	local pill
	for _, fs in ipairs(d:findText("Ask hop fee (" .. d.W.Money(5000) .. ")", false, true)) do
		local b = d:clickable(fs)
		if b and b.IsObjectType and b:IsObjectType("Button") then pill = b end
	end
	ok(pill and pill:IsVisible(), "the card has the button")
	local asked = {}
	local real = d.env.InitiateTrade
	d.env.InitiateTrade = function(unit) asked[#asked + 1] = unit return real(unit) end
	d:clickOn(pill)
	w:advance(0.2)
	eq(#asked, 1, "one trade asked for")
	eq(d.W.Key(d.env.GetUnitName(asked[1], true)), key, "with the Mage on the card")
end)
