-- Tests of #766 Ride Coupons (Drive.Raincheck, Drive.Book, UI.Driver.Customers, UI.Driver.Rows).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local KAELEN, MIRA = "Kaelen", "Mira Vale"

local function newDriver(o)
	o = o or {}
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	if o.open ~= false then
		DR.SetOpen(true)
		w:advance(2)
	end
	return w, a, W, DR
end

local function newConsole(o)
	o = o or {}
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	local cs = o.queue or {}
	DR.Sorted = function() return cs end
	DR.customers = {}
	for _, c in ipairs(cs) do DR.customers[c.key] = c end
	DR.IsOpen = function() return true end
	if o.wide then
		a.wide = true
		W.db.coach = true
		W.UI.WindowWide(true)
	elseif W.UI and W.UI.WindowWide then
		W.UI.WindowWide(false)
	end
	T.openDrive(a)
	if W.UI and W.UI.ShowDrive then W.UI.ShowDrive("console") end
	w:advance(2)
	W.Driver.RefreshNow()
	w:advance(1)
	return w, a, W, DR
end

local function rider(name, o)
	local c = { name = name, key = name:lower(), state = "lead", source = "whisper", at = 10, price = 5000, paid = 0 }
	for k, v in pairs(o or {}) do c[k] = v end
	return c
end

local function texts(c) return table.concat(c:visibleTexts(), " | ") end

test("drive.coupon: DR.CouponDecide covers every branch", function()
	local w, a, W, DR = newDriver({ open = false })
	ok(type(DR.CouponDecide) == "function", "DR.CouponDecide exists")

	-- raid / helper return empty table
	local dRaid = DR.CouponDecide({ state = "available" }, { service = "summon", raid = true })
	eq(dRaid.tag, nil, "raid: no tag") eq(dRaid.action, nil, "raid: no action") eq(dRaid.zeroDue, nil, "raid: no zeroDue")
	local dHelper = DR.CouponDecide({ state = "available" }, { service = "summon", helper = true })
	eq(dHelper.tag, nil, "helper: no tag") eq(dHelper.action, nil, "helper: no action")

	-- no coupon record -> issue
	local dNone = DR.CouponDecide(nil, { surface = "customer", service = "summon" })
	eq(dNone.tag, nil, "nil rec: no tag") eq(dNone.action, "issue", "nil rec: issue")

	-- available coupon for summon (summons only; other services are not eligible)
	local d = DR.CouponDecide({ state = "available" }, { surface = "queue", service = "summon", reqId = "r1", completed = false, notified = false })
	eq(d.tag, "available", "summon: tag")
	eq(d.action, "redeem", "summon: action")
	eq(d.canCancel, false, "summon: canCancel false on queue")
	eq(d.zeroDue, true, "summon: zeroDue")
	eq(d.notify, true, "summon: notify true when not notified")
	eq(d.autoRedeem, false, "summon: autoRedeem false before completion")

	local dOther = DR.CouponDecide({ state = "available" }, { surface = "queue", service = "other", reqId = "r1", completed = true, notified = false })
	eq(dOther.zeroDue, false, "non-summon service: zeroDue false")
	eq(dOther.autoRedeem, false, "non-summon service: autoRedeem false")

	-- notified = true suppresses notify; completed = true enables autoRedeem
	local dDone = DR.CouponDecide({ state = "available" }, { surface = "queue", service = "summon", reqId = "r1", completed = true, notified = true })
	eq(dDone.notify, false, "notified suppresses notify")
	eq(dDone.autoRedeem, true, "completed enables autoRedeem")

	-- canCancel only on customer surface
	local dCust = DR.CouponDecide({ state = "available" }, { surface = "customer" })
	eq(dCust.canCancel, true, "canCancel true on customer surface")
	eq(dCust.zeroDue, false, "nil service: zeroDue false")
	eq(dCust.notify, false, "nil service: notify false")
	eq(dCust.autoRedeem, false, "nil service: autoRedeem false")

	-- skipReq matching reqId prevents burning on the same ride
	local dSkip = DR.CouponDecide({ state = "available", skipReq = "r1" }, { surface = "queue", service = "summon", reqId = "r1", completed = true })
	eq(dSkip.tag, "available", "skipReq match still shows available")
	eq(dSkip.action, "redeem", "skipReq match still allows explicit redeem")
	eq(dSkip.zeroDue, false, "skipReq match does not waive current ride")
	eq(dSkip.notify, false, "skipReq match does not notify on current ride")
	eq(dSkip.autoRedeem, false, "skipReq match does not autoRedeem on current ride")

	-- skipReq NOT matching reqId applies normally
	local dNext = DR.CouponDecide({ state = "available", skipReq = "r1" }, { surface = "queue", service = "summon", reqId = "r2", completed = false })
	eq(dNext.zeroDue, true, "skipReq mismatch waives next ride")
	eq(dNext.notify, true, "skipReq mismatch notifies on next ride")

	-- redeemed on this reqId shows redeemed chip + allows issuing a fresh coupon
	local dRedSame = DR.CouponDecide({ state = "redeemed", redeemedOn = "r1" }, { surface = "queue", service = "summon", reqId = "r1" })
	eq(dRedSame.tag, "redeemed", "redeemed on same reqId shows redeemed tag")
	eq(dRedSame.action, "issue", "redeemed allows issuing another")

	-- redeemed on an older reqId shows no tag + allows issuing
	local dRedOld = DR.CouponDecide({ state = "redeemed", redeemedOn = "r1" }, { surface = "queue", service = "summon", reqId = "r2" })
	eq(dRedOld.tag, nil, "redeemed on old reqId shows no tag")
	eq(dRedOld.action, "issue", "redeemed on old reqId allows issuing")

	T.clean(w)
end)

test("drive.coupon: WuberDB.coupons persistence, cancel, self-reject, and pruning", function()
	local w, a, W, DR = newDriver({ open = false })
	eq(W.db.coupons, nil, "coupons table is nil until first issue")

	-- cannot issue to self or empty
	local okSelf = DR.IssueCoupon(T.ANITA)
	eq(okSelf, false, "cannot issue coupon to self")
	local okEmpty = DR.IssueCoupon("   ")
	eq(okEmpty, false, "cannot issue coupon to empty name")
	eq(W.db.coupons, nil, "still nil after rejected issues")

	-- issue to Kaelen
	local okI, rec = DR.IssueCoupon(KAELEN)
	eq(okI, true, "issued to Kaelen")
	ok(type(W.db.coupons) == "table" and W.db.coupons.v == 1, "WuberDB.coupons created")
	eq(rec.state, "available", "state available")
	eq(DR.CouponState(KAELEN), "available", "CouponState returns available")
	ok(DR.CouponEntry(KAELEN) == rec, "CouponEntry returns record")
	ok(type(DR.CouponList()) == "table" and DR.CouponList()[W.Key(KAELEN)] == rec, "CouponList has Kaelen")

	-- appears in DR.Customers even with 0 rides
	local custs = DR.Customers()
	local found = false
	for _, e in ipairs(custs) do
		if e.key == W.Key(KAELEN) then
			found = true
			eq(e.coupon, "available", "DR.Customers entry carries coupon state")
		end
	end
	ok(found, "0-ride coupon holder appears in DR.Customers")

	-- cancel removes available coupon
	eq(DR.CancelCoupon(KAELEN), true, "CancelCoupon removes available coupon")
	eq(DR.CouponState(KAELEN), nil, "CouponState nil after cancel")
	eq(DR.CancelCoupon(KAELEN), false, "second CancelCoupon returns false")

	-- pruning: >500 entries prunes >90d redeemed but keeps available
	local nowT = a.env.time()
	DR.IssueCoupon(KAELEN)
	local list = W.db.coupons.list
	for i = 1, 505 do
		list["old" .. i] = { name = "Old" .. i, state = "redeemed", issuedAt = nowT - 100 * 86400, redeemedAt = nowT - 95 * 86400 }
	end
	DR.IssueCoupon(MIRA)
	eq(DR.CouponState(KAELEN), "available", "available coupon survives pruning")
	eq(DR.CouponState(MIRA), "available", "new available coupon present")
	eq(list["old1"], nil, "old redeemed coupon pruned past 500 cap")

	T.clean(w)
end)

test("drive.coupon: summon auto-waive, cancel preserves coupon, arrival auto-redeems as paid", function()
	local w, a, W, DR = newDriver()
	local events = {}
	W.Listen("COUPON", function(st, k, name, svc)
		events[#events + 1] = { state = st, key = k, name = name, service = svc }
	end)

	ok(DR.IssueCoupon(KAELEN), "issued coupon")

	-- Request arrives: fare waived to 0, COUPON available fires once
	local c = DR.Request(KAELEN, "whisper", "summon please")
	ok(c, "customer created")
	eq(c.price, 0, "fare waived to 0 on request")
	eq(DR.Due(c), 0, "DR.Due is 0")
	eq(c.coupon, "available", "c.coupon is available")
	eq(#events, 1, "COUPON available fired once")
	eq(events[1].state, "available", "event state available")
	eq(events[1].service, "summon", "service is summon")

	-- Joining with wuberPrice re-asserts price = 0 and does not double-fire toast
	c.wuberPrice = 5000
	c.price = 5000
	DR.SetState(c, "joined")
	eq(c.price, 0, "price re-zeroed on joined")
	eq(DR.Due(c), 0, "DR.Due still 0 on joined")
	eq(#events, 1, "no duplicate available event")

	-- Cancel / drop before arrival keeps coupon intact
	DR.Do("DROP", KAELEN)
	w:advance(1)
	eq(DR.CouponState(KAELEN), "available", "coupon still available after pre-arrival cancel")

	-- Second summon request arrives and completes -> auto-redeems + marks paid
	local c2 = DR.Request(KAELEN, "whisper", "wtb summon to undercity")
	ok(c2, "second customer created")
	DR.SetState(c2, "joined")
	eq(c2.price, 0, "second summon request fare waived")
	local _, rightText = W.Driver.Describe(c2)
	ok(not tostring(rightText or ""):find("owes", 1, true), "Describe never says owes on coupon ride")
	-- walked = true must NOT auto-redeem
	c2.walked = true
	DR.SetState(c2, "arrived")
	eq(DR.CouponState(KAELEN), "available", "walked arrival does not burn coupon")

	-- Real arrival auto-redeems and marks paid with 0 copper
	c2.walked = nil
	c2.state = "joined"
	DR.SetState(c2, "arrived")
	w:advance(1)
	eq(DR.CouponState(KAELEN), "redeemed", "coupon auto-redeemed on arrival")
	eq(c2.coupon, "redeemed", "row tagged redeemed")
	eq(c2.state, "paid", "ride auto-marked paid")
	eq(DR.Due(c2), 0, "due is 0")
	eq(DR.NonPayer and DR.NonPayer(c2) or false, false, "never flagged as non-payer")
	local lastEv = events[#events]
	eq(lastEv.state, "redeemed", "COUPON redeemed event fired")
	eq(lastEv.service, "summon", "redeemed service recorded as summon")

	T.clean(w)
end)

test("drive.coupon: UI Customers new-name card, Note sheet, Row Options menu, Row chip, and Toast", function()
	local kRow = rider(KAELEN, { state = "joined", price = 5000 })
	local w, a, W, DR = newConsole({ queue = { kRow }, wide = true })
	local D = W.Driver

	-- 1. Row Options menu shows Issue coupon, clicking issues with skipReq so current ride isn't burned
	ok(D.OpenMenu(kRow), "open row menu")
	w:advance(1)
	ok(texts(a):find("Issue coupon", 1, true), "row menu offers Issue coupon")
	local menu = W.UI.drive.menu
	ok(menu and menu.pick, "menu sheet present")
	menu.pick("coupon")
	w:advance(1)
	eq(DR.CouponState(KAELEN), "available", "coupon issued from row menu")
	eq(kRow.price, 5000, "current ride price untouched because skipReq set")

	-- Row chip shows Coupon available
	D.RefreshNow()
	w:advance(1)
	local row = D.ui.console.rows[1]
	ok(row and row.coupon and row.coupon:IsShown(), "row coupon chip shown")
	eq(row.coupon.label:GetText(), "Coupon available", "chip says Coupon available")

	-- Row menu now offers Redeem coupon; clicking redeems it
	ok(D.OpenMenu(kRow), "reopen row menu")
	w:advance(1)
	ok(texts(a):find("Redeem coupon", 1, true), "row menu offers Redeem coupon")
	menu.pick("coupon")
	w:advance(1)
	eq(DR.CouponState(KAELEN), "redeemed", "coupon redeemed from row menu")
	eq(kRow.coupon, "redeemed", "row marked redeemed")
	D.RefreshNow()
	w:advance(1)
	eq(row.coupon.label:GetText(), "Coupon redeemed", "chip says Coupon redeemed")

	-- 2. Customers screen: typing a new 0-ride player name shows Issue coupon card
	W.UI.ShowDrive("customers")
	w:advance(1)
	local cs = W.UI.drive.screens.customers
	ok(cs and cs.search, "customers screen open")
	cs.search:SetText(MIRA)
	cs.update()
	w:advance(1)
	ok(cs.newCard and cs.newCard:IsShown(), "new-name Issue coupon card shown")
	ok(texts(a):find("Issue coupon", 1, true), "Issue coupon button visible")
	local S = H.state
	S[cs.newCard.btn].scripts.OnClick(cs.newCard.btn, "LeftButton")
	w:advance(1)
	eq(DR.CouponState(MIRA), "available", "coupon issued to 0-ride player from Customers")
	ok(not (cs.newCard and cs.newCard:IsShown()), "new-name card hides once player is in list")
	ok(texts(a):find("Coupon available", 1, true), "Coupon available shown on Customers screen")

	-- 3. Note sheet: shows Coupon available + Redeem coupon + Cancel; Cancel removes coupon -> shows Issue coupon
	D.ShowSheet("note", { name = MIRA })
	w:advance(1)
	local ns = D.ui.sheets.note
	ok(ns and ns.couponTag and ns.couponTag:IsShown(), "Note sheet shows Coupon available")
	ok(ns.couponRedeem and ns.couponRedeem:IsShown(), "Note sheet shows Redeem coupon")
	ok(ns.couponCancel and ns.couponCancel:IsShown(), "Note sheet shows Cancel")
	S[ns.couponCancel].scripts.OnClick(ns.couponCancel, "LeftButton")
	w:advance(1)
	eq(DR.CouponState(MIRA), nil, "Cancel removed coupon from Note sheet")
	ok(ns.couponIssue and ns.couponIssue:IsShown(), "Note sheet now shows Issue coupon")
	S[ns.couponIssue].scripts.OnClick(ns.couponIssue, "LeftButton")
	w:advance(1)
	eq(DR.CouponState(MIRA), "available", "Issue coupon on Note sheet re-issued coupon")

	-- 4. Quiet COUPON toast fires with Redeem coupon button
	local toasts = {}
	local origToast = W.UI.Toast
	W.UI.Toast = function(msg, kind, onClick, direct, btn)
		toasts[#toasts + 1] = { msg = msg, kind = kind, btn = btn }
		return origToast(msg, kind, onClick, direct, btn)
	end
	W.Fire("COUPON", "available", W.Key(MIRA), MIRA, "summon", nil)
	ok(#toasts >= 1 and toasts[#toasts].msg:find("Coupon available", 1, true), "COUPON available toast fired")
	ok(type(toasts[#toasts].btn) == "table" and toasts[#toasts].btn.label == "Redeem coupon", "toast has Redeem coupon button")
	toasts[#toasts].btn.fn()
	eq(DR.CouponState(MIRA), "redeemed", "clicking toast Redeem coupon button redeems coupon")
	ok(toasts[#toasts].msg:find("Coupon redeemed", 1, true), "COUPON redeemed toast fired")

	T.clean(w)
end)

test("drive.coupon: PC2 #1 reused customer row after done is not auto-waived on next ride", function()
	local w, a, W, DR = newDriver()
	ok(DR.IssueCoupon(KAELEN), "issued coupon")

	local c = DR.Request(KAELEN, "whisper", "summon please")
	ok(c, "first request created")
	eq(c.price, 0, "first ride waived")
	DR.SetState(c, "joined")
	DR.SetState(c, "arrived")
	w:advance(1)
	eq(c.state, "paid", "first ride auto-marked paid")
	eq(c.coupon, "redeemed", "first ride marked redeemed")

	-- Finish the ride (done), then rider requests a second ride on the reused customer row
	DR.SetState(c, "done")
	local c2 = DR.Request(KAELEN, "whisper", "summon please again")
	ok(c2 == c, "second request reuses the done customer row")
	eq(c2.coupon, nil, "second ride must not inherit stale redeemed coupon")
	ok((tonumber(c2.price) or 0) > 0, "second ride must charge normal fare, got " .. tostring(c2.price))
	DR.SetState(c2, "joined")
	DR.SetState(c2, "arrived")
	w:advance(1)
	eq(c2.state, "arrived", "second ride must NOT be auto-marked paid without a new coupon")

	-- Issuing a fresh coupon for a third ride after done applies normally
	DR.SetState(c2, "done")
	ok(DR.IssueCoupon(KAELEN), "issued second coupon")
	local c3 = DR.Request(KAELEN, "whisper", "summon third time")
	eq(c3.coupon, "available", "fresh coupon applies to third ride")
	eq(c3.price, 0, "third ride waived by fresh coupon")

	T.clean(w)
end)

test("drive.coupon: PC2 #2 Wuber app rider keeps 0 fare across NetAfterChange and DRIVE_STATE", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	local r = T.rider(w, KAELEN)
	T.settle(w)
	T.goOnline(d)
	local DR = d.W.Drive
	ok(DR.IssueCoupon(KAELEN), "issued coupon to Wuber app rider")

	r.W.RequestRide(T.ANITA:lower())
	w:advance(2)

	local c = DR.customers[d.W.Key(KAELEN)]
	ok(c, "Wuber app customer exists in queue")
	eq(c.coupon, "available", "coupon applied on Wuber app request")
	eq(c.price, 0, "Wuber app rider price stays 0 after Net request handling")
	eq(DR.Due(c), 0, "DR.Due is 0 for Wuber app rider")

	-- Trigger NetAfterChange and DRIVE_STATE transitions
	DR.NetAfterChange()
	eq(c.price, 0, "price stays 0 after DR.NetAfterChange")
	DR.SetState(c, "joined")
	DR.NetAfterChange()
	eq(c.price, 0, "price stays 0 after joined + DR.NetAfterChange")
	eq(DR.Due(c), 0, "DR.Due still 0 after joined")

	T.clean(w)
end)

test("drive.coupon: PC2 #3 issuing coupon mid-ride from Note sheet sets skipReq and preserves current fare", function()
	local w, a, W, DR = newDriver()
	T.rider(w, KAELEN)
	local D = W.Driver
	local S = H.state
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(1)

	local c = DR.Request(KAELEN, "whisper", "summon please")
	ok(c and DR.customers[c.key] == c, "live customer in DR.customers")
	local origPrice = c.price
	ok((tonumber(origPrice) or 0) > 0, "live customer has positive fare")

	-- Open Note sheet for a rider currently mid-ride and click Issue coupon
	D.ShowSheet("note", { name = KAELEN })
	w:advance(1)
	local ns = D.ui.sheets.note
	ok(ns and ns.couponIssue and ns.couponIssue:IsShown(), "Note sheet shows Issue coupon")
	S[ns.couponIssue].scripts.OnClick(ns.couponIssue, "LeftButton")
	w:advance(1)

	local rec = DR.CouponEntry(KAELEN)
	ok(type(rec) == "table" and rec.state == "available", "coupon issued from Note sheet")
	ok(rec.skipReq ~= nil and rec.skipReq == DR.CouponReqId(c), "skipReq must be set to current ride reqId, got " .. tostring(rec.skipReq))
	eq(c.price, origPrice, "current ride price untouched")

	-- Arriving on the current ride must NOT burn the coupon issued for a future ride
	DR.SetState(c, "joined")
	DR.SetState(c, "arrived")
	w:advance(1)
	eq(DR.CouponState(KAELEN), "available", "coupon saved for next ride, not burned on current ride")

	T.clean(w)
end)

test("drive.coupon: PC2 #4 SNAP persists coupon state across /reload", function()
	local w, a, W, DR = newDriver()
	ok(DR.IssueCoupon(KAELEN), "issued coupon")

	local c = DR.Request(KAELEN, "whisper", "summon please")
	DR.SetState(c, "joined")
	local reqId = DR.CouponReqId(c)
	ok(DR.RedeemCoupon(KAELEN, "summon", reqId), "manually redeemed coupon before arrival")
	eq(c.coupon, "redeemed", "c.coupon is redeemed before snapshot")
	eq(c.couponReqId, reqId, "c.couponReqId set before snapshot")

	DR.Snapshot()
	local saved = DR.char().queue
	ok(type(saved) == "table" and type(saved.list) == "table" and #saved.list >= 1, "snapshot saved queue")
	local row
	for _, s in ipairs(saved.list) do
		if s.key == W.Key(KAELEN) then row = s break end
	end
	ok(row, "Kaelen in snapshot")
	eq(row.coupon, "redeemed", "SNAP persists coupon")
	eq(row.couponReqId, reqId, "SNAP persists couponReqId")
	eq(row.couponNotified, true, "SNAP persists couponNotified")

	T.clean(w)
end)

test("drive.coupon: PC2 #5 normal paid/done ride with mid-ride coupon clears couponReqId on next summon", function()
	local w, a, W, DR = newDriver()

	-- Normal (non-coupon) ride
	local c = DR.Request(KAELEN, "whisper", "summon please")
	ok(c, "first normal request created")
	local origPrice = c.price
	ok((tonumber(origPrice) or 0) > 0, "first ride charges normal fare")
	eq(c.coupon, nil, "no coupon on first ride")

	-- Driver issues a coupon mid-ride (with skipReq so current ride is not waived)
	local firstReqId = DR.CouponReqId(c)
	ok(firstReqId ~= nil, "first ride has couponReqId")
	ok(DR.IssueCoupon(KAELEN, firstReqId), "issued coupon mid-ride with skipReq")
	eq(c.price, origPrice, "current ride price untouched")

	-- Normal ride completes and reaches paid -> done
	DR.SetState(c, "joined")
	DR.SetState(c, "arrived")
	DR.SetState(c, "paid")
	DR.SetState(c, "done")
	eq(DR.CouponState(KAELEN), "available", "coupon still available after first ride done")

	-- Rider's next summon reuses the customer row: must clear old couponReqId and waive fare
	local c2 = DR.Request(KAELEN, "whisper", "summon please again")
	ok(c2 == c, "second request reuses the done customer row")
	ok(DR.CouponReqId(c2) ~= firstReqId, "reused row must get a fresh couponReqId, not " .. tostring(firstReqId))
	eq(c2.coupon, "available", "second ride must apply saved coupon (Coupon available)")
	eq(c2.price, 0, "second ride fare must be waived to 0")
	eq(DR.Due(c2), 0, "second ride DR.Due must be 0")

	-- Completing second ride auto-redeems the coupon
	DR.SetState(c2, "joined")
	DR.SetState(c2, "arrived")
	w:advance(1)
	eq(DR.CouponState(KAELEN), "redeemed", "second ride auto-redeems coupon")
	eq(c2.state, "paid", "second ride auto-marked paid")

	T.clean(w)
end)
