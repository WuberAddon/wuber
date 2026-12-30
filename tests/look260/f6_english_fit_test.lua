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

test("f6 english 4: the text fit known list only shrinks: 32 lines at most, its header says so, and its lines are 2.6.1 work", function()
	-- (2.6.0) the list held 1101 lines before text fit group 6; this is the most it may ever hold again. Never raise it: a fix that
	-- empties lines lowers it in the same pull request.
	local MOST = 32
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

-- (3.0.0) "f6 english 6", the fare's own row under the strip, went with that row: the line stays one line at every width
-- (tests/v3_slots_console/line_test.lua: the ladder at each boundary, and the same line whatever stood before).
