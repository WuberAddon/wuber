-- Layout scenes for the "Heard in chat" block on Home. Installed by tests/layout/extra_screens.lua at its end (X.install calls this
-- file's install), so they work alone (--screen home_heard) and inside a whole sweep. The setting and the rows are stubs for this
-- shot only (L.PhotoReset puts them back).
--   home_heard        the drivers' list with the block under it: 8 rows, the longest place and name, a price and "no price given"
--   home_heard_few    the same with two rows
--   home_heard_empty  nobody online: the block stands above the empty state
-- Returns install(L, W): adds the screens, returns the ids it added.
local X = {}

function X.install(L, W)
	local added = {}
	if type(W.Heard) ~= "table" then return added end
	local K = L.PhotoKit
	local function base(id)
		for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == id then return s end end
	end
	local function shotStub(tbl, key, value)
		local t = K and type(K.tour) == "function" and K.tour()
		if not (t and type(K.stub) == "function") then return false end
		t.shotStubs = t.shotStubs or {}
		t.shotStubs[#t.shotStubs + 1] = { tbl, key, tbl[key] }
		return K.stub(tbl, key, value)
	end
	local PLACES = { "Blackrock Depths", "Stratholme", "Thunder Bluff", "Undercity", "Orgrimmar", "Booty Bay", "Gadgetzan", "Ratchet" }
	local function rows(n)
		local out = {}
		for i = 1, n do
			out[i] = { key = "seller" .. i, name = i == 1 and "Alexandrina Longname" or ("Seller " .. string.char(64 + i)), place = PLACES[i],
				price = (i % 2 == 1) and (i * 5000) or nil, at = (W.Now and W.Now() or 0) - i * 40, where = "Trade", text = "WTS summons" }
		end
		return out
	end
	local function scene(id, baseId, title, n)
		local b = base(baseId)
		if not (b and type(b.run) == "function") then return end
		local e = {}
		for k, v in pairs(b) do e[k] = v end
		e.id, e.title = id, title
		e.run = function(w, view)
			shotStub(w.db, "heardSellers", true)
			shotStub(w.Heard, "List", function() return rows(n) end)
			local r = b.run(w, view)
			if r ~= true then return r end
			if w.UI.RefreshNow then w.UI.RefreshNow() end
			return true
		end
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = e
		added[#added + 1] = id
	end
	scene("home_heard", "home_empty", "Rider home, nobody online: the Heard in chat block above the empty state, eight rows", 8)
	scene("home_heard_few", "home_empty", "Rider home, nobody online: the Heard in chat block above the empty state, two rows", 2)
	scene("home_heard_empty", "home_empty", "Rider home, nobody online: the Heard in chat block above the empty state", 2)
	return added
end

return X
