-- Layout scene for the Drive console's raid-end card (2.6.3 09b: "Raid summons are done. Open to everyone for 15 minutes?").
-- Installed by tests/layout/extra_screens.lua.
local X = {}

function X.install(L, W)
	local added = {}
	local DR, D = W.Drive, W.Driver
	if not (type(DR) == "table" and type(D) == "table" and type(D.ShowRaidCard) == "function") then return added end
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
	table.insert(L.PHOTO_SCREENS, at + 1, { id = "console_raid_card", side = "driver", unfold = true,
		title = "Driver console: raid summons stopped with the crew still in the group, offering to open for 15 minutes",
		run = function(w)
			local r = base.run(w)
			if r ~= true then return r end
			local d = w.Driver
			if shotStub(d, "ShowRaidCard", function() return true end) == false then return "no shot stub (L.PhotoKit)" end
			if type(d.RefreshNow) == "function" then d.RefreshNow() elseif type(d.Refresh) == "function" then d.Refresh(true) end
			local v = type(d.ui) == "table" and d.ui.console
			local card = type(v) == "table" and v.raidCard
			if not (card and card:IsShown()) then return "the console shows no raid end card" end
			if card.text:GetText() ~= w.L["Raid summons are done. Open to everyone for 15 minutes?"] then
				return "the raid card text reads: " .. tostring(card.text:GetText())
			end
			return true
		end })
	added[#added + 1] = "console_raid_card"
	return added
end

return X
