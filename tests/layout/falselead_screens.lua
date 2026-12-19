-- Layout scene for #1131 (Oops, false lead):
--   sheet_falselead_menu   the row menu of a lead heard in chat: Invite, "Oops, false lead", Take off the list, Block
-- Installed by tests/layout/extra_screens.lua so it works alone (--screen sheet_falselead_menu) and in a sweep.
local X = {}

function X.install(L, W)
	local added = {}
	local DR = W and W.Drive
	if not (type(DR) == "table" and type(DR.CanFalseLead) == "function") then return added end

	local byId = {}
	for _, s in ipairs(L.PHOTO_SCREENS) do byId[s.id] = s end
	if not byId.console_closed then return added end

	local K = L.PhotoKit
	local function shotStub(tbl, key, value)
		local t = K and type(K.tour) == "function" and K.tour()
		if not (t and type(K.stub) == "function") then return false end
		t.shotStubs = t.shotStubs or {}
		t.shotStubs[#t.shotStubs + 1] = { tbl, key, tbl[key] }
		return K.stub(tbl, key, value)
	end

	local function add(s)
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = s
		added[#added + 1] = s.id
	end

	add({
		id = "sheet_falselead_menu",
		side = "driver",
		title = "Row Options menu of a lead heard in chat: Oops, false lead",
		run = function(w)
			local r = byId.console_closed.run(w)
			if r ~= true then return r end
			local c = { name = "Dan Rider", key = "dan rider", state = "lead", source = "public", msg = "anyone summon uc", price = 0, paid = 0, at = 0 }
			shotStub(w.Drive, "RaidMode", function() return false end)
			shotStub(w.Drive, "customers", { ["dan rider"] = c })
			if w.Driver and type(w.Driver.OpenMenu) == "function" then w.Driver.OpenMenu(c) end
			return true
		end,
	})

	return added
end

return X
