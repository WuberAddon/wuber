-- A pop-up sheet or card over a drawn button that has an invisible one on it (attack 5 of the first list: "modal sheets"). The invisible button hangs on UIParent
-- in a higher strata than any sheet of the window, so unless it is put away it takes the click that was meant for the sheet: a summon is
-- asked for, or a message goes out, by a player who pressed "Send". Here: the cards that come up by themselves, and the sheets and pages of the Drive tab over the
-- big button. Every sheet over every invisible button: sheets_every_button_test.lua; in a fight: sheets_fight_test.lua; big button and map: big_button_sheets_test.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local O = dofile(T.dir .. "/lib/overlays.lua")
local C = assert(loadfile(T.dir .. "/lib/click_scenes.lua"))(T)
local red = dofile(T.dir .. "/lib/known_red.lua")(T)
local looks = C.looks

red("clicks sheets: a login tip over a heard seller's Whisper button takes its own clicks",
	{ fails = "the tip up (at once), a click goes to the wrong thing: WuberHeardButton takes the click on", turns = "when UI/Secure.lua modalSheetUp knows the tip card" }, function()
	local w, c = C.heard({})
	ok(H.visible(c.env.WuberHeardButton), "the invisible button is up")
	c.W.Mod("UI.Tips").ShowNow()
	ok(H.visible(c.W.Mod("UI.Tips").Card()), "the tip is up")
	looks(w, c, "the tip up")
	T.clean(w)
end)

red("clicks sheets: the first-open guide over a heard seller's Whisper button takes its own clicks",
	{ fails = "the guide up (at once), a click goes to the wrong thing: WuberHeardButton takes the click on", turns = "when UI/Secure.lua modalSheetUp knows the first-open guide" }, function()
	local w, c, s = C.heard({ prep = function(c) c.W.db.coach = nil end })
	local row = s.heardPool[1]
	ok(c.W.UI.state.coaching and H.visible(c.W.UI.state.coach), "the guide is up")
	local r = H.rect(row.button)
	ok(O.isUnder(c:framesAt(r.l + r.w / 2, r.b + r.h / 2)[2] or c:topAt(row.button), c.W.UI.state.coach) or O.isUnder(c:topAt(row.button), c.W.UI.state.coach),
		"the guide lies over the Whisper pill")
	looks(w, c, "the guide up")
	T.clean(w)
end)

-- the Mage's advert goes into a public channel: the worst of these to send by mistake
red("clicks sheets: the one-time \"Have a Warlock friend?\" card over the Mage's advert button: a click on the card posts nothing",
	{ fails = "a click on the card posted an advert", turns = "when UI/Secure.lua modalSheetUp knows the front-door card" }, function()
	local w, m = C.mage({ frontDoor = true })
	w:advance(1)
	local card, pill = m.env.WuberFrontDoorCard, m.W.Eats.AdvertTarget()
	ok(card and H.visible(card), "the card came up by itself")
	ok(pill and H.visible(pill), "the advert pill is drawn under it")
	local r = H.rect(pill)
	local x, y = r.l + r.w / 2, r.b + r.h / 2
	local on = m:framesAt(x, y)
	ok(O.isUnder(on[1], card) or O.isUnder(on[2], card), "the player sees the card there (" .. O.name(on[1]) .. " / " .. O.name(on[2]) .. ")")
	m:clickAt(x, y)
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
