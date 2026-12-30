-- A rider's call for a driver, heard from a player of another realm type, whom no whisper gets: no offer goes out for it.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local NAME = "Bella Lock"

test("v300 call from another realm type: no offer; one from mine, or one that names none, gets the offer", function()
	local w = T.newWorld()
	w.channelCycle, w.channelSlots = true, true
	local d = T.driver(w, NAME, { netOnly = true })
	d.W.VERSION = "3.0.0"
	T.settle(w)
	ok(d.W.SetRuleset("EU-PvE"), "control: my realm type")
	d.W.SetLocalDriver(function()
		if d.W.Char().drive ~= true then return nil end
		return { dest = "Ratchet", price = 20000, state = "open", team = 3, seats = 4, queue = 0, service = "Bella" }
	end)
	d.W.SetDriving(true)
	w:advance(8)
	local n = 0
	local function offers(claim)
		n = n + 1
		local name = "Rider " .. ({ "Aa", "Bb", "Cc" })[n]
		w:addBot(name)
		local was = #T.msgs(w, "D", NAME, "WHISPER")
		w:inject(name, table.concat({ "Q", "1", "", "", "", "Ratchet", "w", "1", "3.0.0", "ab1" .. n, claim, "", "" }, "~"), "CHANNEL", nil, nil, d.W.CHANNEL)
		w:advance(40)
		return #T.msgs(w, "D", NAME, "WHISPER") - was
	end
	eq(offers("H7055"), 0, "another realm type: nothing")
	eq(offers("A6939"), 1, "my realm type")
	eq(offers(""), 1, "not said")
	T.clean(w)
end)
