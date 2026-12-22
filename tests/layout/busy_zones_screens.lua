-- Layout scene changes for the 2.6.0 busy-zone hint (UI.Driver.Demand's drawBusy), on the two lab shots the layout check
-- maps to UI/Driver/Demand: "demand" (the console's "what riders want" page) also shows "4 riders looking for a ride" with
-- "2 of them to Orgrimmar" under it, and "pvp" (the console with the PvP warning) "1 rider looking for a ride" (no zone
-- known). So both forms and the zone part are drawn in the sweep (tests/locale/fit_coverage.txt) and the layout check
-- measures them. No new screen: the shots' runs are wrapped here (installed by tests/layout/extra_screens.lua), so the lab
-- need not change and the probe gate sees the same screens (the line is not a control: a tip only). The demo summary is a
-- shot stub (L.PhotoKit), which L.PhotoReset puts back before the next screen. Each scene checks itself: no line, no shot.
-- Without a tour's shot stubs (the button suite's world) the shots stay exactly as the lab makes them.
-- Returns install(L, W): wraps the shots, returns the ids it added (none).
local X = {}

X.SHOTS = {
	demand = { riders = 5, asking = 3, checking = 2, zones = { { zone = "Orgrimmar", riders = 2 }, { zone = "The Barrens", riders = 1 } } },
	pvp = { riders = 2, asking = 1, checking = 1, zones = {} },
}

function X.install(L, W)
	local added = {}
	local BZ = W.BusyZones
	if not (type(BZ) == "table" and type(BZ.Summary) == "function") then return added end
	local K = L.PhotoKit
	local function shotStub(tbl, key, value)
		local t = K and type(K.tour) == "function" and K.tour()
		if not (t and type(K.stub) == "function") then return false end
		t.shotStubs = t.shotStubs or {}
		t.shotStubs[#t.shotStubs + 1] = { tbl, key, tbl[key] }
		return K.stub(tbl, key, value)
	end
	for _, s in ipairs(L.PHOTO_SCREENS) do
		local demo = X.SHOTS[s.id]
		if demo and type(s.run) == "function" and not s.busyZones then
			local run = s.run
			s.busyZones = true
			s.run = function(w, ...)
				local r = run(w, ...)
				if r ~= true then return r end
				local bz = w.BusyZones
				if type(bz) ~= "table" then return r end
				-- (outside a photo tour, as in the button suite's world, there is no shot stub: the shot stays as the lab made it)
				if shotStub(bz, "Summary", function() return demo end) == false then return r end
				if type(w.Drive) == "table" and type(w.Drive.Sorted) == "function" then
					shotStub(w.Drive, "Sorted", function() return {} end)
				end
				local d = w.Driver
				if type(d.RefreshNow) == "function" then d.RefreshNow() elseif type(d.Refresh) == "function" then d.Refresh(true) end
				local v = type(d.ui) == "table" and d.ui.console
				local line = type(v) == "table" and v.busy
				if not (line and line:IsShown()) then return "the console shows no busy-zone line" end
				local want
				if demo.asking > 0 then
					want = w.Plural(demo.asking, "%d rider asked for a summon in the last 10 minutes", "%d riders asked for a summon in the last 10 minutes")
				else
					want = w.Plural(demo.checking, "%d Wuber player checked for drivers", "%d Wuber players checked for drivers")
				end
				if line.text:GetText() ~= want then return "the busy-zone line reads: " .. tostring(line.text:GetText()) end
				local top = demo.zones[1]
				if top then
					local z = w.Lf("%d of them to %s", top.riders, w.PlaceLabel(top.zone))
					if not (line.sub:IsShown() and tostring(line.sub:GetText()):sub(1, #z) == z) then return "the busy-zone line's zone reads: " .. tostring(line.sub:GetText()) end
				elseif line.sub:GetText() ~= (demo.asking > 0 and demo.checking > 0 and w.Plural(demo.checking, "%d Wuber player checked for drivers", "%d Wuber players checked for drivers") or "") then
					return "the busy-zone line shows a zone with none known"
				end
				return true
			end
		end
	end
	return added
end

return X
