-- The small driving window hangs under the middle of the big button at every size it can have, and off the open phone. And what it says of a
-- new rider names the place as the player's own language has it.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local DRIVER = "Ana Smith"

local function world(locale)
	local w = T.newWorld()
	local d = w:addClient(DRIVER, { spot = "Undercity", class = "WARLOCK", shards = 10,
		saved = locale and { Wuber = { languageTest = true } } or nil,
		prepare = locale and function(env)
			env.GetLocale = function() return locale end
			local real = env.C_Map.GetMapInfo
			env.C_Map.GetMapInfo = function(id) -- (the German client's name of the city)
				local info = real(id)
				if id == 1458 and info then info.name = "Unterstadt" end
				return info
			end
		end or nil })
	w:advance(10)
	d.W.db.dragTipSeen = true
	d.W.SetAdvanced(true)
	d.W.Drive.SetOpen(true)
	w:advance(5)
	return w, d, d.W.Drive, d.W
end
-- left and right edge on the screen, in UIParent's units
local function edges(d, f)
	local k = f:GetEffectiveScale() / d.env.UIParent:GetEffectiveScale()
	return f:GetLeft() * k, f:GetRight() * k
end
local function middle(d, f) local l, r = edges(d, f) return (l + r) / 2 end

for _, size in ipairs({ "small", "medium", "large" }) do
	test("v300 mini middle: under the middle of the big button, " .. size, function()
		local w, d, DR, W = world()
		W.UI.SetDriveSize(size)
		w:advance(2)
		local b, m = d.env.WuberDriveButton, d.env.WuberDriveMini
		ok(b:IsVisible() and m:IsVisible(), "control: both show")
		local left = edges(d, m)
		ok(left > 1 and select(2, edges(d, m)) < d.env.UIParent:GetWidth() - 1, "control: away from the screen's edges")
		ok(math.abs(middle(d, b) - middle(d, m)) <= 1, ("button %.1f, small window %.1f"):format(middle(d, b), middle(d, m)))
		T.clean(w)
	end)
end

test("v300 mini middle: Large beside the open phone lies over nothing of the phone, and comes back to the middle when it shuts", function()
	local w, d, DR, W = world()
	W.UI.SetDriveSize("large")
	W.UI.Toggle(true)
	w:advance(4)
	local b, m, win = d.env.WuberDriveButton, d.env.WuberDriveMini, W.UI.state.win
	ok(b:IsVisible() and m:IsVisible() and win:IsVisible(), "control: all three show")
	local pl, pr = edges(d, win)
	local bl, br = edges(d, b)
	local ml, mr = edges(d, m)
	ok(bl >= pr or br <= pl, "control: the button stands beside the phone")
	ok(ml >= pr - 0.5 or mr <= pl + 0.5, ("phone %.0f to %.0f, small window %.0f to %.0f"):format(pl, pr, ml, mr))
	ok(math.abs(middle(d, b) - middle(d, m)) <= 1, ("beside the phone too: button %.1f, small window %.1f"):format(middle(d, b), middle(d, m)))
	W.UI.Toggle(false)
	w:advance(4)
	ok(math.abs(middle(d, b) - middle(d, m)) <= 1, "in the middle again")
	T.clean(w)
end)

test("v300 mini middle: Large, a button put at the screen's edge stays there, and its small window is whole on the screen", function()
	local w, d, DR, W = world()
	W.UI.SetDriveSize("large")
	W.UI.Toggle(false)
	local b, m = d.env.WuberDriveButton, d.env.WuberDriveMini
	local wide = d.env.UIParent:GetWidth()
	for _, side in ipairs({ "LEFT", "RIGHT" }) do
		DR.SetPlacedPosition({ side, side, 0, 200 })

		w:advance(3)
		local bl, br = edges(d, b)
		ok(math.abs(side == "LEFT" and bl or wide - br) <= 1, ("%s: the button from %.0f to %.0f"):format(side, bl, br))
		local ml, mr = edges(d, m)
		ok(m:IsVisible() and ml >= -0.5 and mr <= wide + 0.5, ("%s: the small window from %.0f to %.0f"):format(side, ml, mr))
	end
	T.clean(w)
end)

test("v300 mini middle: Large, the place kept for a driver who is still closed is where both then stand", function()
	local w, d, DR, W = world()
	W.UI.SetDriveSize("large")
	W.UI.Toggle(false)
	DR.SetPlacedPosition({ "CENTER", "CENTER", -200, 100 })

	w:advance(3)
	local b, m = d.env.WuberDriveButton, d.env.WuberDriveMini
	local bl, br = edges(d, b)
	local ml, mr = edges(d, m)
	ok(ml < bl - 1 and mr > br + 1, "control: wider than the button on both sides")
	DR.SetOpen(false)
	w:advance(3)
	eq(b:IsShown(), false, "control: closed, nothing on the screen")
	local box = DR.Button.PlacedBox()
	ok(box, "a place is kept")
	ok(math.abs(box[1] - ml) <= 1 and math.abs(box[2] - mr) <= 1, ("kept %.0f to %.0f, the small window stood %.0f to %.0f"):format(box[1], box[2], ml, mr))
	T.clean(w)
end)

test("v300 mini middle: the note about a new rider names the place in the player's language", function()
	local w, d, DR, W = world("deDE")
	local label = W.PlaceLabel("Undercity")
	ok(label ~= "Undercity", "control: German has a name of its own: " .. label)
	local said, was = {}, W.UI.Toast
	W.UI.Toast = function(text, ...) said[#said + 1] = tostring(text) return was(text, ...) end
	W.UI.Toggle(false)
	w:addBot("Dan Miller", { spot = "Ratchet", class = "MAGE" })
	DR.opts().autoInvite = false
	w:botWhisper("Dan Miller", d, "summon pls")
	w:advance(3)
	local note
	for _, text in ipairs(said) do if text:find("Dan", 1, true) and (text:find(label, 1, true) or text:find("Undercity", 1, true)) then note = text end end
	ok(note, "control: a note names the place: " .. table.concat(said, " | "))
	ok(note:find(label, 1, true) and not note:find("Undercity", 1, true), note)
	T.clean(w)
end)
