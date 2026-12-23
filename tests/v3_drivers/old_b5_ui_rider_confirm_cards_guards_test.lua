-- Cases taken out of tests/mutation/b5_ui_rider_confirm_cards_guards_test.lua when version 3 was split up: they look at the screens of the part "drivers" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setupRiderAndDriver(opts)
	opts = opts or {}
	local w = T.newWorld({ clubs = true })
	local d = T.driver(w, T.ANITA, {
		spot = opts.spot or "Orgrimmar",
		price = opts.price or 50000,
		seats = opts.seats,
		busy = opts.busy,
	})
	local r = T.rider(w, T.DAN, { spot = "Durotar", money = 200000, screenW = opts.screenW, screenH = opts.screenH })
	w:advance(15)
	if not r.W.drivers[d.W.myKey] then
		r.W.drivers[d.W.myKey] = {
			name = d.W.myName,
			key = d.W.myKey,
			dest = opts.spot or "Orgrimmar",
			price = opts.price or 50000,
			state = opts.busy and "busy" or "open",
			seats = opts.seats ~= nil and opts.seats or 4,
			team = 1,
			service = opts.service or "Anita's Rides",
			creator = opts.creator,
			rank = opts.rank,
			heard = r.env.GetTime(),
		}
	end
	r.W.UI.Toggle(true)
	w:advance(2.5)
	r.W.UI.Refresh(true)
	return w, d, r
end

local function hoverBody(c, region)
	local enter = region:GetScript("OnEnter")
	ok(type(enter) == "function", "OnEnter script present")
	enter(region)
	local fs = c.env.GameTooltipTextLeft2
	local text = fs and fs:GetText() or ""
	local leave = region:GetScript("OnLeave")
	if leave then leave(region) end
	return text
end

---------------------------------------------------------------------------
-- Wuber/UI/Rider/Cards.lua guards
---------------------------------------------------------------------------

-- guards Wuber/UI/Rider/Cards.lua:75 (cmp ~=->==: HideDriver initializes W.db.hidden when missing)
test("mutation b5 ui rider cards: HideDriver initializes W.db.hidden table if missing", function()
	local w, d, r = setupRiderAndDriver()
	local origHide = r.W.HideDriver
	r.W.HideDriver = nil
	r.W.db.hidden = nil
	r.W.UI.HideDriver(d.W.myKey, d.W.myName)
	ok(type(r.W.db.hidden) == "table" and r.W.db.hidden[d.W.myKey] == true, "W.db.hidden created and key marked hidden")
	r.W.HideDriver = origHide
	T.clean(w)
end)

-- guards Wuber/UI/Rider/Cards.lua:109 (return -> nil: HeartButton tooltip returns nil when not favourited)
test("mutation b5 ui rider cards: HeartButton tooltip explains favourites when unfavourited", function()
	local w, _, r = setupRiderAndDriver()
	local hb = r.W.UI.HeartButton(r.env.UIParent, 14)
	hb:SetFav(false)
	local body = hoverBody(r, hb)
	ok(body:find("Add to your favourites:", 1, true) ~= nil, "unfavourited heart tooltip shown: " .. tostring(body))
	T.clean(w)
end)

-- guards Wuber/UI/Rider/Cards.lua:166 (drop statement: cardMenu does not match win/UIParent scale)
test("mutation b5 ui rider cards: right-click cardMenu matches window effective scale", function()
	local w, d, r = setupRiderAndDriver()
	r.W.db.adv = true
	r.W.UI.Refresh(true)
	local card = r.W.UI.state.cards and r.W.UI.state.cards[d.W.myKey]
	ok(card ~= nil, "driver card present on home")
	local win = r.W.UI.state.win
	ok(card:GetEffectiveScale() == win:GetEffectiveScale(), "a row has the window's scale")
	local origWinScale = card.GetEffectiveScale
	card.GetEffectiveScale = function() return 0.75 end
	r:clickOn(card, "RightButton")
	local menu
	for _, ch in ipairs({ r.env.UIParent:GetChildren() }) do
		if ch.fav and ch:IsShown() then
			menu = ch
			break
		end
	end
	ok(menu ~= nil, "cardMenu opened on right click")
	eq(menu:GetScale(), 0.75, "cardMenu scale matches win/UIParent effective scale ratio")
	card.GetEffectiveScale = origWinScale
	T.clean(w)
end)

-- (3.0.0) the old layout's anchors went with it; what it was for: a long name and every sign leave the fare and the heart clear
test("mutation b5 ui rider cards: a name that grows long keeps the signs, the heart and the fare apart", function()
	local w, d, r = setupRiderAndDriver({ screenW = 800, screenH = 600, price = 100000 })
	local origRankOf = r.W.RankOf
	r.W.RankOf = function() return 1, "Learner" end
	local drv = r.W.drivers[d.W.myKey]
	drv.rank = 1
	r.W.IsCreator = function() return true end
	for _, name in ipairs({ "Hi", "Anita Express Summons " .. string.rep("Word ", 20), "Hi" }) do
		drv.service = name
		r.W.UI.Refresh(true)
		w:advance(1)
		r.W.UI.Refresh(true)
		local card = r.W.UI.state.cards[d.W.myKey]
		ok(card ~= nil and card.tag:IsShown() and card.medal:IsShown(), "driver card present, with its signs")
		local last = card:GetLeft()
		for _, part in ipairs({ card.medal, card.tag, card.price }) do
			ok(part:GetLeft() >= last - 0.5, "one after the other: " .. name:sub(1, 12))
			last = part == card.tag and part:GetLeft() + part:GetStringWidth() or part:GetRight()
		end
		ok(card.heart:GetLeft() + card.heart:GetWidth() / 2 + 6 <= card.price:GetLeft() + 0.5, "the heart is before the fare")
	end
	r.W.RankOf = origRankOf
	T.clean(w)
end)

-- guards Wuber/UI/Rider/Cards.lua:455 (cmp ==->~=: DangerOf ignores string 'level:secs' danger field)
-- guards Wuber/UI/Rider/Cards.lua:457 (swap or->and: DangerOf drops parsed seconds from string danger)
-- guards Wuber/UI/Rider/Cards.lua:461 (return -> nil: DangerOf returns nil instead of level, secs)
test("mutation b5 ui rider cards: DangerOf parses string 'level:secs' and returns level and seconds", function()
	local w, _, r = setupRiderAndDriver()
	local level, secs = r.W.UI.DangerOf({ danger = "2:90" })
	eq(level, 2, "parsed danger level 2")
	eq(secs, 90, "parsed danger seconds 90")
	T.clean(w)
end)

-- guards Wuber/UI/Rider/Cards.lua:543 (drop statement: fillCard leaves c.stateText nil)
-- guards Wuber/UI/Rider/Cards.lua:545 (drop statement: fillCard leaves c.subText nil)
test("mutation b5 ui rider cards: the second line says the place and the state", function()
	local w, d, r = setupRiderAndDriver({ busy = true, seats = 0 })
	local card = r.W.UI.state.cards and r.W.UI.state.cards[d.W.myKey]
	ok(card ~= nil, "driver card present")
	ok(card.subText:find("Group full", 1, true) ~= nil and card.subText:find("Busy", 1, true) ~= nil, "the state is said: " .. tostring(card.subText))
	ok(card.subText:find(r.W.PlaceLabel(card.view.dest), 1, true) == 1, "after the place: " .. tostring(card.subText))
	T.clean(w)
end)
