-- Layout scenes for 2.8.2: the Wuber Helper's list is loaded, but not for this character (W.HelperStatus() "elsewhere"),
-- so the phone's signal tip says which list it holds and what to do. Each runs the sweep's own Rider home (the real phone
-- inside the window), stands in for W.HelperStatus and W.HelperElsewhere (shot stubs, put back before the next screen)
-- and shows the signal bars' tip as if the mouse were over them. Installed by tests/layout/extra_screens.lua. The Lab's
-- Auto check has its own copy of each in AutoLayout2.lua (same ids and titles).
--   home_helper_elsewhere           the list is for another realm type: "...; this character is ..." + "Change it in the Helper"
--   home_helper_elsewhere_unknown   two lists and no realm type known: "... doesn't know ..." + "Pick your realm type in Settings"
--   home_helper_nolist              (2.9.0) the Helper is installed, no character ticked in it (W.HelperStatus "nolist")
local X = {}

local SCENES = {
	{ "home_helper_elsewhere", "Rider home, signal tip: the Wuber Helper's list is for another realm type",
		{ held = { { rs = "EU-PvP", fac = "A" } }, rs = "EU-PvE", fac = "A" } },
	{ "home_helper_elsewhere_unknown", "Rider home, signal tip: two Wuber Helper lists, this character's realm type not known",
		{ held = { { rs = "EU-PvE", fac = "A" }, { rs = "EU-PvP", fac = "A" } }, rs = nil, fac = "A" } },
	-- (2.9.0) the Helper's file is there but no character is ticked in it (W.HelperStatus "nolist"): "...no character is
	-- ticked in it." + "Open the Helper from its icon by your clock, tick this character, then type /reload."
	{ "home_helper_nolist", "Rider home, signal tip: the Wuber Helper is installed, but no character is ticked in it",
		nil, "nolist" },
}

function X.install(L, W)
	local added = {}
	local K = L.PhotoKit
	if not (type(W.HelperStatus) == "function" and type(W.HelperElsewhere) == "function") then return added end
	local b
	for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == "home" then b = s end end
	if not (b and type(b.run) == "function") then return added end
	for _, sc in ipairs(SCENES) do
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = sc[1], side = "rider", unfold = false, title = sc[2], ready = b.ready,
			run = function(w, view)
				local r = b.run(w, view)
				if r ~= true then return r end
				local t = K and type(K.tour) == "function" and K.tour()
				if not (t and type(K.stub) == "function") then return "no shot stub (L.PhotoKit)" end
				K.stub(w, "HelperStatus", function() return sc[4] or "elsewhere" end)
				K.stub(w, "HelperElsewhere", function() return sc[3] end)
				if type(w.UI.UpdateStatusBar) == "function" then w.UI.UpdateStatusBar() end
				local ph = type(w.UI.state) == "table" and w.UI.state.phone
				local sig = type(ph) == "table" and ph.signal
				if not (type(sig) == "table" and type(sig.wuberTip) == "table") then return "the phone's signal bars have no tip" end
				if not (type(w.Theme) == "table" and type(w.Theme.RefreshTip) == "function") then return "no W.Theme.RefreshTip" end
				sig.wuberTipShown = true
				w.Theme.RefreshTip(sig)
				if type(w.Theme.TipOwner) == "function" and w.Theme.TipOwner() ~= sig then return "the signal tip did not show" end
				t.tip = sig
				return true
			end,
			afterShot = b.afterShot, hide = b.hide }
		added[#added + 1] = sc[1]
	end
	return added
end

return X
