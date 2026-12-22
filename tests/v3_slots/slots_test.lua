-- tests/v3_slots/slots_test.lua: UI.Slot, UI.StillTrue, UI.SlotButtons (UI/Secure.lua): a page says which button it drew and what that
-- button shows, and every way a click arrives goes by that. Run through tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots/setup.lua")(T)
local C = X.C

local function catchErrors(S)
	S.W.Error = function(where, what) S.errors[#S.errors + 1] = tostring(where) .. ": " .. tostring(what) end
end

test("slots: a slot copies what it is told and answers whether it is on", function()
	local S = X.scene()
	local b = X.button(S)
	local shown = { key = S.akey, price = C.SHOWN, place = C.PLACE }
	eq(S.UI.Slot("request", b, shown), true, "on")
	shown.price, shown.key = 1, "somebody else"
	X.settle(S)
	local sent = X.click(S, b)
	X.asked(S, sent, 1, "the click goes by what was said, not by the caller's table later")
	eq(sent.asks[1].to, T.ANITA, "to the driver shown")
	eq(#sent.whispers, 1, "with the whisper")
	T.clean(S.w)
end)

test("slots: off with a reason; the drawn button says it in words and asks nobody", function()
	local S = X.scene()
	local b = X.button(S)
	local on, why = S.UI.Slot("request", b, nil, "gone")
	eq(on, false, "off")
	eq(why, "gone", "and why")
	X.settle(S)
	ok(not H.visible(S.env.WuberRequestButton), "no invisible button over one that is off")
	local sent, said = X.click(S, b)
	X.asked(S, sent, 0, "a click on it")
	eq(said, "That driver has gone offline", "says why")
	eq(S.UI.SlotButtons().request, nil, "an off slot has no button")
	T.clean(S.w)
end)

test("slots: refuses what can't be a slot: a driver without her price, a row of a list, a share, an unknown name", function()
	local S = X.scene()
	catchErrors(S)
	local b = X.button(S)
	eq(S.UI.Slot("request", b, { key = S.akey }), false, "no price")
	eq(S.UI.Slot("request", b, {}), false, "neither driver nor place")
	eq(S.UI.Slot("heard", b, { place = C.PLACE }), false, "a seller without a name")
	eq(S.UI.Slot("share", b, {}), false, "share goes through UI.Share.Register")
	eq(S.UI.Slot("nonsense", b, {}), false, "no such slot")
	eq(S.UI.Slot("request", nil, S.offer), false, "no button")
	local row = S.env.CreateFrame("Frame", nil, S.env.UIParent)
	row.wuberListed = true
	local listed = X.button(S, 600, 300, row)
	eq(S.UI.Slot("request", listed, S.offer), false, "never in a list")
	eq(#S.errors, 7, "each one is a mistake of a page and is written down")
	X.settle(S)
	ok(not H.visible(S.env.WuberRequestButton), "nothing is laid")
	X.asked(S, (X.click(S, listed)), 0, "a click on the row's button")
end)

test("slots: only a button on the screen has the slot; one that is hidden lets go, the next one has it at once", function()
	local S = X.scene()
	local a, b = X.button(S, 300, 300), X.button(S, 700, 500)
	local none = S.env.CreateFrame("Button", nil, S.env.UIParent) -- (no place on the screen yet)
	S.UI.Slot("request", a, S.offer)
	X.settle(S)
	local over = S.env.WuberRequestButton
	eq(over.pill, a, "laid on the first page's button")
	eq(S.UI.SlotButtons().request, a, "which has the slot")
	a:Hide()
	S.w:advance(0.05)
	ok(not H.visible(over), "gone with it, without a word from the page")
	eq(S.UI.SlotButtons().request, nil, "no button has the slot")
	S.UI.Slot("request", none, S.offer)
	S.w:advance(0.05)
	ok(not H.visible(over), "a button without a place is let be")
	none:Hide()
	S.UI.Slot("request", b, S.offer)
	X.settle(S)
	eq(over.pill, b, "laid on the next page's")
	ok(H.visible(over), "and up")
	a:Show()
	S.UI.Slot("request", b, S.offer)
	S.w:advance(0.05)
	eq(S.UI.SlotButtons().request, b, "of two on the screen the one said last")
	T.clean(S.w)
end)

test("slots: a button that turns up again on another slot belongs to that one only", function()
	local S = X.scene()
	local b = X.button(S)
	S.UI.Slot("request", b, S.offer)
	S.UI.Slot("cancel", b, {})
	X.settle(S)
	ok(not H.visible(S.env.WuberRequestButton), "Request is off it")
	local sent = X.click(S, b)
	X.asked(S, sent, 0, "a click on it")
	eq(S.UI.Slot("request", b, nil), false, "off for the slot it had")
	eq(S.UI.SlotButtons().cancel, b, "does not take it from the new one")
	T.clean(S.w)
end)

test("slots: SlotButtons names the drawn buttons in a fight too, and leaves out a greyed one", function()
	local S = X.scene()
	local a, b = X.button(S, 300, 300), X.button(S, 700, 500)
	S.UI.Slot("request", a, S.offer)
	C.fightStuck(S)
	S.UI.Slot("cancel", b, {})
	eq(S.UI.SlotButtons().request, a, "the one from before the fight")
	eq(S.UI.SlotButtons().cancel, b, "one drawn in it")
	a.inactive = true
	eq(S.UI.SlotButtons().request, nil, "greyed: off")
	T.clean(S.w)
end)

-- UI.StillTrue, slot by slot -------------------------------------------------

test("slots: StillTrue for a driver: the same one, at her place, nothing dearer", function()
	local S = X.scene({ second = { price = 5000 } })
	local U = S.UI
	local function is(want, why, change, what)
		local o = { key = S.akey, price = C.SHOWN, place = C.PLACE }
		for k, v in pairs(change or {}) do o[k] = v end
		local yes, no = U.StillTrue("request", o)
		eq(yes, want, what)
		if why then eq(no, why, what .. ": why") end
	end
	is(true, nil, nil, "as shown")
	is(true, nil, { price = C.SHOWN + 1 }, "cheaper than shown")
	is(false, "price", { price = C.SHOWN - 1 }, "a copper dearer than shown")
	is(false, "place", { place = C.ELSEWHERE }, "elsewhere")
	is(false, "gone", { key = "nobody here" }, "gone")
	is(false, "price", { house = true }, "On the house, and it is not")
	is(false, "price", { cover = 100 }, "a raincheck that is not there")
	eq((U.StillTrue("request", nil)), false, "nothing shown")
	eq((U.StillTrue("nonsense", {})), false, "no such slot")
	T.clean(S.w)
end)

test("slots: StillTrue for a place: somebody at or under the highest price shown is left", function()
	local S = X.scene({ second = { price = 9000 } })
	local U = S.UI
	eq((U.StillTrue("request", { place = C.PLACE, max = 9000 })), true, "both")
	eq((U.StillTrue("request", { place = C.PLACE, max = C.SHOWN })), true, "the cheaper one is enough")
	local yes, why = U.StillTrue("request", { place = C.PLACE, max = C.SHOWN - 1 })
	eq(yes, false, "only dearer ones")
	eq(why, "price", "why")
	yes, why = U.StillTrue("request", { place = C.ELSEWHERE, max = 90000 })
	eq(yes, false, "nobody goes there")
	eq(why, "nobody", "why")
	T.clean(S.w)
end)

test("slots: StillTrue for a seller heard in chat: the same one, the same place, not dearer", function()
	local S = X.scene()
	S.W.db.heardSellers = true
	S.w:chatFrom("Dan Seller", "WTS summons to Undercity 2g", "CHANNEL", "Trade")
	S.w:advance(1)
	local row = S.W.Heard.List()[1]
	ok(row and row.key and row.price, "control: heard, with a price")
	local U = S.UI
	local o = { key = row.key, name = row.name, place = row.place, price = row.price }
	eq((U.StillTrue("heard", o)), true, "as shown")
	o.price = row.price - 1
	local yes, why = U.StillTrue("heard", o)
	eq(yes, false, "dearer") eq(why, "price", "why")
	o.price, o.place = row.price, "Stratholme"
	yes, why = U.StillTrue("heard", o)
	eq(yes, false, "elsewhere") eq(why, "place", "why")
	yes, why = U.StillTrue("heard", { key = "somebody else", place = row.place, price = row.price })
	eq(yes, false, "somebody else") eq(why, "driver", "why")
	T.clean(S.w)
end)

test("slots: StillTrue for Remove from group and Target: the player the button names", function()
	local S = X.scene()
	local who = "Castmage"
	S.W.Driver.ScrollKickTarget = function() return nil, who end
	S.W.Eats.TargetMacro = function() return "/target " .. who end
	for _, name in ipairs({ "kick", "eatsTarget" }) do
		eq((S.UI.StillTrue(name, { key = "castmage", name = "Castmage" })), true, name .. ": the same one")
		local yes, why = S.UI.StillTrue(name, { key = "bystander", name = "Bystander" })
		eq(yes, false, name .. ": another") eq(why, "driver", name .. ": why")
	end
	who = nil
	S.W.Eats.TargetMacro = function() return "/target Two\n/say hi" end
	eq((S.UI.StillTrue("kick", { key = "castmage", name = "Castmage" })), false, "nobody to remove")
	eq((S.UI.StillTrue("eatsTarget", { key = "two", name = "Two" })), false, "never a macro of two lines")
	T.clean(S.w)
end)

-- A change nobody could read ----------------------------------------------------

test("slots: for half a second after the price went up on the button a click is refused, then it books", function()
	for _, case in ipairs({ { 0.1, 0 }, { 0.7, 1 } }) do
		local S = X.scene()
		local b = X.button(S)
		S.UI.Slot("request", b, S.offer)
		X.settle(S)
		X.priceIs(S, 6000)
		S.UI.Slot("request", b, { key = S.akey, price = 6000, place = C.PLACE })
		S.w:advance(case[1])
		local sent, said = X.click(S, b)
		X.asked(S, sent, case[2], case[1] .. " s after the redraw")
		if case[2] == 0 then
			eq(#sent.whispers, 0, "and no whisper")
			eq(said, "Their price has just changed.", "the rider is told")
			S.w:advance(0.7)
			X.asked(S, (X.click(S, b)), 1, "the next click")
		end
		T.clean(S.w)
	end
end)

test("slots: turned off and on with a worse offer between two redraws is no way round the half second", function()
	local S = X.scene()
	local b = X.button(S)
	S.UI.Slot("request", b, S.offer)
	X.settle(S)
	X.priceIs(S, 6000)
	S.UI.Slot("request", b, nil, "off")
	S.w:advance(0.1)
	S.UI.Slot("request", b, { key = S.akey, price = 6000, place = C.PLACE })
	b:Hide() b:Show() -- (a page that is put together again in one redraw)
	X.asked(S, (X.click(S, b)), 0, "at once")
	T.clean(S.w)
end)

test("slots: a cheaper offer and a page just opened count from the first moment", function()
	local S = X.scene()
	local b = X.button(S)
	S.UI.Slot("request", b, { key = S.akey, price = 6000, place = C.PLACE })
	X.settle(S)
	S.UI.Slot("request", b, S.offer)
	X.asked(S, (X.click(S, b)), 1, "cheaper")
	T.clean(S.w)

	S = X.scene()
	b = X.button(S)
	S.UI.Slot("request", b, { key = S.akey, price = 4000, place = C.PLACE })
	X.settle(S)
	b:Hide()
	S.w:advance(1)
	b:Show()
	S.UI.Slot("request", b, S.offer)
	S.w:advance(0.05)
	X.asked(S, (X.click(S, b)), 1, "a page opened anew showed nobody the old price")
	T.clean(S.w)
end)

test("slots: another driver picked on the same button is the player's own pick and books at once", function()
	local S = X.scene({ second = { price = 6000 } })
	local b = X.button(S)
	S.UI.Slot("request", b, S.offer)
	X.settle(S)
	S.UI.Slot("request", b, { key = S.bkey, price = 6000, place = C.PLACE })
	local sent = X.click(S, b)
	X.asked(S, sent, 1, "at once")
	eq(sent.asks[1].to, T.BOB, "the one picked")
	eq(#sent.whispers, 1, "and whispered")
	eq(S.W.Key(sent.whispers[1].to), S.bkey, "the same one")
	T.clean(S.w)
end)

test("slots: under Remove from group another player counts as worse: nobody is removed by a click meant for the first", function()
	local S = X.scene()
	local who = "Castmage"
	S.W.Driver.ScrollKickTarget = function() return nil, who end
	local b = X.button(S)
	S.UI.Slot("kick", b, { key = "castmage", name = "Castmage" })
	X.settle(S)
	who = "Bystander"
	S.UI.Slot("kick", b, { key = "bystander", name = "Bystander" })
	S.w:advance(0.1)
	local rec = S.UI.SlotButtons().kick
	eq(rec, b, "the slot has the button")
	local _, said = X.click(S, b)
	eq(said, "That has just changed. Look again.", "refused in words")
	S.w:advance(0.7)
	_, said = X.click(S, b)
	ok(said ~= "That has just changed. Look again.", "read by now: " .. tostring(said))
	T.clean(S.w)
end)
