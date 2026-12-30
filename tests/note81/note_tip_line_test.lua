-- #81: the Note sheet shows the whole tip line (two lines), clear of the note box under it.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function sheet(adv)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	w:advance(15)
	local W = a.W
	local DR, D = W.Drive, W.Driver
	W.SetAdvanced(adv)
	local now = a.env.GetServerTime() -- the fake game's frozen clock, never the real one
	local rides = W.db.drive.log.rides
	-- two paid rides on different days, both tipped: the longest tip line
	rides[#rides + 1] = (now - 3 * 86400) .. ",60000,Zed Return,Orgrimmar,t,50000"
	rides[#rides + 1] = (now - 86400) .. ",55000,Zed Return,Orgrimmar,t,50000"
	w:advance(1)
	T.openDrive(a)
	D.ShowSheet("note", { name = "Zed Return" })
	w:advance(1)
	return w, a, D.ui.sheets.note
end

test("note tip line #81: the Note sheet's tip line is shown whole and ends above the note box", function()
	-- (3.0.0: the column measures the drawn words, so this asks with the letters' real widths)
	local was = T.H.textMetrics
	T.H.textMetrics = dofile(T.H.root .. "/tools/preview/textlayout.lua")
	local w, a, s = sheet(true)
	local f = s.facts
	local full = a.W.Driver.CustomerFacts("Zed Return")
	ok(full:find("tipped in all", 1, true), "control: a real tip line: " .. full)
	-- (3.0.0) the line breaks between two of its parts, never inside one, and the dot there goes: read with the dot again it is the whole line
	eq((f:GetText():gsub("\n", " · ")), full, "the label holds the whole line")
	-- the whole line at full size: it wraps (the fake game's own measure of a wrapped label, as the other pages' tests use)
	ok(f:GetNumLines() == 2 and not f:IsTruncated(), "the line wraps instead of being cut or shrunk (width " .. f:GetStringWidth() .. " in " .. f:GetWidth() .. " px)")
	eq(f.wuberBase, a.W.Theme.SIZE.sub, "at full size")
	ok(s.field:GetTop() <= f:GetTop() - f:GetStringHeight() + 0.5, "the note box starts below two lines of the tip line: field " .. s.field:GetTop() .. ", label " .. f:GetTop())
	T.clean(w)
	T.H.textMetrics = was
end)

-- guard: the Customers right pane (unfolded) already gives its tip line two lines
test("note tip line #81: guard: the sheet's other labels keep their place order (privacy under the note, Serve under the privacy)", function()
	local w, a, s = sheet(true)
	ok(not s.serve:IsVisible() and s.block:IsVisible(), "control: nothing owed, so no Serve pill")
	local function under(b, what)
		ok(s.privacy:GetTop() <= s.field:GetBottom() + 0.5, "privacy line is under the note box")
		ok(b:IsVisible() and b:GetTop() <= s.privacy:GetBottom() - 15.5, what .. " is under the privacy line, with air between the two: " .. s.privacy:GetBottom() - b:GetTop())
	end
	under(s.block, "Block")
	ok(a.W.Drive.SetServeHold("Zed Return", true), "control: held")
	a.W.Driver.Refresh()
	a.W.Driver.ShowSheet("note", { name = "Zed Return" })
	w:advance(1)
	under(s.serve, "Serve pill")
	ok(s.block:GetTop() < s.serve:GetBottom(), "and Block under that")
	T.clean(w)
end)
