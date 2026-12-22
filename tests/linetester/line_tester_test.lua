-- "What would this line do?": the dry run in Settings, Driving. DR.WouldDo(text, source) says what Auto mode would
-- do with one chat line (invite, hold as a lead, skip, ignore) and why. It sends nothing, invites nobody and changes
-- no queue, lead, customer or saved value.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function openDriver(spot)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = spot or "Undercity" })
	T.settle(w)
	local state = { afk = false, taxi = false }
	a.env.UnitIsAFK = function() return state.afk end
	a.env.UnitOnTaxi = function() return state.taxi end
	local DR = a.W.Drive
	local o = DR.opts()
	o.autoInvite, o.watchPublic, o.autoPublic = true, true, true
	DR.char().price = 10000 -- 1g
	ok(DR.SetOpen(true), "driver open")
	w:advance(3)
	return w, a, DR, state
end

-- a stable text of a table, keys in order (the tables hold no cycles)
local function dump(v, seen)
	if type(v) ~= "table" then return type(v) == "function" and "fn" or tostring(v) end
	seen = seen or {}
	if seen[v] then return "cycle" end
	seen[v] = true
	local keys = {}
	for k in pairs(v) do keys[#keys + 1] = k end
	table.sort(keys, function(x, y) return tostring(x) < tostring(y) end)
	local out = {}
	for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "=" .. dump(v[k], seen) end
	seen[v] = nil
	return "{" .. table.concat(out, ",") .. "}"
end

local CASES = {
	{ name = "clear request", src = "public", text = "lf summon to uc", action = "invite", reason = "clear request" },
	{ name = "portal request", src = "public", text = "lf port uc", action = "invite" },
	{ name = "seller advert", src = "public", text = "WTS summon to Orgrimmar 1g pst", action = "ignore" },
	{ name = "price below mine", src = "public", text = "lf summon to uc paying 70s", action = "skip", reason = "offers 70s, below 1g" },
	{ name = "price at mine", src = "public", text = "lf summon to uc paying 1g", action = "invite", reason = "clear request" },
	{ name = "price above mine", src = "public", text = "lf summon to uc paying 2g", action = "invite", reason = "clear request" },
	{ name = "no place", src = "public", text = "anyone summon pls?", action = "ignore", reason = "no place named" }, -- (the maintainer, 1 Dec 2026: only my place is listed)
	{ name = "empty", src = "public", text = "   ", action = "ignore", reason = "nothing typed" },
	{ name = "whisper request", src = "whisper", text = "summon to uc please", action = "invite" },
	{ name = "whisper price below mine", src = "whisper", text = "summon to uc for 70s", action = "skip", reason = "offers 70s, below 1g" },
	{ name = "whisper price question", src = "whisper", text = "how much for a summon", action = "lead", reason = "asks your price; waits for your click" },
	{ name = "whisper cancel", src = "whisper", text = "have to cancel my summon", action = "ignore", reason = "a cancel; nothing is done by itself" },
}

for _, case in ipairs(CASES) do
	test("line tester: " .. case.name .. " (" .. case.src .. ")", function()
		local w, a, DR = openDriver()
		local r = DR.WouldDo(case.text, case.src)
		eq(r.action, case.action, "the verdict (said: " .. tostring(r.reason) .. ")")
		if case.reason then eq(r.reason, case.reason, "the plain reason") end
		ok(type(r.reason) == "string" and r.reason ~= "", "a reason is always given")
		ok(#r.reason <= 60, "the reason is short")
		T.clean(w)
	end)
end

test("line tester: the auto pause (instance, away, flight) is named, and a line is ignored while paused", function()
	local w, a, DR, st = openDriver()
	a.player.instance = "party"
	a:fire("PLAYER_ENTERING_WORLD", false, false)
	local r = DR.WouldDo("lf port uc", "public")
	eq(r.action, "ignore", "instance: ignored")
	eq(r.reason, "paused: you are in an instance", "instance: the reason")
	a.player.instance = nil
	a:fire("PLAYER_ENTERING_WORLD", false, false)
	st.afk = true
	eq(DR.WouldDo("lf port uc", "public").reason, "paused: you are away", "away: the reason")
	st.afk = false
	st.taxi = true
	eq(DR.WouldDo("lf port uc", "public").reason, "paused: you are on a flight", "flight: the reason")
	local rw = DR.WouldDo("summon to uc please", "whisper")
	eq(rw.action, "lead", "a whisper waits while paused")
	st.taxi = false
	local rb = DR.WouldDo("lf port uc", "public")
	eq(rb.action, "invite", "back: invite again (said: " .. tostring(rb.reason) .. ")")
	DR.SetOpt("autoPause", false)
	st.afk = true
	eq(DR.WouldDo("lf port uc", "public").action, "invite", "the pause switch off: no pause")
	T.clean(w)
end)

test("line tester: Lowest price I accept takes a lower price and says so; below it is skipped", function()
	local w, a, DR = openDriver()
	DR.SetOpt("skipLowOffers", false)
	DR.char().price = 20000
	DR.SetLowestPrice(10000)
	local r = DR.WouldDo("lf summon to uc paying 1g 70s", "public")
	eq(r.action, "invite", "1g 70s is between my lowest and my price")
	eq(r.note, "at their price, " .. a.W.Money(17000), "the note names their price")
	local r2 = DR.WouldDo("lf summon to uc paying 20s", "public")
	eq(r2.action, "skip", "20s is below my lowest price")
	T.clean(w)
end)

test("line tester: switches that are off make it wait as a lead", function()
	local w, a, DR = openDriver()
	DR.opts().autoPublic = false
	eq(DR.WouldDo("lf port uc", "public").action, "lead", "Invite public chat riders off: public line waits")
	DR.opts().autoInvite = false
	eq(DR.WouldDo("summon to uc please", "whisper").action, "lead", "auto invite off: whisper waits")
	DR.opts().watchPublic = false
	eq(DR.WouldDo("lf port uc", "public").action, "ignore", "public chat not read")
	DR.SetOpen(false)
	eq(DR.WouldDo("summon to uc please", "whisper").action, "ignore", "not online as a driver")
	T.clean(w)
end)

test("line tester: it sends nothing and changes no queue, lead, customer or saved data", function()
	local w, a, DR = openDriver()
	DR.opts().autoPublic = true
	local lines = { "lf port uc", "lf port uc paying 70s", "WTS summon uc", "anyone summon pls?", "|Hitem:1234:0|h[Sword]|h lf port uc" }
	local before = dump(a.W.db) .. dump(DR.customers) .. dump(DR.char())
	local inv, wh, ad = #w.invites, #w.whispers, #w.addonLog
	local lowSkip = DR.lastLowSkip
	for _, src in ipairs({ "public", "whisper" }) do
		for _, line in ipairs(lines) do DR.WouldDo(line, src) end
	end
	eq(dump(a.W.db) .. dump(DR.customers) .. dump(DR.char()), before, "saved data and the book are the same")
	w:advance(5)
	eq(#w.invites, inv, "no invite")
	eq(#w.whispers, wh, "no whisper")
	eq(#w.addonLog, ad, "no hidden message")
	eq(next(DR.customers), nil, "no customer or lead made")
	eq(DR.lastLowSkip, lowSkip, "no skipped-price record")
	T.clean(w)
end)

test("line tester: Settings, Driving has the box and the source choice, and a typed line shows its answer without sending", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)
	local DR = d.W.Drive
	DR.opts().autoInvite, DR.opts().watchPublic, DR.opts().autoPublic = true, true, true
	DR.char().price = 10000
	DR.SetOpen(true)
	d.W.db.coach = true
	d.W.UI.Toggle(true)
	w:advance(3)
	d.W.UI.OpenSettings("driving")
	w:advance(1)
	local st = d.W.UI.settings
	local fld, seg = st.controls["drive.lineTest"], st.controls["drive.lineTestSource"]
	ok(fld ~= nil, "the line box exists")
	ok(seg ~= nil, "the source choice exists")
	if fld then
		eq(fld:GetParent().label:GetText(), "What would this line do?", "exact row label")
		local before = #w.whispers + #w.invites + #w.addonLog
		local function typeLine(text)
			fld.edit:GetScript("OnEditFocusGained")(fld.edit)
			fld.edit:SetText(text)
			fld.edit:GetScript("OnEditFocusLost")(fld.edit)
		end
		typeLine("lf summon to uc")
		eq(st.lineTestShown, "Would invite: clear request.", "the answer for a clear request")
		typeLine("lf summon to uc paying 70s")
		eq(st.lineTestShown, "Would skip: offers 70s, below 1g.", "the answer for a low price")
		eq(#w.whispers + #w.invites + #w.addonLog, before, "typing a line sends nothing")
		eq(next(DR.customers), nil, "and makes no lead")
		eq(d.W.db.lineTest, nil, "and saves nothing of its own")
	end
	T.clean(w)
end)
