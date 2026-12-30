-- What a fight, a long evening or a full page catches in the middle: cards on their way, an answer to an order from before a /reload, the
-- line "all flight paths" that had no room, and Escape with a gamepad's interface.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function rider()
	local w = T.newWorld({ frameStep = 0.02 })
	local c = T.rider(w, T.TESTCHAR)
	T.settle(w)
	c.W.db.fx, c.W.db.reduceMotion = "full", false
	c.W.Fire("SETTINGS", "fx")
	return w, c, c.W
end

test("v300 middle: a sheet on its way up or down when a fight starts is at its end at once", function()
	local w, c, W = rider()
	local host = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	host:SetSize(400, 600) host:SetPoint("CENTER")
	local sh = W.Theme.Sheet(host, 200, "Title")
	sh:Open() w:advance(0.06)
	ok(sh.run, "control: on its way up")
	c:fire("PLAYER_REGEN_DISABLED")
	eq(sh.run, nil, "up") ok(sh:IsShown(), "and there")
	c:fire("PLAYER_REGEN_ENABLED") w:advance(1)
	sh:Close() w:advance(0.06)
	ok(sh.run and sh:IsShown(), "control: on its way down")
	c:fire("PLAYER_REGEN_DISABLED")
	ok(not sh:IsShown(), "gone")
	T.clean(w)
end)

test("v300 middle: a card that springs in and a number that counts up are whole when a fight starts", function()
	local w, c, W = rider()
	local M = W.FX.Motion
	local f = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	f:SetSize(100, 50) f:SetPoint("CENTER")
	local fs = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	fs:SetPoint("CENTER")
	local n = 0
	M.SpringIn(f, { fromY = -20, onDone = function() n = n + 1 end })
	M.CountUp(fs, 0, 50, { duration = 1, onDone = function() n = n + 1 end })
	w:advance(0.06)
	ok(f:GetAlpha() < 1, "control: coming")
	c:fire("PLAYER_REGEN_DISABLED")
	eq(f:GetAlpha(), 1, "whole") ok((fs:GetText() or ""):find("50", 1, true), "the number: " .. tostring(fs:GetText())) eq(n, 2, "both say so once")
	T.clean(w)
end)

test("v300 middle: a Mage who has answered twenty old orders this evening still answers the next one later on", function()
	local w, c, W = rider()
	local Mod = W.Mod("Eats.Order")
	local sent = 0
	W.Eats.Send = function(_, what) if what == "x" then sent = sent + 1 end return true end
	local from = { name = "Bea Jones", key = "bea jones" }
	for i = 1, 25 do -- (three to one Mage at most, so they come from several)
		local who = "Mage" .. string.char(96 + math.ceil(i / 3)) .. " Jones"
		Mod.heardA({ id = "old" .. i }, { name = who, key = who:lower() })
	end
	eq(sent, 20, "control: no more than twenty at once")
	w:advance(W.Eats.TUNE.forget + 5)
	Mod.heardA({ id = "late" }, from)
	eq(sent, 21, "answered")
	Mod.heardA({ id = "late" }, from)
	eq(sent, 21, "once")
	T.clean(w)
end)

test("v300 middle: \"all flight paths\" without room for it is not taken for said", function()
	local w, c, W = rider()
	local FM = W.Mod("UI.Rider.FlightMap")
	W.Char().fly = W.Char().fly or {}
	local data = FM.Data
	FM.Data = function(view, ...) if view == "row" then return { done = true, words = "All 35 flight paths known", name = "", label = "Explore" } end return data(view, ...) end
	local page = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	page:SetSize(360, 400) page:SetPoint("CENTER")
	local low = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	low:SetText("lowest") low:SetPoint("BOTTOM", page, "BOTTOM", 0, 2)
	W.UI.FlightMap.WhereSlot(page, nil, low)
	eq(W.Char().fly.doneShown, nil, "no room: it is said another time")
	low:ClearAllPoints() low:SetPoint("TOP", page, "TOP", 0, 0)
	W.UI.FlightMap.WhereSlot(page, nil, low)
	eq(W.Char().fly.doneShown, true, "with room it was said")
	T.clean(w)
end)

test("v300 middle: with a gamepad's interface the quick setup leaves the game's Escape list alone, as every other card does", function()
	local w, c, W = rider()
	W.GamepadUI = function() return true end
	local function listed(name) for _, n in ipairs(c.env.UISpecialFrames) do if n == name then return true end end return false end
	W.UI.QuickSetup.Open() w:advance(1)
	ok(c.env.WuberQuickSetupFrame:IsShown(), "control: it is open")
	eq(listed("WuberQuickSetupFrame"), false)
	W.UI.ThemePicker.RunTest() w:advance(0.2)
	ok(c.env.WuberThemeTestFrame, "control: the show")
	eq(listed("WuberThemeTestFrame"), false)
	T.clean(w)
end)

test("v300 middle: the paying rider sees one burst over the driver whose glow has just begun, not two", function()
	local w, c, W = rider()
	w:addBot("Glowbota") c:showPlate("Glowbota", { force = true })
	local GL, key = W.Plates.GLOW, W.Key("Glowbota")
	W.drivers[key] = { name = "Glowbota", key = key, dest = "Ratchet", price = 5000, state = "open", team = 3, heard = c.env.GetTime() }
	W.GlowRose = function(k) return k == key and W.Now() - 1 or nil end
	local n, burst = 0, GL.burst
	GL.burst = function(...) n = n + 1 return burst(...) end
	W.Fire("RIDE_GLOW", { id = "g1", driver = "Glowbota", driverKey = key, glow = { tier = 2, up = true } })
	local lit = 0
	for _ in pairs(GL.byUnit) do lit = lit + 1 end
	eq(lit, 1, "control: it glows")
	eq(n, 1)
	T.clean(w)
end)
