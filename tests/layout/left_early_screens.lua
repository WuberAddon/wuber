-- Layout scene for the Drive console's "Left before the summon" card (riders who left the group or declined the invite
-- before the summon, with Block and Dismiss; Drive.Ready DR.LeftEarlyList, UI.Driver.Draw drawLeftEarly). Installed by
-- tests/layout/extra_screens.lua (X.install calls this file's install), so the scene works alone
-- (--screen console_left_early) and inside a whole sweep; its words are then drawn in the sweep (tests/locale/fit_coverage.txt).
--   console_left_early  the console open with nobody waiting, one rider who left the group and one who declined the invite
-- It builds on the lab's console_closed (an empty queue); the stub is the tour's own shot stub (L.PhotoKit), which
-- L.PhotoReset puts back before the next screen.
-- Returns install(L, W): adds the screen, returns the ids it added.
local X = {}

X.LEFT = { "Cal Rider", "Dan Moss" }

function X.install(L, W)
	local added = {}
	local DR, D = W.Drive, W.Driver
	if not (type(DR) == "table" and type(D) == "table" and type(DR.LeftEarlyList) == "function") then return added end
	local K = L.PhotoKit
	local function shotStub(tbl, key, value)
		local t = K and type(K.tour) == "function" and K.tour()
		if not (t and type(K.stub) == "function") then return false end
		t.shotStubs = t.shotStubs or {}
		t.shotStubs[#t.shotStubs + 1] = { tbl, key, tbl[key] }
		return K.stub(tbl, key, value)
	end
	local base, at
	for i, s in ipairs(L.PHOTO_SCREENS) do if s.id == "console_closed" then base, at = s, i end end
	if not (base and type(base.run) == "function") then return added end
	table.insert(L.PHOTO_SCREENS, at + 1, { id = "console_left_early", side = "driver", unfold = true,
		title = "Driver console: open, nobody waiting; one rider left the group and one declined the invite before the summon",
		run = function(w)
			local r = base.run(w)
			if r ~= true then return r end
			local dr = w.Drive
			local list = {
				{ key = X.LEFT[1]:lower(), name = X.LEFT[1], at = 0, why = "left" },
				{ key = X.LEFT[2]:lower(), name = X.LEFT[2], at = 0, why = "declined" },
			}
			if shotStub(dr, "LeftEarlyList", function() return list end) == false then return "no shot stub (L.PhotoKit)" end
			shotStub(dr, "IsOpen", function() return true end)
			shotStub(dr, "IsPaused", function() return false end)
			local d = w.Driver
			if type(d.RefreshNow) == "function" then d.RefreshNow() elseif type(d.Refresh) == "function" then d.Refresh(true) end
			-- the scene checks itself: the card is up with its title (a shot without it would prove nothing)
			local v = type(d.ui) == "table" and d.ui.console
			local card = type(v) == "table" and v.leftEarly
			if not (card and card:IsShown()) then return "the console shows no Left before the summon card" end
			if card.title:GetText() ~= w.L["Left before the summon"] then return "the card title reads: " .. tostring(card.title:GetText()) end
			return true
		end })
	added[#added + 1] = "console_left_early"
	return added
end

return X
