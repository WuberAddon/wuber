-- Ride home: a list for two places says where each driver goes, and the tooltip of a Whisper button says what it sends.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function says(items)
	local out = {}
	for i, it in ipairs(items) do out[i] = it.id .. ": " .. table.concat(it.says, ", ", 1, it.must) end
	return table.concat(out, " | ")
end
test("v300 rider lists: a search that means two places names the place on every row, a search for one place on none", function()
	local w = T.newWorld()
	local r = T.rider(w, nil, { spot = "Orgrimmar" })
	T.settle(w)
	local W, Bar = r.W, r.W.Mod("UI.Rider.ListBar")
	local function drives(key, dest) return { key = key, name = key, dest = dest, state = "open", price = 10000, service = "Svc", seats = 3, helpers = 2, raw = {} } end
	W.UI.Drivers = function() return { drives("ann ash", "Dire Maul"), drives("bea bay", "The Deadmines") } end
	W.UI.SetSearch("dm")
	local f = W.UI.state.filter
	ok(f and f.place and f.also, "control: two places (" .. tostring(f and f.place) .. ", " .. tostring(f and f.also) .. ")")
	local list = Bar.Data(f).items
	eq(#list, 2)
	for _, it in ipairs(list) do ok(it.says[1] == it.place, "says where: " .. says(list)) end
	list = Bar.Data({ place = "Dire Maul", text = "Dire Maul" }).items
	eq(#list, 1)
	ok(list[1].says[1] ~= list[1].place, "one place: the list is called by it, the row need not say it")
	T.clean(w)
end)

test("v300 rider lists: the tooltip of a Whisper button says what it sends and what was written", function()
	local w = T.newWorld()
	local r = T.rider(w, nil, { spot = "Orgrimmar", saved = { Wuber = { heardSellers = true } } })
	T.settle(w)
	local W = r.W
	W.db.heardSellers = true
	w:addBot("Dan Seller", { class = "WARLOCK" })
	W.UI.Toggle(true)
	w:advance(2)
	w:chatFrom("Dan Seller", "WTS summons to Undercity 2g", "CHANNEL", "Trade", r.player.faction)
	w:advance(3)
	W.UI.RefreshNow()
	local row
	for _, x in ipairs(W.UI.state.screens.home.heardPool or {}) do if x.heardKey and x:IsShown() then row = x end end
	ok(row, "control: the seller has a row")
	local tip = row.button.wuberTip
	eq(W.Heard.CapLeft(), nil, "control: a whisper may go now")
	eq(tip.title(), "Whisper Dan Seller")
	ok(tip.text():find("WTB summon to Undercity for 2g", 1, true), "what is sent: " .. tip.text())
	ok(tip.text():find("WTS summons to Undercity 2g", 1, true), "what was written: " .. tip.text())
	W.Heard.CapLeft = function() return 30 end
	ok(tip.text():find("Try again a little later", 1, true) and not tip.text():find("WTB", 1, true), "over the limit: only when it works again: " .. tip.text())
	T.clean(w)
end)
