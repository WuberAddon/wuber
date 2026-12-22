-- (2.6.0, text fit group 6: English too, and tidy; design 4597 "Migration plan" row 6) One code path for every language:
-- the kit's fit rule (T.Box, T.Fit's ladder: grow, wrap, one size smaller, report) runs in English as in the other
-- languages; the per-site cures are gone (fs.wuberSpare, UI.FitOrWrap, now the kit's T.FitOrWrap); the text fit known
-- list (tests/locale/fit_known.lua) shrinks to the few lines that need a different layout (2.6.1) and may never grow; tools/check.lua holds two ratchets (hand-built buttons with translated
-- words, typed widths on translated labels) that may only fall. Before this change every test here failed.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local Fit = dofile(T.dir .. "/lib/fit.lua")

local function english()
	local w = T.newWorld()
	local c = w:addClient("Lockale", { spot = "Orgrimmar", class = "MAGE", money = 100000, allowMissing = not T.HAVE_UI })
	T.settle(w)
	return w, c
end
local function host(c, width, height)
	local f = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	f:SetPoint("CENTER", c.env.UIParent, "CENTER", 0, 0)
	f:SetSize(width, height or 120)
	return f
end
local function src(rel) return T.readFile(H.ADDONS.Wuber .. "/" .. rel) or "" end
-- the TOC's Lua files (paths under Wuber/)
local function tocFiles()
	local out = {}
	for l in (src("Wuber.toc") .. "\n"):gmatch("([^\r\n]*)\r?\n") do
		if l:find("%.lua$") then out[#out + 1] = (l:gsub("\\", "/")) end
	end
	return out
end
-- a file's code with its comments taken out (a word named in a comment is no use of it)
local function codeOf(text)
	return (text:gsub("%-%-%[(=*)%[.-%]%1%]", ""):gsub("%-%-[^\n]*", ""))
end

test("f6 english 1: in English a 90x28 pill whose words need more grows to hold them, and short words keep 90", function()
	local w, c = english()
	local Th = c.W.Theme
	eq(c.W.Locale.Code(), "enUS", "the client shows English")
	local q = Th.Pill(host(c, 328), "Skip tips", "dark", 90, 28)
	q:SetPoint("RIGHT", q:GetParent(), "RIGHT", -12, 0)
	w:advance(0.1)
	eq(q:GetWidth(), 90, "words that fit: 90 as given")
	local p = Th.Pill(host(c, 328), "Skip the tips for drivers", "dark", 90, 28)
	p:SetPoint("RIGHT", p:GetParent(), "RIGHT", -12, 0)
	w:advance(0.1)
	ok(p:GetWidth() > 90, "longer words: the pill grew from 90: " .. tostring(p:GetWidth()))
	ok(p.label:IsTruncated() ~= true, "the words are whole")
	Fit.expect(T, c, p:GetParent(), { kinds = { "inside", "truncated" } })
	eq(p:GetHeight(), 28, "one line, the height it was given")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("f6 english 2: T.FitOrWrap: one line a step smaller while that holds, two lines only when still cut, refitted at each SetText", function()
	local w, c = english()
	local Th = c.W.Theme
	eq(type(Th.FitOrWrap), "function", "the kit has T.FitOrWrap")
	eq(c.W.UI.FitOrWrap, nil, "UI.FitOrWrap is gone (the kit's now)")
	if type(Th.FitOrWrap) ~= "function" then T.clean(w) return end
	local h = host(c, 400)
	local fs = Th.Text(h, "body", "white", "LEFT", "medium")
	fs:SetPoint("TOPLEFT", h, "TOPLEFT", 0, 0)
	fs:SetWidth(120)
	Th.FitOrWrap(fs)
	fs:SetText("Orgrimmar")
	eq(fs.wuberWrapped, false, "short words: one line")
	eq(fs.wuberPx, fs.wuberBase, "at full size")
	-- a few letters too long for one line at full size: one line, a step smaller
	local base = fs.wuberBase
	local function need(t, px) return Th.MeasureText(t, px, fs.wuberWeight) end
	local mid = "Feathermoon Strong"
	if need(mid, base) <= 120 then mid = mid .. "hold" end
	fs:SetText(mid)
	ok(need(mid, base) > 120, "setup: too long for one line at full size")
	if need(mid, fs.wuberPx) <= 120 then
		eq(fs.wuberWrapped, false, "one line at a smaller size")
		ok(fs.wuberPx < base, "a step smaller: " .. tostring(fs.wuberPx))
	end
	-- far too long for one line at any size: two lines (no SetText-time call needed: the label refits by itself)
	fs:SetText("Feathermoon Stronghold, Feralas, the far south-west of Kalimdor")
	eq(fs.wuberWrapped, true, "very long words: two lines")
	-- and back to short words: one line, full size
	fs:SetText("Orgrimmar")
	eq(fs.wuberWrapped, false, "short again: one line")
	eq(fs.wuberPx, base, "short again: full size")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("f6 english 3: no per-site cure is left in Wuber/: no wuberSpare, no UI.FitOrWrap, no English guard in the kit", function()
	local bad = {}
	for _, p in ipairs(tocFiles()) do
		local text = codeOf(src(p))
		if text:find("wuberSpare", 1, true) then bad[#bad + 1] = p .. ": wuberSpare" end
		if text:find("UI%.FitOrWrap") then bad[#bad + 1] = p .. ": UI.FitOrWrap" end
		if p:find("^Theme/") and text:find("Locale%.Active") then bad[#bad + 1] = p .. ": a W.Locale.Active() branch in the kit" end
	end
	eq(#bad, 0, table.concat(bad, "\n  "))
end)

test("f6 english 4: the text fit known list only shrinks: 93 lines at most, its header says so, and its lines are 2.6.1 work", function()
	-- (2.6.0) the list held 1101 lines before text fit group 6; this is the most it may ever hold again. Never raise it: a fix that
	-- empties lines lowers it in the same pull request.
	local MOST = 93
	local K = dofile(H.root .. "/tests/locale/fit_known.lua")
	local n = 0
	for _, part in ipairs({ "sweep", "slots" }) do
		for _, keys in pairs(K[part] or {}) do
			for _ in pairs(keys) do n = n + 1 end
		end
	end
	ok(n <= MOST, "the known list holds " .. n .. " lines, the most it may hold is " .. MOST .. " (it only shrinks)")
	local head = (T.readFile(H.root .. "/tests/locale/fit_known.lua") or ""):sub(1, 1200)
	ok(head:find("ONLY SHRINKS", 1, true) ~= nil, "the header says the list only shrinks")
	ok(head:find("2.6.1", 1, true) ~= nil, "the header says its lines are 2.6.1 work")
end)

test("f6 english 5: tools/check.lua's text fit ratchets hold today's counts and fail on a new hand-built button or typed width", function()
	local C = assert(loadfile(H.root .. "/tools/check.lua"))("--lib")
	eq(type(C.scanFitRatchet), "function", "C.scanFitRatchet")
	eq(type(C.checkFitRatchet), "function", "C.checkFitRatchet")
	if type(C.scanFitRatchet) ~= "function" then return end
	local fails = C.checkFitRatchet(H.root)
	eq(#fails, 0, "the counts equal tools/fit-ratchet.txt:\n  " .. table.concat(fails, "\n  "))
	-- a new hand-built button with translated words, and a typed width on a translated label, each count one
	local h, t = C.scanFitRatchet(table.concat({
		'local b = CreateFrame("Button", nil, parent)',
		'b.label = T.Text(b, "body", "white")',
		'b.label:SetText(W.L["Skip"])',
		'local note = T.Text(parent, "caption", "muted")',
		'note:SetWidth(120)',
		'note:SetText(W.L["Drivers come to you"])',
		'local x = T.Text(parent, "caption", "muted")',
		'x:SetWidth(120)',
		'x:SetText(name)',
	}, "\n"))
	eq(h, 1, "one hand-built button")
	eq(t, 1, "one typed width on a translated label (not the one showing a name)")
	-- a comment naming either counts nothing
	local h2, t2 = C.scanFitRatchet('-- CreateFrame("Button") W.L["x"]\n-- note:SetWidth(120) note:SetText(W.L["y"])')
	eq(h2 + t2, 0, "comments count nothing")
end)

-- (review of the pull request) the fare's own row under the strip (State.lua layStatus) is planned once a paint from the words'
-- widths alone (planStatus; tests/look260/f6_status_plan_test.lua has the plan's own tests): at the width where it moves and a
-- pixel each side, in English and German, a pass returns, moves the row at most once, and a second pass leaves the row where
-- the first put it. A fresh strip here is one with no plan from a paint before (v.statusPlan).
local function ownRow(v) return v.statusPlan ~= nil and v.statusPlan.fareRow == true end
local function statusClient(locale)
	local w = T.newWorld()
	local opts = { spot = "Ratchet", class = "WARLOCK", shards = 20 }
	if locale then opts.locale, opts.languageOn = locale, true end
	local c = w:addClient("Anita", opts)
	T.openDrive(c)
	c.W.UI.ShowDrive("console")
	w:advance(2)
	return w, c, c.W.Driver.ui.console
end

for _, locale in ipairs({ false, "deDE" }) do
	local name = locale or "enUS"
	test("f6 english 6: the strip's fare row is decided once a pass and does not flip at the boundary width or a pixel each side (" .. name .. ")", function()
		local w, c, v = statusClient(locale)
		local W = c.W
		local layStatus = W.Mod("UI.Driver.Build").layStatus
		eq(type(layStatus), "function", "Build.layStatus is shared")
		ok(v and v.status and v.status.fuel and v.fare and v.fare.text, "the strip, its shard count and its fare are built")
		if type(layStatus) ~= "function" or not (v and v.status and v.status.fuel and v.fare) then T.clean(w) return end
		local fuel, fare = v.status.fuel, v.fare
		-- (2.9.1) the Part-time clock is on this line now; this test is about the fare's row alone, at the room it was sized
		-- for, so the clock is put away (drive_status_compact_291_test has the clock's own place on the line)
		if v.clock then v.clock:Hide() end
		-- no refresh between looks: the fare's words are the long ones set here, the room is the shard count's width (1 px a step)
		local place = "Feathermoon Stronghold"
		fare.text:SetText(W.Lf("%s to %s", "50s", place))
		local moves = 0
		local orig = fare.ClearAllPoints
		fare.ClearAllPoints = function(self, ...) moves = moves + 1 return orig(self, ...) end
		local function look(fuelW)
			fuel.w = fuelW
			moves = 0
			local done, err = pcall(layStatus, v)
			local first, firstMoves = ownRow(v), moves
			moves = 0
			local done2, err2 = pcall(layStatus, v)
			return done and done2, tostring(err or err2 or ""), first, ownRow(v), firstMoves, moves
		end
		local function check(fuelW, where)
			local done, err, first, second, m1, m2 = look(fuelW)
			ok(done, where .. " fuel " .. fuelW .. ": the layout returned (" .. err .. ")")
			eq(second, first, where .. " fuel " .. fuelW .. ": the fare row after the second pass is the one after the first")
			ok(m1 <= 1, where .. " fuel " .. fuelW .. ": the first pass placed the fare " .. m1 .. " times")
			ok(m2 <= 1, where .. " fuel " .. fuelW .. ": the second pass placed the fare " .. m2 .. " times")
			return first
		end
		-- the width at which a fresh strip first sends the fare to its own row
		local boundary
		for width = 0, 320 do
			v.statusPlan = nil
			local done, _, first = look(width)
			if done and first then boundary = width break end
		end
		ok(boundary ~= nil, name .. ": setup: the long fare needs a row of its own at some shard width")
		if boundary then
			-- a pixel each side, from a fresh strip and walking along (up, down, up) without resetting it
			for _, width in ipairs({ boundary - 1, boundary, boundary + 1 }) do
				v.statusPlan = nil
				check(width, name .. " fresh")
			end
			-- the row is a matter of the width alone: walking back and forth, each width has the row it had fresh
			local want = { [boundary - 1] = false, [boundary] = true, [boundary + 1] = true }
			for _, width in ipairs({ boundary - 1, boundary, boundary + 1, boundary, boundary - 1, boundary, boundary + 1 }) do
				eq(check(width, name .. " walking"), want[width], name .. " walking, fuel " .. width .. ": the row a fresh strip has at this width, whichever way it was reached")
			end
			-- a sweep over every width, up and then down, never changes the row more than once each way
			v.statusPlan = nil
			local function sweep(from, to, step)
				local last, changes = ownRow(v), 0
				for width = from, to, step do
					local row = check(width, name .. " sweep")
					if row ~= last then changes = changes + 1 last = row end
				end
				return changes
			end
			local up = sweep(0, boundary + 40, 1)
			local down = sweep(boundary + 40, 0, -1)
			ok(up <= 1, name .. ": widening the row's load changed the fare row " .. up .. " times")
			ok(down <= 1, name .. ": narrowing it changed the fare row " .. down .. " times")
		end
		fare.ClearAllPoints = orig
		T.clean(w)
	end)
end
