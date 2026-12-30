-- (3.0.0) Another player's name is drawn whole on every screen, whatever letters it is written in: no letter comes out as an empty box
-- (Theme/Tokens.lua, T.FaceFor; Core/Locale.lua, ScriptFont). Which letters a font has is read from the font files:
-- tests/lib/locale_font_data.lua, made by tools/fonts/locale-glyphs.py. The names are made up (tests/v3_names/names.lua).
-- Loaded by tests/run.lua with its helper table T.   Run: lua5.1 tests/run.lua --files=v3_names/names_test
-- Every screen in every state, not one state of each: WUBER_LAYOUT_NAMES=mixed lua5.1 tools/layout-check.lua --config 1920x1080@1
local T = ...
if not T.HAVE_UI then return end
local test, ok, eq, H = T.test, T.ok, T.eq, T.H
local LF = dofile(H.root .. "/tests/lib/locale_fonts.lua")
local DATA = dofile(H.root .. "/tests/lib/locale_font_data.lua")
local Names = dofile(H.root .. "/tests/v3_names/names.lua")
local ARIAL, KOREAN, HAN = "Fonts\\ARIALN.TTF", "Fonts\\2002.TTF", "Fonts\\ARKai_T.ttf"

---------------------------------------------------------------------------
-- The screens: of each one the state with the most names
---------------------------------------------------------------------------
-- (maps.tip_busy, not maps.tip: a pin's card has one line for who it is, and in maps.tip the driver has a name for the service, which stands there)
local SCREENS = {
	{ "home.guestsempty", "drivers.tight", "news_line.fare", "slots_request_driver.all", "slots_request_raid.here", "maps.tip_busy", "maps_flight.window" },
	{ "riderparts.plain", "riderparts_wait.new", "slots_riding.joining", "slots_riding_finding.finding_long", "slots_riding_pay.other_payee", "slots_riding_strip.strip_payee" },
	{ "done.glow", "done_sorry.long", "done_thanks.short", "trips.end", "recap.share", "recap_week.this", "moments.first_fare", "moments_gift.portal", "moments_screen.glow_rider" },
	{ "consolebody.end", "consolebody_cards.left", "consolebody_provider.many", "slots_console.last", "slots_console_runner.open", "slots_console_scroll.casting", "slots_raid.queue" },
	{ "crew.others", "crew_wizard.asked", "customers.many", "customers_note.asks", "earnings.split_long", "messages_blocked.many", "sheets.pick_several" },
	{ "queue.friend", "queue_mini.friend", "queue_raid.list", "mini.more", "mini_offer.week", "bird.faster" },
	{ "eats.buyer", "eats.many", "slots_eats_order.eight", "slots_eats_handover.invite", "slots_eats_mage.five" },
}

-- each(shot id, script, texts with a name, texts with a box in them). A screen is opened once, with Cyrillic names; then the same labels get
-- the same words with a name of the next script in place of the Cyrillic one.
local function look(ids, each)
	local keep = { H.textMetrics, H.TEXT_PIXELS, H.ALPHA_HOLD }
	local untag
	local good, err = pcall(function()
		local E = assert(loadfile(H.root .. "/tests/layout/engine.lua"))(H)
		local tag = E.tag
		E.tag = function(...) untag = tag(...) return untag end
		local Run = assert(loadfile(H.root .. "/tests/layout/run.lua"))(H, E, H.root)
		local TL = dofile(H.root .. "/tools/preview/textlayout.lua")
		local cfg = { w = 1920, h = 1080, ui = 1, scale = 1, names = function(W) Names.put(W, "cyrillic") end }
		local shots = {}
		for _, s in ipairs(Run.Declared.shots()) do shots[s.id] = s end
		for _, id in ipairs(ids) do
			local shot, seen = assert(shots[id], "no such screen any more: " .. id), 0
			Run.Stage.run(shot, shot.views[1], cfg, { {} }, function(c)
				seen = seen + 1
				local _, _, _, fonts = E.check(c, { TL = TL })
				local named, bad = {}, {}
				local function judge(text, path)
					local why = path and LF.problem(path, text)
					if why then bad[#bad + 1] = ('"%s" in %s'):format(text, tostring(path):match("[^\\/]+$")) end
				end
				for _, f in ipairs(fonts) do
					local text = tostring(f.text or "")
					local name = Names.inside(text, "cyrillic")
					if name then named[#named + 1] = { f.obj, text, name } end
					judge(text, f.path)
				end
				each(id, "cyrillic", #named, bad)
				for _, script in ipairs({ "hangul", "han", "simplified" }) do
					bad = {}
					for i, n in ipairs(named) do
						local at, to = n[2]:find(n[3], 1, true)
						n[1]:SetText(n[2]:sub(1, at - 1) .. Names.OF[script][(i - 1) % 8 + 1] .. n[2]:sub(to + 1))
						judge(n[1]:GetText() or "", (n[1]:GetFont()))
					end
					each(id, script, #named, bad)
				end
			end)
			ok(seen > 0, id .. " was looked at")
		end
	end)
	if type(untag) == "function" then untag() end
	H.textMetrics, H.TEXT_PIXELS, H.ALPHA_HOLD = keep[1], keep[2], keep[3]
	if not good then error(err, 0) end
end

for i, ids in ipairs(SCREENS) do
	test(("v3 names: Cyrillic, Korean and Chinese names on the screens, %d of %d: every letter is drawn"):format(i, #SCREENS), function()
		local bad = {}
		look(ids, function(id, script, named, boxes)
			ok(named > 0, id .. " shows a name")
			for _, b in ipairs(boxes) do bad[#bad + 1] = id .. ", " .. script .. ": " .. b end
		end)
		eq(table.concat(bad, "\n  "), "", "no empty boxes")
	end)
end

---------------------------------------------------------------------------
-- The one place
---------------------------------------------------------------------------
local function client(locale)
	local w = T.newWorld()
	local c = w:addClient("Test Character", { spot = "Orgrimmar", class = "WARRIOR", locale = locale })
	w:advance(15)
	return c, w
end
local function drawn(fs)
	local path, size = fs:GetFont()
	return path, size, LF.problem(path, fs:GetText() or "")
end

test("v3 names: a label takes the font that has the letters, at the size that looks the same, and goes back with its next words", function()
	local c = client()
	local Th = c.W.Theme
	local fs = Th.Text(c.env.UIParent, "body", "ink", "LEFT", "bold")
	fs:SetText("Mia Runner")
	local usual, size = fs:GetFont()
	ok(usual:find("Inter", 1, true), "an English name in Wuber's own font: " .. usual)
	for _, p in ipairs({ { "Метелица", ARIAL, math.floor(size * 1.05 + 0.5) }, { "바람소리", KOREAN, size }, { "山風", HAN, size }, { "Éloïse", usual, size } }) do
		fs:SetText(p[1])
		local path, px, box = drawn(fs)
		eq(path, p[2], p[1] .. ": the font")
		eq(px, p[3], p[1] .. ": the size")
		eq(box, nil, p[1] .. ": whole")
		eq(fs:GetText(), p[1], "the name itself")
	end
	fs:SetText("山風")
	Th.SetFont(fs, "title", "bold")
	eq((fs:GetFont()), HAN, "another size keeps the font")
	fs:SetText("Mia Runner")
	local path, px = fs:GetFont()
	eq(path, usual, "back in Wuber's own font")
	eq(px, Th.DrawnSize and Th.DrawnSize(Th.SIZE.title) or Th.SIZE.title, "at the size asked for meanwhile")
end)

test("v3 names: a label made by hand and a box to type in as well", function()
	local c, w = client()
	local Th = c.W.Theme
	local raw = c.env.UIParent:CreateFontString(nil, "OVERLAY")
	Th.SetFont(raw, "heading", "bold")
	raw:SetText("Гринвальд")
	eq((raw:GetFont()), ARIAL, "the label made by hand")
	raw:SetText("Eve")
	ok((raw:GetFont()):find("Inter", 1, true), "and back")
	local f = Th.Field(c.env.UIParent, 200, 32, {})
	f:SetText("바람소리")
	w:advance(0.1)
	eq((f.edit:GetFont()), KOREAN, "the box to type in")
	eq(f:Text(), "바람소리", "holds what was typed")
end)

test("v3 names: two scripts no single font has: what is left over is a word, never a box", function()
	local c = client()
	local W, Th = c.W, c.W.Theme
	local fs = Th.Text(c.env.UIParent, "body", "ink", "LEFT", "medium")
	fs:SetText("Метелица, 바람소리")
	eq((fs:GetFont()), KOREAN, "Cyrillic and Korean: one font has both")
	eq(fs:GetText(), "Метелица, 바람소리", "so both names stand")
	fs:SetText("山風, 바람소리")
	local _, _, box = drawn(fs)
	eq(box, nil, "no box: " .. fs:GetText())
	ok(fs:GetText():find(W.L["Someone"], 1, true), "the neutral word stands for one of them: " .. fs:GetText())
	fs:SetText("ไทย") -- (a script none of the game's fonts has)
	eq(fs:GetText(), W.L["Someone"], "a whole name in such letters")
end)

test("v3 names: a font the game will not set is not used: the word instead of boxes", function()
	local c = client()
	local W, Th = c.W, c.W.Theme
	W.Locale.FontGone(KOREAN)
	W.Locale.FontGone(HAN)
	local fs = Th.Text(c.env.UIParent, "body", "ink", "LEFT", "medium")
	fs:SetText("바람소리")
	eq(fs:GetText(), W.L["Someone"], "the word")
	ok((fs:GetFont()):find("Inter", 1, true), "in Wuber's own font")
end)

test("v3 names: the first name in a font leaves the size a page picked for another label", function()
	local c, w = client()
	local Th = c.W.Theme
	local title = Th.Text(c.env.UIParent, "display", "ink", "LEFT", "bold")
	title:SetPoint("CENTER")
	title:SetText("Waiting for Eve")
	Th.SetFont(title, "title", "bold")
	title.wuberBase = Th.SIZE.display -- (as Drive/Button.lua steps its title down)
	local _, size = title:GetFont()
	local name = Th.Text(c.env.UIParent, "body", "ink", "LEFT", "medium")
	name:SetPoint("CENTER", 0, -40)
	name:SetText("山風")
	w:advance(3)
	eq((select(2, title:GetFont())), size, "the title's size")
	eq((name:GetFont()), HAN, "the name's font")
end)

test("v3 names: a Korean, Chinese or Russian client draws the other scripts too", function()
	for _, locale in ipairs({ "koKR", "zhCN", "zhTW", "ruRU" }) do
		local c = client(locale)
		local fs = c.W.Theme.Text(c.env.UIParent, "body", "ink", "LEFT", "medium")
		for _, script in ipairs(Names.SCRIPTS) do
			for _, name in ipairs(Names.OF[script]) do
				fs:SetText(name)
				local path, _, box = drawn(fs)
				eq(box, nil, locale .. ": " .. name .. " in " .. path)
				eq(fs:GetText(), name, locale .. ": the name itself")
			end
		end
	end
end)

---------------------------------------------------------------------------
-- What the code believes about the fonts is what is in the files
---------------------------------------------------------------------------
local function utf8(cp)
	if cp < 0x800 then return string.char(0xC0 + math.floor(cp / 64), 0x80 + cp % 64) end
	return string.char(0xE0 + math.floor(cp / 4096), 0x80 + math.floor(cp / 64) % 64, 0x80 + cp % 64)
end
local function covered(ranges)
	local set = {}
	for part in ranges:gmatch("[^,]+") do
		local a, b = part:match("^(%x+)%-(%x+)$")
		for cp = tonumber(a or part, 16), tonumber(b or part, 16) do set[cp] = true end
	end
	return set
end

-- Known: text is looked at by the first byte of its letters, so a rare letter beside common ones is not found. Inter lacks U+0149 (an old
-- 'n) and the Chinese font U+017F (the old long s), both in no name. On a Russian client Arial Narrow lacks three letters of Bulgarian and
-- Macedonian, and all of that client's text would be read for them.
local NOT_LOOKED = { han = { [0x17F] = true }, inter = { [0x149] = true }, arialn = { [0x40D] = true, [0x450] = true, [0x45D] = true } }
test("v3 names: each font's letters in Core/Locale.lua are the ones in the font files", function()
	local Locale = client().W.Locale
	local FILE = { arialn = ARIAL, korean = KOREAN, han = HAN, big5 = "Fonts\\bLEI00D.ttf" }
	-- the letters names are written in: accented Latin, Cyrillic, Chinese, Hangul
	local LETTERS = { { 0xC0, 0x17F }, { 0x401, 0x45F }, { 0x4E00, 0x9FA5 }, { 0xAC00, 0xD7A3 } }
	for kind, ranges in pairs(DATA.cover) do
		local set, wrong, n = covered(ranges), {}, 0
		for _, r in ipairs(LETTERS) do
			for cp = r[1], r[2] do
				-- Cyrillic goes to Arial Narrow on every client, also where the client's own font has it
				if FILE[kind] == nil or kind == "arialn" or r[1] ~= 0x401 then
					local path, lacks = Locale.ScriptFont(utf8(cp), FILE[kind])
					n = n + 1
					if (path == nil and not lacks) ~= (set[cp] == true) and not (NOT_LOOKED[kind] or {})[cp] then wrong[#wrong + 1] = ("U+%04X"):format(cp) end
				end
			end
		end
		ok(n > 30000, kind .. ": all letters asked: " .. n)
		eq(table.concat(wrong, " ", 1, math.min(#wrong, 20)), "", kind .. ": " .. #wrong .. " letters differ from the file")
	end
end)

---------------------------------------------------------------------------
-- The true name in everything that leaves the screen
---------------------------------------------------------------------------
test("v3 names: a ride between two players with such names: asked, invited, paid and saved under the true names", function()
	local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
	local DRIVER, RIDER = "Метелица Гринвальд", "바람소리 별빛"
	local w = T.newWorld()
	local d, r = P.driver(w, DRIVER), P.rider(w, RIDER)
	T.settle(w)
	d.W.Drive.SetOpt("autoTrade", false)
	P.open(w, d)
	P.knows(w, r, DRIVER)
	P.request(w, r, DRIVER)
	P.reach(w, r, "ingroup")
	w:advance(1)
	P.cast(w, d, RIDER)
	P.portal(w, d.clickers[1], d.clickers[2])
	P.takeSummon(w, r)
	P.reach(w, r, "arrived")
	P.pay(w, d, r, 10000)
	eq(P.state(r), "done", "the ride is over")
	local whole = {}
	for _, ride in ipairs(r.W.db.rides) do whole[#whole + 1] = tostring(ride.driver) end
	eq(table.concat(whole, ","), DRIVER, "saved with the driver's true name")
	T.clean(w)
end)
