-- Settings opened at the server type (UI.OpenSettings("realm")): the types to choose from stand on the screen, inside the page, and a click on
-- one chooses it. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local SERVER = 7401 -- (in no table of Wuber's)

test("settings at the server type: the types stand inside the page as it opens, and a click on one chooses it", function()
	for _, simple in ipairs({ true, false }) do
		local w = T.newWorld()
		local r = T.rider(w, T.TESTCHAR, { simple = simple })
		w:player(T.TESTCHAR).serverId = SERVER
		r.player.serverId = SERVER
		T.settle(w)
		local W = r.W
		eq(W.RulesetKnown(), nil, "control: the type is not known")
		W.UI.OpenSettings("realm")
		w:advance(2)
		eq(W.UI.SettingsShown(), true, "Settings is open")
		local st = W.Mod("UI.Settings.Rows").st
		local types = st.controls.realmTypeTypes
		ok(types and T.H.visible(types.PvP), "with the types to choose from on the screen")
		local clip = st.clip
		ok(types.PvP:GetTop() <= clip:GetTop() + 1 and types.PvP:GetBottom() >= clip:GetBottom() - 1, "inside the page as it stands: "
			.. types.PvP:GetTop() .. " in " .. clip:GetTop() .. " to " .. clip:GetBottom())
		r:clickOn(types.PvP)
		w:advance(8)
		ok(W.RulesetKnown(), "chosen")
		T.clean(w)
	end
end)
