-- tests/v3_pioneer/gone_303_test.lua: (3.0.3) the race for the Pioneer Driver places is over. With the list file as it ships no driver sees the
-- progress line, a claim, its news or a word of it in Settings, whatever their count. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function shipped(fn)
	local path = H.PIONEER_LIST
	local stand = H.memFiles[path]
	H.memFiles[path] = nil -- (the other tests get a stand-in with free places: tests/harness.lua)
	local good, err = pcall(fn)
	H.memFiles[path] = stand
	if not good then error(err, 0) end
end

test("303 pioneer: the shipped file gives no place out: no progress line, no claim and no news, at 1, 419, 420 and 5,000 summons", function()
	shipped(function()
		for _, n in ipairs({ 1, 419, 420, 5000 }) do
			local w = T.newWorld()
			local d = T.driver(w, T.ANITA)
			T.settle(w)
			d.W.SetRuleset("EU-PvE")
			d.W.Char().rank = { n = n, seen = {} }
			eq(d.W.PIONEER_LEFT, 0, "the shipped number")
			d.W.db.drive.stats.rides = 1 -- (the line came with the first paid ride)
			T.goOnline(d)
			T.openDrive(d)
			w:advance(2)
			local card = d.W.Driver.ui.console and d.W.Driver.ui.console.pioneerRace
			ok(not (card and card:IsVisible()), n .. ": no line on the Drive page")
			eq(d.W.Drive.ClaimDue(), nil, n .. ": nothing to claim")
			eq(d.W.Drive.ClaimNews(), nil, n .. ": no news")
			eq(d.W.AnyPioneers(), false, n .. ": nobody has the badge")
			T.clean(w)
		end
	end)
end)

test("303 pioneer: control: with places left the line is there", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w)
	d.W.SetRuleset("EU-PvE")
	d.W.Char().rank = { n = 36, seen = {} }
	d.W.db.drive.stats.rides = 1
	T.goOnline(d)
	T.openDrive(d)
	w:advance(2)
	local card = d.W.Driver.ui.console.pioneerRace
	ok(card and card:IsVisible(), "the line")
	T.clean(w)
end)
