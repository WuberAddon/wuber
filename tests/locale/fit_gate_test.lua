-- The text fit gate (tools/layout-check.lua's languages pass with its margin and known list, tests/locale/fit_known.lua) and the
-- two checker rules it needs, on small made-up screens and tables (seconds; the sweep itself runs in tools/pr-checks.sh and the
-- hosted workflow when Wuber/Theme, Wuber/UI or Wuber/Locales changed):
--   * the known list: a listed problem is known while it fails; a listed line that no longer fails is reported "now fits: take it
--     off the list"; a moved source line still counts and names its new key; the list's own shape
--   * the margin: 8% wider for the five Latin languages (the real Inter), 15% for ruRU koKR zhCN zhTW (stand-in fonts)
--   * kind "pill": a label held by ONE anchor point on its own button (no second edge: it never wraps or cuts) that runs past
--     the button is a problem, whatever the point (the deDE Skip pill, "Überspringen" on 58 px); two anchors or a label hung
--     beside the button on purpose are not
--   * kind "type" does not fire for the font Core/Locale.lua's W.Locale.font gives a language, at its sizes (the theme's
--     seven times 1.12), and still fires for another file or size
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local S = H.state
local root = H.root

local FitKnown = assert(loadfile(root .. "/tools/layout-check.lua"))("--fit-lib")
local E = assert(loadfile(root .. "/tests/layout/engine.lua"))(H)
local Type = dofile(root .. "/tests/layout/type.lua")
local NINE = { "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }

test("text fit gate: a known line passes while it fails, fails as 'now fits' once it passes, and follows a moved source line", function()
	eq(FitKnown.where('Confirm.lua:247(Tokens.lua) headline "Nach Undercity beschwören"'), "Confirm.lua:247(Tokens.lua) headline", "the words are not part of the key")
	eq(FitKnown.where("Build.lua:633(Forms.lua) rows.5"), "Build.lua:633(Forms.lua) rows.#", "a row's number is not part of the key")
	eq(FitKnown.where('"Best: 19:00-22:00"'), '"Best: 19:00-22:00"', "a problem named only by its words (tofu, type) keeps them")
	local list = { deDE = {
		["confirm/folded | Confirm.lua:247(Tokens.lua) headline | under"] = "the title runs under its card",
		["trips/unfolded | Trips.lua:160(Tokens.lua) name | cut"] = "Weltenwanderer",
	} }
	local J = FitKnown.judge(list)
	eq(J.match("deDE", "confirm/folded", 'Confirm.lua:247(Tokens.lua) headline "Nach Undercity beschwören"', "under"), "the title runs under its card", "a listed problem is known")
	eq(J.match("deDE", "confirm/folded", 'Confirm.lua:247(Tokens.lua) headline "x"', "cut"), nil, "another kind on the same label is not")
	eq(J.match("frFR", "confirm/folded", 'Confirm.lua:247(Tokens.lua) headline "x"', "under"), nil, "another language is not")
	eq(J.match("deDE", "confirm/unfolded", 'Confirm.lua:247(Tokens.lua) headline "x"', "under"), nil, "another shot is not")
	local stale = J.stale({ deDE = true })
	eq(#stale, 1, "the line not seen in a language that ran")
	eq(stale[1].key, "trips/unfolded | Trips.lua:160(Tokens.lua) name | cut", "the stale line")
	eq(#J.stale({ frFR = true }), 0, "a language that did not run judges no line")
	eq(#J.stale({ deDE = true }, function(shot) return shot:find("^confirm") ~= nil end), 0, "a shot that did not run (--screen) judges no line")
	ok(FitKnown.NOW_FITS:find("now fits: take it off the list", 1, true), "the message")
	-- the label's code moved down two lines: still known, and the new key is given
	local J2 = FitKnown.judge(list)
	local why, now = J2.match("deDE", "trips/unfolded", 'Trips.lua:162(Tokens.lua) name "Weltenwanderer"', "cut")
	eq(why, "Weltenwanderer", "a moved line still counts")
	eq(now, "trips/unfolded | Trips.lua:162(Tokens.lua) name | cut", "and names the key to write")
end)

test("text fit gate: the margin is 8% for the Latin languages and 15% for the stand-in fonts, for all nine", function()
	for _, loc in ipairs(NINE) do
		local want = (loc == "ruRU" or loc == "koKR" or loc == "zhCN" or loc == "zhTW") and 15 or 8
		eq(FitKnown.STRETCH[loc], want, loc .. " margin")
	end
end)

test("text fit gate: the known list is keyed by language, shot, source line and kind (sweep) or by file and key (slots), each with a reason", function()
	local K = dofile(root .. "/tests/locale/fit_known.lua")
	ok(type(K) == "table" and type(K.sweep) == "table" and type(K.slots) == "table", "sweep and slots tables")
	local isLoc = {}
	for _, l in ipairs(NINE) do isLoc[l] = true end
	local bad = {}
	for loc, keys in pairs(K.sweep) do
		if not isLoc[loc] then bad[#bad + 1] = "sweep: not one of the nine: " .. tostring(loc) end
		for k, why in pairs(keys) do
			local shot, where, kind = tostring(k):match("^([%w_/]+) | (.-) | ([%a%-]+)$")
			-- (a problem named only by its words, kinds tofu and type, keeps them: it has no source line)
			local wordsOnly = where and where:sub(1, 1) == '"'
			if not (shot and (where:find("%.lua") or wordsOnly)) then bad[#bad + 1] = "sweep " .. loc .. ": not <shot> | <source line> | <kind>: " .. tostring(k) end
			if where and not wordsOnly and where:find('"', 1, true) then bad[#bad + 1] = "sweep " .. loc .. ": words in the key: " .. k end
			if type(why) ~= "string" or why == "" then bad[#bad + 1] = "sweep " .. loc .. ": no reason: " .. tostring(k) end
		end
	end
	for loc, keys in pairs(K.slots) do
		if not isLoc[loc] then bad[#bad + 1] = "slots: not one of the nine: " .. tostring(loc) end
		for k, why in pairs(keys) do
			if not tostring(k):match("^[%w_/]+%.lua | .+$") then bad[#bad + 1] = "slots " .. loc .. ": not <file> | <key>: " .. tostring(k) end
			if type(why) ~= "string" or why == "" then bad[#bad + 1] = "slots " .. loc .. ": no reason: " .. tostring(k) end
		end
	end
	eq(#bad, 0, "fit_known.lua:\n  " .. table.concat(bad, "\n  "))
end)

-- a client with no addon; frames made here are Wuber's (the engine checks only Wuber's)
local function screen()
	local w = T.newWorld()
	local c = w:addClient("Fit Gate", { spot = "Orgrimmar", class = "MAGE", addons = {}, allowMissing = true, screenW = 1000, screenH = 800 })
	local env = c.env
	local function frame(kind, parent, x, y, wd, ht)
		local f = env.CreateFrame(kind, nil, parent or env.UIParent)
		f:SetPoint("BOTTOMLEFT", parent or env.UIParent, "BOTTOMLEFT", x, y)
		f:SetSize(wd, ht)
		S[f].lcTag = "Wuber"
		local t = f:CreateTexture(nil, "BACKGROUND")
		t:SetAllPoints(f)
		t:SetColorTexture(0.1, 0.1, 0.1, 1)
		return f
	end
	local function label(button, s)
		local fs = button:CreateFontString(nil, "OVERLAY")
		fs:SetFont("Fonts\\FRIZQT__.TTF", 12)
		fs:SetText(s)
		return fs
	end
	return w, c, frame, label
end
local function pills(out)
	local n, all = 0, {}
	for _, h in ipairs(out) do
		all[#all + 1] = h.kind .. ": " .. h.what .. " " .. h.detail
		if h.kind == "pill" then n = n + 1 end
	end
	return n, table.concat(all, "\n  ")
end

test("text fit gate: a label on ONE anchor point of its button that runs past it is a problem (kind pill), whatever the point", function()
	for _, pt in ipairs({ "CENTER", "LEFT", "RIGHT" }) do
		local w, c, frame, label = screen()
		local win = frame("Frame", nil, 100, 100, 400, 300)
		local b = frame("Button", win, 200, 200, 58, 26)
		local fs = label(b, "Überspringen und blockieren")
		fs:SetPoint(pt, b, pt, 0, 0)
		local n, all = pills(E.check(c))
		ok(n >= 1, pt .. ": the word past its button is a pill problem; got:\n  " .. all)
		if T.clean then T.clean(w) end
	end
end)

test("text fit gate: a label held by two anchors, or hung beside its button, is not a pill problem; a word inside is not either", function()
	local w, c, frame, label = screen()
	local win = frame("Frame", nil, 100, 100, 400, 300)
	local b1 = frame("Button", win, 20, 200, 58, 26)
	local fs1 = label(b1, "Überspringen und blockieren")
	fs1:SetPoint("LEFT", b1, "LEFT", 6, 0)
	fs1:SetPoint("RIGHT", b1, "RIGHT", -6, 0)
	local b2 = frame("Button", win, 20, 100, 26, 26)
	local fs2 = label(b2, "Beside the button on purpose")
	fs2:SetPoint("LEFT", b2, "RIGHT", 6, 0)
	local b3 = frame("Button", win, 20, 30, 120, 26)
	local fs3 = label(b3, "Skip")
	fs3:SetPoint("CENTER", b3, "CENTER", 0, 0)
	local n, all = pills(E.check(c))
	eq(n, 0, "no pill problem; got:\n  " .. all)
	if T.clean then T.clean(w) end
end)

test("text fit gate: kind type is quiet for the font W.Locale.font gives the language, and fires for another file or size", function()
	local w = T.newWorld()
	local c = w:addClient("Fitter", { spot = "Orgrimmar", class = "WARLOCK", locale = "ruRU", languageOn = true, allowMissing = not T.HAVE_UI })
	w:advance(1)
	local lf = c.W.Locale and c.W.Locale.font
	ok(type(lf) == "string" and lf ~= "", "a ruRU client draws Wuber in its own font (W.Locale.font)")
	local allowed = Type.allowed(c)
	ok(allowed, "the theme's sizes and files")
	-- every size the theme draws on this client: the seven, times 1.12 in the client's font
	for _, px in ipairs({ 11, 12, 14, 17, 22, 28, 40 }) do
		local hits = Type.judge({ { text = "Заказать", path = lf, size = math.floor(px * 1.12 + 0.5) } }, allowed)
		eq(#hits, 0, ("the language's own font at %d (%d x 1.12)"):format(math.floor(px * 1.12 + 0.5), px))
	end
	-- the theme's labels as the client draws them: a real T.Text in each size, no type problem
	local T2 = c.W.Theme
	local fonts = {}
	for _, size in ipairs({ "caption", "sub", "body", "heading", "title", "display", "hero" }) do
		local fs = T2.Text(c.env.UIParent, size, "white", "LEFT")
		fs:SetText("Водители в сети")
		local path, px = fs:GetFont()
		fonts[#fonts + 1] = { text = "Водители в сети", path = path, size = px }
	end
	local hits = Type.judge(fonts, allowed)
	eq(#hits, 0, "the theme's own sizes on ruRU: " .. ((hits[1] and hits[1].detail) or ""))
	eq(#Type.judge({ { text = "x", path = "Fonts\\FRIZQT__.TTF", size = 13 } }, allowed), 1, "another font file is still a type problem")
	eq(#Type.judge({ { text = "x", path = lf, size = 15 } }, allowed), 1, "a size outside the scale is still a type problem")
	if T.clean then T.clean(w) end
end)
