-- The extra shots of the part "queue" in the photo tour and the layout check. tests/layout/extra_screens.lua finds this file by
-- itself and says what an entry looks like. `at` is the place in the tour: a shot finds the game as the shot before left it.
local TOUR = {}

-- (FIX3 group E) the game's word on a rider's summon, on the console's rows and the big button: its scenes are in
--  (console_summon_seen, console_summon_long, float_summon_held)
TOUR[#TOUR + 1] = { at = 190, file = "f3_e_screens.lua" }

TOUR[#TOUR + 1] = { at = 250, install = function(L, W, X, added)
	-- a lead Wuber whispered, and one the driver whispered by hand
	local base = X.shot(L, "console_open")
	if base and type(base.run) == "function" then
		local savedCustomers, savedReplied
		local function restoreCustomers(w)
			if not savedCustomers then return end
			local prev = savedCustomers
			local prevRep = savedReplied
			savedCustomers, savedReplied = nil, nil
			local dr = type(w) == "table" and w.Drive
			if type(dr) == "table" then
				if type(dr.customers) == "table" then
					for k in pairs(dr.customers) do dr.customers[k] = nil end
					for k, v in pairs(prev) do dr.customers[k] = v end
				else
					dr.customers = prev
				end
				if prevRep and type(dr.db) == "table" and type(dr.db.replied) == "table" then
					dr.db.replied[prevRep.k] = prevRep.v
				end
				if type(w.Driver) == "table" and type(w.Driver.RefreshNow) == "function" then
					pcall(w.Driver.RefreshNow)
				end
			end
		end
		if type(L.PhotoReset) == "function" then
			local prevReset = L.PhotoReset
			L.PhotoReset = function(w, ...)
				restoreCustomers(w)
				return prevReset(w, ...)
			end
		end
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "console_lead_whispered", side = "driver", unfold = true,
			title = "Driver console: lead row with whispered chip",
			run = function(w)
				local dr = w.Drive
				if type(dr) ~= "table" or type(dr.Lead) ~= "function" then return "no W.Drive" end
				local r = base.run(w)
				if r ~= true then return r end
				savedCustomers = {}
				if type(dr.customers) == "table" then
					for k, v in pairs(dr.customers) do
						savedCustomers[k] = v
						dr.customers[k] = nil
					end
				end
				local c = dr.Lead("Dan Miller", "anyone doing summons today? need to get to Orgrimmar soon pls", "relay")
				if c then c.heardVia = "mia"; c.heardKind = "i" end
				if c and type(dr.ReplyNote) == "function" then dr.ReplyNote(c.name, true, nil, "auto") end
				local c2 = dr.Lead("Eva Stone", "WTB summon to Orgrimmar", "public")
				if c2 and type(dr.ReplyHeard) == "function" then
					local dk = w.Key(c2.name)
					savedReplied = { k = dk, v = type(dr.db) == "table" and type(dr.db.replied) == "table" and dr.db.replied[dk] or nil }
					dr.ReplyHeard(dk)
				end
				if c2 and type(dr.ReplyNote) == "function" then dr.ReplyNote(c2.name, true, nil, "hand") end
				if w.Driver and w.Driver.RefreshNow then w.Driver.RefreshNow() end
				return true
			end,
			hide = function()
				restoreCustomers(W)
			end }
		added[#added + 1] = "console_lead_whispered"
	end
end }

-- (3.0.4) "Clicker" on the row of somebody who never asked for a ride
TOUR[#TOUR + 1] = { at = 252, file = "clicker_row_screens.lua" }

-- (design round 4, group D) Wuber's own tooltip at the screen's edge and with many words: the scenes' own file
TOUR[#TOUR + 1] = { at = 440, file = "d4_d_screens.lua" }

-- Can riders see you? row and check sheet over sixteen states
TOUR[#TOUR + 1] = { at = 520, file = "reach_screens.lua" }

return TOUR
