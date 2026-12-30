-- Find clickers (28 Dec 2026), the driver's side: the button of the setup and the Crew page, there only while clickers are missing, and
-- the page it opens. And 2.9 and version 3 find each other both ways. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local Old = dofile(T.dir .. "/lib/oldwuber.lua")(H)
local NEWEST = Old.versions[#Old.versions]
local ANA, BEA, CAL, DAN = "Ana Smith", "Bea Jones", "Cal Brown", "Dan Clicker"
local SPOT = "Undercity"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
local function visible(f) return f ~= nil and f:IsVisible() == true end

local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end

-- A Warlock alone who never drove (o.crew: Bea and Cal on her list, Bea in the group), and a Mage far away. o.a, o.d: their client's options
local function setup(o)
	o = o or {}
	local w = T.newWorld()
	local chr = o.crew and { captain = "", wizard = true, crew = { { name = BEA, role = "helper", app = false }, { name = CAL, role = "helper", app = false } } }
		or { captain = "" }
	local function opts(more, base)
		for k, v in pairs(base) do if more[k] == nil then more[k] = v end end
		return more
	end
	local a = w:addClient(ANA, opts(o.a or {}, { spot = SPOT, class = o.class or "WARLOCK", saved = { Wuber = { coach = true, advanced = o.crew and true or nil, chars = { [key(ANA)] = chr } } } }))
	a.crewRule = true
	local d = w:addClient(DAN, opts(o.d or {}, { spot = "Orgrimmar", class = "MAGE", saved = { Wuber = { coach = true } } }))
	for _, n in ipairs({ BEA, CAL }) do w:addBot(n, { spot = SPOT, class = "MAGE" }) end
	T.settle(w, 30)
	if o.crew then w:group({ ANA, BEA }) end
	w:advance(3)
	return w, a, d
end

local function sent(w, from, verb, chat)
	local n = 0
	for _, e in ipairs(T.msgs(w, "H", from, chat or "CHANNEL")) do
		if (e.target == nil or type(e.target) == "number" or chat == "WHISPER") and T.fields(e)[3] == verb then n = n + 1 end
	end
	return n
end

local function drive(w, a, page)
	a.W.UI.Toggle(true)
	a.W.UI.ShowDrive(page or "console")
	w:advance(1)
end
local function wizard(a) return a.W.Mod("UI.Driver.Wizard").view end
local function crew(a) return a.W.Mod("UI.Driver.Crew").view end
local function find(a) return a.W.Mod("UI.Driver.FindClickers").view end
local function press(w, a, b)
	a:clickOn(b)
	w:advance(1)
end
-- the button of the Crew page: at its lower end, under everything about the crew
local function pressFind(w, a)
	crew(a).scroll:ScrollTo(9999, true)
	w:advance(0.6)
	press(w, a, crew(a).find)
end

test("v3 find clickers, page: contract", function()
	local _, w = T.contract("UI.Driver.FindClickers", "tests/v3_find_clickers/page_test.lua", { ["Mod.Data"] = "function", ["Mod.Offer"] = "function" })
	T.clean(w)
end)

test("v3 find clickers, page: a lonely Warlock on the Drive tab has the button under the gold one; it asks and opens the page", function()
	local w, a = setup()
	drive(w, a)
	local v = wizard(a)
	eq(v.main.label:GetText(), "Invite a friend", "the gold button stays")
	ok(visible(v.can), "a second button")
	eq(v.can.label:GetText(), "Find clickers")
	eq(v.can.style, "dark", "quiet, but a button")
	eq(#a:findText("I can click", false, true), 0, "never both buttons")
	ok(v.can:GetTop() < v.main:GetBottom(), "under the gold one")
	eq(sent(w, ANA, "A"), 0, "nothing goes before the click")
	press(w, a, v.can)
	eq(sent(w, ANA, "A"), 1, "one ask")
	eq(a.W.Drive.IsOpen(), false, "and she is not open for riders")
	local p = find(a)
	ok(visible(p.frame), "the page is there")
	ok(#a:findText("Asking for 2 clickers", false, true) > 0, table.concat(a:visibleTexts(), " / "))
	ok(#a:findText("Undercity", false, true) > 0, "where")
	ok(#a:findText("Nobody yet. Wuber keeps asking.", false, true) > 0, "an empty list says so")
	-- back: the setup says that Wuber is asking, and Stop ends it
	press(w, a, p.back)
	eq(wizard(a).can.label:GetText(), "Asking for 2 clickers")
	eq(a.W.Clickers.Asking(), true, "going back does not end it")
	press(w, a, wizard(a).can)
	press(w, a, p.ask.order[1].btn)
	eq(a.W.Clickers.Asking(), false, "Stop")
	ok(visible(wizard(a).frame) and not visible(p.frame), "and back where the button is")
	w:advance(65)
	eq(sent(w, ANA, "E"), 1, "the others hear that it is over")
	eq(sent(w, ANA, "A"), 1, "one ask in all")
	done(w)
end)

test("v3 find clickers, page: the Crew page has it in gold while clickers are missing; with two there it is gone, and the asking ends by itself", function()
	local w, a = setup({ crew = true })
	drive(w, a, "crew")
	local v = crew(a)
	ok(visible(v.find), "one clicker is missing: the button")
	eq(v.find.style, "primary", "gold")
	eq(v.wizard.style, "dark", "the only gold one")
	pressFind(w, a)
	ok(#a:findText("Asking for 1 clicker", false, true) > 0, "one is missing")
	w:group({ ANA, BEA, CAL })
	w:advance(3)
	eq(a.W.Clickers.Asking(), false, "the crew is complete: the asking ended")
	local p = find(a)
	ok(#a:findText("Crew ready", false, true) > 0, "the page says so")
	eq(p.main.label:GetText(), "Done")
	press(w, a, p.main)
	ok(visible(v.frame), "back on the Crew page")
	ok(not visible(v.find), "no button any more")
	w:group({ ANA, BEA })
	w:advance(3)
	ok(visible(v.find), "one left: it is back")
	done(w)
end)

test("v3 find clickers, page: two who stand here and are not in the crew yet are enough: the asking ends and the setup says Start", function()
	local w, a = setup()
	drive(w, a)
	press(w, a, wizard(a).can)
	w:group({ ANA, BEA, CAL })
	w:advance(3)
	eq(a.W.Clickers.Asking(), false, "enough are here")
	press(w, a, find(a).main)
	eq(wizard(a).main.label:GetText(), "Start")
	done(w)
end)

test("v3 find clickers, page: not for another class alone, a crew member, raid summons, nor a Warlock without the spell", function()
	local w, a, d = setup()
	drive(w, d)
	local v = d.W.Mod("UI.Driver.Wizard").view
	ok(not visible(v.can) or v.can.label:GetText() ~= "Find clickers", "a Mage alone")
	local Find, DR = a.W.Mod("UI.Driver.FindClickers"), a.W.Drive
	ok(Find.Offer() ~= nil, "control: the Warlock")
	local function without(name, value)
		local was = DR[name]
		DR[name] = function() return value end
		local got = Find.Offer()
		DR[name] = was
		return got
	end
	eq(without("IsCaptain", false), nil, "a crew member")
	eq(without("Mode", "raid"), nil, "raid summons")
	eq(without("CantSummon", true), nil, "too low for the spell")
	eq(without("Lock", "rr"), nil, "another addon drives")
	done(w)
end)

-- old: whose client runs 2.9 ("a", "d" or nil)
for _, old in ipairs({ "none", "driver", "clicker" }) do
	test("v3 find clickers: they find each other both ways, " .. old .. " on " .. NEWEST, function()
		local w, a, d = setup({ crew = true, a = old == "driver" and Old.opts(NEWEST) or nil, d = old == "clicker" and Old.opts(NEWEST) or nil })
		drive(w, a, "crew")
		d.W.UI.Toggle(true)
		w:advance(3)
		eq(a.W.Clickers.Ask(true), true, "asking")
		eq(d.W.Clickers.Available(true), true, "can click")
		w:advance(5)
		local asks, avail = d.W.Clickers.List(), a.W.Clickers.AvailList()
		eq(#asks, 1, "the clicker sees who asks")
		eq(asks[1].name, ANA)
		eq(asks[1].need, 1)
		eq(asks[1].place, "Undercity")
		eq(#avail, 1, "the driver sees who can click")
		eq(avail[1].name, DAN)
		eq(avail[1].place, "Orgrimmar")
		eq(d.W.Clickers.Offer(key(ANA)), true, "offers")
		w:advance(3)
		eq(#a.W.Clickers.Offers(), 1, "and the driver has the offer")
		eq(#w:messages(nil, DAN, "WHISPER") > 0 and #T.msgs(w, "TO", ANA) or 0, 0, "no question goes to the stranger by itself")
		eq(d.W.InGroup(), false, "and no invite")
		a.W.Clickers.Ask(false)
		d.W.Clickers.Available(false)
		w:advance(130)
		eq(#d.W.Clickers.List(), 0, "both ends are heard")
		eq(#a.W.Clickers.AvailList(), 0)
		done(w)
	end)
end

test("v3 find clickers: a stranger is invited by the click on Invite alone; their Yes makes them crew, and the asking ends", function()
	local w, a, d = setup({ crew = true })
	drive(w, a, "crew")
	pressFind(w, a)
	d.W.UI.Toggle(true)
	w:advance(3)
	d.W.Clickers.Available(true)
	w:advance(3)
	local p = find(a)
	eq(#p.people.order, 1, "one row")
	local row = p.people.order[1]
	eq(row.title:GetText(), DAN)
	eq(row.sub:GetText(), "Orgrimmar", "where they are")
	w:advance(120)
	eq(a.W.Drive.offers[key(DAN)], nil, "two minutes on the list: nobody asked them")
	eq(d.W.InGroup(), false)
	eq(next(d.W.Drive.pendingOffers), nil)
	local riders, invites = a.W.Drive.lastInviteAt, #w.invites
	press(w, a, row.btn)
	ok(a.W.Drive.offers[key(DAN)] ~= nil, "the click asks them into the crew")
	ok(d.W.Drive.pendingOffers[key(ANA)] ~= nil, "and the question is theirs to answer")
	eq(row.btn.label:GetText(), "Invited")
	eq(#w.invites, invites + 1, "and into the group, once")
	eq(a.W.Drive.lastInviteAt, riders, "a rider's invite does not wait for it")
	d.W.Drive.AnswerOffer(ANA, true)
	w:group({ ANA, BEA, DAN })
	w:advance(5)
	ok(a.W.Drive.CrewEntry(key(DAN)) ~= nil, "in the crew")
	eq(a.W.Clickers.Asking(), false, "the crew is complete: the asking ended")
	eq(d.W.Clickers.IsAvailable(), false, "and theirs too")
	done(w)
end)

test("v3 find clickers: hidden, blocked, a rider, one who said No and one who stands here are not on the page", function()
	local w, a = setup({ crew = true })
	local Net, DR = a.W.Mod("Net.Clickers"), a.W.Drive
	drive(w, a, "crew")
	pressFind(w, a)
	local names = { "Hid Den", "Blo Ked", "Ri Der", "No Way", BEA, "Ok Fine" }
	for _, n in ipairs(names) do Net.heard(n, n, key(n), { "V", "Orgrimmar", "0", "H" }, "CHANNEL") end
	w:advance(1)
	a.W.db.hidden = { [key("Hid Den")] = true }
	DR.db.blocklist[key("Blo Ked")] = { name = "Blo Ked" }
	DR.offers[key("No Way")] = { name = "No Way", at = 0, state = "no" }
	local is = DR.IsRider
	DR.IsRider = function(k) return k == key("Ri Der") and "rider" or is(k) end
	local Page = a.W.Mod("UI.Driver.FindClickers")
	local d = Page.Data({ page = Page.page })
	eq(#d.people, 1, "one is left")
	eq(d.people[1].title, "Ok Fine")
	eq((Page.Acts.invite({ key = key("Ri Der"), name = "Ri Der" })), false, "nor does an old button invite one of them")
	DR.IsRider = is
	done(w)
end)

test("v3 find clickers: with the window shut the asking goes on, at most six times in its half hour, and nothing goes out afterwards", function()
	local w, a = setup({ crew = true })
	drive(w, a, "crew")
	pressFind(w, a)
	a.W.UI.Toggle(false)
	w:advance(29 * 60)
	eq(sent(w, ANA, "A"), 6, "six asks, as in 2.9")
	w:advance(3 * 60)
	eq(a.W.Clickers.Asking(), false, "over by itself")
	eq(sent(w, ANA, "E"), 1, "one end")
	w:advance(10 * 60)
	eq(sent(w, ANA, "A") + sent(w, ANA, "E"), 7, "and no more")
	done(w)
end)
