-- Version 3, the riding screen: everything stands where it belongs. The way back is as large as the window's x, long words break where
-- they read well, the founder's gold card keeps to the page's column, small lines side by side stand on one line, gaps are the same.
-- Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local S = dofile(T.dir .. "/v3_slots_riding/setup.lua")(T)

local function pageOf(c)
	local screens = c.W.UI.state.screens
	return screens.found and screens.found.frame:IsVisible() and screens.found or screens.finding
end
-- where a frame stands, in the window's own units
local function rectOf(c, f)
	local r, one = H.rect(f), c.W.UI.state.win:GetEffectiveScale()
	return { l = r.l / one, r = (r.l + r.w) / one, b = r.b / one, t = (r.b + r.h) / one, w = r.w / one, h = r.h / one }
end
local function near(a, b, what, by) ok(math.abs(a - b) <= (by or 0.6), ("%s: %.1f and %.1f"):format(what, a, b)) end
local function widest(c, fs)
	local most = 0
	for line in (fs:GetText() or ""):gmatch("[^\n]+") do most = math.max(most, c.W.Theme.FitWidth(fs, line)) end
	return most
end
local function lines(fs) return select(2, (fs:GetText() or ""):gsub("\n", "\n")) + 1 end

test("v3 riding looks: the way back is as large as the window's x", function()
	for _, id in ipairs({ "accepted", "portal", "arrived" }) do
		local w, c = S.scene(id)
		local s = pageOf(c)
		ok(s.head.back and H.visible(s.head.back), id .. ": it is there")
		near(rectOf(c, s.head.back).w, rectOf(c, c.W.UI.state.close).w, id .. ": as large")
		T.clean(w)
	end
end)

-- a line of words with 10 units to a letter
local function ruler(c)
	local T3, real = c.W.Theme, c.W.Theme.FitWidth
	T3.FitWidth = function(_, words) return 10 * select(2, words:gsub("[^\128-\191]", "")) end
	return c.W.Mod("UI.Rider.Pay").TwoLines, function() T3.FitWidth = real end
end

test("v3 riding looks: words too long for one line break after a sentence, then after a comma, then into even halves", function()
	local w, c = S.scene("arrived")
	local two, back = ruler(c)
	eq(two(nil, "Try another driver.", 200), "Try another driver.", "what fits stays")
	eq(two(nil, "Your summon is under way", 220), "Your summon\nis under way", "no word alone")
	eq(two(nil, "Something went wrong. Try another driver.", 300), "Something went wrong.\nTry another driver.", "a sentence each")
	eq(two(nil, "Pay Bob. Type 50 in silver", 200), "Pay Bob.\nType 50 in silver", "also when one is much shorter")
	eq(two(nil, "Go to Mia, then click the button", 260), "Go to Mia,\nthen click the button", "after a comma")
	eq(two(nil, "Flying: 87s · this summon: 27s", 200), "Flying: 87s\nthis summon: 27s", "the dot goes, and starts no line")
	eq(two(nil, "one two three four five six seven", 100), "one two three four five six seven", "more than two lines: as it was")
	eq(two(nil, "first line\nsecond line is long", 100), "first line\nsecond line is long", "broken by its writer: as it was")
	eq(two(nil, "Your summon is under way", 0), "Your summon is under way", "no width yet")
	eq(two(nil, "你在小队中。请先离开，这样才能邀请你。", 140), "你在小队中。\n请先离开，这样才能邀请你。", "Chinese has no space after a sentence")
	eq(two(nil, "\229\143\172\229\148\164\229\183\178\231\187\143\229\135\134\229\164\135", 50), "\229\143\172\229\148\164\229\183\178\231\187\143\229\135\134\229\164\135", "words without a space: the game breaks them")
	back()
	T.clean(w)
end)

test("v3 riding looks: no word of a title or of the line under it stands alone on the second line", function()
	local broke = 0
	for _, id in ipairs({ "asked", "third", "ready", "casting", "finishing", "failed", "relog", "second_warlock", "arrived", "other_payee", "riding_long" }) do
		local w, c = S.scene(id)
		local s = pageOf(c)
		for _, fs in ipairs({ s.title, s.sub }) do
			local room = fs:GetWidth()
			local n = lines(fs)
			ok(widest(c, fs) <= room + 0.5, ("%s: every line of %q fits as it is broken"):format(id, fs:GetText()))
			if n > 1 then
				broke = broke + 1
				local last = fs:GetText():match("\n(.*)$")
				ok(last:find(" ", 1, true) or fs:GetText():find("[%.!%?,]\n"), ("%s: %q leaves a word alone"):format(id, fs:GetText()))
			end
		end
		T.clean(w)
	end
	local w, c = S.scene("finding_long")
	eq(pageOf(c).group:GetText(), "You're in a group.\nLeave it so Bartholomewx can invite you.", "a sentence each")
	T.clean(w)
	ok(broke >= 2, "control: some of them needed two lines (" .. broke .. ")")
end)

test("v3 riding looks: a gold card is as wide as the page's cards and lies over nothing; its words stand inside", function()
	for _, id in ipairs({ "creator_portal", "creator_line", "pay_creator", "creator" }) do
		local w, c = S.scene(id)
		local s = pageOf(c)
		local gold, body, face = rectOf(c, s.card.ground), rectOf(c, s.column.body), rectOf(c, s.card.face)
		local pad = c.W.Theme.Look("pad.page")
		ok(H.visible(s.card.ground), id .. ": the gold is there")
		near(gold.l, body.l + pad, id .. ": the left edge")
		near(gold.r, body.r - pad, id .. ": the right edge")
		ok(face.l >= gold.l + 8 and face.r <= gold.r - 8 and face.t <= gold.t - 4 and face.b >= gold.b + 4, id .. ": its words stand inside")
		for _, name in ipairs({ "name", "service", s.card.big:IsShown() and "big" or "price", "note", "disc" }) do
			local r = rectOf(c, s.card[name])
			ok(r.t <= gold.t - 4 and r.b >= gold.b + 4 and r.l >= gold.l + 8 and r.r <= gold.r - 8, id .. ": " .. name .. " stands inside the gold")
		end
		local seen = 0
		for _, part in ipairs({ "payLine", "flight", "hair", "queue", "taps", "route", "tipKey" }) do
			local f = part == "tipKey" and s.tipKeys[1] or s[part]
			if f and H.visible(f) and H.rect(f) then
				local r = rectOf(c, f)
				seen = seen + 1
				ok(r.t <= gold.b + 0.5 or r.b >= gold.t - 0.5, id .. ": the gold lies on " .. part)
			end
		end
		ok(seen >= 1, id .. ": control: what stands round it was looked at")
		T.clean(w)
	end
end)

test("v3 riding looks: a driver's service and the note under the sum stand on one line", function()
	for _, id in ipairs({ "accepted", "ingroup", "arrived", "tip20", "baller", "guild", "creator_portal" }) do
		local w, c = S.scene(id)
		local card = pageOf(c).card
		if H.visible(card.service) and H.visible(card.note) and (card.service:GetText() or "") ~= "" and (card.note:GetText() or "") ~= "" then
			local a, b = rectOf(c, card.service), rectOf(c, card.note)
			if math.abs(a.h - b.h) < 1 then near(a.b, b.b, id .. ": their lower edges") end
		end
		T.clean(w)
	end
end)

test("v3 riding looks: a guild ride says why right under Nothing to pay, a flight's two sums stay whole", function()
	local w, c = S.scene("guild")
	local s = pageOf(c)
	eq(s.card.note:GetText(), c.W.L["On the house (guild)"])
	eq(s.payLine:GetText() or "", "", "and once")
	T.clean(w)
	w, c = S.scene("pay_max")
	s = pageOf(c)
	local words = s.flight:GetText()
	ok(H.visible(s.flight) and words ~= "", "control: the line about flying shows")
	ok(widest(c, s.flight) <= rectOf(c, s.column.body).w - 36 + 0.5, "it is broken between its sums: " .. words)
	T.clean(w)
end)

test("v3 riding looks: under the hairline the place in line and the clickers begin equally far down", function()
	local gaps = {}
	for i, at in ipairs({ { "third", "queue" }, { "casting", "taps" } }) do
		local w, c = S.scene(at[1])
		local s = pageOf(c)
		local part = s[at[2]]
		ok(part and H.visible(part), at[1] .. ": its row shows")
		gaps[i] = rectOf(c, s.hair).t - rectOf(c, part).t
		T.clean(w)
	end
	near(gaps[1], gaps[2], "the gaps", 1.5)
end)

test("v3 riding looks: the stars of a tip stand in the middle of their place while no arrow is beside them", function()
	for id, arrow in pairs({ glow = true, glow_off = false }) do
		local w, c = S.scene(id)
		local f = pageOf(c).glowSign
		ok(H.visible(f), id .. ": the sign shows")
		eq(f.arrow:IsShown(), arrow, id .. ": its arrow")
		local place, sign, up = rectOf(c, f), rectOf(c, f.sign), rectOf(c, f.arrow)
		near(sign.l - place.l, place.r - (arrow and up.r or sign.r), id .. ": as much room left and right")
		T.clean(w)
	end
end)

test("v3 riding looks: in German and Chinese the sum's line and the place in line break between their parts, and no tip's name is torn", function()
	for _, loc in ipairs({ "deDE", "zhCN" }) do
		local w, c = S.scene("pay_max", { locale = loc })
		local s = pageOf(c)
		local words = s.payLine:GetText()
		ok(not words:find("·", 1, true) or not words:find("\n", 1, true), loc .. ": broken in place of the dot: " .. words)
		ok(widest(c, s.payLine) <= rectOf(c, s.column.body).w - 36 + 0.5, loc .. ": and each part is whole: " .. words)
		for _, key in ipairs({ s.tipKeys[1], s.tipKeys[2] }) do
			local name = key.top:GetText()
			ok(name:find(" ", 1, true) or c.W.Theme.FitWidth(key.top, name) <= rectOf(c, key).w - 8 + 0.5 or key.small,
				loc .. ": one word too wide for its key is a size smaller: " .. name) -- (this game measures Chinese far too wide)
		end
		T.clean(w)
		w, c = S.scene("third", { locale = loc })
		s = pageOf(c)
		words = s.queueText:GetText()
		ok(widest(c, s.queueText) <= rectOf(c, s.queueText).w + 0.5, loc .. ": the place in line: " .. words)
		T.clean(w)
	end
end)

test("v3 riding looks: the warning under a stranger's trade breaks between its two sentences, and its words stay as they are", function()
	local w, c = S.scene("strip_wrong")
	local fs = S.Rides.strip(c).wrong.text
	local words = fs:GetText()
	local first = words:match("^(.-%.) ")
	ok(first and not words:find("\n", 1, true), "two sentences: " .. words)
	local room, next = fs:GetWidth(), words:sub(#first + 2):match("^%S+")
	ok(c.W.Theme.FitWidth(fs, first) <= room, "the first has one line")
	ok(c.W.Theme.FitWidth(fs, words) > room, "control: they need two")
	ok(c.W.Theme.FitWidth(fs, first .. " " .. next) > room, "and the next begins the second line")
	T.clean(w)
end)
