-- The extra shots of the part "done" in the photo tour and the layout check. tests/layout/extra_screens.lua finds this file by
-- itself and says what an entry looks like. `at` is the place in the tour: a shot finds the game as the shot before left it.
local TOUR = {}

-- (decisions round, group Q) payment by mail: the unpaid Done screen's "Send ... by mail" line and the Customers
-- screen's "Mail seen" note:  (done_unpaid_mail, customers_mail)
TOUR[#TOUR + 1] = { at = 200, file = "dec_q_screens.lua" }

TOUR[#TOUR + 1] = { at = 210, install = function(L, W, X, added)
	-- (words244 C) the ended page of a rider removed from the group: the "Removed from the group" line above the unpaid card
	local base, at
	for i, s in ipairs(L.PHOTO_SCREENS) do if s.id == "done_unpaid" then base, at = s, i end end
	if base and type(base.run) == "function" then
		table.insert(L.PHOTO_SCREENS, at + 1, { id = "done_removed", side = "rider", unfold = base.unfold, only = base.only,
			title = "Ride ended: removed from the group while the summon box was up",
			run = function(w)
				local r = base.run(w)
				if r ~= true then return r end
				if type(w.ride) ~= "table" then return "no demo ride" end
				w.ride.removed = true
				w.Fire("RIDE")
				w.UI.Show("done")
				local scr = type(w.UI.state) == "table" and type(w.UI.state.screens) == "table" and w.UI.state.screens.done
				if type(scr) == "table" and type(scr.update) == "function" then scr.update() end
				local text = type(scr) == "table" and scr.unpaidText and scr.unpaidText:GetText() or ""
				-- the line in the client's language (a localised client shows the translation, not the English)
				local want = type(w.L) == "table" and w.L["Removed from the group"] or "Removed from the group"
				if not tostring(text):find(want, 1, true) then return "the card does not show the line" end
				return true
			end })
		added[#added + 1] = "done_removed"
	end
end }

-- (2.6.3 step 03c) Nobody could take it / No driver open
TOUR[#TOUR + 1] = { at = 540, file = "nobody_screens.lua" }

-- (say thanks) the card after a summon from a seller heard in chat: . Only when asked for (the global
-- WUBER_THANKS_SHOTS): tests/heard/g_thanks_layout_test.lua shoots it in every language. A screen of the whole sweep needs a row in the
-- Lab's Auto check first; give it one and take this condition out.
TOUR[#TOUR + 1] = { at = 920, file = "thanks_screens.lua", only = "WUBER_THANKS_SHOTS" }

return TOUR
