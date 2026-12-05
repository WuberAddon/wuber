-- Layout scene change for the 2.6.0 look's Crew names line (UI.Driver.Draw drawNames): on the lab's "console_closed" shot
-- the crew's summoners take turns (a main caster, me, and the cast order me, Vex, Nyla: Draw.lua takingTurns), so the
-- line under the Crew heading reads "You · Vex · Nyla · Bea" with "Taking turns" at its right. So "Taking turns" is drawn
-- in the sweep (tests/locale/fit_coverage.txt) and the layout check measures it in every language. No new screen: the
-- shot's run is wrapped here (installed by tests/layout/extra_screens.lua), so the lab need not change and the probe gate
-- sees the same screens. The turn order is a shot stub (L.PhotoKit), which L.PhotoReset puts back before the next screen.
-- The scene checks itself: no "Taking turns", no shot. Without a tour's shot stubs (the button suite's world) the shot
-- stays exactly as the lab makes it.
-- Returns install(L, W): wraps the shot, returns the ids it added (none).
local X = {}

X.SHOTS = { console_closed = { "vex ember", "nyla frost" } }

function X.install(L, W)
	local added = {}
	local K = L.PhotoKit
	local function shotStub(tbl, key, value)
		local t = K and type(K.tour) == "function" and K.tour()
		if not (t and type(K.stub) == "function") then return false end
		t.shotStubs = t.shotStubs or {}
		t.shotStubs[#t.shotStubs + 1] = { tbl, key, tbl[key] }
		return K.stub(tbl, key, value)
	end
	for _, s in ipairs(L.PHOTO_SCREENS) do
		local others = X.SHOTS[s.id]
		if others and type(s.run) == "function" and not s.crewTurns then
			local run = s.run
			s.crewTurns = true
			s.run = function(w, ...)
				local r = run(w, ...)
				if r ~= true then return r end
				local DR = w.Drive
				if type(DR) ~= "table" then return r end
				local me = w.myKey or "anita lift"
				local order = { me }
				for _, k in ipairs(others) do order[#order + 1] = k end
				-- (outside a photo tour there is no shot stub: the shot stays as the lab made it)
				if shotStub(DR, "MainCaster", function() return me end) == false then return r end
				shotStub(DR, "CastOrder", function() return order end)
				shotStub(DR, "MayCast", function() return true, me end)
				local d = w.Driver
				if type(d.RefreshNow) == "function" then d.RefreshNow() elseif type(d.Refresh) == "function" then d.Refresh(true) end
				-- (unfolded, the crew is in the side pane: the line is the folded console's)
				if type(d.Wide) == "function" and d.Wide("console") then return r end
				local v = type(d.ui) == "table" and d.ui.console
				local turns = type(v) == "table" and v.crewTurns
				if not (turns and turns:IsShown()) then return "the console's Crew line shows no Taking turns" end
				return true
			end
		end
	end
	return added
end

return X
