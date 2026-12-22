-- Layout scene for the "Get Wuber Helper" card (UI.Bird): the large line, the sentence, Get it, Not now, Don't show again.
-- Installed by tests/layout/extra_screens.lua. Matched by get_helper_card in lab/WuberLab/AutoLayout2.lua.
local X = {}

local shownWas, stageGame
local function holdButton(w)
	stageGame = w
	local okc, Cast = pcall(w.Mod, "Drive.Cast")
	local b = okc and type(Cast) == "table" and type(Cast.btnDB) == "function" and Cast.btnDB() or nil
	if type(b) == "table" then
		if shownWas == nil then shownWas = (b.shown == nil) and "nil" or b.shown end
		b.shown = false
	end
	local DR, D = w.Drive, w.Driver
	if type(DR) == "table" and type(DR.Button) == "table" and type(DR.Button.Refresh) == "function" then pcall(DR.Button.Refresh) end
	if type(D) == "table" then
		if type(D.SyncMini) == "function" then pcall(D.SyncMini) end
		if type(D.UpdateMini) == "function" then pcall(D.UpdateMini) end
	end
	local btn = type(DR) == "table" and DR.button
	if type(btn) == "table" and type(btn.Hide) == "function" then pcall(btn.Hide, btn) end
end

local function restoreStage()
	local w = stageGame
	if shownWas == nil or not w then return end
	local okc, Cast = pcall(w.Mod, "Drive.Cast")
	local b = okc and type(Cast) == "table" and type(Cast.btnDB) == "function" and Cast.btnDB() or nil
	if type(b) == "table" then if shownWas == "nil" then b.shown = nil else b.shown = shownWas end end
	shownWas = nil
end

local function clearStage(w)
	w.db.coach = true
	local okc, Coach = pcall(w.Mod, "UI.Coach")
	if okc and type(Coach) == "table" and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
	if type(w.UI.Toggle) == "function" then pcall(w.UI.Toggle, false) end
	local win = type(w.UI.state) == "table" and w.UI.state.win
	if type(win) == "table" and win.IsShown and win:IsShown() then pcall(win.Hide, win) end
	for _, name in ipairs({ "UI.WhatsNew", "UI.InFlight", "UI.Weekly", "UI.Tips" }) do
		local okm, M = pcall(w.Mod, name)
		if okm and type(M) == "table" and type(M.Hide) == "function" then pcall(M.Hide) end
	end
	local okb, Bird = pcall(w.Mod, "UI.Bird")
	if okb and type(Bird) == "table" then
		if type(Bird.HideHelperNudge) == "function" then pcall(Bird.HideHelperNudge) end
		if type(Bird.HideNextStop) == "function" then pcall(Bird.HideNextStop, true) end
		if type(Bird.HideMageTip) == "function" then pcall(Bird.HideMageTip, true) end
		if type(Bird.HideRealmAsk) == "function" then pcall(Bird.HideRealmAsk, true) end
	end
	if type(w.UI.HideHelperCopy) == "function" then pcall(w.UI.HideHelperCopy) end
	holdButton(w)
end

local function checkTexts(w, c)
	if not (c and c:IsShown()) then return "Get Wuber Helper card did not show" end
	if c.text:GetText() ~= w.L["Find drivers even when channels are busy"] then return "title mismatch" end
	if c.line:GetText() ~= w.L["Wuber Helper is a free Windows app that keeps the driver list fresh on every layer."] then return "body mismatch" end
	if c.primary.label:GetText() ~= w.L["Get it"] then return "Get it button mismatch" end
	if c.notNow.label:GetText() ~= w.L["Not now"] then return "Not now button mismatch" end
	if c.never.label:GetText() ~= w.L["Don't show again"] then return "Don't show again button mismatch" end
	return true
end

function X.install(L, W)
	local added = {}
	local K = L.PhotoKit
	local ok, Bird = pcall(W.Mod, "UI.Bird")
	if not (ok and type(Bird) == "table" and type(Bird.ShowGetHelper) == "function" and type(Bird.HideGetHelper) == "function") then
		return added
	end
	if not L.getHelperResetWrapped then
		L.getHelperResetWrapped = true
		local reset = L.PhotoReset
		L.PhotoReset = function(w, ...)
			if reset then pcall(reset, w, ...) end
			local okb, B = pcall(function() return w.Mod("UI.Bird") end)
			if okb and type(B) == "table" and type(B.HideGetHelper) == "function" then pcall(B.HideGetHelper, true) end
		end
	end
	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = {
		id = "get_helper_card",
		side = "rider",
		unfold = false,
		title = "Get Wuber Helper card: the large line, the sentence, Get it, Not now and Don't show again",
		run = function(w)
			clearStage(w)
			local t = K and type(K.tour) == "function" and K.tour()
			if not (t and type(K.stub) == "function") then return "no shot stub (L.PhotoKit)" end
			K.stub(w, "HelperStatus", function() return "none" end)
			local B = w.Mod("UI.Bird")
			local okShow = B.ShowGetHelper(nil, true)
			if not okShow then
				return "Get Wuber Helper card did not show: " .. tostring(B.GetHelperWhy and B.GetHelperWhy(nil, true))
			end
			return checkTexts(w, B.GetHelperCard())
		end,
		afterShot = function(w)
			local okb, B = pcall(w.Mod, "UI.Bird")
			if okb and type(B) == "table" and type(B.HideGetHelper) == "function" then pcall(B.HideGetHelper, true) end
			restoreStage()
		end,
		hide = function()
			local w = L.W and L.W() or stageGame
			if w then
				local okb, B = pcall(w.Mod, "UI.Bird")
				if okb and type(B) == "table" and type(B.HideGetHelper) == "function" then pcall(B.HideGetHelper, true) end
			end
			restoreStage()
		end,
	}
	added[#added + 1] = "get_helper_card"
	return added
end

return X
