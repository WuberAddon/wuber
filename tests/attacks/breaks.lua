-- tests/attacks/breaks.lua: the proof that the tests of this folder can go red. Each entry changes a copy of the addon's source in
-- memory (tests/lib/attacks.lua) and names the attacks that must notice it: { name, proves = { ids }, edits = { { file, find, put } } }.
-- `fix = true`: the change mends a known red, and the test must then pass. `find` must occur exactly `times` times (default 1).
-- The changes are old bugs put back, or the shortest way to break (or keep) one promise; they are never shipped.
local function list(words)
	local out = {}
	for id in words:gmatch("%S+") do out[#out + 1] = id end
	return out
end
-- "a b" with the ways "x y" -> "a-x a-y b-x b-y"
local function each(ids, ways)
	local out = {}
	for id in ids:gmatch("%S+") do
		for way in ways:gmatch("%S+") do out[#out + 1] = id .. "-" .. way end
	end
	return table.concat(out, " ") .. " "
end
-- the line found stays, the new one comes after it (or before it)
local function after(file, find, line) return { file = file, find = find, put = find .. "\n" .. line } end
local function before(file, find, line) return { file = file, find = find, put = line .. "\n" .. find } end
local function swap(file, find, put, times) return { file = file, find = find, put = put, times = times } end

local SECURE, CONFIRM, HOME, RIDE, RIDES = "UI/Secure.lua", "UI/Rider/Confirm.lua", "UI/Rider/Home.lua", "UI/Rider/Ride.lua", "Net/Rides.lua"
local PAGE_DRIVER = "		if d then s.last = d end"
local PAGE_PLACE = '			local btnLabel = W.Lf("Request summon · up to %s", money(hi))'
local HOME_PRICE = '		local priceText = (lo and hi) and (lo == hi and money(hi) or W.Lf("up to %s", money(hi))) or ""'
local RIDE_START = '	if d.key == myKey() then return nil, "self" end\n	if W.RideActive() then'
local MACRO_START = "	local text, to = W.RequestWhisper(driverKey)"
local PLAN_START = "		local plan = W.Booking.Plan(place, maxCopper)"
local FINDING_CANCEL = '	safeScript(s.cancel, "OnClick", function() doCancel(false) end)\n	T.Tip(s.cancel, W.L["Cancel request"]'
local FOUND_CANCEL = '	safeScript(s.cancel, "OnClick", function() doCancel(false) end)'
local CANCEL_START = "local function doCancel(whispered)\n	local rv = rideView()"
local CANCEL_CLICK = "		if armed == nil and inCombat() and not overPill(self) then return end\n		doCancel(armed == \"whisper\")"
local DRAWN_IN_FIGHT = "inCombat() and not why then"
local HOME_IN_FIGHT = "			if inCombat() then\n				local why, plan = placeBlock(ap.place)"
local IN_FIGHT_ASK = "	local why = requestBlock(key)\n	if not why then ride, why = call(W.RequestRide, key) end"
local PLACE_IN_FIGHT_ASK = "	local why, plan = placeBlock(place)\n	local ride"

-- what the page showed is kept as it is drawn, and every way in compares with it
local SHOWN = {
	after(CONFIRM, PAGE_DRIVER, "		W.shownOffer = d and { key = d.key, price = d.price, dest = d.dest } or nil"),
	after(CONFIRM, PAGE_PLACE, "			W.shownOffer = { place = place, max = hi, first = drivers[1].key }"),
	after(HOME, HOME_PRICE, "		W.shownOffer = hi and { place = selected, max = hi, first = plan and plan.drivers[1] and plan.drivers[1].key } or nil"),
}
local function shown(...)
	local out = {}
	for _, e in ipairs(SHOWN) do out[#out + 1] = e end
	for _, e in ipairs({ ... }) do out[#out + 1] = e end
	return out
end

return {
	---------------------------------------------------------------------------
	-- What is shown is what is asked for
	---------------------------------------------------------------------------
	{ name = "every way in compares with what was shown", fix = true,
		proves = list(each("shown-page-price shown-page-place shown-place-price shown-place-driver shown-home-price shown-home-driver",
			"before after stuck drawn") .. "later-place later-home"),
		edits = shown(
			swap(RIDES, RIDE_START, [[
	if d.key == myKey() then return nil, "self" end
	local o = W.shownOffer
	if o and o.key == d.key and (d.price > o.price or d.dest ~= o.dest) then return nil, "changed" end
	if W.RideActive() then]]),
			before(RIDES, MACRO_START, [[
	local o, live = W.shownOffer, W.drivers[driverKey]
	if o and live and (live.price > (o.max or o.price) or (o.key and live.dest ~= o.dest)) then return nil end]]),
			before(RIDES, PLAN_START, [[
		local o = W.shownOffer
		if o and o.place == place then
			maxCopper = math.min(maxCopper or o.max, o.max)
			if #W.Booking.Plan(place, maxCopper).drivers == 0 then return nil, "changed" end
		end]]),
			swap(SECURE, "\"warn\") end\n			ui.manual = \"home\"\n", "\"warn\") end\n			if ride then ui.manual = \"home\" end\n", 2)) },
	{ name = "a page that refuses every change of the price, better ones too", proves = list(each("better-page", "after stuck drawn")),
		edits = shown(swap(RIDES, RIDE_START, [[
	if d.key == myKey() then return nil, "self" end
	if W.shownOffer and W.shownOffer.key == d.key and d.price ~= W.shownOffer.price then return nil, "changed" end
	if W.RideActive() then]])) },
	{ name = "a place's page that refuses when another driver is first in line", proves = list(each("better-place better-home", "after stuck drawn")),
		edits = shown(after(RIDES, PLAN_START,
			"		if W.shownOffer and W.shownOffer.first and plan.drivers[1] and plan.drivers[1].key ~= W.shownOffer.first then return nil, \"changed\" end")) },

	---------------------------------------------------------------------------
	-- Cancel
	---------------------------------------------------------------------------
	{ name = "Cancel compares the driver with the one shown", proves = list(each("cancel-hop", "after stuck drawn")),
		edits = {
			after(CONFIRM, '		local who = rv and rv.short or W.L["the driver"]', "		W.shownWith = rv and rv.driverKey"),
			after(SECURE, CANCEL_START, "	if rv and W.shownWith and rv.driverKey ~= W.shownWith then return end"),
		} },
	{ name = "Cancel takes back a request only, not a ride", proves = list(each("cancel-yes cancel-ride", "after stuck drawn") .. "reach-cancel-found "
			.. each("words-ride-de words-ride-ru", "stuck drawn") .. "reload-ride"),
		edits = { after(SECURE, CANCEL_START, '	if rv and rv.state ~= "requesting" then return end') } },
	{ name = "Cancel tells the driver nothing", proves = list(each("cancel-ask cancel-hop cancel-yes cancel-ride", "after stuck drawn")
			.. "cancel-moved cancel-sliding reach-cancel-finding"),
		edits = { swap(RIDES, '	W.SendTo(r.addr, "C", r.id)\n	return finish(r, "cancelled")', '	return finish(r, "cancelled")') } },
	{ name = "Cancel leaves the booking going", proves = list(each("cancel-hop", "after stuck drawn")),
		edits = {
			swap(RIDES, "		if booking.active then bookingStop(\"cancelled\") end\n		return was", "		return was"),
			swap(RIDES, "function W.CancelRide()\n	if booking.active then bookingStop(\"cancelled\") end", "function W.CancelRide()"),
			swap(RIDES, "	elseif booking.active then bookingStop(\"cancelled\") end", "	end"),
		} },
	{ name = "the invisible Cancel does nothing in a fight", proves = list(each("cancel-hop cancel-ask cancel-yes cancel-ride", "stuck")
			.. "words-finding-de-stuck words-finding-ru-stuck status-tried"),
		edits = { swap(SECURE, CANCEL_CLICK, "		if armed == nil and inCombat() then return end\n		doCancel(armed == \"whisper\")") } },
	{ name = "the drawn Cancel does nothing in a fight", proves = list(each("cancel-hop cancel-ask cancel-yes", "drawn")
			.. "words-finding-de-drawn words-finding-ru-drawn fresh-page fresh-place fresh-home"),
		edits = { swap(CONFIRM, FINDING_CANCEL, '	safeScript(s.cancel, "OnClick", function() if not inCombat() then doCancel(false) end end)\n	T.Tip(s.cancel, W.L["Cancel request"]') } },
	{ name = "the cancel whisper goes to the driver asked first", proves = { "cancel-hop-after" },
		edits = {
			after(RIDES, "		booking.token = booking.token + 1\n		local r = askNext(booking.token)", "		W.firstAsked = r and r.driver"),
			swap(RIDES, 'return "Sorry, I have to cancel - thanks anyway", W.MacroName(r.driver)',
				'return "Sorry, I have to cancel - thanks anyway", W.MacroName(W.firstAsked or r.driver)'),
		} },
	{ name = "Cancel waits for a drag that never ended", proves = { "cancel-moved" }, edits = { after(SECURE, CANCEL_START, "	if ui.moving then return end") } },
	{ name = "Cancel waits for the page to stop sliding", proves = { "cancel-sliding" },
		edits = { after(SECURE, CANCEL_START, "	if now() < (N(ui.animUntil) or 0) then return end") } },

	---------------------------------------------------------------------------
	-- Words that grow in a fight
	---------------------------------------------------------------------------
	{ name = "the warning pushes Request", proves = list(each("words-request-de words-request-ru", "stuck drawn")),
		edits = { after(CONFIRM, "			s.pvp:SetAlert(head, body)", "			s.request:SetHeight(s.request:GetHeight() + (N(s.pvp.body:GetStringHeight()) or 0))") } },
	{ name = "the list of drivers asked pushes Cancel", proves = list(each("words-finding-de words-finding-ru", "stuck drawn")),
		edits = { after(CONFIRM, '			s.sub:SetText(lines ~= "" and lines or W.Lf("Waiting for %s to accept...", who))',
			"			s.cancel:SetHeight(T.MAIN.h + (N(s.sub:GetStringHeight()) or 0) - T.DrawnSize(\"body\"))") } },
	{ name = "the danger at the landing spot pushes Cancel", proves = list(each("words-ride-de words-ride-ru", "stuck drawn")),
		edits = { after(RIDE, "		setShown(s.cancel, cancellable(rv))",
			"		do local d = W.drivers[rv.driverKey] s.cancel:SetHeight(40 + 14 * (d and N(d.danger) or 0)) end") } },
	{ name = "the count over the places takes a second line", proves = list(each("words-home-ru", "stuck drawn")),
		edits = { after(HOME, "	local selected, found = ui.wherePlace, false", "	if openTotal > 1 then w.count:SetText(w.count:GetText() .. \"\\n\" .. w.count:GetText()) end") } },
	{ name = "Summon me stands at the page's foot", fix = true, proves = list(each("words-home-de", "stuck drawn")),
		edits = { swap(HOME, 'go:SetPoint("TOPLEFT", grid, "BOTTOMLEFT", 0, -6); go.label:Hide()', 'go:SetPoint("BOTTOM", w, "BOTTOM", 0, 90); go.label:Hide()') } },
	{ name = "the signal bars push Cancel", proves = { "status-tried" },
		edits = { after("UI/Phone.lua", "	if ph.signal.bars ~= bars or ph.signal.helperStatus ~= hs then",
			"		if rawget(ui.screens, \"found\") then ui.screens.found.cancel:SetHeight(40 + 34 - 8 * bars) end") } },

	---------------------------------------------------------------------------
	-- A page first opened in a fight; both halves of a request
	---------------------------------------------------------------------------
	{ name = "the drawn Request does nothing in a fight", proves = list("fresh-page fresh-place " .. each("better-page better-place", "drawn")
			.. each("words-request-de words-request-ru", "drawn")),
		edits = { swap(CONFIRM, DRAWN_IN_FIGHT, "false then", 2) } },
	{ name = "the drawn Summon me does nothing in a fight", proves = list("fresh-home better-home-drawn words-home-ru-drawn"),
		edits = { swap(SECURE, HOME_IN_FIGHT, "			if inCombat() then\n				if ap then return end\n				local why, plan = placeBlock(ap.place)") } },
	{ name = "the invisible Request does nothing in a fight", proves = list("better-page-stuck better-place-stuck better-home-stuck "
			.. "words-request-de-stuck words-request-ru-stuck words-home-ru-stuck"),
		edits = {
			swap(SECURE, IN_FIGHT_ASK, "	local why = \"offline\""),
			swap(SECURE, PLACE_IN_FIGHT_ASK, "	local why, plan = \"offline\"\n	local ride"),
		} },
	{ name = "the drawn Request asks without a whisper out of a fight too", proves = list("halves-page halves-place"),
		edits = { swap(CONFIRM, DRAWN_IN_FIGHT, "not why then", 2) } },
	{ name = "the drawn Summon me asks without a whisper out of a fight too", proves = { "halves-home" },
		edits = { swap(SECURE, HOME_IN_FIGHT, "			if true then\n				local why, plan = placeBlock(ap.place)") } },
	{ name = "Request whispers and sends no message", proves = list("fresh-page halves-page better-page-after reach-page row-opens ask-hands-over-tried"),
		edits = { swap(SECURE, "			local ride, why = call(W.RequestRide, armed)", "			local ride, why = true, nil") } },
	{ name = "a place's Request whispers and sends no message", proves = list("fresh-place fresh-home halves-place halves-home better-place-after "
			.. "better-home-after reach-place reach-home"),
		edits = { swap(SECURE, "			local ride, why = call(W.Booking.Start, armed.place, armed.maxCopper)", "			local ride, why = true, nil") } },
	{ name = "Open says nothing in a fight", proves = { "fresh-go" },
		edits = { after("UI/Driver/Build.lua", "	safeScript(v.open, \"OnClick\", function()", "		if inCombat() then return end") } },
	{ name = "Whisper says nothing in a fight", proves = { "fresh-heard" },
		edits = { swap("UI/Rider/HeardRows.lua", 'if inCombat() then UI.Toast(WORDS.combat, "warn") end', "return r") } },
	{ name = "Share says nothing in a fight", proves = { "fresh-share" },
		edits = { swap("UI/Share.lua", 'st == "combat" and W.L["Share after combat"] or e.label', "e.label") } },
	{ name = "a sheet blocks every invisible button, in a fight too", fix = true, proves = list("sheet-page sheet-place sheet-cancel"),
		edits = { after(SECURE, "local function securePostClick(self, _, down)\n	if down then return end", "	if inCombat() and modalSheetUp() then return end") } },

	---------------------------------------------------------------------------
	-- The first click
	---------------------------------------------------------------------------
	{ name = "the invisible button is laid from the screen's corner (2.9.1)", proves = list("reach-page reach-place reach-home reach-cancel-finding reach-cancel-found"),
		edits = { swap(SECURE, "	local ox, oy = KitMod.ScreenOrigin()\n	local sig = b.sig", "	local ox, oy = 0, 0\n	local sig = b.sig") } },
	{ name = "the invisible button stays on the window's own layer (2.9.3)", proves = list("reach-page reach-place reach-home reach-cancel-finding reach-cancel-found"),
		edits = { swap(SECURE, "	if pRank >= fdRank then", "	if false then"), swap(SECURE, "	strata, mapLevel = KitMod.OverMap(strata, level, false)", "	mapLevel = 200") } },
	{ name = "the stuck big button stays above the window", proves = list("big-gone-shut big-gone-open"),
		edits = { after("UI/Window.lua", 'W.Listen("DRIVE_BUTTON_STALE", function(on)', "	if on then return end") } },

	---------------------------------------------------------------------------
	-- The ask, the rows, ring discovery, /reload
	---------------------------------------------------------------------------
	{ name = "the pledge is doubled on its way", proves = list("ask-price-5000 ask-price-7500 ask-price-10000"),
		edits = { swap("Net/Bounty.lua", "sendNow(b.place, b.copper, minutesLeft(b))", "sendNow(b.place, b.copper * 2, minutesLeft(b))", 2) } },
	{ name = "a pledge more than the usual one is left out", proves = list("ask-price-7500 ask-price-10000"),
		edits = { swap("Net/Bounty.lua", "	OUTLIER = 3,", "	OUTLIER = 1,") } },
	{ name = "the ask shows beside an open driver", proves = { "ask-served" },
		edits = { swap(HOME, "if same == true or d.dest:lower() == p.name:lower() then return nil end", "if same == 1 then return nil end"),
			swap(HOME, "		local empty = #list == 0 and not raid and hiddenN == 0", "		local empty = true") } },
	{ name = "the engine takes an ask for a served place", proves = { "ask-served" },
		edits = { swap("Net/Bounty.lua", '	if served(place) then return false, "served" end\n', "") } },
	{ name = "a driver who opens is asked without a click", proves = { "ask-books-nothing" },
		edits = { before("UI/Moments.lua", "	count = N(count) or 1\n	local text", "	W.RequestRide(d.key)") } },
	{ name = "a zone means its town", fix = true, proves = { "ask-zone" },
		edits = { swap("Net/Bounty.lua", '	local d = W.CleanDest(text)\n	if d == "" then return nil end', '	local d = W.CleanDest(text)\n	if d == "Winterspring" then d = "Everlook" end\n	if d == "" then return nil end') } },
	{ name = "a click on a row asks at once", proves = { "row-opens" },
		edits = { after("UI/Rider/Cards.lua", '		UI.Show("confirm", self.key)', "		W.RequestRide(self.key)") } },
	{ name = "ring discovery looks for the page under another name", proves = { "rings-ask" },
		edits = { swap("Net/RingRider.lua", "home and home.where", "home and home.whereTo") } },
	{ name = "the page tells ring discovery itself that it is up", fix = true, proves = { "rings-moved" },
		edits = {
			after(HOME, "			if not s.where then s.where = buildWhere(s, s.sheet) end", "			W.WhereFrame = s.where"),
			swap("Net/RingRider.lua", "home and home.where", "home and W.WhereFrame"),
		} },
	{ name = "an old file leans on a new one", proves = { "reload-ride" },
		edits = { swap(SECURE, 'W.Module("UI.Secure", { "UI.Kit" })', 'W.Module("UI.Secure", { "UI.Kit", "UI.BagMarks" })') } },
}
