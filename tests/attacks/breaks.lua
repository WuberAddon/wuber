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
local REQUESTS = "Net/Requests.lua"
local PAGE_DRIVER = "		if d then s.last = d end"
local PAGE_PLACE = '			local btnLabel = W.Lf("Request summon · up to %s", money(hi))'
local HOME_PRICE = '		local priceText = (lo and hi) and (lo == hi and money(hi) or W.Lf("up to %s", money(hi))) or ""'
local MACRO_START = "	local text, to = W.RequestWhisper(driverKey)"
local PLAN_START = "		local plan = W.Booking.Plan(place, maxCopper)"
local CANCEL_START = "local function doCancel(whispered)\n	local rv = rideView()"
local FOUND_CANCEL = '		UI.Slot("cancel", s.cancel, cancellable(rv) and {} or nil)'

-- the one compare (UI.StillTrue) and the ways that ask it
local PLACE_RULE = '	if o.place and d.dest ~= o.place and not samePlace(d.dest, o.place) then return false, "place" end\n	if (N(d.price)'
local PRICE_RULE = '	if (N(d.price) or 0) > o.price then return false, "price" end'
local HOUSE_RULE = '	if o.house and not (type(W.GuildRideWith) == "function" and call(W.GuildRideWith, d) == true) then return false, "price" end\n'
local COVER_RULE = '	if o.cover and liveCover(d) < o.cover then return false, "price" end\n'
local BEFORE_CLICK = "	local ok, why, d, limit = stillTrue(rec)\n	if not ok then return nil, why end\n"
local AFTER_CLICK = "			ride, why = sendRequest(armed.offer, limit)"
local QUIET_START = "local function askQuietly(rec)"
local QUIET_ASK = "	ride, why = sendRequest(rec.offer, limit)"
local DRAWN_IN_FIGHT = "	if inCombat() then return (FIGHT[rec.name] or notNow)(rec) end"
local STUCK = "	local button, rec, name, x, y = drawnUnder(b)"
local COVER_ASKED = "	local over = coverOver(button, x, y)\n"
-- what the player can't have read, or did not pick
local ANOTHER = "	if another(old, new) then return mine ~= true end\n"
local WAS_ASKED = "		ok, why, d, limit = UI.StillTrue(rec.name, rec.was, true)"
local PLACE_UNREAD = "(old.place ~= new.place and not samePlace(old.place, new.place)) or (new.price or 0) > (old.price or 0)"
local LESS_UNREAD = '\n		or (old.house and not new.house) or (mine ~= "cover" and (old.cover or 0) > (new.cover or 0))'

-- what a place's page showed is kept as it is drawn
local SHOWN = {
	after(CONFIRM, PAGE_PLACE, "			W.shownOffer = { place = place, max = hi, first = drivers[1].key }"),
	after(CONFIRM, HOME_PRICE, "		W.shownOffer = hi and { place = selected, max = hi, first = plan and plan.drivers[1] and plan.drivers[1].key } or nil"),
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
	{ name = "a driver's price is not compared (2.9.5)", proves = list(each("shown-page-price", "before after stuck drawn") .. each("unread-page", "after stuck drawn")),
		edits = { swap(SECURE, PRICE_RULE, "") } },
	{ name = "a driver's place is not compared (2.9.5)", proves = list(each("shown-page-place", "before after stuck drawn")),
		edits = { swap(SECURE, PLACE_RULE, "	if (N(d.price)") } },
	{ name = "on the house: nobody asks whether it still is", proves = list(each("shown-page-house", "before after stuck drawn")),
		edits = { swap(SECURE, HOUSE_RULE, "") } },
	{ name = "a raincheck: nobody asks whether it is still good", proves = list(each("shown-page-cover", "before after stuck drawn")),
		edits = { swap(SECURE, COVER_RULE, "") } },
	{ name = "half of that: the request is refused, the whisper of the live offer still goes", proves = list("shown-page-price-before shown-page-place-before "
			.. "shown-page-house-before shown-page-cover-before"),
		edits = { swap(SECURE, BEFORE_CLICK, (BEFORE_CLICK:gsub("return nil, why end", "\n		if not rec.offer.key then return nil, why end\n		d = UI.Driver(rec.offer.key)\n	end"))) } },
	{ name = "nobody waits until the new price can have been read", proves = list(each("unread-page unread-place unread-home", "after stuck drawn")),
		edits = { swap(SECURE, "local UNREAD = 0.5", "local UNREAD = 0") } },
	{ name = "a place's booking goes up to the limit in Settings (2.9.5)", proves = list(each("shown-place-price shown-place-driver shown-home-price "
			.. "shown-home-driver", "before after stuck drawn") .. each("favourite-place favourite-home", "after stuck drawn") .. "later-place later-home"),
		edits = { swap(SECURE, "	if why or not max or max >= limit then return why, plan, limit end", "	do return why, plan, limit end") } },
	{ name = "the button names the lowest price, the booking goes up to the highest", proves = list("limit-place limit-home"),
		edits = { swap(CONFIRM, PAGE_PLACE, '			local btnLabel = W.Lf("Request summon · up to %s", money(lo))'),
			swap(CONFIRM, HOME_PRICE, '		local priceText = lo and W.Lf("up to %s", money(lo)) or ""') } },
	{ name = "a click on a driver's page books whoever goes there", proves = list("better-page-after halves-page reach-page fresh-page"),
		edits = { swap(SECURE, AFTER_CLICK, "			ride, why = call(W.Booking.Start, armed.offer.place, placeMaxCopper())") } },
	{ name = "in a fight a driver's page asks another open driver", proves = list("better-page-stuck better-page-drawn fresh-page"),
		edits = { swap(SECURE, QUIET_ASK, "	local key = rec.offer.key\n	for k, d in pairs(W.drivers) do if key and k ~= key and d.state == \"open\" then key = k break end end\n"
			.. "	if ok then ride, why = sendRequest(key and { key = key } or rec.offer, limit) end") } },
	{ name = "the whisper goes to another open driver than the request", proves = list("better-page-after better-place-after better-home-after "
			.. "halves-page halves-place halves-home fresh-page fresh-place fresh-home reach-page reach-place reach-home row-opens"),
		edits = { before(RIDES, MACRO_START, "	for k, d in pairs(W.drivers) do if k ~= driverKey and d.state == \"open\" then driverKey = k break end end") } },
	{ name = "a yes sets the price", proves = list("yes-dearer-page yes-dearer-page-fight yes-dearer-place yes-dearer-next"),
		edits = {
			swap(RIDES, "	elseif price then r.price = clamp(price, W.MIN_PRICE_HEARD, math.max(W.MIN_PRICE_HEARD, localInt(r.price) or W.MIN_PRICE_HEARD)) end",
				"	elseif price then r.price = price end"),
			swap(RIDES, "price and booking.maxCopper and price > booking.maxCopper then", "price and booking.maxCopper and price > 200000 then"),
		} },

	-- a click for what nobody can have read, or picked
	{ name = "another town or driver on the button is the player's own pick, whoever changed it", proves = list(each("moved-double moved-held", "after stuck drawn")),
		edits = { swap(SECURE, ANOTHER, "	if another(old, new) then return old == BLANK end\n") } },
	{ name = "a button that asked nobody and asks now counts at once", proves = list(each("came-page came-place came-home", "after stuck drawn")
			.. each("first-page first-place first-home", "after drawn")),
		edits = { swap(SECURE, ANOTHER, "	if old == BLANK then return false end\n" .. ANOTHER) } },
	{ name = "nobody says that Summon me is off while its words are others", proves = list(each("first-home", "after drawn")),
		edits = { swap(CONFIRM, '		UI.Slot("request", go, nil)', "") } },
	{ name = "on the house or a raincheck may go without being read", proves = list(each("unread-page-house unread-page-cover", "after stuck drawn")),
		edits = { swap(SECURE, LESS_UNREAD, "") } },
	{ name = "the same driver may be elsewhere without being read", proves = list(each("unread-page-place", "after stuck drawn")),
		edits = { swap(SECURE, PLACE_UNREAD, "(new.price or 0) > (old.price or 0)") } },
	{ name = "in the unread half second the new offer's drivers are asked", proves = list(each("dearer-place dearer-home", "after stuck drawn")),
		edits = { swap(SECURE, WAS_ASKED, "		ok, why = UI.StillTrue(rec.name, rec.was, true)") } },
	{ name = "between the whisper and the request the button forgets what it showed before", proves = list(each("dearer-place dearer-home", "after")),
		edits = { swap(SECURE, ', offer = o, was = rec.was, wasUntil = rec.wasUntil, limit = limit }', ", offer = o, limit = limit }") } },
	{ name = "the page says a raincheck that is switched off", proves = list(each("raincheck-off", "after stuck drawn")),
		edits = { swap(CONFIRM, "cover = useRc and cover or nil }", "cover = cover }") } },
	{ name = "a raincheck that the player switched off has to be read", proves = list(each("raincheck-switch", "after stuck drawn")),
		edits = { swap(CONFIRM, '		UI.Picked("request", "cover")', "") } },
	{ name = "a driver the player picked has to be read", proves = list(each("pick-page", "after stuck drawn")),
		edits = { swap(CONFIRM, '		UI.Picked("request") --', "		--") } },
	{ name = "a town the player tapped has to be read", proves = list(each("pick-home", "after stuck drawn")),
		edits = { swap(CONFIRM, ' UI.Picked("request"); UI.Refresh(true) end', " UI.Refresh(true) end") } },
	{ name = "the town tapped loses its tile with its driver (2.9.5)", proves = { "moved-tapped-home" },
		edits = { swap(CONFIRM, "	if not kept then picks[3] = nil addPlace(tapped) end", "") } },
	{ name = "the second half of a double-click is a click like any other (2.9.5)", proves = list(each("double-page double-place", "after stuck drawn")),
		edits = { swap(SECURE, "local TWICE, NEAR = 0.6, 12", "local TWICE, NEAR = 0, 12") } },
	{ name = "a stuck Request says that nothing can be asked in combat, though it has just asked", proves = { "double-home-stuck" },
		edits = { swap(SECURE, "rideActive() and BLOCK_TEXT.active or W.L[\"Can't request in combat\"]", "W.L[\"Can't request in combat\"]") } },
	{ name = "a stuck Request waits for a drag that never ended (2.9.5)", proves = list("drag-page drag-place drag-home"),
		edits = { swap(SECURE, '(ui.settingsOpen or name == "request" and ui.closing)', '(ui.settingsOpen or name == "request" and (ui.closing or ui.moving))') } },

	-- the player picks another offer
	{ name = "the invisible Request stays with the first offer it was used for", proves = list(each("switch-page switch-place switch-home", "after")),
		edits = { swap(SECURE, "		local o = rec.offer\n		local macro\n", "		self.bound = self.bound or rec.offer\n		local o = self.bound\n		local macro\n") } },
	{ name = "in a fight Request stays with the driver or place it was laid for", proves = list(each("switch-page switch-place switch-home", "stuck drawn")),
		edits = {
			swap(SECURE, "	local sheetUp = modalSheetUp()", "	for _, x in pairs(Slots.recs) do x.laid = x.offer end\n	local sheetUp = modalSheetUp()"),
			after(SECURE, QUIET_START, "	if rec.laid then rec = { name = rec.name, offer = rec.laid, button = rec.button } end"),
		} },
	{ name = "a page that refuses every change of the price, better ones too", proves = list(each("better-page", "after stuck drawn")),
		edits = { swap(SECURE, PRICE_RULE, (PRICE_RULE:gsub(">", "~="))) } },
	{ name = "a place's page that refuses when another driver is first in line", proves = list(each("better-place better-home", "after stuck drawn")),
		edits = shown(after(RIDES, PLAN_START,
			"		if W.shownOffer and W.shownOffer.first and plan.drivers[1] and plan.drivers[1].key ~= W.shownOffer.first then return nil, \"changed\" end")) },

	---------------------------------------------------------------------------
	-- Cancel
	---------------------------------------------------------------------------
	{ name = "Cancel compares the driver with the one shown", proves = list(each("cancel-hop", "after stuck drawn")),
		edits = {
			after(RIDE, '		local who = rv and rv.short or W.L["the driver"]', "		W.shownWith = rv and rv.driverKey"),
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
			.. "words-finding-de-stuck words-finding-ru-stuck status-tried cancel-later-stuck edge-cancel-stuck"),
		edits = { after(SECURE, STUCK, "	if b.slot == \"cancel\" then return end") } },
	{ name = "the drawn Cancel does nothing in a fight", proves = list(each("cancel-hop cancel-ask cancel-yes", "drawn")
			.. "words-finding-de-drawn words-finding-ru-drawn fresh-page fresh-place fresh-home cancel-next-home edge-cancel-drawn"),
		edits = { swap(SECURE, DRAWN_IN_FIGHT, "	if inCombat() and rec.name == \"cancel\" then return end\n" .. DRAWN_IN_FIGHT) } },
	{ name = "the cancel whisper goes to the driver asked first", proves = { "cancel-hop-after" },
		edits = {
			after(RIDES, "		booking.token = booking.token + 1\n		local r = askNext(booking.token)", "		W.firstAsked = r and r.driver"),
			swap(RIDES, 'return "Sorry, I have to cancel - thanks anyway", W.MacroName(r.driver)',
				'return "Sorry, I have to cancel - thanks anyway", W.MacroName(W.firstAsked or r.driver)'),
		} },
	{ name = "Cancel works only until the driver has invited", proves = list(each("cancel-invited cancel-ingroup cancel-summoning", "after stuck drawn")
			.. each("words-joined-de words-joined-ru", "stuck drawn")),
		edits = { after(SECURE, CANCEL_START, '	if rv and rv.state ~= "requesting" and rv.state ~= "accepted" then UI.Toast(W.L["Too late to cancel now"], "warn") return end') } },
	{ name = "Cancel gives up when the booking has moved on without a no", proves = list(each("cancel-silent", "after stuck drawn")),
		edits = { after(SECURE, CANCEL_START, "	local b = bookingState()\n	if b and b.active and b.asking ~= b.list[1] and #b.declined == 0 then return end") } },
	{ name = "a silent driver is not told that the booking moves on", proves = list(each("cancel-silent", "after stuck drawn")),
		edits = { swap(RIDES, '		W.SendTo(r.addr, "C", r.id)\n		bookingAdvanceOrEnd(r, "timeout", nil)', '		bookingAdvanceOrEnd(r, "timeout", nil)') } },
	{ name = "the ride's page made in a fight has a dead Cancel", proves = { "cancel-later-drawn", "cancel-later-stuck" },
		edits = { swap(RIDE, FOUND_CANCEL, '		if not (InCombatLockdown and InCombatLockdown()) then UI.Slot("cancel", s.cancel, cancellable(rv) and {} or nil) end') } },
	{ name = "the cancel whisper is never sent", proves = list("cancel-ask-after cancel-hop-after cancel-yes-after cancel-ride-after cancel-silent-after "
			.. "cancel-invited-after reach-cancel-finding reach-cancel-found reload-ride driver-fights-cancelled"),
		edits = { swap(SECURE, "		local macro = rv and cancelMacro(rv)", "		local macro = nil") } },
	{ name = "a driver in a fight does not hear a Cancel", proves = { "driver-fights-cancelled" },
		edits = { after(REQUESTS, "local function heardCancel(key, f)", "	if W.InCombat() then return end") } },
	{ name = "a driver in a fight does not hear a request", proves = { "driver-fights-asked" },
		edits = { after(REQUESTS, "local function heardRequest(addr, name, key, f, byChat)", "	if W.InCombat() then return end") } },
	{ name = "a driver does nothing with a Cancel", proves = list(each("cancel-ask cancel-hop cancel-yes cancel-ride cancel-silent", "after stuck drawn")
			.. "cancel-moved cancel-sliding cancel-next-home"),
		edits = { after(REQUESTS, "local function heardCancel(key, f)", "	if true then return end") } },
	{ name = "a stuck button acts only for the slot it was laid for (2.9.5)", proves = list("cancel-next-page cancel-next-place request-next-page request-next-place"),
		edits = { after(SECURE, STUCK, "	if rec and rec.name ~= b.slot then return end") } },
	{ name = "a stuck button acts only on the drawn button it was laid on (2.9.5)", proves = list("cancel-later-stuck cancel-next-page request-next-page"),
		edits = { after(SECURE, STUCK, "	if button ~= b.pill then return end") } },
	{ name = "the invisible Cancel stays where a card lies over its button", proves = { "edge-cancel-quiet" },
		edits = { swap(SECURE, "	if target and coverOver(target, nil, nil, said) then return nil end\n", "") } },
	{ name = "Cancel waits for a drag that never ended", proves = { "cancel-moved" }, edits = { after(SECURE, CANCEL_START, "	if ui.moving then return end") } },
	{ name = "Cancel waits for the page to stop sliding", proves = { "cancel-sliding" },
		edits = { after(SECURE, CANCEL_START, "	if now() < (N(ui.animUntil) or 0) then return end") } },

	---------------------------------------------------------------------------
	-- Words that grow in a fight
	---------------------------------------------------------------------------
	{ name = "the warning pushes Request", proves = list(each("words-request-de words-request-ru", "stuck drawn")),
		edits = { after(CONFIRM, "			s.pvp:SetAlert(head, body)", "			s.request:SetHeight(s.request:GetHeight() + (N(s.pvp.body:GetStringHeight()) or 0))") } },
	{ name = "the list of drivers asked pushes Cancel", proves = list(each("words-finding-de words-finding-ru", "stuck drawn")),
		edits = { after(RIDE, '			s.sub:SetText(lines ~= "" and lines or W.Lf("Waiting for %s to accept...", who))',
			"			s.cancel:SetHeight(T.MAIN.h + (N(s.sub:GetStringHeight()) or 0) - T.DrawnSize(\"body\"))") } },
	{ name = "the danger at the landing spot pushes Cancel", proves = list(each("words-ride-de words-ride-ru", "stuck drawn")),
		edits = { after(RIDE, "		setShown(s.cancel, cancellable(rv))",
			"		do local d = W.drivers[rv.driverKey] s.cancel:SetHeight(40 + 14 * (d and N(d.danger) or 0)) end") } },
	{ name = "a place's page makes Request higher for every open driver", proves = list(each("words-place-de words-place-ru", "stuck drawn")),
		edits = { after(CONFIRM, PAGE_PLACE, "			s.request:SetHeight(T.MAIN.h + 14 * (count - 1))") } },
	{ name = "a long place makes Request higher", proves = list(each("words-moved-de words-moved-ru", "stuck drawn")),
		edits = { after(CONFIRM, PAGE_DRIVER, "		s.request:SetHeight(T.MAIN.h + ((d and #W.PlaceLabel(d.dest) > 12) and 14 or 0))") } },
	{ name = "in another language a place's Request is dead in a fight", proves = list("words-place-de-drawn words-place-ru-drawn"),
		edits = { after(SECURE, "function slotClick(rec)", "	if inCombat() and W.Locale.Active() and rec.offer and rec.offer.place and not rec.offer.key then return end") } },
	{ name = "Cancel goes up as the ride goes on", proves = list(each("words-joined-de words-joined-ru", "stuck drawn")),
		edits = { after(RIDE, "		setShown(s.cancel, cancellable(rv))",
			"		s.cancel:ClearAllPoints() s.cancel:SetPoint(\"BOTTOMLEFT\", s.cancel:GetParent(), \"BOTTOMLEFT\", PAD, T.MAIN.foot + T.MAIN.h + (rv.rank > 2 and 24 or 8))") } },
	{ name = "the count over the places takes a second line", proves = list(each("words-tiles-de words-tiles-ru", "stuck drawn")),
		edits = { after(CONFIRM, "	local selected, found = ui.wherePlace, false", "	if openTotal > 1 then w.count:SetText(w.count:GetText() .. \"\\n\" .. w.count:GetText()) end") } },
	{ name = "Summon me stands at the page's foot", fix = true, proves = list(each("words-home-de words-home-ru", "stuck drawn")),
		edits = { swap(CONFIRM, 'go:SetPoint("TOPLEFT", grid, "BOTTOMLEFT", 0, -6); go.label:Hide()', 'go:SetPoint("BOTTOM", w, "BOTTOM", 0, 90); go.label:Hide()') } },
	{ name = "the signal bars push Cancel", proves = { "status-tried" },
		edits = { after("UI/Phone.lua", "	if ph.signal.bars ~= bars or ph.signal.helperStatus ~= hs then",
			"		if rawget(ui.screens, \"found\") then ui.screens.found.cancel:SetHeight(40 + 34 - 8 * bars) end") } },

	---------------------------------------------------------------------------
	-- A page first opened in a fight; both halves of a request
	---------------------------------------------------------------------------
	{ name = "the drawn Request does nothing in a fight", proves = list("fresh-page fresh-place fresh-home request-next-home " .. each("better-page better-place better-home", "drawn")
			.. each("words-request-de words-request-ru words-tiles-de words-tiles-ru", "drawn")),
		edits = { swap(SECURE, DRAWN_IN_FIGHT, "	if inCombat() and rec.name == \"request\" then return end\n" .. DRAWN_IN_FIGHT) } },
	{ name = "the invisible Request does nothing in a fight", proves = list("better-page-stuck better-place-stuck better-home-stuck "
			.. "words-request-de-stuck words-request-ru-stuck words-tiles-de-stuck words-tiles-ru-stuck"),
		edits = { after(SECURE, STUCK, "	if b.slot == \"request\" then return end") } },
	{ name = "the drawn Request asks without a whisper out of a fight too", proves = list("halves-page halves-place halves-home"),
		edits = { swap(SECURE, "		if coverOver(rec.button) or modalSheetUp() then return askQuietly(rec) end", "		if rec then return askQuietly(rec) end") } },
	{ name = "Request whispers and sends no message", proves = list("fresh-page halves-page better-page-after reach-page row-opens ask-hands-over-tried"),
		edits = { swap(SECURE, AFTER_CLICK, "			if armed.offer.key then ride = true else ride, why = sendRequest(armed.offer, limit) end") } },
	{ name = "a place's Request whispers and sends no message", proves = list("fresh-place fresh-home halves-place halves-home better-place-after "
			.. "better-home-after reach-place reach-home"),
		edits = { swap(SECURE, AFTER_CLICK, "			if not armed.offer.key then ride = true else ride, why = sendRequest(armed.offer, limit) end") } },
	{ name = "Open says nothing in a fight", proves = { "fresh-go" },
		edits = { after("UI/Driver/Console.lua", "	safeScript(v.open, \"OnClick\", function()", "		if inCombat() then return end") } },
	{ name = "Whisper says nothing in a fight", proves = { "fresh-heard" },
		edits = { swap("UI/Rider/HeardRows.lua", 'if inCombat() then UI.Toast(WORDS.combat, "warn") end', "return r") } },
	{ name = "Share says nothing in a fight", proves = { "fresh-share" },
		edits = { swap("UI/Share.lua", 'st == "combat" and W.L["Share after combat"] or e.label', "e.label"),
			swap("UI/Share.lua", 'if inCombat() then return UI.Toast(W.L["Share after combat"], "warn") end', "if inCombat() then return end") } },
	{ name = "a stuck button doesn't ask what lies over the page (2.9.5)", proves = list("sheet-page sheet-place sheet-cancel edge-cancel-stuck"),
		edits = { swap(SECURE, COVER_ASKED, "	local over = nil\n") } },
	{ name = "the invisible Share goes for the first pill, also under a sheet", proves = { "sheet-share" },
		edits = { swap("UI/Share.lua", "if p:IsVisible() and fits(e) and not UI.Covered(p) then", "if p:IsVisible() and fits(e) then"),
			swap("UI/Share.lua", "return under or wanted or first", "return first") } },
	{ name = "the big button keeps its place under a sheet or a card", proves = list(each("big-sheet big-card", "calm fight")),
		edits = { swap("UI/Driver/Console.lua", 'if type(U.Covered) == "function" and U.Covered(ui.console.slot) then return nil end', "") } },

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
	{ name = "the pledge is doubled on its way", proves = list("ask-price-10000 ask-price-15000 ask-price-20000"),
		edits = { swap("Net/Bounty.lua", "sendNow(b.place, b.copper, minutesLeft(b))", "sendNow(b.place, b.copper * 2, minutesLeft(b))", 2) } },
	{ name = "a pledge more than the usual one is left out", proves = list("ask-price-15000 ask-price-20000"),
		edits = { swap("Net/Bounty.lua", "	OUTLIER = 3,", "	OUTLIER = 1,") } },
	{ name = "the ask shows beside an open driver", proves = { "ask-served" },
		edits = { swap(CONFIRM, "if same == true or d.dest:lower() == p.name:lower() then return nil end", "if same == 1 then return nil end"),
			swap(HOME, "		local empty = #list == 0 and not raid and hiddenN == 0", "		local empty = true") } },
	{ name = "the engine takes an ask for a served place", proves = { "ask-served" },
		edits = { swap("Net/Bounty.lua", '	if served(place) then return false, "served" end\n', "") } },
	{ name = "a driver who opens is asked without a click", proves = { "ask-books-nothing" },
		edits = { before("UI/Moments.lua", "	local text = Mod.OnlineNote(kind, d, count", "	W.RequestRide(d.key)") } },
	{ name = "a zone means its town", fix = true, proves = { "ask-zone" },
		edits = { swap("Net/Bounty.lua", '	local d = W.CleanDest(text)\n	if d == "" then return nil end', '	local d = W.CleanDest(text)\n	if d == "Winterspring" then d = "Everlook" end\n	if d == "" then return nil end') } },
	{ name = "a click on a row asks at once", proves = { "row-opens", "row-ride" },
		edits = { after("UI/Rider/Cards.lua", '		UI.Show("confirm", key)', "		W.RequestRide(key)") } },
	{ name = "ring discovery never asks which places are up", proves = { "rings-ask" },
		edits = { swap("Net/RingRider.lua", '	if not places.tiles then return end -- ("Where to?" is not up)', "	if places then return end") } },
	{ name = "ring discovery asks only while no driver at all is open", proves = { "rings-tile" },
		edits = { swap("Net/RingRider.lua", "not tile.served then", "tile.served == nil then") } },
	{ name = "a page that moved is not reported", proves = { "rings-moved" },
		edits = { swap("UI/Kit.lua", "if drawn then W.Error(", "if false then W.Error(") } },
	{ name = "an old file leans on a new one", proves = { "reload-ride" },
		edits = { swap(SECURE, 'W.Module("UI.Secure", { "UI.Kit" })', 'W.Module("UI.Secure", { "UI.Kit", "Features.BagMarks.Marks" })') } },
}
