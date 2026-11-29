-- Proof test for #215: WuberMinimapButton must not overlap WuberDriveButton when
-- a Warlock in corner position and folded saved state opens Settings via /wuber help
-- at 1920x1080 scale 2.2.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, ok, H = T.test, T.ok, T.H

local function overlapArea(a, b)
	if not (a and b) then return 0, 0 end
	local ow = math.min(a.l + a.w, b.l + b.w) - math.max(a.l, b.l)
	local oh = math.min(a.b + a.h, b.b + b.h) - math.max(a.b, b.b)
	if ow > 0 and oh > 0 then return ow, oh end
	return 0, 0
end

test("bugsnext: b9_minimap_drive_overlap #215 minimap button stays clear of WuberDriveButton after /wuber help", function()
	local w = T.newWorld()
	local unitH = 768
	local unitW = 1920 / 1080 * unitH
	local a = w:addClient(T.ANITA, {
		spot = "Ratchet",
		class = "WARLOCK",
		addons = { "Wuber" },
		screenW = unitW,
		screenH = unitH,
		physW = 1920,
		physH = 1080,
	})
	w:addBot("Dan", { spot = "Orgrimmar" })
	w:addBot("Kim", { spot = "Orgrimmar" })
	w:addBot("Lou", { spot = "Orgrimmar" })
	w:addBot("Max", { spot = "Orgrimmar" })
	w:advance(1)
	a.W.db.pos = { "TOPLEFT", "TOPLEFT", 20, -20 }
	a.W.db.scale = 2.2
	a.W.db.scaleV = 2
	a.W.db.fold = {
		v = 1,
		pages = { ride = "closed", confirm = "closed", trips = "closed", settings = "closed", console = "closed", raid = "closed", earnings = "closed", messages = "closed" },
		narrow = false,
	}
	a.W.Drive.SetScale(2.2)
	if a.W.UI.ApplyScale then a.W.UI.ApplyScale() end
	local DR = a.W.Drive
	DR.SetOpen(true)
	w:advance(2)
	a:chatEvent("CHAT_MSG_WHISPER", "summon", "Dan")
	a:chatEvent("CHAT_MSG_WHISPER", "summon", "Kim")
	a:chatEvent("CHAT_MSG_WHISPER", "summon", "Lou")
	a:chatEvent("CHAT_MSG_WHISPER", "summon", "Max")
	w:advance(1)
	DR.Do("PAID", "Dan", 5000, "m")
	w:advance(2)
	a:slash("/wuber help")
	w:advance(2)

	local mm = a.env.WuberMinimapButton
	local db = a.env.WuberDriveButton
	ok(mm and mm:IsVisible(), "WuberMinimapButton is visible")
	ok(db and db:IsVisible(), "WuberDriveButton is visible")

	local rm = H.rect(mm)
	local rd = H.rect(db)
	local ow, oh = overlapArea(rm, rd)
	ok(ow == 0 or oh == 0, ("WuberMinimapButton and WuberDriveButton do not overlap (overlap %.0fx%.0f)"):format(ow, oh))
	ok(a.W.db.minimapAngle == 215, "dodging does not overwrite saved minimapAngle")
	T.clean(w)
end)
