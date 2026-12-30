-- Layout scenes for 2.9.2 "Reset my earnings" in Settings > Driving:
--   settings_reset_earnings          the Driving section scrolled to show the "Reset my earnings" row and Reset pill
--   settings_reset_earnings_confirm  the same with Reset clicked so the confirm step ([Reset] / [Cancel]) is open
local X = {}

function X.install(L, W)
	local added = {}
	local byId = {}
	for _, s in ipairs(L.PHOTO_SCREENS or {}) do byId[s.id] = s end
	if not byId.settings_driving then return added end

	local function scrollToRow(w)
		local st = w.UI and w.UI.settings
		local r = st and st.resetEarningsRow
		if not (st and r and st.clip and st.content) then return "missing resetEarningsRow" end
		local ct = st.content.GetTop and st.content:GetTop()
		local rb = r.GetBottom and r:GetBottom()
		local clipH = st.clip.GetHeight and st.clip:GetHeight() or 400
		if ct and rb then
			local target = math.max(st.scrollMin or 0, math.min(st.scrollMax or 0, (ct - rb) - clipH + 24))
			st.scrollTarget, st.scroll = target, target
			st.content:ClearAllPoints()
			st.content:SetPoint("TOPLEFT", st.clip, "TOPLEFT", 0, st.scroll)
		end
		return true
	end

	local function make(id, title, openConfirm)
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = {
			id = id,
			side = "driver",
			unfold = true,
			title = title,
			run = function(w)
				local res = byId.settings_driving.run(w)
				if res ~= true then return res end
				local sc = scrollToRow(w)
				if sc ~= true then return sc end
				local st = w.UI.settings
				if openConfirm then
					if type(st.resetEarningsOpen) ~= "function" then return "missing resetEarningsOpen" end
					st.resetEarningsOpen() -- (the page itself brings the whole question into the view)
					if not (st.resetEarningsConfirm and st.resetEarningsConfirm:IsShown()) then
						return "confirm step did not open"
					end
				end
				return true
			end,
			afterShot = function(w)
				local st = w.UI and w.UI.settings
				if st and type(st.resetEarningsClose) == "function" then st.resetEarningsClose() end
			end,
		}
		added[#added + 1] = id
	end

	make("settings_reset_earnings", "Settings > Driving scrolled to Reset my earnings (2.9.2)", false)
	make("settings_reset_earnings_confirm", "Settings > Driving with Reset my earnings confirm open (2.9.2)", true)
	return added
end

return X
