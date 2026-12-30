-- 3.0.0: a code typed with "/wuber vig" while nobody has told Wuber what type of server this is can't be checked. It used to be met with
-- silence; now a note says what to do first and leads to that setting. A code that is wrong is still met with silence.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local SERVER = 7401 -- (in no table of Wuber's)

local function scene(simple)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { simple = simple })
	w:player(T.TESTCHAR).serverId = SERVER
	r.player.serverId = SERVER
	T.settle(w)
	eq(r.W.RulesetKnown(), nil, "control: the type is not known")
	return w, r, r.W
end
local function note(r) return r:findText("Pick your server type first", false, true)[1] end

test("a code before the server type is known: the note, and its button opens Settings at the choice", function()
	for _, simple in ipairs({ true, false }) do
		local w, r, W = scene(simple)
		W.SlashCommand("vig")
		w:advance(1)
		ok(not note(r), "no code: nothing")
		W.SlashCommand("vig ANY-CODE")
		w:advance(1)
		ok(note(r), "the note is there")
		eq(next(W.db.vigProofs or {}), nil, "nothing is saved")
		ok(r:clickText("Settings"), "its button")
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
		W.SlashCommand("vig ANY-CODE")
		w:advance(1)
		ok(not note(r), "known: a wrong code is met with silence")
		T.clean(w)
	end
end)
