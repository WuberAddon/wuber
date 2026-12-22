-- The extra shots of the part "cards" in the photo tour and the layout check. tests/layout/extra_screens.lua finds this file by
-- itself and says what an entry looks like. `at` is the place in the tour: a shot finds the game as the shot before left it.
local TOUR = {}

TOUR[#TOUR + 1] = { at = 10, install = function(L, W, X, added)
	local mod, homeWith = X.mod, X.homeWith
	-- the login tip card with the longest tip text
	local Tips = mod(W, "UI.Tips")
	if Tips and type(Tips.ShowNow) == "function" then
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "tipcard", side = "rider", unfold = true,
			title = "Login tip card: the longest tip, in the phone",
			run = function(w)
				homeWith(w)
				local TT = mod(w, "UI.TipTexts")
				local id
				if type(Tips.Longest) == "function" then local t = Tips.Longest() id = t and t.id end
				if not id then local _, i2 = X.longest(TT and TT.list) id = i2 end
				w.db.tipsOn = true
				w.db.tipsSeen = {}
				local shown, why = Tips.ShowNow(id)
				if not shown then return "the tip card did not show: " .. tostring(why) end
				return true
			end }
		added[#added + 1] = "tipcard"
	end
end }

-- (FIX3 group J) the What's new card's scene lives in its own file
TOUR[#TOUR + 1] = { at = 290, file = "f3_j_screens.lua" }

return TOUR
