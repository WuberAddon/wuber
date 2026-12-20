-- 2.9.1: the Drive tab's status card holds the Drive row, and the card's top band is gone.
-- The maintainer, testing the 2.9.0 RC: "the big button area and the buttons underneath it take up far too much
-- vertical space in the main window". Now one card: the big button's slot at its top, Open / Pause / Advertise as its
-- bottom row (34 tall, 8 apart); the Part-time clock and Skip are on the status line above it. Also the
-- "Checking if riders can see you..." row drew its title and the line under it on top of each other.
-- Wuber/UI/Driver/State.lua (HERO_H, SLOT_H, PILL_H, ROW_IN, the gaps), Build.lua (buildSlot, buildControls, the status
-- line), Draw.lua (drawStatus, drawControls), Reach.lua (paintRow).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local E = assert(loadfile(T.dir .. "/layout/engine.lua"))(H)

-- a Warlock driver with the Drive tab's console up (the welcome skipped, as "Just open the console" does)
local function console(size, open, opts)
	local w = T.newWorld()
	local o = { spot = "Undercity" }
	for k, x in pairs(opts or {}) do o[k] = x end
	local d = T.driver(w, T.ANITA, o)
	T.settle(w)
	local W = d.W
	if size then W.UI.SetSize(size) end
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
				-- (the slot 104: the docked button's two-line title and three-line sub in the long languages, secure_fit_test, and Chinese)
				eq(v.hero:GetHeight(), 148 + extra, how .. "the card with its row (was 146 and a 40 row 12 under it: 198)")
				eq(v.slot:GetHeight(), 104, how .. "the big button's slot (was 112)")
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
	-- the fixed top: was 34 + 10 + 146 + 12 + 40 + 12 = 254
	eq(St.TOP_FIXED, 34 + 6 + 148 + 8, "the fixed top (was 254)")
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
		-- the fill as on main: the look's "white" at 0.12 (15 minutes: the accent)
		d:clickOn(v.clock) d:clickOn(v.clock) d:clickOn(v.clock)
		w:advance(0.5)
		eq(v.clock.fill.colour, "white", how .. "the clock's fill colour, as on main")
		eq(#w.errors, 0, how .. "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
		T.clean(w)
	end
end)

test("drive status compact: Skip takes the take's place at the status line's end, above the card", function()
	local w, d, v = console("medium", true)
	ok(v ~= nil, "the console is up")
	v.skip:Show()
	v.skip.label:SetText("Skip")
	local Build = d.W.Mod("UI.Driver.Build")
	pcall(Build.layStatus, v)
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
	local seen = 0
	for _, loc in ipairs({ "enUS", "deDE", "frFR", "ruRU", "zhCN", "koKR" }) do
		for _, size in ipairs({ "small", "medium", "large" }) do
			local w, d, v = console(size, true, loc ~= "enUS" and { locale = loc, languageOn = true } or nil)
			local how = loc .. " " .. size .. ": "
			local r = v and v.reach
			if r and r:IsShown() and r.key == "joining" or (r and r:IsShown() and r.level == "check") then
				seen = seen + 1
				local tr, cr, rr = H.rect(r.title), H.rect(r.cap), H.rect(r)
				local ti, ci = E.inkOf(r.title, tr), E.inkOf(r.cap, cr)
				ok(ti and ci, how .. "both lines are drawn")
				if ti and ci then
					ok(ti.b >= ci.t - 0.5, ("%sthe title (bottom %.1f) is above the line under it (top %.1f)"):format(how, ti.b, ci.t))
					ok(ci.b >= rr.b - 0.5 and cr.b >= rr.b - 0.5, how .. "the line under it is inside the row")
					local e = H.effScale(r)
					local need = math.ceil(N(d.W.Theme.FitWidth(r.cap, r.cap.wuberText or "")) or 0) > (r.cap:GetWidth() or 0) and 2 or 1
					ok((cr.b + cr.h - rr.b) / e >= need * 11 + 8 - 0.5, how .. "the row has room for the lines the words under the title take (" .. need .. ")")
					ok(ti.t <= rr.b + rr.h + 0.5, how .. "the title is inside the row")
				end
			end
			eq(#w.errors, 0, how .. "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
			T.clean(w)
		end
	end
	ok(seen >= 12, "Checking rows looked at: " .. seen)
end)
