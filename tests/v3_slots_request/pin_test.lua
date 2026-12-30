-- tests/v3_slots_request/pin_test.lua: the wish that is pinned by itself when nobody could take the ride (Mod.Acts.pinFor, called by the
-- page after a ride). It is a wish and never a request: at the lowest price, once in 30 minutes for a place, never over one that is
-- up, never in a fight or inside a dungeon. Run through tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local X = dofile(T.dir .. "/v3_slots_request/setup.lua")(T)
local C, P = X.C, X.P
local PLACE = "Gadgetzan"

local function scene() return X.scene({ second = { price = 10200, spot = PLACE, state = "off" } }) end
local function pin(S, place) return S.W.Mod("UI.Rider.Confirm").Acts.pinFor(place or PLACE) end
local function wishes(S) return #T.msgs(S.w, "W", S.r.player.name, "CHANNEL") end

test("slots-request pin: it pins the place once, at the lowest price, and asks no driver", function()
	local S = scene()
	C.mark(S)
	eq(pin(S), true, "pinned")
	eq(pin(S), false, "not a second time")
	S.w:advance(2)
	local mine = S.W.Bounty.Mine()
	eq(mine.place, PLACE) eq(mine.copper, S.UI.BOUNTY_PICKS[1], "the lowest price")
	eq(wishes(S), 1, "one wish went out")
	X.nobody(C.sent(S), "a wish")
	T.clean(S.w)
end)

test("slots-request pin: never over a wish that is up, in a fight, in a dungeon, for a zone, beside an open driver, or again within 30 minutes", function()
	local S = scene()
	ok(S.W.Bounty.Pin("Everlook", 20000), "control: a wish of the player's own")
	eq(pin(S), false, "over the player's own")
	eq(S.W.Bounty.Mine().place, "Everlook", "which stays") eq(S.W.Bounty.Mine().copper, 20000, "at its price")
	S.W.Bounty.Cancel()
	S.w:enterCombat(S.r)
	eq(pin(S), false, "in a fight")
	S.w:leaveCombat(S.r)
	S.w:advance(0.5)
	local inside = S.W.InInstance
	S.W.InInstance = function() return true end
	eq(pin(S), false, "in a dungeon")
	S.W.InInstance = inside
	eq(pin(S, "Winterspring"), false, "for a zone")
	eq(pin(S, C.PLACE), false, "beside an open driver")
	eq(pin(S), true, "control: now it may")
	S.W.Bounty.Cancel()
	S.w:advance(29 * 60)
	eq(pin(S), false, "29 minutes later")
	S.w:advance(2 * 60)
	eq(pin(S), true, "31 minutes later")
	T.clean(S.w)
end)

test("slots-request pin: the page after a ride nobody could take pins it, says so, and its Unpin takes it down", function()
	local S = X.scene()
	S.W.SetAdvanced(false)
	X.PAGES[2].open(S)
	X.one(S, X.click(S, X.button(S)), { to = T.ANITA, place = C.PLACE, price = C.SHOWN }, "control: the place's click")
	S.a.offer.state = "off"
	T.goOffline(S.a)
	C.declineNow(S, T.ANITA)
	S.w:advance(20)
	local mine = S.W.Bounty.Mine()
	ok(mine and mine.place == C.PLACE, "the wish is pinned: " .. P.words(S.r, P.page(S.r)))
	ok(P.sees(S.r, "Drivers see you want it"), "and the page says so")
	eq(mine.copper, S.UI.BOUNTY_PICKS[1], "at the lowest price")
	S.r:clickOn(P.button(S.r, "Remove") or error("control: no Unpin on the page: " .. P.words(S.r, P.page(S.r)), 0))
	S.w:advance(1)
	eq(S.W.Bounty.Mine(), nil, "Unpin takes it down")
	S.UI.Refresh(true)
	S.w:advance(5)
	eq(S.W.Bounty.Mine(), nil, "and it does not come back by itself")
	T.clean(S.w)
end)

test("slots-request pin: a refused pin says why", function()
	local S = scene()
	ok(S.W.Bounty.Pin("Everlook", 20000), "control: a wish of the player's own")
	local yes, why = pin(S)
	eq(yes, false, "control: refused")
	eq(type(why), "string", "the reason of the refusal")
	S.W.Bounty.Cancel()
	S.w:enterCombat(S.r)
	eq(type((select(2, pin(S)))), "string", "the reason in a fight")
	S.w:leaveCombat(S.r)
	S.w:advance(0.5)
	eq(type((select(2, pin(S, "Winterspring")))), "string", "the reason for a zone")
	T.clean(S.w)
end)
