-- Settings: a heading begins with a capital letter in every language, and a note that comes and goes moves what lies under it once.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function openDriving(opts)
	local w = T.newWorld(opts)
	local c = w:addClient("Rider One", { spot = "Orgrimmar", class = "WARLOCK", faction = "Horde", allowMissing = true, locale = opts and opts.locale,
		saved = { Wuber = { coach = true, advanced = true } } })
	w:advance(1)
	if opts and opts.wide then
		c.wide = true
		c.W.db.fold = { v = 1, pages = {}, narrow = false }
	end
	c.W.UI.Toggle("settings")
	w:advance(0.1)
	c.W.UI.OpenSettings("driving")
	w:advance(0.1)
	return w, c, c.W.Mod("UI.Settings.Rows").st
end
-- small letters of two bytes that have a capital
local function small(s)
	local a, b = s:byte(1, 2)
	return s:match("^[a-z]") ~= nil or a == 0xD1 or (a == 0xD0 and b >= 0xB0) or (a == 0xC3 and b >= 0xA0)
end

for _, locale in ipairs({ "enUS", "deDE", "ruRU", "frFR", "esES", "ptBR" }) do
	test("Driving's headings begin with a capital: " .. locale, function()
		local _, c, st = openDriving({ locale = locale })
		if locale == "ruRU" then ok(c.W.Locale.Active(), "the pack is in use") end
		local n = 0
		for _, g in ipairs(st.groups) do
			if g:GetParent() == st.driveAdv and g.head then
				local words = g.head:GetText()
				n = n + 1
				ok(not small(words), locale .. ": " .. words)
			end
		end
		ok(n >= 5, "headings seen: " .. n)
	end)
end

test("Driving's advanced page is as tall as its cards and the air under them, and stays so", function()
	local w, c, st = openDriving()
	local p = c.W.Mod("UI.Settings.Rows").Shown("drivingAdv", c.W.Mod("UI.Settings.Pages"))
	eq(st.driveAdv.baseH, p.height)
	c.W.UI.UpdateSettings()
	w:advance(1)
	eq(st.driveAdv.baseH, p.height)
	eq(math.floor(st.driveAdv:GetHeight() + 0.5), math.floor(p.height + 0.5))
end)

-- the hint under "Settings" ran into the first row of the page beside it, in languages that need more words for it
for _, locale in ipairs({ "enUS", "esES", "ptBR", "koKR", "ruRU" }) do
	test("the hint stays beside the rows and over the search box: " .. locale, function()
		local w, _, st = openDriving({ locale = locale, wide = true })
		w:advance(4)
		ok(st.wide, "two panes")
		ok(st.hint:IsVisible(), "the hint shows")
		ok(st.hint:GetRight() <= st.clip:GetLeft() + 0.5, ("it ends at %.0f, the rows begin at %.0f"):format(st.hint:GetRight(), st.clip:GetLeft()))
		local box = st.find.box
		ok(st.hint:GetBottom() >= box:GetTop() - 0.5, ("its foot %.0f, the box %.0f"):format(st.hint:GetBottom(), box:GetTop()))
		ok(box:GetBottom() > st.nav.rows[1]:GetTop(), "the list under the box")
		-- (the fake game measures Cyrillic too wide, so its list is taller here than on the screen)
		if locale ~= "ruRU" then ok(st.nav.bug:GetBottom() >= st.panel:GetBottom(), "the whole list is on the page") end
	end)
end
