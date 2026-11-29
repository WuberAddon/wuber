-- Mutation run guards for Wuber/Drive/AutoReply.lua (portal-request answer).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function whispersFor(w, name)
	local out = {}
	local low = name:lower()
	for _, m in ipairs(w.whispers or {}) do
		local to = tostring(m.to or m.target or ""):lower()
		if to:find(low, 1, true) then out[#out + 1] = m end
	end
	return out
end

local function setupDriver(spot, opts)
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = spot or "Orgrimmar", faction = "Horde" })
	T.settle(w)
	T.goOnline(d)
	if opts then
		for k, v in pairs(opts) do d.W.Drive.opts()[k] = v end
	end
	return w, d, d.W, d.W.Drive
end

-- guards Wuber/Drive/AutoReply.lua:178 (swap or->and: nil/empty place returns text)
-- guards Wuber/Drive/AutoReply.lua:179 (if cond negated: invited vs non-invited text swapped)
test("mutation b9 drive.autoreply.portal: PortalReplyText handles empty place and invited flag", function()
	local w, _, _, DR = setupDriver("Orgrimmar")
	eq(DR.PortalReplyText(nil, true), nil, "nil place returns nil")
	eq(DR.PortalReplyText("", false), nil, "empty place returns nil")
	local inv = DR.PortalReplyText("Orgrimmar", true)
	local noInv = DR.PortalReplyText("Orgrimmar", false)
	ok(type(inv) == "string" and inv:find("sent you a group invite", 1, true) ~= nil, "invited text mentions sent invite")
	ok(type(noInv) == "string" and noInv:find("Whisper me to be invited", 1, true) ~= nil, "non-invited text asks for whisper")
	T.clean(w)
end)

-- guards Wuber/Drive/AutoReply.lua:235 (cmp ==->~=: empty or >160 char text accepted)
-- guards Wuber/Drive/AutoReply.lua:236 (swap and->or: game link check broken)
-- guards Wuber/Drive/AutoReply.lua:240 (if cond negated: price filter inverted)
test("mutation b9 drive.autoreply.portal: PortalAsk rejects empty, >160 chars, links, wuber tag, and prices", function()
	local w, _, _, DR = setupDriver("Orgrimmar")
	local p1, why1 = DR.PortalAsk("")
	eq(p1, nil, "empty rejected")
	eq(why1, "no text", "empty reason")

	local pLong = DR.PortalAsk("WTB portal to Orgrimmar " .. string.rep("a", 150))
	eq(pLong, nil, ">160 chars rejected")

	local pLink, whyLink = DR.PortalAsk("WTB portal to Orgrimmar |cffffffff|Hitem:6948:0:0:0|h[Hearthstone]|h|r")
	eq(pLink, nil, "game link rejected")
	eq(whyLink, "game link", "game link reason")

	local pWub, whyWub = DR.PortalAsk("[Wuber] portal to Orgrimmar")
	eq(pWub, nil, "wuber tag rejected")
	eq(whyWub, "wuber tag", "wuber tag reason")

	local pPrice, whyPrice = DR.PortalAsk("WTB portal to Orgrimmar 15g")
	eq(pPrice, nil, "price rejected")
	eq(whyPrice, "price", "price reason")
	T.clean(w)
end)

-- guards Wuber/Drive/AutoReply.lua:196 (cmp >-><=: edit1 length diff >1 accepted)
-- guards Wuber/Drive/AutoReply.lua:224 (swap or->and: portal typo requires both portal and teleport)
test("mutation b9 drive.autoreply.portal: PortalAsk accepts 1-edit portal typos and rejects 2-edit words", function()
	local w, _, _, DR = setupDriver("Orgrimmar")
	eq(DR.PortalAsk("WTB portel to Orgrimmar"), "Orgrimmar", "1-edit substitution accepted")
	eq(DR.PortalAsk("WTB teleprt to Orgrimmar"), "Orgrimmar", "1-edit deletion on teleport accepted")
	local bad = DR.PortalAsk("WTB pxrtzl to Orgrimmar")
	eq(bad, nil, "2-edit word rejected")
	local shortBad = DR.PortalAsk("WTB portl to Orgrimmar")
	eq(shortBad, "Orgrimmar", "known short typo portl accepted")
	T.clean(w)
end)

-- guards Wuber/Drive/AutoReply.lua:256 (swap and->or: buyer with soft sell word rejected)
-- guards Wuber/Drive/AutoReply.lua:275 (swap or->and: port me/tp me/startsPortal requires all three)
-- guards Wuber/Drive/AutoReply.lua:280 (swap and->or: sellish without buyer/question accepted)
test("mutation b9 drive.autoreply.portal: PortalAsk distinguishes buyers from sellers and handles port/tp shapes", function()
	local w, _, _, DR = setupDriver("Orgrimmar")
	eq(DR.PortalAsk("LF portal to Orgrimmar whisper me"), "Orgrimmar", "buyer with soft-sell whisper accepted")
	eq(DR.PortalAsk("selling portal to Orgrimmar whisper me"), nil, "seller rejected")
	eq(DR.PortalAsk("tp me to Orgrimmar"), "Orgrimmar", "tp me accepted")
	eq(DR.PortalAsk("port me to Orgrimmar"), "Orgrimmar", "port me accepted")
	eq(DR.PortalAsk("portal to Orgrimmar"), "Orgrimmar", "startsPortal accepted")
	T.clean(w)
end)

-- guards Wuber/Drive/AutoReply.lua:323 (unserved destination rejected)
test("mutation b9 drive.autoreply.portal: PortalAsk handles from-to routing and rejects multiple destinations or unserved", function()
	local w, _, _, DR = setupDriver("Orgrimmar")
	eq(DR.PortalAsk("WTB portal from Undercity to Orgrimmar"), "Orgrimmar", "destination after to is matched")
	local multi = DR.PortalAsk("WTB portal to Orgrimmar and Undercity")
	eq(multi, nil, "two destinations rejected")
	local unserved = DR.PortalAsk("WTB portal to Undercity")
	eq(unserved, nil, "unserved destination rejected")
	T.clean(w)
end)

-- guards Wuber/Drive/AutoReply.lua:608 (cmp ~=->==: unknown verdict accepted)
-- guards Wuber/Drive/AutoReply.lua:611 (cmp ==->~=: answerPortals == false still whispers)
test("mutation b9 drive.autoreply.portal: TryReply sends nothing when off or answerPortals is false or verdict invalid", function()
	local w, d, _, DR = setupDriver("Orgrimmar", { autoReply = true, answerPortals = false })
	local okOff, whyOff = DR.TryReply("Bob-Realm", "WTB portal to Orgrimmar", "portal", false)
	eq(okOff, false, "answerPortals=false blocks TryReply")
	eq(whyOff, "Also answer portal requests is off", "clear reason when answerPortals is off")
	eq(#whispersFor(w, "Bob"), 0, "no whisper sent when answerPortals is off")

	DR.opts().answerPortals = true
	local okBad, whyBad = DR.TryReply("Bob-Realm", "WTB portal to Orgrimmar", "ignore", false)
	eq(okBad, false, "invalid verdict rejected")
	eq(whyBad, "not a clear request", "invalid verdict reason")
	eq(#whispersFor(w, "Bob"), 0, "no whisper sent for invalid verdict")
	T.clean(w)
end)

-- guards Wuber/Drive/AutoReply.lua:401 (if cond negated: portal hourly cap skipped)
-- guards Wuber/Drive/AutoReply.lua:407 (if cond negated: PORTAL_REPLY_HOURLY check inverted)
test("mutation b9 drive.autoreply.portal: TryReply enforces 10/hour portal cap and resets after 1 hour", function()
	local w, d, _, DR = setupDriver("Orgrimmar", { autoReply = true, answerPortals = true })
	for i = 1, DR.PORTAL_REPLY_HOURLY do
		local sender = "Rider" .. i .. "-Realm"
		local sent, why = DR.TryReply(sender, "WTB portal to Orgrimmar", "portal", false)
		eq(sent, true, "portal reply " .. i .. " succeeds: " .. tostring(why))
		w:advance(DR.REPLY_GAP + 1)
	end
	local over, whyOver = DR.TryReply("RiderExtra-Realm", "WTB portal to Orgrimmar", "portal", false)
	eq(over, false, "11th portal reply within hour is blocked")
	eq(whyOver, "portal whisper back limit for the hour reached", "portal hourly cap reason")
	eq(#whispersFor(w, "RiderExtra"), 0, "no whisper sent over portal hourly cap")

	-- Advance past 3600s so portalSentAt entries expire
	w:advance(3605)
	local afterHour, whyAfter = DR.TryReply("RiderAfter-Realm", "WTB portal to Orgrimmar", "portal", false)
	eq(afterHour, true, "portal reply succeeds again after 1 hour: " .. tostring(whyAfter))
	T.clean(w)
end)

-- guards Wuber/Drive/AutoReply.lua:618 (swap and->or: relayPlace branch misfires)
-- guards Wuber/Drive/AutoReply.lua:650 (local value -> nil: PortalReplyText not used for portal)
test("mutation b9 drive.autoreply.portal: TryReply handles relayPlace and only whispers once per player per hour", function()
	local w, d, _, DR = setupDriver("Orgrimmar", { autoReply = true, answerPortals = true })
	w:addBot("RelayAsk-Realm", { spot = "Ratchet", faction = "Horde" })
	local okRelay, whyRelay = DR.TryReply("RelayAsk-Realm", nil, "portal", true, false, "Orgrimmar")
	eq(okRelay, true, "relayPlace portal reply succeeds: " .. tostring(whyRelay))
	local wh = whispersFor(w, "RelayAsk")
	eq(#wh, 1, "exactly one whisper sent")
	ok((wh[1].text or wh[1].msg or ""):find("No portal here", 1, true) ~= nil, "portal reply text used")

	w:advance(DR.REPLY_GAP + 1)
	local okDup, whyDup = DR.TryReply("RelayAsk-Realm", nil, "portal", true, false, "Orgrimmar")
	eq(okDup, false, "duplicate within hour blocked")
	eq(whyDup, "already whispered within the hour", "duplicate reason")
	eq(#whispersFor(w, "RelayAsk"), 1, "still only one whisper sent")
	T.clean(w)
end)
