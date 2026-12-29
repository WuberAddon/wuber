-- Layout scenes for 2.8.2 BALLER MODE's Gold Aviator Shades (the maintainer's test of 2.8.1: the shades dropped off a
-- head that already had the crown):
--   baller_stack       over your own head, mid-screen: the founder's crown, your Pioneer emblem (the preview) and the
--                      Gold Aviator Shades together, one above the other (the scene fails when any two overlap)
--   tip_baller_shades  the Trips card with the Silver Badge's tooltip up: "Gold Aviator Shades: 2 days 14 hours left"
-- Installed by tests/layout/extra_screens.lua.
local X = {}

function X.install(L, W)
	local added = {}
	if not (type(W.Plates) == "table" and type(W.Plates.BallerEnsureSelf) == "function" and type(W.BallerShadesLine) == "function") then
		return added
	end
	local saved
	local function restore(w)
		if not saved then return end
		local s = saved
		saved = nil
		w.IsCreator = s.isCreator
		if w.db then w.db.ballerShadesUntil, w.db.ballerBadge = s.untilAt, s.badge end
		if type(w.Emblem) == "table" and type(w.Emblem.Preview) == "function" and s.preview then pcall(w.Emblem.Preview, false) end
		local me = w.myKey or (w.Me and w.Key(w.Me()))
		if me and type(w.BallerMark) == "function" then pcall(w.BallerMark, me, "0") end
		if type(w.Plates.EnsureSelf) == "function" then pcall(w.Plates.EnsureSelf) end
		if type(w.Theme) == "table" and type(w.Theme.TipHide) == "function" then pcall(w.Theme.TipHide) end
	end
	if type(L.PhotoReset) == "function" then
		local prevReset = L.PhotoReset
		L.PhotoReset = function(w, ...)
			restore(w or W)
			return prevReset(w, ...)
		end
	end
	local function keep(w)
		saved = saved or { isCreator = w.IsCreator, untilAt = w.db and w.db.ballerShadesUntil, badge = w.db and w.db.ballerBadge, preview = false }
	end
	local function top(h, size)
		local up = h and h:IsShown() and tonumber(h.lastUp)
		return up and (up + size) or nil, up
	end

	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = {
		id = "baller_stack",
		side = "rider",
		noWin = true,
		wait = 0.6,
		title = "Over your own head: the founder's crown, your Pioneer emblem and the BALLER Gold Aviator Shades, stacked, none covering another",
		run = function(w)
			keep(w)
			if w.UI and w.UI.state and w.UI.state.win and w.UI.state.win.Hide then w.UI.state.win:Hide() end
			local me = w.myKey or (w.Me and w.Key(w.Me()))
			if not me then return "no key of my own" end
			w.IsCreator = function(k) return k == me end
			w.Plates.EnsureSelf()
			if type(w.Emblem) == "table" and type(w.Emblem.Preview) == "function" then
				w.Emblem.Preview(true)
				saved.preview = true
			end
			w.BallerMark(me, "2")
			w.Plates.BallerEnsureSelf()
			return true
		end,
		post = function(w)
			local crown = w.Plates.SelfCrown()
			local e = type(w.Emblem) == "table" and w.Emblem.SelfHolder and w.Emblem.SelfHolder() or nil
			local shades = w.Plates.BallerSelf()
			if not (crown and crown:IsShown()) then return "the crown does not show" end
			if not (shades and shades:IsShown()) then return "the shades do not show" end
			local crownTop = top(crown, 46)
			local eTop, eUp = top(e, e and tonumber(e.stackSize) or 0)
			local _, sUp = top(shades, 44)
			if eUp and eUp < crownTop then return ("the emblem (%s) overlaps the crown (top %s)"):format(eUp, crownTop) end
			if sUp < crownTop then return ("the shades (%s) overlap the crown (top %s)"):format(sUp, crownTop) end
			if eTop and sUp < eTop then return ("the shades (%s) overlap the emblem (top %s)"):format(sUp, eTop) end
			return true
		end,
		afterShot = function() restore(W) end,
		hide = function() restore(W) end,
	}
	added[#added + 1] = "baller_stack"

	local base
	for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == "trips" then base = s end end
	if base and type(base.run) == "function" then
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = {
			id = "tip_baller_shades",
			side = "rider",
			title = "Trips: the Silver Badge's tooltip says how long the Gold Aviator Shades still last",
			run = function(w)
				keep(w)
				local wall = type(w.WallNow) == "function" and w.WallNow() or 0
				w.db.ballerBadge = w.db.ballerBadge or 1
				w.db.ballerShadesUntil = wall + 2 * 86400 + 14 * 3600 + 30
				local r = base.run(w)
				if r ~= true then return r end
				if type(w.UI.Refresh) == "function" then w.UI.Refresh(true) end
				return true
			end,
			post = function(w)
				local bb = w.UI.trips and w.UI.trips.level and w.UI.trips.level.ballerBadge
				if not (bb and bb:IsVisible()) then return "the Silver Badge does not show" end
				bb.wuberTipShown = true
				w.Theme.RefreshTip(bb)
				if w.Theme.TipOwner() ~= bb then return "the tip did not show" end
				return true
			end,
			afterShot = function() restore(W) end,
			hide = function() restore(W) end,
		}
		added[#added + 1] = "tip_baller_shades"
	end
	return added
end

return X
