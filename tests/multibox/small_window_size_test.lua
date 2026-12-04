-- The big button's automatic size ("Fit") does not grow on small game windows (1280 px wide or less): four
-- game windows on one screen would each get a button over half the window wide. A size the player chose is kept.
local T = ...
local test, ok, eq = T.test, T.ok, T.eq

local function sized(w, d, pw, ph)
	d.physW, d.physH = pw, ph
	d.W.Drive.SetScale(nil)
	w:advance(0.5)
end

local function hosting()
	local w = T.newWorld()
	local d = T.driver(w, T.ANA)
	T.settle(w)
	T.goOnline(d, { price = 5000 })
	w:advance(2)
	return w, d
end

for _, size in ipairs({ { 960, 540 }, { 1280, 720 } }) do
	local pw, ph = size[1], size[2]
	test("big button size: a " .. pw .. "x" .. ph .. " game window keeps the Fit size at 1.0", function()
		local w, d = hosting()
		sized(w, d, pw, ph)
		eq(d.W.Drive.AutoScale(), 1, "the automatic size")
		eq(d.W.Drive.Scale(), 1, "the size used")
		local b = d.env.WuberDriveButton
		ok(b and (tonumber(b:GetScale()) or 9) <= 1, "the button is drawn at 1.0 or less (got " .. tostring(b and b:GetScale()) .. ")")
		T.clean(w)
	end)
end

test("big button size: a size the player chose is kept on a small game window", function()
	local w, d = hosting()
	sized(w, d, 960, 540)
	d.W.Drive.SetScale(1.6)
	w:advance(0.5)
	eq(d.W.Drive.Scale(), 1.6, "the chosen size")
	T.clean(w)
end)

test("big button size: wider game windows still fit the button to the screen height", function()
	local w, d = hosting()
	sized(w, d, 1920, 1080)
	eq(d.W.Drive.AutoScale(), 1.7, "1080 px tall")
	sized(w, d, 1600, 900)
	eq(d.W.Drive.AutoScale(), 2, "900 px tall")
	sized(w, d, 3840, 2160)
	eq(d.W.Drive.AutoScale(), 1, "4K")
	T.clean(w)
end)
