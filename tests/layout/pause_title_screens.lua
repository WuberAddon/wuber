-- Layout scene for 2.6.2 step 07: the automatic-pause title ("Paused: crew not complete") drawn at heading size (17 px)
-- on one line in both the docked Drive slot and the big button, with the sub line in full white. Installed by
-- tests/layout/extra_screens.lua.
local X = {}

function X.install(L, W)
	local added = {}
	local DR, D = W.Drive, W.Driver
	if not (type(DR) == "table" and type(D) == "table") then return added end
	local K = L.PhotoKit
	local function shotStub(tbl, key, value)
		local t = K and type(K.tour) == "function" and K.tour()
		if not (t and type(K.stub) == "function") then return false end
		t.shotStubs = t.shotStubs or {}
		t.shotStubs[#t.shotStubs + 1] = { tbl, key, tbl[key] }
		return K.stub(tbl, key, value)
	end
	local function screen(id)
		for i, s in ipairs(L.PHOTO_SCREENS) do if s.id == id then return s, i end end
	end
	local function addAfter(base, s)
		local _, at = screen(base)
		table.insert(L.PHOTO_SCREENS, (at or #L.PHOTO_SCREENS) + 1, s)
		added[#added + 1] = s.id
	end
	local base = screen("console_closed")
	if not (base and type(base.run) == "function") then return added end
	addAfter("console_closed", {
		id = "console_pause_crew",
		side = "driver",
		unfold = true,
		title = "Driver console: open, paused for crew not complete at heading size (one line)",
		run = function(w)
			local r = base.run(w)
			if r ~= true then return r end
			local dr, d = w.Drive, w.Driver
			if shotStub(dr, "IsOpen", function() return true end) == false then return "no shot stub (L.PhotoKit)" end
			shotStub(dr, "IsPaused", function() return false end)
			shotStub(dr, "AutoPauseReason", function() return "crew" end)
			shotStub(dr, "AutoPauseLine", function() return w.L["Paused: crew not complete"] end)
			shotStub(dr, "Plan", function()
				return {
					marks = {},
					color = "wait",
					title = w.L["Paused: crew not complete"],
					titleSize = "heading",
					sub = w.L["Open needs 2 others in your group to click the portal: invite them from Crew."],
				}
			end)
			if type(dr.Button) == "table" and type(dr.Button.Refresh) == "function" then dr.Button.Refresh() end
			if type(d.RefreshNow) == "function" then d.RefreshNow() elseif type(d.Refresh) == "function" then d.Refresh(true) end
			local slot = type(d.ui) == "table" and d.ui.console and d.ui.console.slot
			if not (slot and slot.title and slot.title.wuberBase == 17 and slot.title.wuberPx and slot.title.wuberPx <= 17) then
				return "slot title not at heading size (<=17 px): base=" .. tostring(slot and slot.title and slot.title.wuberBase)
					.. " px=" .. tostring(slot and slot.title and slot.title.wuberPx)
			end
			local b = dr.button
			if not (b and b.title and b.title.wuberBase == 17 and b.title.wuberPx and b.title.wuberPx <= 17 and b.title.wuberLines == nil) then
				return "button title not 1 line at heading size (<=17 px): base=" .. tostring(b and b.title and b.title.wuberBase)
					.. " px=" .. tostring(b and b.title and b.title.wuberPx)
					.. " lines=" .. tostring(b and b.title and b.title.wuberLines)
			end
			return true
		end,
	})
	return added
end

return X
