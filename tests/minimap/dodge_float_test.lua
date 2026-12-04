-- The minimap icon dodges the floating big button (WuberDriveButton) the moment the button is placed. The icon sits
-- above the button (DIALOG, so a window dragged over the minimap never takes its click), so where the two meet the
-- icon covers part of the button's face: at size 2.2 on a 1920x1080 game window the floating button reaches the
-- minimap's rim. The icon looked for a clear place only on the DRIVE and FOLD events and 0.6 s after them, so for a
-- moment after the window shut (the button floating to its saved place at the top right) it lay on the button.
local T = ...
local test, ok = T.test, T.ok

local function rect(f)
	local e = f:GetEffectiveScale()
	return { f:GetLeft() * e, f:GetRight() * e, f:GetBottom() * e, f:GetTop() * e }
end

local function meet(a, b)
	return a[1] < b[2] and a[2] > b[1] and a[3] < b[4] and a[4] > b[3]
end

local function fmt(r) return ("%.0f..%.0f x %.0f..%.0f"):format(r[1], r[2], r[3], r[4]) end

test("minimap icon: dodges the big button as soon as it floats over the icon's place at size 2.2 (window shut)", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANA)
	T.settle(w)
	T.goOnline(d, { price = 5000 })
	w:advance(2)
	local W, env = d.W, d.env
	d.physW, d.physH = 1920, 1080
	W.Drive.SetScale(2.2)
	W.UI.Toggle(true)
	w:advance(1)
	W.UI.SelectTab("Drive")
	w:advance(1)
	local mm, btn = env.WuberMinimapButton, env.WuberDriveButton
	ok(mm and mm:IsVisible(), "the minimap icon shows")
	-- the floating button's saved place: the top right, its right end on the icon's usual place (215 degrees)
	W.db.drive.button.pos = { "TOPRIGHT", "TOPRIGHT", -60, 0 }
	W.UI.Toggle(false)
	-- the button floats (as the Lab's float_ shots do once the window has gone)
	W.Drive.Button.Refresh()
	-- the step the button reaches its saved place (it passes a place beside the shutting window first): the icon
	-- must be clear in that same step, not after the next DRIVE event or the 0.6 s settle
	local bb
	for _ = 1, 40 do
		w:advance(0.05)
		bb = rect(btn)
		if math.abs(bb[2] - 1788) < 2 then break end
	end
	ok(W.Drive.Button.Floating(), "the big button floats with the window shut")
	ok(math.abs(bb[2] - 1788) < 2, "the button reached its saved place (button " .. fmt(bb) .. ")")
	local mb = rect(mm)
	ok(meet(bb, { 1748, 1780, 928, 960 }), "the test's set-up: the button covers the icon's usual place (button " .. fmt(bb) .. ")")
	ok(not meet(mb, bb), "the icon " .. fmt(mb) .. " is clear of the floating button " .. fmt(bb))
	local mini = env.WuberDriveMini
	if mini and mini:IsVisible() then
		local nb = rect(mini)
		ok(not meet(mb, nb), "the icon " .. fmt(mb) .. " is clear of the button's console " .. fmt(nb))
	end
	T.clean(w)
end)
