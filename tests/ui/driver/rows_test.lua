-- Tests of UI.Driver.Rows (round 13, agent B: a reviewer's in-game screenshot findings). Loaded by
-- tests/run.lua with its helper table T. What a queue row says: waits read as a clock ("0:30"),
-- never like a price ("30s" looked like 30 silver next to "owes 50s" and on free raid summons).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function driver()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	return w, a, a.W
end

test("ui.driver.rows: I17 waits read as a stopwatch (0:30, 1:10, 12 min), never like silver (30s)", function()
	local w, a, W = driver()
	local D = W.Driver
	local t = 10000
	local _, r1 = D.DescribeRaid({ name = "Dan Rider", asked = t - 30, state = "queued", tries = 0 }, t)
	eq(r1, "0:30", "a raider who asked 30 s ago")
	local _, r2 = D.DescribeRaid({ name = "Gus Hill", asked = t - 70, state = "queued", tries = 1 }, t)
	eq(r2, "1:10", "70 s")
	local _, r3 = D.DescribeRaid({ name = "Ivy Moss", asked = t - 5, state = "summoning", claimedBy = W.myKey }, t)
	eq(r3, "0:05", "5 s, two digits")
	local _, q1 = D.Describe({ name = "Eve Night", state = "queued", at = t - 725 }, t)
	eq(q1, "12 min", "a queued rider: 12 min 5 s (from 10 min, minutes: 12:05 looked like a time of day)")
	local _, q4 = D.Describe({ name = "Eve Night", state = "queued", at = t - 245 }, t)
	eq(q4, "4:05", "4 min 5 s")
	local _, q2 = D.Describe({ name = "Eve Night", state = "invited", invitedAt = t - 50 }, t)
	eq(q2, "0:50", "invited 50 s ago")
	local _, q3 = D.Describe({ name = "Eve Night", state = "waiting", endAt = t - 9 }, t)
	eq(q3, "0:09", "the summon window")
	for _, x in ipairs({ r1, r2, r3, q1, q2, q3, q4 }) do ok(not x:find("%ds$"), x .. " has no s for seconds") end
	T.clean(w)
end)


-- a lead's row: '"Any summons to loch modan?" · in...' was cut (the lab: width 219). The words
-- fit at every row width, the whole quote or a shorter form, never cut
test("ui.driver.rows: P2 a lead's chat line fits its row at every width, never cut", function()
	local w, a, W = driver()
	local D, H = W.Driver, T.H
	local parent = a.env.CreateFrame("Frame", nil, a.env.UIParent)
	parent:SetSize(400, 200)
	parent:SetPoint("CENTER")
	parent:Show()
	local msgs = { "Any summons to loch modan?", "LF summon to Orgrimmar please, anyone around? paying well" }
	local shown = {}
	for _, wdt in ipairs({ 340, 284, 260, 240 }) do
		for _, msg in ipairs(msgs) do
			for _, src in ipairs({ "public", "whisper" }) do
				local r = D.Row(parent, wdt)
				r:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
				local c = { name = "Zep Ashrender", state = "lead", source = src, msg = msg, at = 1000 }
				D.PaintRow(r, c, 1000)
				local text = r.what:GetText() or ""
				local where = wdt .. " " .. src .. " " .. msg .. ": " .. text
				ok(H.truncation(r.what) == nil, "not cut at " .. where)
				ok(not r.what:IsTruncated(), "the game says not cut at " .. where)
				ok(not text:find("...", 1, true), "no dots at " .. where)
				local quoted = text:match('"(.*)"')
				ok(quoted == nil or quoted == msg, "a quote is the whole line, never a part: " .. where)
				shown[wdt .. src .. msg] = text
				r:Hide()
			end
		end
	end
	-- (lead age: the right-hand age takes width on the row, so the console row shows the whole quote without " · in chat", and the mini console falls back to "asked for Loch Modan")
	eq(shown["340public" .. msgs[1]], ' · "Any summons to loch modan?"', "the console row: the whole quote (right-hand age takes the rest of the width)")
	eq(shown["284public" .. msgs[1]], " · asked for Loch Modan", "the mini console: falls back to the place when the age takes right-hand width")
	eq(shown["260public" .. msgs[2]], " · asked in chat", "a long line: falls back to asked in chat when age takes right-hand width")
	eq(shown["240public" .. msgs[2]], " · asked in chat", "the narrowest: falls back to asked in chat when age takes right-hand width")
	T.clean(w)
end)

test("ui.driver.rows: lead-age shows queued stopwatch format (0:47, 2:47) and covers busy/wantsPrice/nil-at", function()
	local w, a, W = driver()
	local D = W.Driver
	local t = 10000
	local _, q47 = D.Describe({ name = "Eve Night", state = "queued", at = t - 47 }, t)
	local _, q167 = D.Describe({ name = "Eve Night", state = "queued", at = t - 47 }, t + 120)
	eq(q47, "0:47", "queued 47 s ago format")
	eq(q167, "2:47", "queued 2 min later format")

	local lead = { name = "Zep Ashrender", state = "lead", source = "public", msg = "summon uc?", at = t - 47 }
	local w47, r47 = D.Describe(lead, t)
	eq(w47, '"summon uc?"', "lead text")
	eq(r47, q47, "lead heard 47 s ago matches queued seconds format")

	local _, r167 = D.Describe(lead, t + 120)
	eq(r167, q167, "lead 2 min later matches queued minute format")

	local wEmpty, rEmpty = D.Describe({ name = "Zep Ashrender", state = "lead", source = "public", msg = "", at = t - 47 }, t)
	eq(wEmpty, W.L["asked in chat"], "empty msg falls back to asked in chat")
	eq(rEmpty, q47, "empty msg lead still shows age")

	local wBusy, rBusy = D.Describe({ name = "Zep Ashrender", state = "lead", busy = true, at = t - 47 }, t)
	eq(wBusy, W.L["already in a group"], "busy lead text")
	eq(rBusy, q47, "busy lead shows age")

	local wPrice0, rPrice0 = D.Describe({ name = "Zep Ashrender", state = "lead", wantsPrice = true, priceTold = false, at = t - 47 }, t)
	eq(wPrice0, W.L["asks the price"], "wantsPrice unanswered text")
	eq(rPrice0, q47, "wantsPrice unanswered shows age")

	local wPrice1, rPrice1 = D.Describe({ name = "Zep Ashrender", state = "lead", wantsPrice = true, priceTold = true, at = t - 47 }, t)
	eq(wPrice1, W.L["asked the price - answered"], "wantsPrice answered text")
	eq(rPrice1, q47, "wantsPrice answered shows age")

	local _, rNilAt = D.Describe({ name = "Zep Ashrender", state = "lead", msg = "hi" }, t)
	eq(rNilAt, "0:00", "nil c.at falls back to 0:00")
	T.clean(w)
end)

test("ui.driver.rows: lead-age repeated line keeps c.at inside DR.LEAD_AGAIN and resets it after", function()
	local w, a, W = driver()
	local DR, D = W.Drive, W.Driver
	local t0 = a.env.GetTime()
	local c = DR.Lead("Zep Ashrender", "summon uc?", "public")
	ok(c ~= nil, "lead created")
	eq(c.at, t0, "initial c.at recorded")

	w:advance(10)
	local c1 = DR.Lead("Zep Ashrender", "summon uc pls?", "public")
	eq(c1, c, "same lead entry reused within DR.LEAD_AGAIN")
	eq(c.at, t0, "repeated line within DR.LEAD_AGAIN does not reset c.at")
	eq(c.msg, "summon uc pls?", "repeated line updates c.msg")
	local _, right10 = D.Describe(c, a.env.GetTime())
	eq(right10, "0:10", "age reflects original first-heard time inside DR.LEAD_AGAIN")

	w:advance(37)
	local t47 = a.env.GetTime()
	local c2 = DR.Lead("Zep Ashrender", "anyone in uc for summon?", "public")
	eq(c2, c, "same lead entry reused after DR.LEAD_AGAIN")
	eq(c.at, t47, "repeated line after DR.LEAD_AGAIN resets c.at")
	eq(c.msg, "anyone in uc for summon?", "repeated line updates c.msg")

	local _, right = D.Describe(c, a.env.GetTime())
	eq(right, "0:00", "age resets to 0:00 after re-ask")

	local parent = a.env.CreateFrame("Frame", nil, a.env.UIParent)
	parent:SetSize(400, 100)
	parent:Show()
	local r = D.Row(parent, 340)
	D.PaintRow(r, c, a.env.GetTime())
	eq(r.right:GetText(), "0:00", "painted row shows 0:00 on right")
	T.clean(w)
end)

test("ui.driver.rows: lead-age fits beside longest lead text in console and mini (enGB and deDE)", function()
	for _, loc in ipairs({ "enGB", "deDE" }) do
		local w = T.newWorld({ locale = loc })
		local a = T.driver(w, T.ANITA, { spot = "Undercity" })
		w:advance(15)
		local W = a.W
		local D, H = W.Driver, T.H
		local parent = a.env.CreateFrame("Frame", nil, a.env.UIParent)
		parent:SetSize(400, 200)
		parent:SetPoint("CENTER")
		parent:Show()
		local longMsg = "LF summon to Eastern Plaguelands / Light's Hope Chapel please, anyone around right now?"
		for _, wdt in ipairs({ 340, 284 }) do
			local r = D.Row(parent, wdt)
			r:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
			local c = { name = "Zep Ashrender", state = "lead", source = "public", msg = longMsg, at = 1000 }
			D.PaintRow(r, c, 1167)
			eq(r.right:GetText(), "2:47", loc .. " wdt=" .. wdt .. " right shows age")
			ok(H.truncation(r.what) == nil and not r.what:IsTruncated(), loc .. " wdt=" .. wdt .. " what not cut")
			ok(H.truncation(r.right) == nil and not r.right:IsTruncated(), loc .. " wdt=" .. wdt .. " right not cut")
			r:Hide()
		end
		T.clean(w)
	end
end)

test("ui.driver.rows whole names small: Block toast and 'heard by' show full name without realm and mask when Streaming is on", function()
	local w, a, W = driver()
	local D, DR = W.Driver, W.Drive
	local lastToast
	local origToast = W.UI.Toast
	W.UI.Toast = function(msg, kind, onClick)
		lastToast = msg
		if origToast then return origToast(msg, kind, onClick) end
	end
	local origBlack, origWhoIs = DR.Blacklist, DR.WhoIs
	DR.Blacklist = function() return "dan rider" end
	DR.WhoIs = function(k)
		if k == "mia helper" then return "Mia Helper-Nordanaar" end
		return origWhoIs and origWhoIs(k) or nil
	end

	-- 1) Block toast via D.RowAction(c, "block")
	local c = { name = "Dan Rider-Nordanaar", key = "dan rider", state = "joined" }
	DR.customers = DR.customers or {}
	DR.customers[c.key] = c
	W.db.streamHide = false
	lastToast = nil
	ok(D.RowAction(c, "block"), "RowAction block succeeds")
	eq(lastToast, "Dan Rider won't be served again. Undo it in Blocked.", "Rows block toast shows full character name without realm")

	W.db.streamHide = true
	lastToast = nil
	ok(D.RowAction(c, "block"), "RowAction block succeeds with streamHide on")
	local expectedRider = W.ShowName("Dan Rider-Nordanaar", "rider", "full")
	eq(lastToast, expectedRider .. " won't be served again. Undo it in Blocked.", "Rows block toast masks name when Streaming is on")
	ok(not tostring(lastToast):find("Dan", 1, true) and not tostring(lastToast):find("Rider-Nordanaar", 1, true), "Rows block toast leaks no real name when Streaming is on")

	-- 2) 'heard by' on rider row
	local parent = a.env.CreateFrame("Frame", nil, a.env.UIParent)
	parent:SetSize(400, 200)
	parent:SetPoint("CENTER")
	parent:Show()
	local row = D.Row(parent, 340)
	row:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
	local relayed = { name = "Zep Ashrender", key = "zep ashrender", state = "queued", source = "relay", heardVia = "mia helper", at = 955 }

	W.db.streamHide = false
	D.PaintRow(row, relayed, 1000)
	local shown = (row.what:GetText() or "") .. " | " .. ((row.heard and row.heard:IsShown() and row.heard.label and row.heard.label:GetText()) or "")
	ok(shown:find("heard by Mia Helper", 1, true) ~= nil, "heard by shows full crew name without realm: " .. shown)
	ok(not shown:find("Nordanaar", 1, true), "heard by strips realm tail: " .. shown)

	W.db.streamHide = true
	D.PaintRow(row, relayed, 1000)
	local shownS = (row.what:GetText() or "") .. " | " .. ((row.heard and row.heard:IsShown() and row.heard.label and row.heard.label:GetText()) or "")
	local expectedCrew = W.ShowName("Mia Helper-Nordanaar", "driver", "full")
	ok(shownS:find("heard by " .. expectedCrew, 1, true) ~= nil, "heard by masks via W.ShowName when Streaming is on: " .. shownS)
	ok(not shownS:find("Mia", 1, true) and not shownS:find("Helper", 1, true), "heard by leaks no real crew name when Streaming is on: " .. shownS)

	DR.Blacklist, DR.WhoIs = origBlack, origWhoIs
	T.clean(w)
end)

test("ui.driver.rows row cache: skips widget writes on 10 unchanged redraws and repaints on state/width/theme/font/scale change", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W = a.W
	local D, DR, Theme = W.Driver, W.Drive, W.Theme
	local t0 = a.env.GetTime()
	local cs = {
		{ name = "Dan Rider", key = "dan rider", state = "queued", source = "wuber", at = t0 - 10, price = 5000, paid = 0 },
		{ name = "Eve Night", key = "eve night", state = "joined", source = "wuber", at = t0 - 20, price = 5000, paid = 0 },
		{ name = "Gus Hill", key = "gus hill", state = "arrived", source = "wuber", at = t0 - 30, price = 5000, paid = 0 },
		{ name = "Ivy Moss", key = "ivy moss", state = "lead", source = "whisper", msg = "summon please", at = t0 - 40, price = 5000, paid = 0 },
		{ name = "Leo Vance", key = "leo vance", state = "paid", source = "wuber", at = t0 - 50, price = 5000, paid = 5000 },
	}
	DR.Sorted = function() return cs end
	DR.LeftEarlyList = function() return {} end
	DR.customers = {}
	for _, c in ipairs(cs) do DR.customers[c.key] = c end
	DR.IsOpen = function() return true end
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(1)
	D.RefreshNow()

	local rows = D.ui and D.ui.console and D.ui.console.rows or {}
	eq(#rows >= 5, true, "5 rows created")

	local counts = { SetText = 0, SetWidth = 0, SetPoint = 0, SetVertexColor = 0, Show = 0, Hide = 0 }
	local total = 0
	local hooked = {}
	local function hookWidget(obj)
		if type(obj) ~= "table" or hooked[obj] then return end
		hooked[obj] = true
		for _, m in ipairs({ "SetText", "SetWidth", "SetPoint", "SetVertexColor", "Show", "Hide" }) do
			local orig = obj[m]
			if type(orig) == "function" then
				obj[m] = function(self, ...)
					counts[m] = counts[m] + 1
					total = total + 1
					return orig(self, ...)
				end
			end
		end
		if type(obj.GetRegions) == "function" then
			for _, reg in ipairs({ obj:GetRegions() }) do hookWidget(reg) end
		end
		if type(obj.GetChildren) == "function" then
			for _, ch in ipairs({ obj:GetChildren() }) do hookWidget(ch) end
		end
	end
	for i = 1, 5 do hookWidget(rows[i]) end

	local function resetCounts()
		for k in pairs(counts) do counts[k] = 0 end
		total = 0
	end

	-- 10 unchanged redraws: 0 widget calls
	resetCounts()
	for _ = 1, 10 do D.RefreshNow() end
	eq(total, 0, ("0 widget calls on 10 unchanged redraws (SetText=%d SetWidth=%d SetPoint=%d SetVertexColor=%d Show=%d Hide=%d)"):format(
		counts.SetText, counts.SetWidth, counts.SetPoint, counts.SetVertexColor, counts.Show, counts.Hide))

	-- State change -> immediate repaint
	resetCounts()
	cs[1].state = "joined"
	D.RefreshNow()
	ok(total > 0, "state change triggers repaint")
	ok(rows[1].what:GetText():find("ready to summon", 1, true) ~= nil, "state change updates row text")

	-- Width change -> immediate repaint
	resetCounts()
	rows[2]:SetWidth(250)
	resetCounts()
	D.RefreshNow()
	ok(total > 0, "width change triggers repaint")

	-- Theme change -> immediate repaint
	resetCounts()
	Theme.ApplyTheme(Theme.ThemeId(), true)
	D.RefreshNow()
	ok(total > 0, "theme change triggers repaint")

	-- Font/text refresh -> immediate repaint
	resetCounts()
	W.Fire("FONT_READY")
	D.RefreshNow()
	ok(total > 0, "FONT_READY triggers repaint")

	-- Scale change -> immediate repaint
	resetCounts()
	a:fire("UI_SCALE_CHANGED")
	D.RefreshNow()
	ok(total > 0, "UI_SCALE_CHANGED triggers repaint")

	T.clean(w)
end)
