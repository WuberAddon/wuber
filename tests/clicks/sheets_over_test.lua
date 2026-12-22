-- A pop-up sheet or card over a drawn button that has an invisible one on it (attack 5 of the first list: "modal sheets"). The invisible button hangs on UIParent
-- in a higher strata than any sheet of the window, so unless it is put away it takes the click that was meant for the sheet: a summon is
-- asked for, or a message goes out, by a player who pressed "Send". Here: the cards that come up by themselves, and the sheets and pages of the Drive tab over the
-- big button. Every sheet over every invisible button: sheets_every_button_test.lua; in a fight: sheets_fight_test.lua; big button and map: big_button_sheets_test.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local O = dofile(T.dir .. "/lib/overlays.lua")
local C = assert(loadfile(T.dir .. "/lib/click_scenes.lua"))(T)
local looks = C.looks

test("clicks sheets: a login tip over a heard seller's Whisper button takes its own clicks", function()
	local w, c = C.heard({})
	ok(H.visible(c.env.WuberHeardButton), "the invisible button is up")
	c.W.Mod("UI.Tips").ShowNow()
	ok(H.visible(c.W.Mod("UI.Tips").Card()), "the tip is up")
	looks(w, c, "the tip up")
	T.clean(w)
end)

test("clicks sheets: the first-open guide over a heard seller's Whisper button takes its own clicks", function()
	local w, c, s = C.heard({ prep = function(c) c.W.db.coach = nil end })
	local row = s.heardPool[1]
	ok(c.W.UI.state.coaching and H.visible(c.W.UI.state.coach), "the guide is up")
	eq(c.W.Mod("UI.Coach").StandsOn(c.W.UI.state.coach), nil, "(3.0.0) the guide stands beside the window, over no button that asks")
	ok(not O.isUnder(c:topAt(row.button), c.W.UI.state.coach), "and not over the Whisper pill")
	looks(w, c, "the guide up")
	T.clean(w)
end)

-- the Mage's advert goes into a public channel: the worst of these to send by mistake
test("clicks sheets: the one-time \"Have a Warlock friend?\" card beside the Mage's advert button: a click on the card posts nothing", function()
	local w, m = C.mage({ frontDoor = true })
	w:advance(1)
	local card, pill = m.env.WuberFrontDoorCard, m.W.Eats.AdvertTarget()
	ok(card and H.visible(card), "the card came up by itself")
	ok(pill and H.visible(pill), "the advert pill is drawn under it")
	eq(m.W.Mod("UI.Coach").StandsOn(card), nil, "(3.0.0) the card stands beside the window, over no button that asks")
	ok(not O.isUnder(m:topAt(pill), card), "and not over the advert button")
	-- every part of the card, its buttons left out
	local r = H.rect(card)
	for _, at in ipairs({ { 0.5, 0.95 }, { 0.1, 0.5 }, { 0.5, 0.5 }, { 0.5, 0.02 } }) do
		local x, y = r.l + r.w * at[1], r.b + r.h * at[2]
		if O.isUnder(m:framesAt(x, y)[1], card) and not O.isUnder(m:framesAt(x, y)[1], card.go) and not O.isUnder(m:framesAt(x, y)[1], card.skip) then m:clickAt(x, y) end
	end
	w:advance(1)
	ok(#(w.chatPosts or {}) == 0, "a click on the card posted an advert: " .. tostring(w.chatPosts and w.chatPosts[1] and w.chatPosts[1].text))
	T.clean(w)
end)

test("clicks sheets: every sheet and page of the Drive tab over the big button and the advert button takes its own clicks", function()
	local w, d, v = C.drive({}, true)
	local W, advert, big = d.W, d.env.WuberAdvertButton, d.env.WuberDriveButton
	local function whole(when)
		local all, got = O.reach(d, v.advert, advert)
		ok(all > 0 and got == all, when .. ": the advert button (" .. got .. " of " .. all .. ")")
		all, got = O.reach(d, v.slot, big)
		ok(all == O.ALL and got == O.ALL, when .. ": the big button (" .. got .. " of " .. all .. ")")
	end
	whole("before")
	for _, name in ipairs({ "sheet", "gflist", "menu", "note", "shift", "demand", "reach", "raidpick", "crew", "customers", "earnings", "messages" }) do
		ok(W.Driver.ShowScreen(name), name .. " opens")
		looks(w, d, name .. " open")
		local s = W.Driver.ui.sheets[name]
		if s and s.frame.open then
			local r = H.rect(v.slot)
			-- the sheet has the screen now: the big button must be out of its way, not behind or over it
			for _, f in ipairs(d:framesAt(r.l + r.w / 2, r.b + r.h / 2)) do ok(f ~= big, name .. ": the big button is still in its slot under the sheet") end
			s.frame:Close(true)
		end
		W.Driver.ShowScreen("console")
		w:advance(1.5)
		whole("after " .. name)
	end
	for _, s in ipairs(C.anywhere(d)) do
		s[2]()
		looks(w, d, s[1] .. " open") -- (O.faults: neither invisible button, nor the big one, on top of the sheet)
		s[3]()
		w:advance(1.5)
		whole("after " .. s[1])
	end
	eq(#(w.chatPosts or {}), 0, "no advert was posted")
	T.clean(w)
end)
