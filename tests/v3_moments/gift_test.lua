-- (3.0.0) UI.Gift: the driver's gift as the rider sees it. A real driver and a real rider; when it plays, once a ride, what holds it
-- back, what it says, that it takes no click, and that nothing false stays when the gift is taken back.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local DRIVER, RIDER = "Mia Runner", "Wuber TestCharacter"

-- o.closed: the window is shut; o.before(s): just before the ride is asked for
local function scene(o)
	o = o or {}
	local w = H.NewWorld({})
	local d = w:addClient(DRIVER, { spot = "Undercity", class = "WARLOCK", shards = 10 })
	local r = w:addClient(RIDER, { spot = "Orgrimmar", class = "MAGE", money = 1000000, screenW = 1365, screenH = 768 })
	w:advance(15)
	r.W.db.coach, r.W.db.sizeAsked = true, true
	d.W.Drive.SetPrice(30000)
	d.W.Drive.SetOpen(true)
	w:advance(8)
	ok(r.W.RequestRide("mia runner"), "requested")
	w:advance(9)
	local s = { w = w, d = d, r = r, W = r.W, DR = d.W.Drive, G = r.W.Mod("UI.Gift"), plays = {}, toasts = {}, sounds = {} }
	s.c = s.DR.customers["wuber testcharacter"]
	ok(s.c and s.c.wuberRide, "taken")
	eq(r.W.ride.price, 30000, "3g")
	if r.W.UI.IsShown() ~= not o.closed then r.W.UI.Toggle(not o.closed) end
	w:advance(8) -- (the toasts of the ride have gone)
	local play, toast, sound = s.G.Play, r.W.UI.Toast, r.W.Sound
	s.G.Play = function(ride, ...)
		local card = play(ride, ...)
		s.plays[#s.plays + 1] = card and card.take or "off"
		return card
	end
	r.W.UI.Toast = function(text, ...) s.toasts[#s.toasts + 1] = text return toast(text, ...) end
	r.W.Sound = function(name) s.sounds[#s.sounds + 1] = name return sound(name) end
	return s
end
local function gift(s)
	ok(s.DR.GiftRide(s.c), "gifted")
	s.w:advance(1)
end
local function heard(s, name)
	for _, x in ipairs(s.sounds) do if x == name then return true end end
	return false
end
-- every word on the card that can be seen now
local function words(card)
	local out = {}
	for _, k in ipairs({ "who", "was", "free", "saved" }) do
		local fs = card.words[k]
		if H.visible(fs) and fs:GetAlpha() > 0.4 then out[#out + 1] = fs:GetText() end
	end
	return table.concat(out, " | ")
end
local function summoning(s)
	s.DR.SetState(s.c, "summoning")
	s.c.tries = 1
	s.DR.Changed()
	s.w:advance(3)
end

test("v3 gift: it plays once, says who gave it and what it saved, and goes by itself", function()
	local s = scene()
	local screen = s.W.UI.state.manual
	gift(s)
	eq(s.G.Up(), true, "it is there")
	local card = s.G.Card()
	eq(card.take, s.G.TAKE, "the picked take")
	s.w:advance(2)
	eq(words(card), "Mia gave you this ride | 3g | FREE | You saved 3g")
	ok(heard(s, "milestone"), "one sound as it opens")
	eq(#s.toasts, 0, "and no toast beside it")
	s.w:advance(4)
	eq(s.G.Up(), true, "seven seconds in it can still be read")
	eq(card:GetAlpha(), 1, "and has not begun to go")
	s.w:advance(2)
	eq(s.G.Up(), false, "gone by itself")
	eq(card:IsShown(), false)
	eq(card:GetScript("OnUpdate"), nil, "and nothing runs on")
	eq(s.W.UI.state.manual, screen, "no page was opened")
	s.W.Fire("GIFTED", s.W.ride)
	s.w:advance(5)
	eq(#s.plays, 1, "the same ride again: nothing")
	s.w:reload(s.r)
	s.w:advance(20)
	local G = s.r.W.Mod("UI.Gift")
	eq(s.r.W.ride and s.r.W.ride.gifted, true, "after a /reload the ride is still a gift")
	eq(G.Up(), false)
	eq(G.Near(), false, "and it does not come again")
	eq(G.Saved(s.r.W.ride.id), 30000, "what it saved is still known")
	T.clean(s.w)
end)

test("v3 gift: every take, and the small one: seen from the first frame, no click taken, nothing made the second time, clear of the window", function()
	local s = scene()
	gift(s)
	s.w:advance(9)
	for _, take in ipairs({ "box", "portal", "wrap", "small" }) do
		local card = s.G.Play(s.W.ride, take)
		eq(card.take, take, "there is room for it")
		local seen = 0
		for _, o in ipairs(s.r.widgets) do
			local p, mine = o, false
			while p do
				if p == card then mine = true break end
				p = p.GetParent and p:GetParent() or nil
			end
			if mine then
				if o.IsMouseEnabled and o:IsObjectType("Frame") then eq(o:IsMouseEnabled(), false, take .. ": it takes no click") end
				if o:IsObjectType("Texture") and H.visible(o) and o:GetAlpha() > 0.05 then seen = seen + 1 end
			end
		end
		ok(seen > 0, take .. ": something is there at the first frame")
		if take ~= "small" then
			local win, box = H.rect(s.W.UI.state.win), H.rect(card)
			ok(box.l >= win.l + win.w or box.l + box.w <= win.l or box.b >= win.b + win.h or box.b + box.h <= win.b, take .. ": beside the window")
			ok(box.l >= 0 and box.b >= 0 and box.l + box.w <= 1365 and box.b + box.h <= 768, take .. ": on the screen")
		end
		s.w:advance(3.5)
		eq(words(card), "Mia gave you this ride | 3g | FREE | You saved 3g", take)
		s.w:advance(5)
		eq(s.G.Up(), false, take .. ": over")
		local made = #s.r.widgets
		s.G.Play(s.W.ride, take)
		s.w:advance(9)
		eq(#s.r.widgets, made, take .. ": the second time makes nothing new")
	end
	T.clean(s.w)
end)

test("v3 gift: the window is shut: the small one, where the toasts come", function()
	local s = scene({ closed = true })
	gift(s)
	eq(s.plays[1], "small")
	eq(s.W.UI.IsShown(), false, "the window stays shut")
	local x, y = s.W.UI.ToastPlace()
	local box = H.rect(s.G.Card())
	ok(math.abs(box.l + box.w / 2 - 1365 / 2 - x) < 1 and math.abs(box.b + box.h - 768 - y) < 1, "in the toasts' place")
	T.clean(s.w)
end)

test("v3 gift: it waits for the end of a fight, a trade and the summon box, and comes again when one cut it short before it was read", function()
	local s = scene()
	s.w:enterCombat(s.r)
	gift(s)
	eq(s.G.Up(), false, "not in a fight")
	s.w:leaveCombat(s.r)
	s.w:advance(1)
	eq(s.G.Up(), true, "after it")
	s.w:enterCombat(s.r)
	eq(s.G.Up(), false, "a fight stops it at once")
	s.w:advance(3)
	eq(#s.plays, 1)
	s.w:leaveCombat(s.r)
	s.w:advance(1)
	eq(#s.plays, 2, "it had not been read: once more")
	s.w:advance(2.5)
	s.w:enterCombat(s.r)
	eq(s.G.Up(), false)
	s.w:leaveCombat(s.r)
	s.w:advance(5)
	eq(#s.plays, 2, "read: that was it")
	T.clean(s.w)

	s = scene()
	s.W.ride.summonUp = true
	gift(s)
	eq(s.G.Held(), "summon")
	eq(#s.plays, 0, "never over the summon box")
	s.W.ride.summonUp = false
	s.w:advance(1)
	eq(s.G.Up(), true)
	s.W.ride.summonUp = true
	s.W.Fire("RIDE", s.W.ride)
	eq(s.G.Up(), false, "the box comes: it makes room at once")
	s.W.ride.summonUp = false
	s.w:advance(1)
	eq(#s.plays, 2, "and comes again")
	T.clean(s.w)

	s = scene()
	local held = s.W.tradeOpen
	s.W.tradeOpen = true
	gift(s)
	eq(#s.plays, 0, "not over the trade window")
	s.W.tradeOpen = held
	s.w:advance(1)
	eq(#s.plays, 1)
	T.clean(s.w)
end)

test("v3 gift: taken back, nothing false stays: it goes at once, or never comes; a new gift plays", function()
	local s = scene()
	local function back(state)
		local r = s.W.ride
		r.gifted, r.price = nil, 30000
		s.W.Fire("RIDE", r)
		return r
	end
	gift(s)
	eq(s.G.Up(), true)
	back()
	eq(s.G.Up(), false, "off the screen at once")
	eq(s.G.Saved(s.W.ride.id), nil, "and nothing was saved")
	s.w:advance(5)
	eq(#s.plays, 1)
	local r = s.W.ride
	s.w:enterCombat(s.r)
	r.gifted, r.price = true, 0
	s.W.Fire("GIFTED", r)
	s.w:advance(1)
	back()
	s.w:leaveCombat(s.r)
	s.w:advance(3)
	eq(#s.plays, 1, "taken back while it waited: it never comes")
	r.gifted, r.price = true, 0
	s.W.Fire("GIFTED", r)
	s.w:advance(1)
	eq(#s.plays, 2, "a gift after all: it plays")
	r.state = "cancelled"
	s.W.Fire("RIDE", r)
	eq(s.G.Up(), false, "the ride was called off")
	T.clean(s.w)
end)

test("v3 gift: a guild ride on the house, a crew ride and a coupon are no surprise: no moment, no flash", function()
	local s = scene()
	local flashes = 0
	s.W.FX.OnPaid = function() flashes = flashes + 1 end
	local r = s.W.ride
	r.gifted, r.guildRide, r.price = true, true, 0
	s.W.Fire("GIFTED", r)
	s.w:advance(3)
	eq(#s.plays, 0)
	eq(s.toasts[1], "Mia's guild ride: on the house", "the quiet words of before")
	r.guildRide, r.crewRide = nil, true
	s.W.Fire("GIFTED", r)
	r.crewRide, r.gifted = nil, nil -- (a coupon: no fare, and no gift was ever said)
	s.W.Fire("RIDE", r)
	s.w:advance(3)
	eq(#s.plays, 0)
	eq(flashes, 0)
	T.clean(s.w)
end)

test("v3 gift: Reduce motion shows a still card, whole at its first frame; with the effects off a line says it", function()
	local s = scene()
	s.W.db.reduceMotion = true
	gift(s)
	local card = s.G.Card()
	ok(card, "it is there")
	eq(words(card), "Mia gave you this ride | 3g | FREE | You saved 3g")
	eq(card:GetScript("OnUpdate"), nil, "nothing moves")
	s.w:advance(9)
	eq(s.G.Up(), false, "and it goes by itself")
	T.clean(s.w)

	s = scene()
	s.W.db.fx = "off"
	gift(s)
	eq(s.plays[1], "off")
	eq(s.G.Up(), false)
	eq(s.toasts[1], "Mia gifted you this ride!")
	T.clean(s.w)
end)

test("v3 gift: the rider stands on the pay page: it turns to free at once", function()
	local s = scene()
	summoning(s)
	s.w:move(RIDER, "Undercity")
	s.w:advance(5)
	local r = s.W.ride
	ok(r.state == "arrived" or r.state == "paying", "landed, and owes: " .. tostring(r.state))
	s.W.UI.Show("ride")
	eq(s.W.UI.PayTotal(r), 30000, "control: the fare")
	eq(#s.r:findText("Trade Mia 3g") > 0, true, "it says what to pay")
	s.sounds = {} -- (the arrival had its own)
	ok(s.DR.GiftRide(s.c), "gifted")
	s.w:advance(1)
	eq(r.state, "done", "nothing to pay any more")
	eq(s.W.UI.PayTotal(r), 0)
	eq(#s.r:findText("Pay 3g"), 0, "no word of paying")
	eq(#s.r:findText("Trade Mia"), 0, "the toast that asked for the fare is gone too")
	eq(s.G.Up(), true, "and the gift is there")
	eq(heard(s, "found"), false, "the page's own fanfare keeps quiet for it")
	T.clean(s.w)
end)

test("v3 gift: the fare is not known (a ride of before the update): it says who gave it, and no number", function()
	local s = scene()
	gift(s)
	s.w:advance(9)
	s.W.db.giftSaved = { id = s.W.ride.id }
	local card = s.G.Play(s.W.ride)
	s.w:advance(3)
	eq(words(card), "Mia gave you this ride | FREE")
	local plate, who = card.words, card.words.who
	local over, under = plate:GetTop() - who:GetTop(), who:GetBottom() - plate:GetBottom()
	ok(math.abs(over - under) <= 2, "its one line stands in the middle of the plate: " .. over .. " over it, " .. under .. " under it")
	T.clean(s.w)
end)
