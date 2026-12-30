-- 2.9.1: the Drive tab's status card holds the Drive row, and the card's top band is gone.
-- The maintainer, testing the 2.9.0 RC: "the big button area and the buttons underneath it take up far too much
-- vertical space in the main window". Now one card: the big button's slot at its top, Open / Pause / Advertise as its
-- bottom row (34 tall, 8 apart); the Part-time clock and Skip are on the status line above it. Also the
-- "Checking if riders can see you..." row drew its title and the line under it on top of each other, and the
-- "Ready to drive?" block under the card is slimmed to compact rows with inline buttons.
-- Wuber/UI/Driver/State.lua (HERO_H, SLOT_H, PILL_H, ROW_IN, the gaps, the status line, drawStatus), Build.lua (readyTitle,
-- drawFirstShift), Console.lua (buildSlot, buildControls, drawControls), Draw.lua (drawReady, drawNames), Reach.lua (paintRow).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, S, test, eq, ok = T.H, T.H.state, T.test, T.eq, T.ok
local E = assert(loadfile(T.dir .. "/layout/engine.lua"))(H)

-- a Warlock driver with the Drive tab's console up (the setup left, as its Back does)
local function console(size, open, opts)
	local w = T.newWorld()
	local o = { spot = "Undercity" }
	for k, x in pairs(opts or {}) do o[k] = x end
	local d = T.driver(w, T.ANITA, o)
	T.settle(w)
	local W = d.W
	if size then W.UI.SetSize(size) end
	W.Char().welcomed = true -- (3.0.0: before the page shows, the setup stays up once it is there)
	W.UI.Toggle(true)
	w:advance(2)
	pcall(W.UI.SelectTab, "Drive")
	w:advance(2)
	local St = W.Mod("UI.Driver.State")
	local ch = St and St.Char and St.Char()
	if ch then ch.welcomed = true end
	pcall(W.Driver.Refresh)
	w:advance(1)
	if open then pcall(W.Driver.SetOnline, true) w:advance(2) end
	pcall(W.Driver.RefreshNow)
	w:advance(1)
	return w, d, W.Driver.ui and W.Driver.ui.console
end

local function N(x) return tonumber(x) end
local function near(a, b, slop) return a ~= nil and b ~= nil and math.abs(a - b) < (slop or 0.5) end

-- the overlay lies exactly over its host (both in screen units)
local function over(b, host)
	local br, hr = b and H.rect(b), host and H.rect(host)
	return br ~= nil and hr ~= nil and near(br.l, hr.l) and near(br.b, hr.b) and near(br.w, hr.w) and near(br.h, hr.h)
end

test("drive status compact: one card holds the big button and the Drive row, under three quarters of its old height", function()
	local St
	for _, size in ipairs({ "medium", "small" }) do
		for _, open in ipairs({ false, true }) do
			local w, d, v = console(size, open)
			St = d.W.Mod("UI.Driver.State")
			local how = size .. (open and " open" or " closed") .. ": "
			ok(v ~= nil, how .. "the console is up")
			if v then
				local extra = v.rowExtra or 0
				-- in the game's own units (the window's size is a scale over them)
				-- (2.9.5 slimmed slot 104 -> 72, card 148 -> 116)
				eq(v.hero:GetHeight(), 116 + extra, how .. "the card with its row (was 146 and a 40 row 12 under it: 198)")
				eq(v.slot:GetHeight(), 72, how .. "the big button's slot (was 112)")
				for _, p in ipairs({ v.open, v.pause, v.advert }) do
					ok(p:GetHeight() >= 32, how .. "a Drive pill is at least 32 tall: " .. tostring(p:GetHeight()))
				end
				local e = H.effScale(v.hero)
				local hr, sr = H.rect(v.hero), H.rect(v.slot)
				local orr, pr, ar = H.rect(v.open), H.rect(v.pause), H.rect(v.advert)
				-- the row is inside the card, under the slot, never over it (the big button lies over the slot)
				for name, r in pairs({ open = orr, pause = pr, advert = ar }) do
					ok(r.l >= hr.l + 6 * e - 0.5 and r.l + r.w <= hr.l + hr.w - 6 * e + 0.5, how .. name .. " inside the card's sides")
					ok(r.b >= hr.b + 6 * e - 0.5, how .. name .. " 6 above the card's bottom")
					ok(r.b + r.h <= sr.b + 0.5, how .. name .. " under the slot")
				end
				-- 6 apart (one line), or Open over Pause and Advertise 8 apart when the words need two lines
				if extra == 0 then
					ok(pr.l - (orr.l + orr.w) >= 6 * e - 0.5, how .. "Open and Pause 6 apart")
				else
					ok(orr.b - (pr.b + pr.h) >= 8 * e - 0.5, how .. "Open and Pause 8 apart (two lines)")
				end
				ok(ar.l - (pr.l + pr.w) >= 6 * e - 0.5, how .. "Pause and Advertise 6 apart")
				-- the page under the card starts 8 below it
				local gap = (hr.b - H.rect(v.scroll).b - H.rect(v.scroll).h) / e
				ok(near(gap, 8), how .. "card to page 8: " .. tostring(gap))
				-- nothing of the card's old top band is left above the slot
				ok(near(hr.b + hr.h, sr.b + sr.h), how .. "the slot is the card's top")
				-- docked, the big button is exactly over the slot; the secure Go and Advert overlays over their pills
				-- (their code is not changed: they take their host's size and place when placed, out of a fight)
				local b = d.W.Drive and d.W.Drive.button
				if open and b and b:IsShown() then ok(over(b, v.slot), how .. "the big button is docked over the slot") end
				local go, adv = d.env.WuberGoButton, d.env.WuberAdvertButton
				if go and go:IsShown() then ok(over(go, v.open), how .. "the Go overlay over Open") end
				if adv and adv:IsShown() then ok(over(adv, v.advert), how .. "the Advert overlay over Advertise") end
			end
			eq(#w.errors, 0, how .. "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
			T.clean(w)
		end
	end
	-- the fixed top: was 34 + 10 + 146 + 12 + 40 + 12 = 254; 2.9.1 = 196; 2.9.5 slim = 164
	eq(St.TOP_FIXED, 34 + 6 + 116 + 8, "the fixed top (was 254)")
end)

test("drive status compact: the Part-time clock is on the status line, one click away, with its tooltip and main's fill", function()
	for _, size in ipairs({ "medium", "small" }) do
		local w, d, v = console(size, false)
		local how = size .. ": "
		ok(v ~= nil and v.clock:IsVisible(), how .. "the clock shows")
		local cr, sr, wr = H.rect(v.clock), H.rect(v.status), H.rect(v.status.word)
		ok(cr.b >= sr.b - 0.5 and cr.b + cr.h <= sr.b + sr.h + 0.5, how .. "the clock is inside the status line")
		ok(cr.l >= wr.l + wr.w, how .. "the clock is right after Closed / Open")
		local fr = H.rect(v.status.fuel)
		ok(fr.l >= cr.l + cr.w, how .. "the shard gauge follows the clock")
		local hr = H.rect(v.hero)
		ok(cr.b >= hr.b + hr.h, how .. "the clock is above the card")
		eq(d:topAt(v.clock), v.clock, how .. "the clock takes the click at its centre")
		d:clickOn(v.clock)
		w:advance(0.5)
		eq((v.clock.label.wuberText or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""), "15m", how .. "one click: 15 minutes")
		ok(v.clock.wuberTip ~= nil or v.clock:GetScript("OnEnter") ~= nil, how .. "the clock keeps its tooltip")
		-- (3.0.0) a button of the look like the others: violet while it runs, as quiet as Pause while it does not
		eq(v.clock.style, "violet", how .. "15 minutes: it runs")
		d:clickOn(v.clock) d:clickOn(v.clock) d:clickOn(v.clock)
		w:advance(0.5)
		eq(v.clock.label:GetText(), "--", how .. "three more clicks: off again")
		eq(v.clock.style, "dark", how .. "and quiet")
		eq(#w.errors, 0, how .. "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
		T.clean(w)
	end
end)

test("drive status compact: Skip takes the take's place at the status line's end, above the card", function()
	local w, d, v = console("medium", true)
	ok(v ~= nil, "the console is up")
	-- (3.0.0) the line is drawn from the engine's answers alone: somebody to skip
	d.W.Drive.SkipTarget = function() return { name = "Dan Rider", key = "dan rider", state = "queued" }, "cast" end
	d.W.Driver.PillKind = function() return "skip" end
	d.W.Driver.RefreshNow()
	w:advance(0.8)
	ok(v.skip:IsShown(), "Skip is on the line")
	local kr, sr, hr = H.rect(v.skip), H.rect(v.status), H.rect(v.hero)
	ok(near(kr.l + kr.w, sr.l + sr.w, 1), "Skip ends at the status line's end")
	ok(kr.b >= hr.b + hr.h, "Skip is above the card (never over the big button)")
	ok(not v.today:IsShown() and not v.status.gold:IsShown(), "today's take gives Skip its place")
	local fr = H.rect(v.fare)
	ok(fr.l + fr.w <= kr.l + 0.5 or fr.b + fr.h <= sr.b + 0.5, "the fare is clear of Skip")
	eq(d:topAt(v.skip), v.skip, "Skip takes the click at its centre")
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

test("drive status compact: the Checking row's title and the line under it never overlap, every size and language", function()
	local seen, two = 0, 0
	H.textMetrics = dofile(T.dir .. "/../tools/preview/textlayout.lua") -- (the shipped fonts' own widths: words wrap as in the game)
	for _, loc in ipairs({ "enUS", "deDE", "frFR", "ruRU", "zhCN", "koKR" }) do
		for _, size in ipairs({ "small", "medium", "large" }) do
			local w, d, v = console(size, true, loc ~= "enUS" and { locale = loc, languageOn = true } or nil)
			local how = loc .. " " .. size .. ": "
			local r = v and v.reach
			if r and r:IsShown() and r.key == "joining" or (r and r:IsShown() and r.level == "check") then
				seen = seen + 1
				local tr, cr, rr = H.rect(r.title), H.rect(r.sub), H.rect(r)
				local ti, ci = E.inkOf(r.title, tr), E.inkOf(r.sub, cr)
				ok(ti and ci, how .. "both lines are drawn")
				if ti and ci then
					ok(ti.b >= ci.t - 0.5, ("%sthe title (bottom %.1f) is above the line under it (top %.1f)"):format(how, ti.b, ci.t))
					ok(ci.b >= rr.b - 0.5 and cr.b >= rr.b - 0.5, how .. "the line under it is inside the row")
					local e = H.effScale(r)
					local need = r.sub:GetNumLines() -- (3.0.0: the row asks the game how many lines its words take)
					two = two + (need > 1 and 1 or 0)
					ok((cr.b + cr.h - rr.b) / e >= need * 11 + 8 - 0.5, how .. "the row has room for the lines the words under the title take (" .. need .. ")")
					ok(ti.t <= rr.b + rr.h + 0.5, how .. "the title is inside the row")
				end
			end
			eq(#w.errors, 0, how .. "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
			T.clean(w)
		end
	end
	ok(seen >= 12 and two > 0, "Checking rows looked at: " .. seen .. ", " .. two .. " of them with two lines under the title")
end)

test("drive status compact: Ready to drive block is slim with compact rows, inline buttons, and wrapped-line clearance", function()
	-- 1) 3 missing items (Crew 1-button, 2 clickers to go 2-button, No Soul Shards 0-button wrapped), no first-shift ticks
	local w, d, v = console("medium", false, { shards = 0 })
	local W = d.W
	local St = W.Mod("UI.Driver.State")
	local ch = St.Char()
	ch.wizard = true
	ch.crew = { { key = "bob", name = "Bob" }, { key = "cat", name = "Cat" } }
	if W.db and W.db.drive then W.db.drive.stats = { rides = 10, copper = 50000 } end
	W.Drive.CrewHere = function() return 1 end
	W.Drive.CrewShort = function() return true end
	pcall(W.Driver.RefreshNow)
	w:advance(1)
	ok(v and v.ready and v.ready:IsShown(), "Ready to drive? card is shown when closed with missing items")
	local rh = v.ready:GetHeight()
	ok(rh <= 145, "Ready to drive? card with 3 missing items is slim (was 165, got " .. tostring(rh) .. ")")
	local l1, l2, l3 = v.ready.lines[1], v.ready.lines[2], v.ready.lines[3]
	ok(l1 and l1:IsShown() and l1.fix and l1.fix:IsShown(), "line 1 (Crew) and its inline fix pill show")
	ok(l1:GetHeight() <= 30, "line 1 is compact with wrapped-line headroom (<= 30, got " .. tostring(l1:GetHeight()) .. ")")
	ok(l1.fix:GetHeight() <= 24, "the fix pill is a small one: " .. tostring(l1.fix:GetHeight()))
	ok(not l1.fix.label:IsTruncated(), "line 1 fix label not truncated")
	ok(not l1.text:IsTruncated(), "line 1 text not truncated")
	local t1r, p1r = H.rect(l1.text), H.rect(l1.fix)
	ok(t1r and p1r and t1r.l + t1r.w <= p1r.l + 1, "line 1 text and button sit side by side on the same line")
	ok(l2 and l2:IsShown() and l2.fix and l2.fix:IsShown(), "line 2 (2 clickers to go) and its buttons show")
	ok(l3 and l3:IsShown() and not (l3.fix and l3.fix:IsShown()), "line 3 (No Soul Shards) shows with no button")
	ok(l3:GetHeight() <= 34, "wrapped text-only line fits cleanly without extra padding (<= 34, got " .. tostring(l3:GetHeight()) .. ")")
	ok(v.scrollTop < v:GetHeight() * 0.45, "fixed top is well under half the phone body (" .. tostring(v.scrollTop) .. " / " .. tostring(v:GetHeight()) .. ")")
	ok(v.scroll:GetHeight() >= rh + 12 + 64, "Closed viewport fits Ready to drive? and empty queue card")
	-- Short 2-button readiness line fits inline on one 24px row (text left, both pills right)
	W.Drive.Readiness = function()
		return { { ok = false, text = "Clickers short", fixes = {
			{ label = "Invite", run = function() end },
			{ label = "Crew", run = function() end },
		} } }
	end
	pcall(W.Driver.RefreshNow)
	w:advance(1)
	local inlineL = v.ready.lines[1]
	ok(inlineL and inlineL:IsShown() and inlineL.fix:IsShown() and inlineL.extraFixes[1] and inlineL.extraFixes[1]:IsShown(), "short 2-fix line shows both pills")
	eq(inlineL:GetHeight(), 24, "short 2-fix line fits inline on one 24px row")
	local itr, ip1, ip2 = H.rect(inlineL.text), H.rect(inlineL.fix), H.rect(inlineL.extraFixes[1])
	ok(itr.l + itr.w <= ip1.l + 0.5 and ip1.l + ip1.w <= ip2.l + 0.5, "inline 2-fix pills sit right of text without overlap")
	eq(#w.errors, 0, "3-item Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)

	-- 2) Brand-new Warlock in Small (2 missing wrapped lines + 5 First Shift ticks): zero row overlap, slim height
	local w2, d2, v2 = console("small", false, { shards = 0 })
	local W2 = d2.W
	W2.Char().wizard = false
	W2.Drive.Shards = function() return 0 end
	pcall(W2.Driver.RefreshNow)
	w2:advance(1)
	ok(v2 and v2.ready and v2.ready:IsShown(), "Small closed Ready card shown")
	local bLine, tLine
	for _, ln in ipairs(v2.ready.lines or {}) do
		if ln:IsShown() then
			if ln.fix and ln.fix:IsShown() then bLine = ln else tLine = ln end
		end
	end
	ok(bLine ~= nil and tLine ~= nil, "both button and text-only wrapped lines shown")
	if bLine and tLine then
		ok(bLine.fix:GetHeight() <= 24, "Set up my crew pill is a small one")
		ok(not bLine.fix.label:IsTruncated(), "Set up my crew label not truncated")
		local br, tr = H.rect(bLine), H.rect(tLine)
		ok(br.b >= tr.b + tr.h - 0.5 or tr.b >= br.b + br.h - 0.5, "wrapped missing-item lines do not overlap")
	end
	ok(v2.ready:GetHeight() < 225, "2 wrapped missing items + 5 ticks is slimmed (was 231, got " .. tostring(v2.ready:GetHeight()) .. ")")
	eq(#w2.errors, 0, "Small closed Lua errors (" .. table.concat(w2.errors, "; ") .. ")")
	T.clean(w2)
end)

test("drive status compact: 2.9.1 WUBER HOUR flash, 67s status tag, clock clearance and in-console card work in compact layout", function()
	local srvPre, srvActive = 1797783300, 1797783600
	local w, d, v = console("small", true)
	local W = d.W
	local ch = W.Mod("UI.Driver.State").Char()
	ch.price = 10000
	ch.wuberHourAuto = false
	ch.wuberHourJoinDay = 0
	ch.wuberHourSkipDay = 0
	ch.wuberHourAdvertDay = 0
	-- 16:15: pre-window shows the WUBER HOUR in-console card cleanly under the compact hero card
	d.env.GetGameTime = function() return 16, 15 end
	d.env.GetServerTime = function() return srvPre end
	W.Driver.RefreshNow()
	w:advance(1)
	ok(v.wuberHourCard and v.wuberHourCard:IsShown(), "WUBER HOUR in-console card shows at 16:15")
	d:scrollIntoView(v.wuberHourCard.joinBtn)
	d:clickOn(v.wuberHourCard.joinBtn)
	w:advance(1)
	eq(v.wuberHourCard:IsShown(), false, "WUBER HOUR card hides after Join today")
	-- 16:20: active WUBER HOUR -> 67s + WUBER HOUR tag on status line, gold Advertise flash on in-card Advertise pill
	d.env.GetGameTime = function() return 16, 20 end
	d.env.GetServerTime = function() return srvActive end
	W.db.reduceMotion = false
	W.Driver.RefreshNow()
	w:advance(1)
	ok(v.clock and v.clock:IsShown(), "Part-time clock shown during WUBER HOUR")
	local fareTxt = v.fare and v.fare.text and v.fare.text:GetText() or ""
	ok(fareTxt:find("67s", 1, true) ~= nil, "status line fare shows 67s: " .. fareTxt)
	ok(fareTxt:find("WUBER HOUR", 1, true) ~= nil, "status line fare shows WUBER HOUR tag: " .. fareTxt)
	local cr, fr2 = H.rect(v.clock), H.rect(v.fare)
	local gr2, rr2 = H.rect(v.status.gold), H.rect(v.status.rides)
	local takeL = math.min(gr2.l, rr2.l)
	ok(fr2.l >= cr.l + cr.w - 0.5 or fr2.b + fr2.h <= cr.b + 0.5, "WUBER HOUR fare clears Part-time clock")
	ok(not v.today:IsShown() or fr2.l + fr2.w <= takeL + 0.5 or fr2.b + fr2.h <= math.min(gr2.b, rr2.b) + 0.5, "WUBER HOUR fare clears today's take text")
	ok(v.advert and v.advert.whFlash and v.advert.whFlash:IsShown(), "gold Advertise flash shows on in-card Advertise pill")
	ok(v.advert.whFlashAg and v.advert.whFlashAg:IsPlaying() == true, "gold Advertise flash animates")
	local hr, ar, flr = H.rect(v.hero), H.rect(v.advert), H.rect(v.advert.whFlash)
	ok(ar and hr and ar.b >= hr.b and ar.b + ar.h <= hr.b + hr.h, "flashing Advertise pill is inside the compact hero card")
	ok(flr and ar and near(flr.l, ar.l) and near(flr.b, ar.b) and near(flr.w, ar.w) and near(flr.h, ar.h), "gold flash matches in-card Advertise pill")
	-- Reduce motion: static highlight
	W.db.reduceMotion = true
	W.Driver.RefreshNow()
	w:advance(1)
	ok(v.advert.whFlash:IsShown() and not v.advert.whFlashAg:IsPlaying(), "Reduce motion keeps static gold highlight on in-card Advertise")
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

-- Scene writer for tools/living-shots.py (same format as tests/theme/living_phone_shape_test.lua)
local STRATA = { WORLD = 0, BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8, BLIZZARD = 9 }
local LAYER = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4, HIGHLIGHT = 5 }
local function shown(obj) local okv, val = pcall(obj.IsVisible, obj) return okv and val == true end
local function owner(obj) local s = S[obj] return s.kind == "frame" and obj or s.parent end
local function enc(val)
	local t = type(val)
	if t == "number" then return ("%.4f"):format(val) end
	if t == "boolean" then return tostring(val) end
	if t == "string" then return '"' .. val:gsub('[%c"\\]', function(ch) return ("\\u%04x"):format(ch:byte()) end) .. '"' end
	if t == "table" then
		local o = {}
		if #val > 0 or next(val) == nil then
			for i = 1, #val do o[i] = enc(val[i]) end
			return "[" .. table.concat(o, ",") .. "]"
		end
		for k, x in pairs(val) do o[#o + 1] = enc(tostring(k)) .. ":" .. enc(x) end
		return "{" .. table.concat(o, ",") .. "}"
	end
	return "null"
end
local function clipScroll(obj, r)
	local l, b, rr, t = r.l, r.b, r.l + r.w, r.b + r.h
	local p = S[obj].parent
	while p do
		local ps = S[p]
		if ps.clips or ps.otype == "ScrollFrame" then
			local pr = H.rect(p)
			if pr then
				l, b = math.max(l, pr.l), math.max(b, pr.b)
				rr, t = math.min(rr, pr.l + pr.w), math.min(t, pr.b + pr.h)
			end
		end
		p = ps.parent
	end
	if rr <= l or t <= b then return nil end
	return { l = l, b = b, w = rr - l, h = t - b }
end
local function dumpScene(W, client, ph, id)
	local pr = H.rect(ph)
	if not pr then return nil end
	local order = {}
	for i, o in ipairs(client.widgets) do order[o] = i end
	local items = {}
	local crop = { pr.l - 30, pr.b - 30, pr.l + pr.w + 30, pr.b + pr.h + 30 }
	for _, obj in ipairs(client.widgets) do
		local s = S[obj]
		if shown(obj) and (s.otype == "Texture" or (s.otype == "FontString" and type(s.text) == "string" and s.text ~= "")) then
			local raw = H.rect(obj)
			local r = raw and raw.w > 0 and raw.h > 0 and clipScroll(obj, raw) or nil
			if r and r.w > 0 and r.h > 0 and r.l < crop[3] and r.l + r.w > crop[1] and r.b < crop[4] and r.b + r.h > crop[2] then
				local f = owner(obj)
				local z = { STRATA[f:GetFrameStrata()] or 3, f:GetFrameLevel(), order[f] or 0, LAYER[s.layer or "ARTWORK"] or 3, s.sublevel or 0, order[obj] or 0 }
				local a = E.effAlpha(obj)
				if s.otype == "Texture" then
					if type(s.color) == "table" then a = a * (tonumber(s.color[4]) or 1) end
					if type(s.vertex) == "table" then a = a * (tonumber(s.vertex[4]) or 1) end
					items[#items + 1] = { k = "tex", z = z, box = { r.l, r.b, r.l + r.w, r.b + r.h }, a = a,
						path = type(s.texture) == "string" and s.texture or "", color = s.color, vertex = s.vertex,
						blend = s.blend, coord = s.texCoord, rot = tonumber(s.rotation) or 0,
						gradDir = type(s.gradient) == "table" and s.gradient[1] or nil,
						grad = (type(s.gradient) == "table" and (s.gradient[1] == "VERTICAL" or s.gradient[1] == "HORIZONTAL")) and {
							{ s.gradient[2].r, s.gradient[2].g, s.gradient[2].b, s.gradient[2].a or 1 },
							{ s.gradient[3].r, s.gradient[3].g, s.gradient[3].b, s.gradient[3].a or 1 } } or nil }
				else
					local ink = E.inkOf(obj, r) or { l = r.l, b = r.b, r = r.l + r.w, t = r.b + r.h }
					items[#items + 1] = { k = "text", z = z, box = { ink.l, ink.b, ink.r, ink.t }, a = obj:GetEffectiveAlpha(),
						text = s.text, color = s.textColor, size = s.font and s.font.size, font = s.font and s.font.path,
						rect = { r.l, r.b, r.l + r.w, r.b + r.h }, justify = s.justifyH or "CENTER", justifyV = s.justifyV or "MIDDLE",
						wrap = s.wrap ~= false and (s.w ~= nil or #(s.points or {}) >= 2), scale = H.effScale(obj) }
				end
			end
		end
	end
	local wr = H.rect(W.UI.state.win)
	return { skin = id, crop = crop, items = items, win = wr and { wr.l, wr.b, wr.l + wr.w, wr.b + wr.h } or nil }
end

test("drive status compact: Closed, Paused and Open in Small and Large under 2 living skins at Glass 20", function()
	local dir = os.getenv("WUBER_SHOTS_DIR")
	local skins = { "arcane_plasma", "fel_fire" }
	local sizes = { "small", "large" }
	local states = { "closed", "paused", "open" }
	local written = 0
	for _, skin in ipairs(skins) do
		for _, size in ipairs(sizes) do
			for _, st in ipairs(states) do
				local w, d, v = console(size, st ~= "closed", st == "closed" and { shards = 0 } or nil)
				local W = d.W
				W.Theme.SetTheme(skin)
				if type(W.Theme.SetGlass) == "function" then W.Theme.SetGlass(20) end
				if st == "closed" then
					local ch = W.Mod("UI.Driver.State").Char()
					ch.wizard = true
					ch.crew = { { key = "bob", name = "Bob" }, { key = "cat", name = "Cat" } }
					if W.db and W.db.drive then W.db.drive.stats = { rides = 10, copper = 50000 } end
					W.Drive.CrewHere = function() return 1 end
					W.Drive.CrewShort = function() return true end
				elseif st == "paused" then
					pcall(W.Driver.SetPaused, true)
				end
				pcall(W.Driver.RefreshNow)
				w:advance(1)
				local how = skin .. " " .. size .. " " .. st .. ": "
				ok(W.Theme.IsLiving and W.Theme.IsLiving(skin), how .. "is a living skin")
				eq(W.Theme.GlassPercent(), 20, how .. "Glass is 20")
				ok(v ~= nil and v.hero ~= nil and v.slot ~= nil, how .. "compact hero card built")
				eq(v.hero:GetHeight(), 116 + (v.rowExtra or 0), how .. "compact hero height")
				eq(v.slot:GetHeight(), 72, how .. "compact slot height")
				for _, p in ipairs({ v.open, v.pause, v.advert }) do
					ok(p and p:IsShown() and p:GetHeight() >= 32, how .. "in-card Drive pill visible")
				end
				if st == "closed" then
					ok(v.ready and v.ready:IsShown(), how .. "Ready to drive? shown")
					ok(v.ready:GetHeight() <= 145, how .. "Ready to drive? slim (" .. tostring(v.ready:GetHeight()) .. ")")
				end
				if dir then
					local client = S[d.env.UIParent].client
					local ph = W.Mod("UI.Kit").ui.phone
					local scene = dumpScene(W, client, ph, skin)
					if scene then
						local fh = assert(io.open(dir .. "/drive_" .. st .. "_" .. size .. "__" .. skin .. ".json", "w"))
						fh:write(enc(scene))
						fh:close()
						written = written + 1
					end
				end
				eq(#w.errors, 0, how .. "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
				T.clean(w)
			end
		end
	end
	ok(dir == nil or written == 12, "drive compact scenes written: " .. written)
end)

test("drive status compact: long Skip in deDE/ruRU steps aside clock (and fuel if needed) and restores both when Skip hides", function()
	for _, loc in ipairs({ "deDE", "ruRU" }) do
		local w = T.newWorld()
		w:setLocale(loc)
		local d = T.driver(w, T.ANITA, { spot = "Undercity" })
		T.settle(w)
		local W = d.W
		W.Char().welcomed = true
		W.UI.Toggle(true)
		w:advance(2)
		pcall(W.UI.SelectTab, "Drive")
		w:advance(2)
		local ch = W.Mod("UI.Driver.State").Char()
		if ch then ch.welcomed = true end
		pcall(W.Driver.SetOnline, true)
		w:advance(2)
		local v = W.Driver.ui and W.Driver.ui.console
		local how = loc .. ": "
		ok(v and v.clock and v.clock:IsShown(), how .. "Part-time clock starts shown")
		ok(v and v.status and v.status.fuel and v.status.fuel:IsShown(), how .. "shard gauge starts shown")
		local realKind, realTarget = W.Driver.PillKind, W.Drive.SkipTarget
		W.Drive.SkipTarget = function() return { name = "Dan Rider", key = "dan rider", state = "queued" }, "cast" end
		W.Driver.PillKind = function() return "skip" end
		W.Driver.RefreshNow()
		w:advance(1)
		ok(v.skip:IsShown(), how .. "Skip pill is shown")
		-- Skip never overlaps clock or shard gauge when shown
		if v.clock:IsShown() then
			ok(H.rect(v.clock).l + H.rect(v.clock).w <= H.rect(v.skip).l + 0.5, how .. "clock clears Skip")
		end
		if v.status.fuel:IsShown() then
			ok(H.rect(v.status.fuel).l + H.rect(v.status.fuel).w <= H.rect(v.skip).l + 0.5, how .. "shard gauge clears Skip")
		end
		-- Hide Skip again: BOTH clock and shard gauge must come back cleanly
		W.Driver.PillKind, W.Drive.SkipTarget = realKind, realTarget
		W.Driver.RefreshNow()
		w:advance(1)
		ok(not v.skip:IsShown(), how .. "Skip pill hides again")
		ok(v.clock:IsShown(), how .. "Part-time clock comes back after Skip hides")
		ok(v.status.fuel:IsShown(), how .. "shard gauge comes back after Skip hides")
		eq(#w.errors, 0, how .. "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
		T.clean(w)
	end
end)
