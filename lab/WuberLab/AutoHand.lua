-- Wuber Lab (developer only, never ship): AutoHand.lua, Auto check rows for steps the tester did by hand in game.
-- Each row was a line of the in-game step list; the game now does it by itself inside the Auto check. Local only: nothing is
-- sent to a player or the network, only Wuber's own functions and a button's own insecure handler are called, nothing runs in
-- combat, and every setting or saved table a row changes is put back by the row (and WuberDB by the tour's snapshot as well).
--
--   a_hand_tall     HAND-TALL    Settings, Window height: Tall makes the list's view taller by at least one row, and Normal
--                                puts it back exactly (was: "switch Normal to Tall, check that lists show more rows, switch back")
--   a_hand_bounty   HAND-BOUNTY  Ride, More: the coin and the words of "Pin a bounty" are one group centred in its pill, the pill
--                                lines up with the two pills under it (was: "check the text lines up with the two buttons")
--                                Measured with the real client's font, which the fake game can only estimate.
--   a_hand_coupon   HAND-COUPON  Drive, Customers: a ride coupon issued to a made-up name shows on its row with "Coupon available",
--                                and is gone after it is removed (was: "issue a ride coupon to an alt, check it, remove it")
--   a_hand_slots    HAND-SLOTS   chat channels: General is /1, Trade (when joined) is /2, and Wuber's hidden channel is neither
--                                (asked by hand in 2.6.0 and 2.6.5; English client only, the game's names differ elsewhere)
--   a_hand_free     HAND-FREE-SLOTS  reads Wuber's count of free chat channel slots (2.6.5), any client language
-- What none of them can do: hear a sound, see a second account, or judge how a screen feels; those stay hand steps.
-- New file: needs a full game restart (a /reload does not find it). Same rules as AutoSteps.lua.

local _, L = ...

local K, P = L.PhotoKit, L.PhotoShotKit
local str, num = L.str, L.num
local fn = K.fn

L.HAND_STEPS = { TALL = "HAND-TALL", BOUNTY = "HAND-BOUNTY", COUPON = "HAND-COUPON", SLOTS = "HAND-SLOTS", FREE = "HAND-FREE-SLOTS" }
local S = L.HAND_STEPS

local SCREENS = L.AUTO_SCREENS
local function screen(s)
	s.auto = true
	SCREENS[#SCREENS + 1] = s
	return s
end

local function data()
	local t = K.tour()
	if not t then return {} end
	t.autoData = t.autoData or {}
	return t.autoData
end
local function result(name, status, detail, step)
	return { name = name, status = status, detail = detail, steps = step and { step } or nil }
end
-- a guarded method call: every value it gives, or nothing
local function callm(o, name, ...)
	if type(o) ~= "table" or not fn(o, name) then return nil end
	local r = { pcall(o[name], o, ...) }
	if not r[1] then return nil end
	return unpack(r, 2)
end
local function secret(v)
	local sec = rawget(_G, "issecretvalue")
	return type(sec) == "function" and sec(v) == true
end
local function shown(f) return callm(f, "IsVisible") == true end
local function inCombat()
	local f = rawget(_G, "InCombatLockdown")
	return type(f) == "function" and f() == true
end
local function guarded(d, key, f)
	local ok, err = pcall(f)
	if not ok then d[key] = { broke = tostring(err):sub(1, 200) } end
end
local function uiState(W) return type(W.UI) == "table" and type(W.UI.state) == "table" and W.UI.state or nil end
local function round(n) return math.floor((n or 0) * 10 + 0.5) / 10 end
-- one record -> one result line
local function verdict(r, name, step)
	if type(r) ~= "table" then return result(name, "skip", "did not run", step) end
	if r.broke then return result(name, "look", "the check itself broke: " .. r.broke, step) end
	if r.skip then return result(name, "skip", r.skip, step) end
	if r.ok then return result(name, "pass", r.why or "proved in this game", step) end
	return result(name, "look", r.why or "check returned false", step)
end
-- every shown text under a frame (skip: frames left out with what they hold)
local function texts(f, out, depth, skip)
	out = out or {}
	depth = depth or 0
	if type(f) ~= "table" or depth > 30 or not shown(f) or (skip and skip[f]) then return out end
	for _, r in ipairs({ callm(f, "GetRegions") }) do
		if type(r) == "table" and callm(r, "GetObjectType") == "FontString" and shown(r) then
			local t = callm(r, "GetText")
			if type(t) == "string" and not secret(t) and t ~= "" then out[#out + 1] = t end
		end
	end
	for _, c in ipairs({ callm(f, "GetChildren") }) do texts(c, out, depth + 1, skip) end
	return out
end
local function hasText(list, want)
	for _, t in ipairs(list) do if t:find(want, 1, true) then return true end end
	return false
end

---------------------------------------------------------------------------
-- a_hand_tall: Window height Tall shows more rows; Normal puts it back
---------------------------------------------------------------------------

-- the Ride list's view and one row's height (the home list's clip and its first shown card)
local function homeView(W)
	local st = uiState(W)
	local home = st and type(st.screens) == "table" and st.screens.home
	local clip = type(home) == "table" and home.clip or nil
	local h = num(callm(clip, "GetHeight"))
	local row
	for _, c in pairs(type(st.cards) == "table" and st.cards or {}) do
		if shown(c) then
			local ch = num(callm(c, "GetHeight"))
			if ch and ch > 0 and (not row or ch < row) then row = ch end
		end
	end
	return h, row
end

local function tallCheck(W)
	local UI = W.UI
	if inCombat() then return { skip = "in combat: the window's size is not changed in a fight" } end
	if not (fn(UI, "ApplyHeight") and fn(UI, "WantedHeight")) or type(W.db) ~= "table" then
		return { skip = "this Wuber has no Window height setting (older than 2.6.5)" }
	end
	local was = W.db.winHeight
	local out = {}
	local okRun, err = pcall(function()
		W.db.winHeight = "normal"
		UI.ApplyHeight(false)
		P.refresh(W)
		local nH, row = homeView(W)
		W.db.winHeight = "tall"
		UI.ApplyHeight(false)
		P.refresh(W)
		local _, fellBack = UI.WantedHeight("tall")
		local tH = homeView(W)
		W.db.winHeight = "normal"
		UI.ApplyHeight(false)
		P.refresh(W)
		local bH = homeView(W)
		out.normal, out.tall, out.back, out.row, out.fellBack = nH, tH, bH, row, fellBack
	end)
	W.db.winHeight = was
	pcall(UI.ApplyHeight, false)
	pcall(P.refresh, W)
	if not okRun then return { broke = tostring(err):sub(1, 200) } end
	if not (out.normal and out.tall and out.back) then return { ok = false, why = "the Ride list's view was not found" } end
	if out.fellBack then return { skip = "this game window has no room for Tall (Wuber says so with a toast): try a taller window" } end
	local row = out.row or 40
	local grew = out.tall - out.normal
	local why = ("list view %s at Normal, %s at Tall (+%s, one row is %s), %s back at Normal"):format(round(out.normal), round(out.tall),
		round(grew), round(row), round(out.back))
	return { ok = grew >= row - 0.5 and math.abs(out.back - out.normal) < 1, why = why }
end

screen({ id = "a_hand_tall", side = "rider", steps = { S.TALL },
	title = "Window height: Tall shows more rows in the Ride list, Normal puts the window back",
	run = function(W)
		P.homeBase(W, P.demoDrivers())
		return P.rider(W, "home")
	end,
	post = function(W)
		local d = data()
		d.handTall = nil
		guarded(d, "handTall", function() d.handTall = tallCheck(W) end)
		return true
	end,
	verify = function()
		return { verdict(data().handTall, "Tall shows more rows, Normal puts it back", S.TALL) }
	end })

---------------------------------------------------------------------------
-- a_hand_bounty: "Pin a bounty" is centred like the pills under it
---------------------------------------------------------------------------

local function box(f)
	local l, r, b, t = num(callm(f, "GetLeft")), num(callm(f, "GetRight")), num(callm(f, "GetBottom")), num(callm(f, "GetTop"))
	if not (l and r and b and t) then return nil end
	return { l = l, r = r, w = r - l, b = b, t = t }
end

local function bountyCheck(W)
	local st = uiState(W)
	local e = st and type(st.screens) == "table" and type(st.screens.home) == "table" and st.screens.home.empty
	if type(e) ~= "table" or type(e.bountyGo) ~= "table" then return { ok = false, why = "the empty Ride screen has no Pin a bounty pill" } end
	if not shown(e.moreMenu) then
		local click = type(e.more) == "table" and fn(e.more, "GetScript") and e.more:GetScript("OnClick")
		if type(click) == "function" then pcall(click, e.more, "LeftButton") end
		P.refresh(W)
	end
	if not shown(e.bountyGo) then return { ok = false, why = "More did not show Pin a bounty" } end
	local b, i, lb = e.bountyGo, e.bountyGo.icon, e.bountyGo.label
	local br, ir, lr = box(b), box(i), box(lb)
	if not (br and ir and lr) then return { skip = "the pill has no place on screen yet" } end
	local words = num(callm(lb, "GetStringWidth")) or 0
	if words > lr.w then words = lr.w end
	local mid = lr.l + lr.w / 2
	local from, to = mid - words / 2, mid + words / 2
	local bad = {}
	if words <= 0 then bad[#bad + 1] = "the words have no width" end
	local centre = (ir.l + to) / 2 - (br.l + br.w / 2)
	if math.abs(centre) > 3 then bad[#bad + 1] = ("coin and words are %s off the pill's centre"):format(round(centre)) end
	local gap = from - ir.r
	if gap < 4 then bad[#bad + 1] = ("the coin overlaps the words (gap %s)"):format(round(gap)) end
	if gap > 12 then bad[#bad + 1] = ("the coin stands %s away from the words"):format(round(gap)) end
	if ir.l < br.l + 8 or to > br.r - 8 then bad[#bad + 1] = "the coin and words do not fit inside the pill" end
	for _, k in ipairs({ "ping", "why" }) do
		local o = box(e[k])
		if o and shown(e[k]) then
			if math.abs(o.l - br.l) > 1 or math.abs(o.r - br.r) > 1 then
				bad[#bad + 1] = ("the %s pill's edges (%s..%s) do not line up with Pin a bounty (%s..%s)"):format(k, round(o.l), round(o.r),
					round(br.l), round(br.r))
			end
		end
	end
	if #bad > 0 then return { ok = false, why = table.concat(bad, "; ") } end
	return { ok = true, why = ("centred within %s, coin %s from the words, edges line up with the pills under it"):format(round(math.abs(centre)), round(gap)) }
end

screen({ id = "a_hand_bounty", side = "rider", steps = { S.BOUNTY },
	title = "Ride, More: Pin a bounty's coin and words are centred and line up with the two pills under it",
	run = function(W)
		P.homeBase(W, {})
		return P.rider(W, "home")
	end,
	post = function(W)
		local d = data()
		d.handBounty = nil
		guarded(d, "handBounty", function() d.handBounty = bountyCheck(W) end)
		return true
	end,
	verify = function()
		return { verdict(data().handBounty, "Pin a bounty lines up", S.BOUNTY) }
	end })

---------------------------------------------------------------------------
-- a_hand_coupon: a coupon issued on Customers shows on its row, and goes when removed
---------------------------------------------------------------------------

local COUPON_NAME = "Labcoupon Friendzq" -- a made-up name: nothing is ever sent to it

local function customersScreen(W)
	local d = type(W.UI) == "table" and type(W.UI.drive) == "table" and W.UI.drive
	local cs = d and type(d.screens) == "table" and d.screens.customers
	return type(cs) == "table" and cs or nil
end

local function couponCheck(W)
	local DR = W.Drive
	if not (fn(DR, "IssueCoupon") and fn(DR, "CancelCoupon") and fn(DR, "CouponState")) then
		return { skip = "this Wuber has no ride coupons (older than 2.6.5)" }
	end
	local cs = customersScreen(W)
	if not (cs and type(cs.search) == "table" and fn(cs, "update")) then return { ok = false, why = "the Customers screen has no search box" } end
	if type(W.db) ~= "table" then return { skip = "saved data not ready" } end
	local had = W.db.coupons
	local copy
	if type(had) == "table" then
		copy = {}
		for k, v in pairs(had) do copy[k] = v end
		if type(had.list) == "table" then
			copy.list = {}
			for k, v in pairs(had.list) do copy.list[k] = v end
		end
	end
	local avail = (type(W.L) == "table" and W.L["Coupon available"]) or "Coupon available"
	local out = {}
	-- the tour shows a demo customer book (a stub of DR.Customers): for this check the screen reads Wuber's own list, which
	-- is the one a coupon holder joins; the stub is put back below
	local stubbed = DR.Customers
	local own = fn(K, "real") and K.real(DR, "Customers") or nil
	if type(own) == "function" then DR.Customers = own end
	local okRun, err = pcall(function()
		local issued = DR.IssueCoupon(COUPON_NAME)
		out.issued = issued == true and DR.CouponState(COUPON_NAME) == "available"
		cs.search:SetText(COUPON_NAME)
		cs.update()
		P.refresh(W)
		-- the rows only: the search box and the "new name" card hold the typed name too
		local skip = {}
		for _, k in ipairs({ "search", "newCard" }) do if type(cs[k]) == "table" then skip[cs[k]] = true end end
		local root = cs.frame or cs.content
		local seen = texts(root, nil, nil, skip)
		local okL, list = pcall(DR.Customers, COUPON_NAME)
		out.listed = okL and type(list) == "table" and #list or -1
		out.texts, out.shown = #seen, shown(cs.frame or cs.content)
		out.row = hasText(seen, COUPON_NAME)
		out.tag = hasText(seen, avail)
		out.removed = DR.CancelCoupon(COUPON_NAME) == true and DR.CouponState(COUPON_NAME) == nil
		cs.update()
		P.refresh(W)
		out.tagGone = not hasText(texts(root, nil, nil, skip), avail)
	end)
	pcall(cs.search.SetText, cs.search, "")
	DR.Customers = stubbed
	pcall(cs.update)
	W.db.coupons = copy
	if had == nil then W.db.coupons = nil end
	if not okRun then return { broke = tostring(err):sub(1, 200) } end
	local bad = {}
	if not out.issued then bad[#bad + 1] = "the coupon was not issued" end
	if not out.row then
		bad[#bad + 1] = ("the name's row did not show on Customers (Wuber lists %s for the name, the screen %s, %s texts shown)"):format(
			tostring(out.listed), out.shown and "shows" or "is hidden", tostring(out.texts))
	end
	if not out.tag then bad[#bad + 1] = "the row did not say " .. avail end
	if not out.removed then bad[#bad + 1] = "removing the coupon failed" end
	if not out.tagGone then bad[#bad + 1] = avail .. " still shows after removing it" end
	if #bad > 0 then return { ok = false, why = table.concat(bad, "; ") } end
	return { ok = true, why = "issued, shown on its Customers row with " .. avail .. ", removed, gone" }
end

screen({ id = "a_hand_coupon", side = "driver", steps = { S.COUPON },
	title = "Drive, Customers: a ride coupon issued to a made-up name shows on its row, then is removed",
	run = function(W)
		local r = P.openConsole(W)
		if r ~= true then return r end
		local DR = W.Drive
		if not (fn(DR, "IssueCoupon") and fn(DR, "CancelCoupon")) then return "this Wuber has no ride coupons (older than 2.6.5): skipped" end
		local D = W.Driver
		if fn(D, "ShowScreen") then D.ShowScreen("customers") elseif fn(W.UI, "ShowDrive") then W.UI.ShowDrive("customers") end
		P.driveRefresh(W)
		return true
	end,
	post = function(W)
		local d = data()
		d.handCoupon = nil
		guarded(d, "handCoupon", function() d.handCoupon = couponCheck(W) end)
		return true
	end,
	verify = function()
		return { verdict(data().handCoupon, "Ride coupon on Customers", S.COUPON) }
	end })

---------------------------------------------------------------------------
-- a_hand_slots: General /1, Trade /2, Wuber's channel neither
---------------------------------------------------------------------------

local function slotsCheck(W)
	local loc = rawget(_G, "GetLocale")
	loc = type(loc) == "function" and loc() or nil
	if loc ~= "enUS" and loc ~= "enGB" then return { skip = "not an English client: the game's channel names differ" } end
	local list = rawget(_G, "GetChannelList")
	if type(list) ~= "function" then return { skip = "the game has no channel list" } end
	local raw = { pcall(list) }
	if not raw[1] then return { skip = "the channel list could not be read" } end
	local at = {}
	for i = 2, #raw, 3 do
		local idx, name = raw[i], raw[i + 1]
		if secret(idx) or secret(name) then return { skip = "the game hides the channel list just now" } end
		if type(idx) == "number" and type(name) == "string" then at[idx] = name end
	end
	local mine = str(W.CHANNEL)
	local bad, why = {}, {}
	local one = at[1] or "nothing"
	why[#why + 1] = "/1 " .. one
	if not one:find("^General") then bad[#bad + 1] = "/1 is " .. one .. ", not General" end
	local tradeAt
	for i, n in pairs(at) do if n:find("^Trade") then tradeAt = i end end
	if tradeAt then
		why[#why + 1] = "/" .. tradeAt .. " Trade"
		if tradeAt ~= 2 then bad[#bad + 1] = "Trade is /" .. tradeAt .. ", not /2" end
	else
		why[#why + 1] = "Trade not joined here (not in a city)"
	end
	if mine then
		for i = 1, 2 do
			if at[i] and at[i]:lower() == mine:lower() then bad[#bad + 1] = "Wuber's channel took /" .. i end
		end
	end
	if #bad > 0 then return { ok = false, why = table.concat(bad, "; ") } end
	return { ok = true, why = table.concat(why, ", ") }
end

screen({ id = "a_hand_slots", side = "rider", noWin = true, steps = { S.SLOTS },
	title = "Chat channels: General is /1, Trade is /2, Wuber's hidden channel is neither",
	run = function() return true end,
	post = function(W)
		local d = data()
		d.handSlots = nil
		guarded(d, "handSlots", function() d.handSlots = slotsCheck(W) end)
		return true
	end,
	verify = function()
		return { verdict(data().handSlots, "General /1 and Trade /2", S.SLOTS) }
	end })

---------------------------------------------------------------------------
-- a_hand_free: the free chat channel slots Wuber counts
---------------------------------------------------------------------------

local function freeCheck(W)
	if type(W.FreeChannelSlots) ~= "function" then
		return { ok = false, why = "Wuber has no free-slot count (a new file: restart the game)" }
	end
	local n = W.FreeChannelSlots()
	if not n then return { skip = "the game gave no channel list" } end
	return { ok = true, why = n .. " of 10 chat channel slots free" }
end

screen({ id = "a_hand_free", side = "rider", noWin = true, steps = { S.FREE },
	title = "Chat channel slots free",
	run = function() return true end,
	post = function(W)
		local d = data()
		d.handFree = nil
		guarded(d, "handFree", function() d.handFree = freeCheck(W) end)
		return true
	end,
	verify = function()
		return { verdict(data().handFree, "Free chat channel slots", S.FREE) }
	end })
