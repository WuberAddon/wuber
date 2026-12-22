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
	local origWinScale = win.GetEffectiveScale
	win.GetEffectiveScale = function() return 0.75 end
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
	win.GetEffectiveScale = origWinScale
	T.clean(w)
end)

-- guards Wuber/UI/Rider/Cards.lua:377 (drop statement: heart not anchored to rightFrame when not onLine and not stacked)
-- guards Wuber/UI/Rider/Cards.lua:396 (swap and->or: rchip jumps onto line 1 when first chip wrapped below)
test("mutation b5 ui rider cards: layoutCard anchors heart to rightFrame and keeps rchip below when first chip wraps", function()
	-- 1) First render short (priceOnLine=true, heart anchored to title), then switch to long multi-word (line 377)
	local w, d, r = setupRiderAndDriver({
		screenW = 800,
		screenH = 600,
		price = 100000,
		service = "Short",
		creator = true,
		rank = 1,
	})
	local origRankOf = r.W.RankOf
	r.W.RankOf = function() return 1, "A" end
	r.W.UI.Refresh(true)
	local card = r.W.UI.state.cards and r.W.UI.state.cards[d.W.myKey]
	ok(card ~= nil, "driver card present")
	eq(card.priceOnLine, true, "initially priceOnLine is true")

	-- Switch to long multi-word title so priceOnLine=false, priceStacked=false -> heart must move to rightFrame
	local drv = r.W.drivers[d.W.myKey]
	drv.service = "Anita Express Summons " .. string.rep("Word ", 20)
	drv.price = 100001
	drv.dest = "Gadgetzan"
	w:advance(1)
	r.W.UI.Refresh(true)
	card = r.W.UI.state.cards and r.W.UI.state.cards[d.W.myKey]
	eq(card.priceOnLine, false, "priceOnLine is false (title=" .. tostring(card.titleText) .. ")")
	eq(card.priceStacked, false, "priceStacked is false")
	local p, rel = card.heart:GetPoint(1)
	ok(p ~= nil and rel == card.rightFrame, "card.heart is re-anchored to card.rightFrame")

	-- 2) Adjust service length + chip widths so chip wraps below while rchip would fit on line 1
	ok(card.royal and card.royal.chip and card.rankChip and card.rankChip:IsShown(), "creator chip and rankChip shown")
	card.royal.chip:SetWidth(500)
	card.rankChip:SetWidth(10)
	drv.service = "Hi"
	drv.price = 100002
	w:advance(1)
	r.W.UI.Refresh(true)
	card = r.W.UI.state.cards and r.W.UI.state.cards[d.W.myKey]
	eq(card.priceStacked, false, "priceStacked is false")
	ok(card.belowBox and card.belowBox:IsShown(), "both chip and rchip wrap into belowBox instead of rchip jumping to line 1")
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
test("mutation b5 ui rider cards: fillCard populates stateText and subText on driver card", function()
	local w, d, r = setupRiderAndDriver({ busy = true, seats = 0 })
	local card = r.W.UI.state.cards and r.W.UI.state.cards[d.W.myKey]
	ok(card ~= nil, "driver card present")
	ok(type(card.stateText) == "string" and card.stateText:find("Group full", 1, true) ~= nil, "stateText populated: " .. tostring(card.stateText))
	ok(type(card.subText) == "string" and card.subText:find("To ", 1, true) == 1, "subText populated: " .. tostring(card.subText))
	T.clean(w)
end)
