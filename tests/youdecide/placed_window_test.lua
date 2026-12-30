-- (2.8.0) "You Drive, You Decide": the driver window (the big secure button WuberDriveButton and its console) stays where
-- the player put it. The main window never moves it: it opens BESIDE it (nearest of right, left, below, above with room on the
-- screen, by that opening only), and where the two still meet (the player drags the main window over it, or no room is left) the
-- driver window lies above, clickable. The place is kept per character (a character with none takes the account's old place once);
-- Settings' "Reset place" makes it automatic again; a window that was never placed keeps its old automatic place (tests/drive/button_test.lua).
-- lua tests/run.lua "placed driver window"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local Daylight = dofile(T.dir .. "/lib/fakes_daylight.lua")

-- a Warlock driver whose big button floats (online, paused, closed console), Daylight UI on (its banners and party header)
local function setup(o)
	o = o or {}
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	local W = d.W
	W.db.coach = true
	W.Char().wizard = true
	if o.daylight ~= false then Daylight.attach(H, w, d, { banners = true, unitFrames = true, flightTimer = false }) end
	W.Driver.SetOnline(true)
	W.Driver.SetPaused(true)
	w:advance(3)
	return w, d, W, d.env.WuberDriveButton
end

-- UIParent-unit rect of a frame
local function box(env, f)
	local k = f:GetEffectiveScale() / env.UIParent:GetEffectiveScale()
	return { l = f:GetLeft() * k, r = f:GetRight() * k, b = f:GetBottom() * k, t = f:GetTop() * k }
end
local function meets(a, c) return a.l < c.r and a.r > c.l and a.b < c.t and a.t > c.b end
local function same(a, c) return math.abs(a.l - c.l) < 0.5 and math.abs(a.r - c.r) < 0.5 and math.abs(a.b - c.b) < 0.5 and math.abs(a.t - c.t) < 0.5 end
local function str(a) return ("%.0f..%.0f x %.0f..%.0f"):format(a.l, a.r, a.b, a.t) end

-- the player drags the button to (x, y) (its bottom left, in UIParent units) with the console's grip and lets go
local function dragTo(w, d, W, b, x, y)
	ok(W.Drive.Button.StartDrag(), "the button can be dragged")
	b:ClearAllPoints()
	b:SetPoint("BOTTOMLEFT", d.env.UIParent, "BOTTOMLEFT", x / b:GetScale(), y / b:GetScale())
	ok(W.Drive.Button.StopDrag(), "let go")
	w:advance(1)
end

local function windowBoxOf(d, W)
	local win = d.env.WuberFrame
	local bz = W.UI.PHONE.bezel
	local k = win:GetEffectiveScale() / d.env.UIParent:GetEffectiveScale()
	return { l = (win:GetLeft() - bz) * k, r = (win:GetRight() + bz) * k, b = (win:GetBottom() - bz - W.UI.PHONE.home) * k, t = (win:GetTop() + bz + W.UI.PHONE.status) * k }
end

-- drag it to the middle of the screen, where the window opens
local function placedMiddle(o)
	local w, d, W, b = setup(o)
	local env = d.env
	local sw, sh = env.UIParent:GetWidth(), env.UIParent:GetHeight()
	local r = box(env, b)
	dragTo(w, d, W, b, sw / 2 - (r.r - r.l) / 2, sh / 2 - 40)
	return w, d, W, b
end

test("placed driver window: the drag is saved for this character, not the account", function()
	local w, d, W, b = placedMiddle()
	local c = W.Char()
	ok(type(c.btnPos) == "table" and c.btnPos[1], "this character holds the place")
	local a = W.db.drive.button.pos
	ok(a and a[3] == c.btnPos[3] and a[4] == c.btnPos[4], "the account holds the last placed place too (the seed for a character with none)")
	T.clean(w)
end)

test("placed driver window: the main window opens beside it; the driver window does not move, none of the window's controls are covered", function()
	for _, daylight in ipairs({ true, false }) do
		local w, d, W, b = placedMiddle({ daylight = daylight })
		local env = d.env
		local before = box(env, b)
		W.UI.Toggle(true)
		w:advance(2)
		local win = env.WuberFrame
		ok(win:IsShown(), "the window is open")
		ok(same(box(env, b), before), "the driver window stayed (" .. str(box(env, b)) .. " vs " .. str(before) .. ")")
		ok(not meets(windowBoxOf(d, W), before), "the main window opened beside it, not over it")
		local mini = env.WuberDriveMini
		if mini and mini:IsVisible() then ok(not meets(windowBoxOf(d, W), box(env, mini)), "and beside its console") end
		-- none of the window's clickable controls is under the driver window or its console
		local n = 0
		local function walk(f, depth)
			if depth > 12 then return end
			local ot = f:GetObjectType()
			if (ot == "Button" or ot == "CheckButton") and f:IsVisible() and f:IsMouseEnabled() and f ~= b and not (mini and f:GetParent() == mini) then
				local r = box(env, f)
				local top = d:frameAt((r.l + r.r) / 2, (r.b + r.t) / 2)
				n = n + 1
				ok(top ~= b and not (top and (top == mini or top:GetParent() == b or top:GetParent() == mini)), "a control of the window lies under the driver window")
			end
			for _, c in ipairs({ f:GetChildren() }) do walk(c, depth + 1) end
		end
		walk(win, 0)
		ok(n > 3, "the window's controls were checked (" .. n .. ")")
		W.UI.Toggle(false)
		w:advance(2)
		ok(same(box(env, b), before), "the window shut: the driver window still stayed")
		T.clean(w)
	end
end)

test("placed driver window: opening beside it leaves the window's saved place alone", function()
	local w, d, W, b = placedMiddle()
	W.UI.Toggle(true)
	w:advance(2)
	ok(W.db.pos == nil, "no saved place was written by the dodge")
	-- it really would have covered it at its usual place
	local before = box(d.env, b)
	W.UI.PlaceWindow()
	ok(meets(windowBoxOf(d, W), before), "(at its usual place the window covers the driver window)")
	T.clean(w)
end)

test("placed driver window: the player's own drag of the main window over it moves nothing of the driver window; it lies above and is clickable", function()
	local w, d, W, b = placedMiddle()
	local env = d.env
	W.UI.Toggle(true)
	w:advance(2)
	local before = box(env, b)
	local win = env.WuberFrame
	-- the player drags the window over the driver window and lets go
	local cx, cy = (before.l + before.r) / 2, (before.b + before.t) / 2
	local k = win:GetEffectiveScale() / env.UIParent:GetEffectiveScale()
	win:ClearAllPoints()
	win:SetPoint("CENTER", env.UIParent, "BOTTOMLEFT", cx / k, cy / k)
	w:advance(2)
	ok(meets(windowBoxOf(d, W), before), "the window is over the driver window now")
	ok(same(box(env, b), before), "the driver window did not move (" .. str(box(env, b)) .. " vs " .. str(before) .. ")")
	eq(b:GetFrameStrata(), "FULLSCREEN_DIALOG", "it lies above the window")
	eq(d:frameAt(cx, cy), b, "the topmost frame at its centre is the driver window")
	-- fold the window wide, tall, close it: still there
	W.UI.Toggle(false)
	w:advance(2)
	ok(same(box(env, b), before), "the window shut: still there")
	T.clean(w)
end)

test("placed driver window: no room for the main window anywhere: it stays put, the driver window lies above it", function()
	local w, d, W, b = placedMiddle()
	local env = d.env
	-- the screen too small for the phone beside the driver window: make the driver window huge
	W.Drive.SetScale(3)
	w:advance(2)
	local before = box(env, b)
	W.UI.Toggle(true)
	w:advance(2)
	ok(same(box(env, b), before), "the driver window stayed")
	if meets(windowBoxOf(d, W), before) then
		eq(d:frameAt((before.l + before.r) / 2, (before.b + before.t) / 2), b, "over the window, it is on top")
	end
	T.clean(w)
end)

test("placed driver window: in a fight nothing is moved or anchored", function()
	local w, d, W, b = placedMiddle()
	local env = d.env
	local before = box(env, b)
	w:enterCombat(d)
	w:advance(0.5)
	local sets = 0
	local realSet, realClear = b.SetPoint, b.ClearAllPoints
	b.SetPoint = function(self, ...) sets = sets + 1 return realSet(self, ...) end
	b.ClearAllPoints = function(self, ...) sets = sets + 1 return realClear(self, ...) end
	W.UI.Toggle(true)
	w:advance(2)
	W.Drive.Button.Place()
	w:advance(1)
	eq(sets, 0, "no SetPoint on the secure button in combat")
	ok(same(box(env, b), before), "it stayed")
	ok(not W.Drive.Button.StartDrag(), "and cannot be dragged in a fight")
	b.SetPoint, b.ClearAllPoints = realSet, realClear
	T.clean(w)
end)

test("placed driver window: Reset place makes it automatic again (the window keeps it clear, as before)", function()
	local w, d, W, b = placedMiddle()
	local env = d.env
	W.UI.Toggle(false)
	w:advance(2)
	W.Drive.ResetPosition()
	w:advance(1)
	ok(not W.Char().btnPos, "this character has no place now")
	-- automatic: the window opens in the middle and the button gets out of its way
	W.UI.Toggle(true)
	w:advance(2)
	ok(not meets(box(env, b), windowBoxOf(d, W)), "automatic again: the button keeps clear of the open window")
	-- and the old account place does not come back on a reload of the character
	W.db.drive.button.pos = { "BOTTOMLEFT", "BOTTOMLEFT", 300, 300 }
	W.Drive.ResetPosition()
	ok(not W.Char().btnPos, "still none")
	T.clean(w)
end)

test("placed driver window: a character with no place of its own takes the account's old one once; a later place stays with its character", function()
	local w, d, W, b = setup()
	local env = d.env
	-- the old account place (before the update)
	W.Char().btnPos = nil
	W.db.drive.button.pos = { "BOTTOMLEFT", "BOTTOMLEFT", 120, 400 }
	W.Drive.Button.Dock(nil)
	d.W.Drive.Button.Place()
	w:advance(1)
	local r = box(env, b)
	ok(math.abs(r.l - 120) < 1 and math.abs(r.b - 400) < 1, "the button stands at the account's old place (" .. str(r) .. ")")
	ok(type(W.Char().btnPos) == "table", "copied to this character")
	-- a new place, made after the migration, belongs to this character only
	dragTo(w, d, W, b, 600, 400)
	ok(W.Char().btnPos[3] ~= 120, "this character's place is the new one")
	eq(W.db.drive.button.pos[3], W.Char().btnPos[3], "the account's last place follows it")
	-- the opening of the window leaves a placed button, even when the old account place is also set
	W.UI.Toggle(true)
	w:advance(2)
	local after = box(env, b)
	ok(math.abs(after.l - 600) < 2, "still where this character put it (" .. str(after) .. ")")
	T.clean(w)
end)

test("placed driver window: a character with its own place keeps it when another character drags; one with none starts from the account's last place", function()
	local w, d, W, b = placedMiddle()
	local first = W.myKey
	local mine = W.Char().btnPos
	ok(mine and mine[1], "the first character placed it")
	local mx, my = mine[3], mine[4]
	-- a second character on the same account, with none of its own: it starts from the account's last place
	W.myKey = "other char"
	ok(W.Char().btnPos == nil, "the second character has no place of its own")
	local seed = W.Drive.PlacedPosition()
	ok(seed and seed[3] == mx and seed[4] == my, "it starts from the account's last place")
	-- and drags it: the first character's own place does not change
	W.Drive.SetPlacedPosition({ "BOTTOMLEFT", "BOTTOMLEFT", 55, 66 })
	W.myKey = first
	eq(W.Char().btnPos[3], mx, "the first character keeps its own place")
	eq(W.Char().btnPos[4], my, "(y too)")
	T.clean(w)
end)

test("placed driver window: an unplaced driver window is placed as before (clear of the open window)", function()
	local w, d, W, b = setup()
	local env = d.env
	ok(not W.Char().btnPos, "never placed")
	W.UI.Toggle(true)
	w:advance(2)
	ok(not meets(box(env, b), windowBoxOf(d, W)), "the automatic place keeps clear of the window")
	T.clean(w)
end)

-- (3.0.0) the everyday way: the driver is still closed, so no driver window stands anywhere yet, opens Wuber, taps Open and
-- reads the customers. The driver window then comes up at its own place: the main window has to have opened beside that place.
local function readsCustomers(w, d, W, b)
	local env = d.env
	W.Driver.SetOnline(false)
	w:advance(1)
	W.UI.Toggle(false)
	w:advance(2)
	ok(not b:IsShown(), "closed: no driver window on the screen")
	W.UI.Toggle(true)
	w:advance(2)
	local at = windowBoxOf(d, W)
	W.UI.SelectTab("Drive")
	w:advance(1)
	W.Driver.SetOnline(true)
	w:advance(1)
	W.Driver.ShowScreen("customers")
	w:advance(2)
	ok(b:IsShown() and not W.Drive.Button.Docked(), "on the customers page the driver window floats")
	ok(same(windowBoxOf(d, W), at), "the main window did not move while it was in use")
	return env
end
test("placed driver window: closed when Wuber opens, open later: the customers page is not under it", function()
	for _, daylight in ipairs({ true, false }) do
		local w, d, W, b = placedMiddle({ daylight = daylight })
		local before = box(d.env, b)
		local env = readsCustomers(w, d, W, b)
		ok(same(box(env, b), before), "it stands where the player put it (" .. str(box(env, b)) .. " vs " .. str(before) .. ")")
		ok(not meets(windowBoxOf(d, W), box(env, b)), "the big button is beside the customers (window " .. str(windowBoxOf(d, W)) .. ", button " .. str(box(env, b)) .. ")")
		local mini = env.WuberDriveMini
		if mini and mini:IsVisible() then ok(not meets(windowBoxOf(d, W), box(env, mini)), "and so is its console (" .. str(box(env, mini)) .. ")") end
		T.clean(w)
	end
end)
test("placed driver window: switched off, nothing will come up there: the main window opens at its usual place", function()
	local w, d, W, b = placedMiddle()
	local before = box(d.env, b)
	W.Driver.SetOnline(false)
	W.db.drive.button.shown = false
	w:advance(1)
	W.UI.Toggle(true)
	w:advance(2)
	ok(not b:IsShown(), "no driver window")
	ok(meets(windowBoxOf(d, W), before), "the window stands where it always does (" .. str(windowBoxOf(d, W)) .. ")")
	T.clean(w)
end)
-- (3.0.0) shut on the Drive page, the window opens on it again and takes the button into its slot while it opens
for _, driving in ipairs({ true, false }) do
	test("placed driver window: Wuber opened again on the Drive page, " .. (driving and "driving" or "closed") .. ": the customers page is not under it", function()
		local w, d, W, b = placedMiddle()
		local env = d.env
		local before = box(env, b)
		if not driving then W.Driver.SetOnline(false) end
		W.UI.Toggle(true)
		W.UI.SelectTab("Drive")
		w:advance(2)
		W.UI.Toggle(false)
		w:advance(3)
		W.UI.Toggle(true)
		w:advance(2)
		eq(W.UI.state.tab, "Drive", "it opens on the Drive page again")
		ok(W.Drive.Button.Docked(), "the button is in its slot there")
		W.Driver.SetOnline(true)
		w:advance(1)
		W.Driver.ShowScreen("customers")
		w:advance(2)
		ok(b:IsShown() and same(box(env, b), before), "it stands where the player put it")
		ok(not meets(windowBoxOf(d, W), before), "beside the customers (window " .. str(windowBoxOf(d, W)) .. ", button " .. str(before) .. ")")
		T.clean(w)
	end)
end
