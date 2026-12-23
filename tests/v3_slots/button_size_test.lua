-- (E3) The console under the floating big button says its own size (UI.Driver.Mini, D.MiniSize) and the button (Drive.Button) asks for it: no number of
-- the console's stands in the button's file, and what the console says is what it draws.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function driver(screen, scale)
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	local W = d.W
	W.db.coach, W.db.sizeAsked, W.db.dragTipSeen = true, true, true
	W.Char().wizard = true
	if screen then
		H.state[d.env.UIParent].w, H.state[d.env.UIParent].h = screen[1], screen[2]
		d.wide = true
		d:fire("DISPLAY_SIZE_CHANGED")
	end
	if scale then W.Drive.SetScale(scale) end
	W.Driver.SetOnline(true)
	w:advance(2)
	return w, d, W
end

local NAMES = { "Dan Miller", "Eve Long", "Fay Short", "Gus Brown", "Hal Green", "Ida White" }

test("button size: the console, closed (nothing over its riders), is never higher than it says for the riders it lists, and never narrower", function()
	local w, d, W = driver()
	local DR, D, m = W.Drive, W.Driver, d.env.WuberDriveMini
	local wide, tall, most = D.MiniSize()
	eq(most, 4, "it lists four riders at most")
	local realRows, realSorted, realOpen = DR.Button.MiniRows, DR.Sorted, DR.IsOpen
	DR.IsOpen = function() return false end
	local list = {}
	DR.Sorted = function() return list end
	for i, n in ipairs(NAMES) do
		list[i] = { key = n:lower(), name = n, class = "MAGE", state = "waiting", order = i }
		for rows = 1, most do
			DR.Button.MiniRows = function() return rows end
			m.dirty = true
			D.UpdateMini()
			local shown = 0
			for _, r in ipairs(m.rows) do if r:IsShown() then shown = shown + 1 end end
			local _, h = D.MiniSize(rows)
			ok(shown <= rows, ("%d riders, room for %d: %d listed"):format(i, rows, shown))
			ok(m:GetHeight() <= h + 0.01, ("%d riders, room for %d: it is %.1f high and says %.1f"):format(i, rows, m:GetHeight(), h))
			ok(m:GetWidth() >= wide, "as wide as it says")
		end
	end
	local _, four = D.MiniSize(most)
	ok(tall >= four - 8 and tall <= four + 60, "its height as a rule is that of a full one: " .. tall .. " and " .. four)
	DR.Button.MiniRows, DR.Sorted, DR.IsOpen = realRows, realSorted, realOpen
	T.clean(w)
end)

test("button size: the button asks the console: a taller one leaves room for fewer riders on a short screen, and a smaller button where no size was chosen", function()
	local w, d, W = driver({ 1024, 768 }, 2.2)
	local DR, D = W.Drive, W.Driver
	local real = D.MiniSize
	local function rows(more)
		D.MiniSize = function(n) local wide, high, most = real(n) return wide, high + more, most end
		d:fire("DISPLAY_SIZE_CHANGED")
		W.Fire("DRIVE_CREW")
		return DR.Button.MiniRows() or 4
	end
	local as = rows(0)
	ok(as > 0 and as < 4, "control: a short screen has room for " .. as .. " of 4")
	eq(rows(48), as - 1, "a row's height more: one rider fewer")
	eq(rows(-48), as + 1, "a row's height less: one more")
	eq(rows(0), as, "and back")
	D.MiniSize = real
	T.clean(w)
	w, d, W = driver({ 1280, 720 })
	DR, D = W.Drive, W.Driver
	real = D.MiniSize
	local was = DR.Scale()
	D.MiniSize = function(n) local wide, high, most = real(n) return wide, high - 60, most end
	ok(DR.Scale() > was, ("a shorter console: a bigger button: %.2f and %.2f"):format(was, DR.Scale()))
	D.MiniSize = real
	eq(DR.Scale(), was, "and back")
	T.clean(w)
end)

test("button size: without the console's file the button still stands on the screen", function()
	local w, d, W = driver({ 1024, 768 }, 2.2)
	local real = W.Driver.MiniSize
	W.Driver.MiniSize = nil
	W.Drive.Button.Dock(nil)
	w:advance(2)
	local r, u = H.rect(d.env.WuberDriveButton), H.rect(d.env.UIParent)
	ok(d.env.WuberDriveButton:IsVisible() and r.l >= -1 and r.b >= -1 and r.l + r.w <= u.w + 1 and r.b + r.h <= u.h + 1, "on the screen")
	W.Driver.MiniSize = real
	T.clean(w)
end)
