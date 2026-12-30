-- A pop-up sheet or card over a drawn button that has an invisible one on it (attack 5 of the first list: "modal sheets"). The invisible button hangs on UIParent
-- in a higher strata than any sheet of the window, so unless it is put away it takes the click that was meant for the sheet: a summon is
-- asked for, or a message goes out, by a player who pressed "Send". Here: the cards that come up by themselves, and the sheets and pages of the Drive tab over the
-- big button. Every sheet over every invisible button: sheets_every_button_test.lua; in a fight: sheets_fight_test.lua; big button and map: big_button_sheets_test.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local O = dofile(T.dir .. "/lib/overlays.lua")
local C = assert(loadfile(T.dir .. "/lib/click_scenes.lua"))(T)
local looks = C.looks

-- (3.0.0) the guide comes when the player asks for it in Help, never by itself
local function guide(w, c)
	ok(not c.W.UI.state.coaching, "the guide does not come by itself")
	c.W.UI.ReplayCoach()
	w:advance(3)
end

test("clicks sheets: a login tip over a heard seller's Whisper button takes its own clicks", function()
	local w, c = C.heard({})
	ok(H.visible(c.env.WuberHeardButton), "the invisible button is up")
	c.W.Mod("UI.Tips").ShowNow()
	ok(H.visible(c.W.Mod("UI.Tips").Card()), "the tip is up")
	looks(w, c, "the tip up")
	T.clean(w)
end)

test("clicks sheets: the guide over a heard seller's Whisper button takes its own clicks", function()
	local w, c, s = C.heard({})
	guide(w, c)
	local row = s.heardPool[1]
	ok(c.W.UI.state.coaching and H.visible(c.W.UI.state.coach), "the guide is up")
	eq(c.W.Mod("UI.Coach").StandsOn(c.W.UI.state.coach), nil, "(3.0.0) the guide stands beside the window, over no button that asks")
	ok(not O.isUnder(c:topAt(row.button), c.W.UI.state.coach), "and not over the Whisper pill")
	looks(w, c, "the guide up")
	T.clean(w)
end)

-- (3.0.0) The cards stand beside the window. One that grows over a button while the mouse is on it stays there until the mouse is gone, raised
-- over the window (UI.Float): until then its clicks are its own.
for _, u in ipairs({
	{ "a login tip", "heard", {}, function(c) c.W.Mod("UI.Tips").ShowNow() return c.W.Mod("UI.Tips").Card() end },
	{ "the guide", "heard", {}, function(c, w) guide(w, c) return c.W.UI.state.coach end },
	-- the Mage's advert goes into a public channel: the worst of these to send by mistake
	{ "a login tip on the Mage's page", "mage", {}, function(c) c.W.Mod("UI.Tips").ShowNow() return c.W.Mod("UI.Tips").Card() end },
}) do
	local name = u[1]
	test("clicks sheets: " .. name .. " that grew over a button with the mouse on it: the button under it does nothing", function()
		local w, c, s = C[u[2]](u[3])
		local pill = u[2] == "mage" and c.W.Eats.AdvertTarget() or s.heardPool[1].button
		local card = u[4](c, w)
		ok(card and H.visible(card), "the card is up")
		card:ClearAllPoints()
		card:SetPoint("CENTER", pill, "CENTER")
		local r = H.rect(pill)
		local x, y = r.l + r.w / 2, r.b + r.h / 2
		c:moveMouse(x, y)
		card:SetTitle(nil) -- (what is in it changed: it is laid out again)
		w:advance(1)
		ok(H.visible(card), "the card stays while the mouse is on it")
		ok(O.isUnder(c:framesAt(x, y)[1], card), "and is what the player sees there: " .. O.name(c:framesAt(x, y)[1]))
		looks(w, c, name)
		local said, posted = #w.whispers, #(w.chatPosts or {})
		c:clickAt(x, y)
		w:advance(0.3)
		ok(#w.whispers == said and #(w.chatPosts or {}) == posted, "a click on the card did what the button under it does")
		T.clean(w)
	end)
end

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
