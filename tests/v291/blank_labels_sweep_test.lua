-- (2.9.1 RC) The maintainer saw a pill with no words at the top-left of the Drive tab's big "Closed" card (skin
-- arcane_plasma, Glass on), after the What's new button with no words (tests/v291/login_bold_font_test.lua). This sweeps
-- every pill, button and label the player can see, under every living skin at Glass 0, 20 and 40: the Drive tab Closed,
-- Paused and Open, the Ride tab, Settings and the pop-ups. A button on screen always shows words or an icon; every shown
-- label with words has a font, a width, alpha and a fresh layout. Bold arrives after Regular, as at a real login.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local S = H.state

local LATE = { ["inter-bold.ttf"] = 8, ["inter-medium.ttf"] = 5, default = 2 }

local function shown(obj)
	local okv, v = pcall(obj.IsVisible, obj)
	return okv and v == true
end

-- a button "has an icon" when a shown texture of its own is drawn above its fill (ARTWORK or OVERLAY)
local function hasIcon(btn)
	for _, r in ipairs({ btn:GetRegions() }) do
		if r:GetObjectType() == "Texture" and shown(r) then
			local layer = r:GetDrawLayer()
			if layer == "ARTWORK" or layer == "OVERLAY" then return true end
		end
	end
	for _, k in ipairs({ btn:GetChildren() }) do
		if shown(k) and hasIcon(k) then return true end
	end
	return false
end

local function words(fs)
	local t = fs:GetText()
	return type(t) == "string" and t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):match("%S") ~= nil
end

-- (3.0.0) How much of a label its parents let through. A page that scrolls on glass takes its parts' own strength away where its
-- view's edge would cut them (part.softAlpha, UI/Rider/Trips.lua soften): such a part does not count, but only for a label that
-- stands within 24 of that edge or across it. Anywhere else a part that stayed faint is a blank label like any other.
local function through(fs)
	local part, view, p = nil, nil, fs
	while p and not view do
		part = part or p.softAlpha and p or nil
		if p.DoesClipChildren and p:DoesClipChildren() or S[p].otype == "ScrollFrame" then view = p end
		p = p:GetParent()
	end
	if not (part and view) then return fs:GetEffectiveAlpha() end
	local r, v = H.rect(fs), H.rect(view)
	if not (r and v) or (r.b >= v.b + 24 and r.b + r.h <= v.b + v.h - 24) then return fs:GetEffectiveAlpha() end
	local a = 1
	p = fs
	while p do
		if p ~= part then a = a * (p:GetAlpha() or 1) end
		p = p:GetParent()
	end
	return a
end

-- every problem on screen now: a shown button whose label(s) are all blank and has no icon; a shown label with words
-- that draws nothing (no font, no width, see-through, or laid out in a font that had not arrived)
local function sweep(client, where, seen)
	local bad = {}
	for _, obj in ipairs(client.widgets) do
		local s = S[obj]
		-- a toast's measuring probe (UI/Toasts.lua toastWiden) is never meant to be seen: alpha 0 on purpose
		local par = s and s.otype == "FontString" and obj:GetParent()
		local probe = par and (par.probe == obj or (par.GetParent and par:GetParent() and par:GetParent().probe == obj))
		if s and shown(obj) and not probe then
			if s.otype == "FontString" and words(obj) then
				local path, size = obj:GetFont()
				local _, _, _, a = obj:GetTextColor()
				local tr = H.truncation(obj)
				local room = H.textRoom(obj)
				if not path or (tonumber(size) or 0) <= 0 then bad[#bad + 1] = "no font: " .. obj:GetText()
				elseif (a or 0) * through(obj) < 0.35 then
					local chain, p = {}, obj
					while p and #chain < 8 do
						chain[#chain + 1] = ("%s a%.2f %dx%d"):format(S[p] and S[p].otype or "?", p:GetAlpha() or -1, p:GetWidth() or 0, p:GetHeight() or 0)
						p = p.GetParent and p:GetParent()
					end
					bad[#bad + 1] = ("see-through (%.2f, colour a %.2f): %s [%s]"):format((a or 0) * obj:GetEffectiveAlpha(), a or -1, obj:GetText(), table.concat(chain, " < "))
				elseif room and room <= 1 then bad[#bad + 1] = "no room: " .. obj:GetText()
				elseif tr and tr.stale then bad[#bad + 1] = "stale layout: " .. obj:GetText() end
			elseif (s.otype == "Button" or s.otype == "CheckButton") and (tonumber(obj:GetWidth()) or 0) >= 16 then
				local labels, any = 0, false
				for _, r in ipairs({ obj:GetRegions() }) do
					if r:GetObjectType() == "FontString" then
						labels = labels + 1
						if shown(r) and words(r) then any = true end
					end
				end
				if labels > 0 and seen then seen.buttons = seen.buttons + 1 end
				if labels > 0 and not any and not hasIcon(obj) then
					local fs
					for _, r in ipairs({ obj:GetRegions() }) do if r:GetObjectType() == "FontString" then fs = r break end end
					bad[#bad + 1] = ("blank button %dx%d (label %s, %s)"):format(obj:GetWidth(), obj:GetHeight(),
						tostring(fs and fs:GetText()), fs and (shown(fs) and "shown" or "hidden") or "-")
				end
			end
		end
	end
	return bad
end

local function skins(W)
	local out = {}
	local Sk = W.Theme.Skins
	local list = Sk and type(Sk.List) == "function" and Sk.List() or {}
	if type(list) ~= "table" then list = {} end
	for _, id in ipairs(list) do
		if type(id) == "table" then id = id.id end
		if type(id) == "string" and W.Theme.IsLiving(id) then out[#out + 1] = id end
	end
	return out
end

local function report(w, where, bad, all)
	for _, b in ipairs(bad) do all[#all + 1] = where .. ": " .. b end
	for _, e in ipairs(w.errors) do all[#all + 1] = where .. ": Lua error " .. e end
end

local function driverWorld(skin, glass)
	local w = T.newWorld()
	w.fontLoadOnUse = LATE
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)
	local W = d.W
	W.UI.Toggle(true)
	w:advance(2)
	W.Theme.SetTheme(skin)
	W.Theme.SetGlass(glass)
	w:advance(0.5)
	return w, d, W
end

local SKINS
do
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)
	SKINS = skins(d.W)
	T.clean(w)
end

test("2.9.1 sweep: the living skins are found", function()
	ok(#SKINS >= 5, "living skins found: " .. table.concat(SKINS, ", "))
end)

for _, skin in ipairs(SKINS) do
	for _, glass in ipairs({ 0, 20, 40 }) do
		test(("2.9.1 sweep (%s, Glass %d): no blank pill, button or label on Drive, Ride, Settings and pop-ups"):format(skin, glass), function()
			local all = {}
			local w, d, W = driverWorld(skin, glass)
			pcall(W.UI.SelectTab, "Drive")
			w:advance(2)
			local St = W.Mod("UI.Driver.State")
			local ch = St and St.Char and St.Char()
			if ch then ch.welcomed = true end
			pcall(W.Driver.RefreshNow)
			w:advance(12)
			local seen = { buttons = 0 }
			report(w, "Drive Closed", sweep(d, "closed", seen), all)
			-- the pill the maintainer saw at the Closed card's top-left: the Part-time clock (on the status line since 2.9.1)
			local v = W.Driver.ui and W.Driver.ui.console
			ok(v and v.clock and H.visible(v.clock), "the Part-time clock pill shows on the Closed card")
			if v and v.clock and H.visible(v.clock) then
				ok(words(v.clock.label) and H.visible(v.clock.label), "the clock pill has words: " .. tostring(v.clock.label:GetText()))
			end
			ok(seen.buttons >= 8, "the Closed screen's buttons were looked at: " .. seen.buttons)
			pcall(W.Driver.SetOnline, true) w:advance(3)
			report(w, "Drive Open", sweep(d, "open"), all)
			pcall(W.Driver.SetPaused, true) w:advance(2)
			report(w, "Drive Paused", sweep(d, "paused"), all)
			pcall(W.Driver.SetPaused, false) pcall(W.Driver.SetOnline, false) w:advance(2)
			for _, tab in ipairs({ "Ride", "Trips", "Clickers" }) do
				pcall(W.UI.SelectTab, tab)
				w:advance(2)
				report(w, tab, sweep(d, tab), all)
			end
			pcall(W.UI.OpenSettings)
			w:advance(2)
			report(w, "Settings", sweep(d, "settings"), all)
			pcall(W.UI.OpenSettings, "drive")
			w:advance(2)
			report(w, "Settings (Driving)", sweep(d, "settings drive"), all)
			pcall(W.UI.CloseSettings)
			w:advance(1)
			-- pop-ups: What's new, the WUBER HOUR card (window closed)
			local WN = W.Mod("UI.WhatsNew")
			if WN and type(WN.Show) == "function" then pcall(WN.Show) w:advance(2) report(w, "What's new", sweep(d, "whatsnew"), all) end
			if all[1] then
				for i = 1, math.min(#all, 12) do print("  " .. all[i]) end
			end
			eq(#all, 0, "blank or unreadable labels (" .. #all .. ")")
			T.clean(w)
		end)
	end
end
