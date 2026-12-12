-- Layout scenes for 2.6.5 step 09h-a (#766 Ride coupons):
--   coupon_console     Driver console row with "Coupon available" chip
--   coupon_customers   Customers screen (folded + unfolded) with new-name "Issue coupon" card & active coupon pane
--   sheet_coupon_note  Customer Note sheet with "Coupon available", "Redeem coupon" and "Cancel"
-- Installed by tests/layout/extra_screens.lua so each works alone (--screen coupon_*) and in a sweep.
local X = {}

function X.install(L, W)
	local added = {}
	local DR = W and W.Drive
	if not (type(DR) == "table" and type(DR.IssueCoupon) == "function") then return added end

	local byId = {}
	for _, s in ipairs(L.PHOTO_SCREENS) do byId[s.id] = s end
	if not (byId.console_closed and byId.note and byId.menu_chat) then return added end

	local K = L.PhotoKit
	local function shotStub(tbl, key, value)
		local t = K and type(K.tour) == "function" and K.tour()
		if not (t and type(K.stub) == "function") then return false end
		t.shotStubs = t.shotStubs or {}
		t.shotStubs[#t.shotStubs + 1] = { tbl, key, tbl[key] }
		return K.stub(tbl, key, value)
	end

	local savedCoupons, hadCoupons
	local function saveCoupons(w)
		if hadCoupons == nil and type(w) == "table" and type(w.db) == "table" then
			hadCoupons = w.db.coupons ~= nil
			savedCoupons = w.db.coupons
		end
	end
	local function restoreCoupons(w)
		if hadCoupons ~= nil and type(w) == "table" and type(w.db) == "table" then
			if hadCoupons then w.db.coupons = savedCoupons else w.db.coupons = nil end
		end
		hadCoupons, savedCoupons = nil, nil
	end

	if type(L.PhotoReset) == "function" then
		local prevReset = L.PhotoReset
		L.PhotoReset = function(w, ...)
			restoreCoupons(w)
			return prevReset(w, ...)
		end
	end

	local function add(spec)
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = spec
		added[#added + 1] = spec.id
	end

	add({
		id = "coupon_console",
		side = "driver",
		unfold = false,
		title = "Driver console: queue row with Coupon redeemed chip",
		run = function(w)
			local r = byId.console_closed.run(w)
			if r ~= true then return r end
			saveCoupons(w)
			w.Drive.IssueCoupon("Dan")
			local c = { name = "Dan", key = "dan", state = "invited", source = "wuber", price = 0, paid = 0, coupon = "redeemed", at = 0 }
			shotStub(w.Drive, "IsOpen", function() return true end)
			shotStub(w.Drive, "Selling", function() return true end)
			shotStub(w.Drive, "IsPaused", function() return false end)
			shotStub(w.Drive, "Plan", function() return { color = "go", title = "Open", sub = "" } end)
			shotStub(w.Drive, "customers", { dan = c })
			shotStub(w.Drive, "Sorted", function() return { c } end)
			if w.Driver and w.Driver.RefreshNow then w.Driver.RefreshNow() end
			local row = w.Driver and w.Driver.ui and w.Driver.ui.console and w.Driver.ui.console.rows and w.Driver.ui.console.rows[1]
			if not (row and row.coupon and row.coupon:IsShown()) then return "coupon_console: row.coupon not shown" end
			return true
		end,
	})

	add({
		id = "coupon_customers",
		side = "driver",
		unfold = true,
		title = "Customers: new-name Issue coupon card and active coupon pane",
		run = function(w)
			local r = byId.console_closed.run(w)
			if r ~= true then return r end
			saveCoupons(w)
			w.Drive.IssueCoupon("Dan")
			local nowT = type(time) == "function" and time() or 1765520000
			shotStub(w.Drive, "Customers", function()
				return {
					{ key = "dan", name = "Dan", rides = 2, last = nowT - 86400, place = "Undercity", coupon = "available" },
				}
			end)
			if w.UI and type(w.UI.ShowDrive) == "function" then w.UI.ShowDrive("customers") end
			local s = w.UI and w.UI.drive and w.UI.drive.screens and w.UI.drive.screens.customers
			if s and s.search then
				s.picked = "Dan"
				s.search:SetText("Mira")
				if s.update then s.update() end
			end
			return true
		end,
	})

	add({
		id = "sheet_coupon_note",
		side = byId.note.side,
		unfold = byId.note.unfold,
		title = "Customer Note sheet: Coupon available, Redeem coupon and Cancel",
		run = function(w)
			local r = byId.note.run(w)
			if r ~= true then return r end
			saveCoupons(w)
			w.Drive.IssueCoupon("Dan Rider")
			if w.Driver and type(w.Driver.ShowSheet) == "function" then w.Driver.ShowSheet("note", { name = "Dan Rider" }) end
			return true
		end,
	})

	add({
		id = "sheet_coupon_redeemed",
		side = byId.note.side,
		unfold = byId.note.unfold,
		title = "Customer Note sheet: Coupon redeemed and Issue coupon",
		run = function(w)
			local r = byId.note.run(w)
			if r ~= true then return r end
			saveCoupons(w)
			w.Drive.IssueCoupon("Dan Rider")
			w.Drive.RedeemCoupon("Dan Rider", "manual")
			if w.Driver and type(w.Driver.ShowSheet) == "function" then w.Driver.ShowSheet("note", { name = "Dan Rider" }) end
			return true
		end,
	})

	add({
		id = "sheet_coupon_menu",
		side = "driver",
		title = "Row Options menu: Redeem coupon when rider holds an available coupon",
		run = function(w)
			local r = byId.console_closed.run(w)
			if r ~= true then return r end
			saveCoupons(w)
			w.Drive.IssueCoupon("Dan Rider")
			local c = { name = "Dan Rider", key = "dan rider", state = "invited", source = "wuber", price = 0, paid = 0, coupon = "available", at = 0 }
			shotStub(w.Drive, "RaidMode", function() return false end)
			shotStub(w.Drive, "customers", { ["dan rider"] = c })
			if w.Driver and type(w.Driver.OpenMenu) == "function" then w.Driver.OpenMenu(c) end
			return true
		end,
	})

	return added
end

return X
