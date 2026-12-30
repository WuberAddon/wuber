-- Tests for 2.6.4 step 02b: Waiting room (honest lines immediately when open with an empty queue,
-- live BZ.Summary count with W.Plural, and pointer to existing secure Advertise button).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function plain(t) return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local function hasText(c, needle)
	for _, t in ipairs(c:visibleTexts()) do
		if plain(t):find(needle, 1, true) then return true end
	end
	return false
end

test("waiting_room: shows immediately when open with empty queue, counts riders via BZ.Summary and W.Plural", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)

	-- Closed: no waiting room
	T.openDrive(d)
	d.W.UI.ShowDrive("console")
	w:advance(0.5)
	ok(not hasText(d, "It can take a while. That is normal."), "closed: no waiting room")

	-- Open with empty queue: waiting room shows immediately (no 10-min wait)
	T.goOnline(d)
	w:advance(0.5)
	ok(hasText(d, "It can take a while. That is normal."), "open empty: shows waiting room at once")
	ok(not hasText(d, "looked in the last"), "0 asks: no number line")
	ok(hasText(d, "Click Advertise above to post in chat."), "advert ready: shows Advertise pointer")

	-- Singular (1 rider): the header shows the 10-min count above, StayLine does not duplicate it
	d.W.BusyZones.Summary = function() return { riders = 1, asking = 1, checking = 0, zones = {} } end
	d.W.Driver.RefreshNow()
	w:advance(0.1)
	ok(hasText(d, "It can take a while. That is normal."), "1 ask: still shows base line")
	ok(hasText(d, "1 rider asked for a ride in the last 10 minutes"), "1 ask: the header shows the count")
	ok(not hasText(d, "looked in the last"), "1 ask: StayLine does not duplicate 10-min count when drawBusy shows it")
	ok(not (d.W.Driver.ui.console.busy and d.W.Driver.ui.console.busy:IsShown()), "the older line is away")
	ok((d.W.Driver.StayLine(false) or ""):find("1 rider looked in the last 10 minutes", 1, true) ~= nil, "1 ask without drawBusy: singular W.Plural")

	-- Plural (4 riders)
	d.W.BusyZones.Summary = function() return { riders = 4, asking = 4, checking = 0, zones = {} } end
	d.W.Driver.RefreshNow()
	w:advance(0.1)
	ok(hasText(d, "4 riders asked for a ride in the last 10 minutes"), "4 asks: the header shows plural count")
	ok(not hasText(d, "looked in the last"), "4 asks: StayLine does not duplicate 10-min count")
	ok(not (d.W.Driver.ui.console.busy and d.W.Driver.ui.console.busy:IsShown()), "the older line is away")
	ok((d.W.Driver.StayLine(false) or ""):find("4 riders looked in the last 10 minutes", 1, true) ~= nil, "4 asks without drawBusy: plural W.Plural")

	-- Back to 0 asks: number line disappears
	d.W.BusyZones.Summary = function() return nil end
	d.W.Driver.RefreshNow()
	w:advance(0.1)
	ok(not hasText(d, "looked in the last"), "back to 0 asks: number line gone")

	-- Rider joins queue: waiting room hides
	d.W.Drive.customers["r1"] = { name = "Riderone", key = "r1", state = "joined", at = w.now }
	d.W.Driver.RefreshNow()
	w:advance(0.1)
	ok(not hasText(d, "It can take a while. That is normal."), "rider in queue: waiting room hidden")

	-- Rider leaves queue: waiting room returns
	d.W.Drive.customers["r1"] = nil
	d.W.Driver.RefreshNow()
	w:advance(0.1)
	ok(hasText(d, "It can take a while. That is normal."), "queue empty again: waiting room returns")

	-- Paused: waiting room hides
	d.W.Drive.SetPaused(true)
	d.W.Driver.RefreshNow()
	w:advance(0.1)
	ok(not hasText(d, "It can take a while. That is normal."), "paused: waiting room hidden")
	d.W.Drive.SetPaused(false)
	d.W.Driver.RefreshNow()
	w:advance(0.1)

	-- Raid mode: waiting room hides
	local origMode = d.W.Drive.Mode
	d.W.Drive.Mode = function() return "raid" end
	d.W.Driver.RefreshNow()
	w:advance(0.1)
	ok(not hasText(d, "It can take a while. That is normal."), "raid mode: waiting room hidden")
	d.W.Drive.Mode = origMode

	-- Helper role: waiting room hides
	local origRole = d.W.Driver.Role
	d.W.Driver.Role = function() return "helper" end
	d.W.Driver.RefreshNow()
	w:advance(0.1)
	ok(not hasText(d, "It can take a while. That is normal."), "helper role: waiting room hidden")
	d.W.Driver.Role = origRole

	T.clean(w)
end)

test("waiting_room: Advertise pointer uses existing WuberAdvertButton, 15-min limit holds, and combat queue toggle is safe", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	T.openDrive(d)
	T.clickGo(d)
	w:advance(2)

	-- Wait past initial Go advert cooldown (15 min) so Advertise is ready
	w:advance(16 * 60)
	d.W.Driver.RefreshNow()
	w:advance(0.5)

	local advertBtn = d.env.WuberAdvertButton
	ok(advertBtn ~= nil and T.H.visible(advertBtn), "existing WuberAdvertButton is visible")
	ok(hasText(d, "Click Advertise above to post in chat."), "pointer shown when advert is ready")

	local chatBefore = #(w.chatPosts or {})
	d:clickOn(advertBtn)
	w:advance(0.5)
	ok(#(w.chatPosts or {}) > chatBefore, "clicking WuberAdvertButton posts advert in chat")

	-- 15-minute cooldown now active: pointer hides, secure overlay hides, and clicking pill does not post
	d.W.Driver.RefreshNow()
	w:advance(0.1)
	local _, why = d.W.Driver.AdvertPlan()
	eq(why, "wait", "15-minute cooldown active after advert")
	ok(not hasText(d, "Click Advertise above to post in chat."), "pointer hidden while on advert cooldown")
	ok(not T.H.visible(advertBtn), "secure overlay hidden while on advert cooldown")

	local chatMid = #(w.chatPosts or {})
	local pill = d.W.Driver.ui and d.W.Driver.ui.console and d.W.Driver.ui.console.advert
	ok(pill and T.H.visible(pill), "Advert pill still visible on cooldown")
	d:clickOn(pill)
	w:advance(0.5)
	eq(#(w.chatPosts or {}), chatMid, "15-minute limit holds: second click does not post")

	-- No new secure frame created; WuberAdvertButton is still the same frame
	eq(d.env.WuberAdvertButton, advertBtn, "no new WuberAdvertButton created")

	-- Queue coming and going in combat does not error or move WuberAdvertButton
	d.inCombat = true
	d.W.Drive.customers["r1"] = { name = "Riderone", key = "r1", state = "joined", at = w.now }
	d.W.Driver.RefreshNow()
	w:advance(0.1)
	ok(not hasText(d, "It can take a while. That is normal."), "combat + rider: waiting room hides")
	d.W.Drive.customers["r1"] = nil
	d.W.Driver.RefreshNow()
	w:advance(0.1)
	ok(hasText(d, "It can take a while. That is normal."), "combat + empty: waiting room shows")
	ok(not hasText(d, "Click Advertise above to post in chat."), "combat + empty: Advertise pointer suppressed while overlay is suppressed")
	d.inCombat = false

	T.clean(w)
end)
