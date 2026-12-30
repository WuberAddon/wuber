-- known: a fault another change mends; the tool names it and does not count it, and the entry goes with the mend.
-- Meant to be so: what the stray checker (tests/layout/stray.lua) may find, each with its reason. key: a pattern for the piece's name (what made
-- it, and a picture's file); on: for the thing it lies on or hangs on; where: for the screen. An entry without a reason is an error.
local LIST = {
	{ kind = "edge", key = "^Phone%.lua:%d+ Texture <glow>", reason = "the handset's own light in the theme's colour, round the outside of it" },
	{ kind = "edge", key = "^Phone%.lua:%d+ Texture <shadow>", reason = "the handset's shadow on the world" },
	{ kind = "across", key = "^Phone%.lua:%d+%S* %a+ <%a+>", reason = "the handset itself: its frame, its opening sign and glass lie round and under everything in the window" },
	{ kind = "edge", key = "^Minimap%.lua:", reason = "the button stands on the minimap's rim, as every addon's does" },
	{ kind = "card", key = "^Minimap%.lua:", reason = "the button's lights and number stand on its rim, and its shade under it" },
	{ kind = "left", key = "^Minimap%.lua:", reason = "the minimap button's lights tell what is so now, not which page is open" },
	{ kind = "left", key = "^Phone%.lua:%d+ Texture <glow>", reason = "the light walks round the handset's frame all the time" },
	{ kind = "edge", key = "^Nameplates%.lua:", reason = "crowns, signs and light round a name plate: they stand over and beside it, that is what they are" },
	{ kind = "edge", key = "^Emblem%.lua:", reason = "the emblem over a name plate" },
	{ kind = "edge", key = "^Moments%.lua:%d+%S* %S+ <[grpw]%a+", reason = "a moment bursts out of its card: the present, its paper, rays and sparks" },
	{ kind = "across", key = "^Moments%.lua:", reason = "the same burst, over the card it comes from" },
	{ kind = "edge", key = " runes <runes_%d+>$", on = "<runes", reason = "the ring of runes has air round it in its picture: nothing of it is seen past the card" },
	{ kind = "card", key = " runes <runes_%d+>$", reason = "the same air round the ring of runes" },
	{ kind = "across", key = "^ThemePicker%.lua:", on = "ThemePicker%.lua:", reason = "the little windows on the Look page are pictures of the looks" },
	{ kind = "card", key = "^ThemePicker%.lua:%d+ Texture <border_runner>", reason = "the living theme's light runs round the edge of its card" },
	{ kind = "layer", key = "^WuberQuickSetupFrame$", reason = "asked for with a click, over the window it was asked from" },
	{ kind = "layer", key = "^WuberCrewOffer$", reason = "a question from another player, with its buttons, over any window" },
	{ kind = "card", key = "^Mini%.lua:%d+%(Effects%.lua%) dark", reason = "the clear air round the disc in its picture (64, the disc is 44 of it): the disc that is seen is 34, in a row of 44" },
	{ kind = "left", key = "^Nameplates%.lua:%d+%(Effects%.lua%) %S+ <parts>", reason = "the same sparks: they never stand still" },
	{ kind = "left", key = "^Trips%.lua:%d+%(Effects%.lua%) dust", reason = "dust that drifts round the portal" },
	{ kind = "left", key = "^Toasts%.lua:", reason = "a message comes when it has something to say, not with a page" },
	{ kind = "layer", key = "^Toasts%.lua:", reason = "a message is read over any window" },
	{ kind = "layer", key = "^WuberDriveButton$", reason = "a secure button cannot stand in the window: it lies on its own place there, or floats where it can be clicked" },
	{ kind = "layer", key = "^Wuber[BCF][ule][gae]%a*$", reason = "the report, the claim and the feedback: a sheet that was asked for, over the page it was asked from" },
	{ kind = "layer", key = "^Phone%.lua:%d+ Button$", reason = "Wide, lifted over an open sheet's dim so that it still works" },
	{ kind = "layer", key = "^Window%.lua:%d+%(Widgets%.lua%) Button$", reason = "the cog and the x, lifted over an open sheet's dim so that they still work" },
	{ kind = "edge", key = "^Pay%.lua:", reason = "Wuber's strip hangs under the game's trade window, which it belongs to" },
	{ kind = "layer", key = "^Pay%.lua:%d+ Frame$", reason = "the same strip, in a layer over the trade window's" },
	{ kind = "layer", key = "^WuberFlightPins$", reason = "the prices on the game's flight map lie on that map" },
	{ kind = "layer", key = "^WuberHelperCopyBox$", reason = "asked for with a click, over the window it was asked from" },
	{ kind = "layer", key = "^WuberWeeklyCard$", reason = "asked for with a click, over the window it was asked from" },
	{ kind = "across", key = "^WorldMap%.lua:", on = "WorldMap%.lua:", reason = "the map's art and the signs that lie on it" },
	{ kind = "across", key = "^HomeMap%.lua:%d+ Texture", reason = "the map's art under the buttons that lie on it" },
	{ kind = "across", key = "^Pins%.lua:", reason = "a pin's crown, medal and heart sit on the rim of its price" },
	{ kind = "card", key = "^Pins%.lua:", reason = "the same pin: its portal is a little taller than the price beside it" },
	{ kind = "layer", key = "^WuberTip$", reason = "a tip lies over the thing it explains" },
	{ kind = "layer", key = "^WuberYouDecide$", reason = "the first setup's own card, before there is a page to look at" },
	{ kind = "across", key = "%(Forms%.lua%) Texture <color>$", reason = "a list fades out over its last row" },
	{ kind = "across", key = "^Coach%.lua:", reason = "the guide's ring goes round the thing it speaks of" },
	{ kind = "across", key = "^Booking%.lua:", where = "on the way", reason = "a page that comes in passes under the window's own buttons, a tenth of a second" },
	{ kind = "way", key = "^Button%.lua:%d+%(Tokens%.lua%) ", known = "the big button's words run ahead of its card when the Drive page comes back" },
}
local Allow = { list = LIST }
function Allow.why(h, where)
	for _, a in ipairs(LIST) do
		assert(a.kind and a.key and (a.reason or a.known), "stray_allow.lua: an entry needs a kind, a key and a reason or what is known")
		if a.kind == h.kind and h.what:find(a.key) and (not a.on or h.key:find(a.on)) and (not a.where or tostring(where):find(a.where)) then
			a.used = true
			return a.reason or a.known, a.known ~= nil
		end
	end
end
return Allow
