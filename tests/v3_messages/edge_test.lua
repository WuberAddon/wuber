-- Version 3, the editor of a message scrolls between the page's title and its two buttons, so in every picture something lies across
-- its edge (tests/layout/allow.lua lets that pass for this page alone). What makes that right is asked here: each heading, the bubble,
-- the box, each word to tap in and the switch can be scrolled wholly into view, narrow and wide, in four languages. Loaded by tests/run.lua.
local T = ...
local H, test, ok = T.H, T.test, T.ok

local function open(loc, wide)
	local w = T.newWorld()
	local o = { spot = "Undercity" }
	if loc ~= "enUS" then
		w:setLocale(loc)
		o.locale, o.languageOn = loc, true
		o.prepare = function(env) env.GetLocale = function() return loc end end
	end
	local a = T.driver(w, T.ANITA, o)
	w:advance(15)
	local W = a.W
	W.db.advanced, W.db.coach, W.db.sizeAsked, W.Char().wizard = true, true, true, true
	a.wide = wide
	W.db.fold = not wide and { v = 1, pages = {}, narrow = true } or nil
	T.openDrive(a)
	W.UI.Fold.Apply()
	w:advance(1)
	W.Driver.ShowScreen("messages", "next")
	w:advance(1.5)
	return w, a, W, W.Driver.ui.subs.messages
end

test("v3 messages: whatever lies across the editor's edge can be scrolled whole into view, in four languages, narrow and wide", function()
	for _, loc in ipairs({ "enUS", "deDE", "ruRU", "zhCN" }) do
		for _, wide in ipairs({ false, true }) do
			local w, _, _, v = open(loc, wide)
			local e, where = v.editor, loc .. (wide and " wide" or " narrow")
			ok(e and H.visible(e.field), where .. ": the editor is open")
			local scroll
			local up = e:GetParent()
			while up and not (up.ScrollTo and up.max) do up = up:GetParent() end
			scroll = up
			ok(scroll, where .. ": it stands in a page that scrolls")
			local parts = { head = e.head, bubble = e.bubble, boxHead = e.boxHead, field = e.field, chipHead = e.chipHead, auto = e.auto }
			for _, b in ipairs(e.chips) do parts[b.code] = b end
			local n = 0
			for name, part in pairs(parts) do
				if part:IsShown() then
					e:Reveal(part)
					w:advance(0.6)
					local p, r = H.rect(part), H.rect(scroll)
					ok(p.b >= r.b - 0.5 and p.b + p.h <= r.b + r.h + 0.5, ("%s: %s stands whole in view (%.0f to %.0f in %.0f to %.0f)"):format(where, name, p.b, p.b + p.h, r.b, r.b + r.h))
					n = n + 1
				end
			end
			ok(n >= 5 + #e.chips, where .. ": all of them were asked, not " .. n)
			T.clean(w)
		end
	end
end)
