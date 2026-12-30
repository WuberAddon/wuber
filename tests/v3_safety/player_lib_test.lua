-- tests/lib/player.lua itself: the right words in the wrong place are no proof that the page says them.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local P = dofile(T.dir .. "/lib/player.lua")(T)

-- a rider who has arrived and owes 50s, the page up
local function arrived()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, {})
	w:advance(15)
	r.W.ride = { id = "r6", driver = "Mia Runner", driverKey = "mia runner", dest = "Undercity", price = 5000, state = "arrived",
		at = r.env.GetTime(), payee = "Mia Runner", payto = "Mia", summoner = "Mia Runner" }
	r.W.Fire("RIDE")
	r.W.UI.Toggle(true)
	w:advance(3)
	return w, r
end

test("player lib: a toast, the status bar and a part of a line are not the page's words", function()
	local w, r = arrived()
	r.W.UI.Toast("You've arrived in Undercity", "found") -- (3.0.0: with a fare to pay the landing has no toast of its own)
	w:advance(1)
	ok(P.sees(r, "You've arrived in Undercity"), "control: the toast is on show")
	eq(P.says(r, "You've arrived in Undercity"), nil, "but the page does not say it")
	ok(P.says(r, "You've arrived"), "the page's own title")
	eq(P.says(r, "You've"), nil, "a part of a line is not the line")
	local clock = r:findText("^%d+:%d%d$")[1]
	ok(clock, "control: the phone shows the time")
	eq(P.says(r, clock:GetText()), nil, "which is no line of the page")
	T.clean(w)
end)

test("player lib: the sum to pay is the page's biggest one, and a page without one has none", function()
	local w, r = arrived()
	eq(P.due(r), "50s", "the fare")
	local page, big = P.page(r), nil
	for _, fs in ipairs(r:findText("^50s$")) do if P.says(r, "50s") == fs then big = fs end end
	local small = page:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	small:SetPoint("CENTER", page, "CENTER")
	small:SetText("12s")
	eq(P.due(r), "50s", "a small sum beside it changes nothing")
	big:SetText("")
	eq(P.due(r), "12s", "with the big one blank only the small one is left")
	small:SetText("")
	ok(P.words(r):find("50s", 1, true), "control: the strip and the fare line still say 50s")
	eq(P.due(r), "", "and they do not count")
	T.clean(w)
end)

test("player lib: sums finds every sum of money in a text, whole, and nothing else", function()
	local list = {}
	for sum in pairs(P.sums("9.3g | 4 rides \194\183 7g \194\183 45 min open | Best: 4g 50s on 22 Dec | |cffffd1001g 20s 5c|r | (+5s) | 6g/h | 12:30 | 3 gold | 10 stars")) do
		list[#list + 1] = sum
	end
	table.sort(list)
	eq(table.concat(list, ", "), "1g 20s 5c, 4g 50s, 5s, 6g, 7g, 9.3g")
end)

test("player lib: a button without words is found by its tip, and a box by what is in it", function()
	local w, r = arrived()
	local back = P.tipped(r, "Back")
	ok(back and H.visible(back), "Back")
	eq(P.words(r, back), "", "it has no words of its own")
	eq(P.tipped(r, "Nothing is called this"), nil, "no such tip")
	r.W.ride = nil
	r.W.Fire("RIDE")
	r.W.UI.state.homeList = true
	r.W.UI.SetSearch("Undercity")
	r.W.UI.Show("home")
	w:advance(3)
	ok(P.box(r, "Undercity"), "the box that holds the word")
	eq(P.box(r, "Ratchet"), nil, "no box holds another")
	T.clean(w)
end)

test("player lib: it finds the drawn button of every invisible one by the button's name, and a name it does not know is an error", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	T.goOnline(d)
	T.openConfirm(r, "anita lift")
	w:advance(1.5)
	local slots, src = r.W.UI.SlotButtons(), assert(io.open(H.root .. "/Wuber/UI/Secure.lua", "rb"))
	local code = src:read("*a")
	src:close()
	ok(slots.request, "control: the page draws Request")
	eq(P.request(r), slots.request, "P.request is that button")
	-- (each button that Secure.lua makes: its name in the game and its slot)
	local seen = 0
	for name in code:gmatch('makeSecure%("(Wuber%a+Button)"') do
		seen = seen + 1
		ok(pcall(P.slot, r, name), "the library knows " .. name)
	end
	for name in code:gmatch('advertButton%("(Wuber%a+Button)"') do
		seen = seen + 1
		ok(pcall(P.slot, r, name), "the library knows " .. name)
	end
	ok(seen >= 10, "control: ten buttons at least are read from the code (" .. seen .. ")")
	ok(not pcall(P.slot, r, "WuberNoSuchButton"), "a name nobody knows is an error, not an empty place")
	T.clean(w)
end)
