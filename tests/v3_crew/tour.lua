-- The extra shots of the part "crew" in the photo tour and the layout check. tests/layout/extra_screens.lua finds this file by
-- itself and says what an entry looks like. `at` is the place in the tour: a shot finds the game as the shot before left it.
local TOUR = {}

-- (one row in "No answer: <name> may not have Wuber": the setup's Step 2 and the Crew screen share it)
local function noAnswerWith(shotStub)
	return function(w)
		local DR = w.Drive
		if type(DR) ~= "table" then return "no Drive" end
		local key = "wolfgangbert"
		shotStub(DR, "Crew", function() return {} end)
		shotStub(DR, "Roster", function() return { { name = "Wolfgangbert", key = key, class = "WARLOCK" } } end)
		shotStub(DR, "offers", { [key] = { name = "Wolfgangbert", at = 0, state = "noapp" } })
		return true
	end
end

local function rowCheck(w, rows, want)
	for _, r in ipairs(rows or {}) do
		if type(r) == "table" and r.sub and r.IsShown and r:IsShown() and r.person then
			local txt = r.sub:GetText() or ""
			if txt ~= w.Lf("No answer: %s may not have Wuber", "Wolfgangbert") then return "the row says: " .. txt end
			if not (r.btn and r.btn:IsShown()) then return "no Add anyway button on the row" end
			-- whole, inside the row and clear of the button (the frame edges, in screen units)
			local sb, rb, sr, bl = r.sub:GetBottom(), r:GetBottom(), r.sub:GetRight(), r.btn:GetLeft()
			-- (a button on a line of its own, under the words, is clear of the line whatever its left edge)
			local bt = r.btn:GetTop()
			if bt and sb and bt <= sb + 0.5 then bl = nil end
			-- a client in another language: a longer line is a layout finding of that screen (not a broken run): said
			-- on stderr, the shot is still taken for the sweep's own checks
			if w.L["No answer: %s may not have Wuber"] ~= "No answer: %s may not have Wuber" then
				local why = (sb and rb and sb < rb and "the line runs below its row") or (sr and bl and sr > bl and "the line reaches the button")
					or (r.sub.IsTruncated and r.sub:IsTruncated() and "the line is cut")
				if why then io.stderr:write("layout note (" .. tostring(want) .. "): " .. why .. "\n") end
				return true
			end
			if sb and rb and sb < rb then return "the line runs below its row (" .. sb .. " < " .. rb .. ")" end
			if sr and bl and sr > bl then return "the line reaches the button (" .. sr .. " > " .. bl .. ")" end
			if r.sub.IsTruncated and r.sub:IsTruncated() then return "the line is cut" end
			return true
		end
	end
	return "no " .. want .. " row is showing"
end

TOUR[#TOUR + 1] = { at = 130, install = function(L, W, X, added)
	-- (round 47, AUD-147) the setup's Step 2 (and the Crew screen) with one row in "No answer: <name> may not have Wuber"
	-- for the longest allowed name (12 letters) and the Add anyway button showing: the line must be whole, inside its
	-- row and clear of the button, at every size
	local wizBase = X.shot(L, "wizard_summoner")
	local noAnswer = noAnswerWith(X.shotStub(L))
	if wizBase and type(wizBase.run) == "function" then
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "wizard_noanswer_long", side = "driver", video = true,
			title = "Setup step 2: a 12-letter name with \"No answer\" and the Add anyway button",
			run = function(w)
				local r = wizBase.run(w)
				if r ~= true then return r end
				return noAnswer(w)
			end,
			post = function(w)
				if not w.UI.ShowDrive("wizard") then return "no setup screen" end
				local ui = type(w.Driver) == "table" and w.Driver.ui
				local s = type(ui) == "table" and type(ui.subs) == "table" and ui.subs.wizard
				if not (type(s) == "table" and type(s.paint) == "function") then return "no setup screen" end
				s.choice, s.step = "friends", 2
				s.paint()
				return rowCheck(w, s.people and s.people.list, "setup")
			end }
		added[#added + 1] = "wizard_noanswer_long"
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "wizard_find_two_clickers", side = "driver", video = true,
			title = "Setup step 2: Just me opens Find two clickers",
			run = function(w)
				local r = wizBase.run(w)
				if r ~= true then return r end
				if not w.UI.ShowDrive("wizard") then return "no setup screen" end
				local ui = type(w.Driver) == "table" and w.Driver.ui
				local s = type(ui) == "table" and type(ui.subs) == "table" and ui.subs.wizard
				if not (type(s) == "table" and type(s.paint) == "function") then return "no setup screen" end
				s.choice, s.step = "solo", 2
				s.paint()
				return true
			end }
		added[#added + 1] = "wizard_find_two_clickers"
	end
end }

TOUR[#TOUR + 1] = { at = 150, install = function(L, W, X, added)
	-- the same line on the Crew screen
	local wizBase = X.shot(L, "wizard_summoner")
	local noAnswer = noAnswerWith(X.shotStub(L))
	if wizBase and type(wizBase.run) == "function" then
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "crew_noanswer_long", side = "driver", video = true,
			title = "Your crew: a 12-letter name with \"No answer\" and the Add anyway button",
			run = function(w)
				local r = wizBase.run(w)
				if r ~= true then return r end
				return noAnswer(w)
			end,
			post = function(w)
				if not w.UI.ShowDrive("crew") then return "no crew screen" end
				local ui = type(w.Driver) == "table" and w.Driver.ui
				local s = type(ui) == "table" and type(ui.subs) == "table" and ui.subs.crew
				if type(s) ~= "table" then return "no crew screen" end
				if type(s.paint) == "function" then s.paint() end
				local rows = {}
				for _, key in ipairs({ "others", "members" }) do
					if type(s[key]) == "table" and type(s[key].list) == "table" then
						for _, r in ipairs(s[key].list) do rows[#rows + 1] = r end
					end
				end
				return rowCheck(w, rows, "crew")
			end }
		added[#added + 1] = "crew_noanswer_long"
	end
end }

return TOUR
