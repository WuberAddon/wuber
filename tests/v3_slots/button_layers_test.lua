-- The big button and what lies round it, in orders nobody plans: the map opened in a fight, a fight that ends with a sheet over the button's place, a click in
-- the moment the map opens, and long random walks. The planned orders are in tests/clicks/big_button_test.lua, big_button_fight_test.lua and
-- big_button_sheets_test.lua. One rule everywhere: the button is in front of its slot while that shows, takes no click over anything else, and holds nothing in a fight.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local B = assert(loadfile(T.dir .. "/lib/big_button.lua"))(T)
local C = assert(loadfile(T.dir .. "/lib/click_scenes.lua"))(T)
local O = dofile(T.dir .. "/lib/overlays.lua")
local MAPS = B.MAPS

for _, m in ipairs(MAPS) do
	if m[2] then
		test("button layers: in a fight, " .. m[1] .. " opens over the Drive tab: a click in the window does not bury the button, and its old place is free on another tab", function()
			local S = B.setup(MAPS[1])
			local w, d, win = S.w, S.d, S.W.UI.state.win
			S.w:enterCombat(d)
			w:advance(1)
			B.openMap(d, m, true)
			w:advance(1.2)
			for i = 1, 3 do
				S.clickWindow()
				w:advance(0.05)
				if m[2] == "FULLSCREEN_DIALOG" then -- (this map lies over the button, which can't be lifted now: the window stays over the map, the button comes back after the fight)
					ok(win:GetFrameLevel() >= m[3], "the window is not lowered under the map")
				else
					local all, got = O.reach(d, S.slot, S.big)
					ok(got == all and O.above(S.big, S.slot), "click " .. i .. ": the button lies over its slot at " .. got .. " of " .. all .. " points")
				end
			end
			S.tab("Ride")
			S.gone("on Ride")
			S.tab("Drive")
			w:leaveCombat(d)
			w:advance(0.05)
			S.front("the fight is over")
			S.done()
		end)
		test("button layers: " .. m[1] .. " opens and the window is clicked in the same moment: the button is in front", function()
			local S = B.setup(MAPS[1])
			B.openMap(S.d, m, true)
			S.clickWindow()
			S.w:advance(0.05)
			S.front("a moment later")
			S.w:advance(0.4)
			S.clickWindow()
			S.w:advance(0.05)
			S.front("clicked again")
			S.d.env.WorldMapFrame:Hide()
			S.clickWindow()
			S.w:advance(0.05)
			S.front("the map shut and the window clicked")
			S.done()
		end)
	end
end

-- a rider who can be summoned: the button is loaded again the moment the fight ends
local function loaded(S)
	local w, d, DR = S.w, S.d, S.W.Drive
	w:addBot("Dan Miller", { spot = "Ratchet", class = "MAGE" })
	w:botWhisper("Dan Miller", d, "summon pls")
	w:advance(3)
	ok(DR.customers["dan miller"], "control: Dan is on the list")
	local a = H.state[S.big].attrs
	ok(a.type ~= nil, "control: a click on the button does something for Dan")
end
for _, m in ipairs(MAPS) do
	test("button layers: " .. m[1] .. ": a sheet opened in a fight is still in front when the fight ends, and a click on it does nothing for the button", function()
		local S = B.setup(m, nil, true)
		local w, d = S.w, S.d
		loaded(S)
		for _, s in ipairs(C.anywhere(d)) do
			if s.anytime then
				w:enterCombat(d)
				w:advance(1)
				eq(H.state[S.big].attrs.type, nil, "the button holds nothing in the fight")
				s[2]()
				w:advance(1.2)
				local r = H.rect(S.slot)
				w:leaveCombat(d)
				S.gone("the fight ends with " .. s[1] .. " open")
				local top = d:frameAt(r.l + r.w / 2, r.b + r.h / 2)
				ok(top ~= S.big, s[1] .. ": the loaded button is under the mouse where the sheet is seen")
				w:advance(0.1)
				S.gone("a tenth of a second later")
				w:advance(1)
				S.gone("a second later")
				s[3]()
				w:advance(1.5)
				S.front(s[1] .. " shut")
			end
		end
		S.done()
	end)
end

test("button layers: with the map open the button's own tip lies over it", function()
	local S = B.setup(MAPS[5], nil, true)
	S.d:hoverOn(S.big)
	S.w:advance(0.5)
	local tip = S.d.env.WuberTip
	ok(tip and tip:IsShown(), "control: the tip shows")
	eq(tip:GetFrameStrata(), S.big:GetFrameStrata(), "the same layer")
	ok(tip:GetFrameLevel() > S.big:GetFrameLevel(), "the tip is above: " .. tip:GetFrameLevel() .. " and " .. S.big:GetFrameLevel())
	S.done()
end)

for _, how in ipairs({ { "made smaller", function(UI) UI.SetSize("small") end, function(UI) UI.SetSize("large") end },
	{ "folded or unfolded", function(UI) UI.Fold.Toggle() end, function(UI) UI.Fold.Toggle() end } }) do
	test("button layers: in a fight the window is " .. how[1] .. ": the button left behind takes no click over it, from the next frame on", function()
		local S = B.setup(MAPS[1])
		local w, d, UI = S.w, S.d, S.W.UI
		d.wide = true
		UI.SetSize("large")
		w:advance(1.5)
		S.front("at first")
		w:enterCombat(d)
		w:advance(1)
		-- (its old place may stick out of the smaller window: over the world nothing can take the mouse off it)
		local function over(when)
			for _, f in ipairs(O.faults(d)) do ok(f:find("takes the click on nothing", 1, true), when .. ": " .. f) end
		end
		-- (the dock looks once a second by itself: at five moments of that second, so it can't be its look that helps)
		for i = 1, 5 do
			how[2](UI)
			w:advance(0.05)
			over("in the next frame, " .. i)
			w:advance(1.5)
			over("at rest")
			if how[3] then how[3](UI) end
			w:advance(1.6 + 0.05)
			S.front("back in its size")
		end
		how[2](UI)
		w:leaveCombat(d)
		w:advance(1.5)
		S.front("after the fight")
		S.done()
	end)
end

for _, m in ipairs({ MAPS[1], MAPS[2], MAPS[3], MAPS[4] }) do
	test("button layers: in a fight, " .. m[1] .. (m[2] and " opens" or "") .. ", then the window is shut and opened again: the button is in front of its slot", function()
		local S = B.setup(MAPS[1])
		local w, d, UI = S.w, S.d, S.W.UI
		w:enterCombat(d)
		w:advance(1)
		if m[2] then B.openMap(d, m, true) end
		w:advance(1.2)
		UI.Toggle(false)
		w:advance(1.2)
		UI.Toggle(true)
		w:advance(1.5)
		if UI.state.tab ~= "Drive" then S.tab("Drive") end
		ok(S.W.Drive.Button.Docked(), "control: still the docked one")
		S.front("opened again")
		w:leaveCombat(d)
		w:advance(0.05)
		S.front("the fight is over")
		S.done()
	end)
end

-- (the game rounds a window's place anew when it opens: a point off is the same place. Forty points off is another one: the button that a fight
-- holds where it was takes no click over the window there)
test("button layers: in a fight the window opens again a point off its old place: the button is in front of its slot; forty points off it is not", function()
	for _, off in ipairs({ 1, 40 }) do
		local S = B.setup(MAPS[1], nil, true)
		local w, d, UI, win = S.w, S.d, S.W.UI, S.W.UI.state.win
		w:enterCombat(d)
		w:advance(1)
		UI.Toggle(false)
		w:advance(1.2)
		UI.Toggle(true)
		local l, b = win:GetLeft(), win:GetBottom()
		win:ClearAllPoints()
		win:SetPoint("BOTTOMLEFT", d.env.UIParent, "BOTTOMLEFT", l - off, b)
		w:advance(1.5)
		if UI.state.tab ~= "Drive" then S.tab("Drive") end
		local a, c = H.rect(S.big), H.rect(S.slot)
		ok(math.abs(math.abs(a.l - c.l) - off * win:GetEffectiveScale()) < 0.5, ("control: the window is %d off: %.1f and %.1f"):format(off, a.l, c.l))
		if off == 1 then
			eq(S.big:GetAlpha(), 1, "a point off: the button is drawn")
			eq(d:topAt(S.slot), S.big, "a point off: and it takes the click on its slot")
		else
			eq(S.big:GetAlpha(), 0, "forty points off: nothing of the button is drawn")
			-- (its old place may stick out of the window: over the world nothing can take the mouse off it)
			for _, f in ipairs(O.faults(d)) do ok(f:find("takes the click on nothing", 1, true), "forty points off: " .. f) end
		end
		w:leaveCombat(d)
		w:advance(1.5)
		S.front("the fight is over")
		S.done()
	end
end)

-- a drag the game never ended (the mouse let go outside of it) goes on with the mouse free: what opens then is clicked
local OPENS = {
	{ "Price and place", function(D) D.ShowScreen("sheet") end },
	{ "Earnings", function(D) D.ShowScreen("earnings") end },
	{ "Settings", function(_, UI) UI.OpenSettings() end, function(_, UI) UI.CloseSettings() end },
}
for _, o in ipairs(OPENS) do
	test("button layers: " .. o[1] .. " opens in a drag of the window that never ended: the big button makes way, and is back after it", function()
		local S = B.setup(MAPS[1], nil, true)
		local w, d, UI, D, big, slot = S.w, S.d, S.W.UI, S.W.Driver, S.big, S.slot
		local win, bar = UI.state.win, nil
		for _, f in ipairs(d.widgets) do
			local s = H.state[f]
			if s.parent == win and s.drag and s.scripts and s.scripts.OnDragStart and H.rect(f) and H.rect(f).h > 40 then bar = f break end
		end
		local function none(when)
			for _, f in ipairs(O.faults(d)) do ok(not f:find("the big button", 1, true), when .. ": " .. f) end
		end
		local function onSlot(when)
			local a, b = H.rect(big), H.rect(slot)
			ok(math.abs(a.l - b.l) < 0.5 and math.abs(a.b - b.b) < 0.5, ("%s: the button is at %.1f, %.1f and its slot at %.1f, %.1f"):format(when, a.l, a.b, b.l, b.b))
		end
		local function moved(dx)
			local l, b = win:GetLeft(), win:GetBottom()
			win:ClearAllPoints()
			win:SetPoint("BOTTOMLEFT", d.env.UIParent, "BOTTOMLEFT", l + dx, b)
		end
		H.state[bar].scripts.OnDragStart(bar, "LeftButton")
		ok(UI.state.moving, "control: the window is being dragged")
		moved(-30)
		onSlot("in the drag")
		o[2](D, UI)
		w:advance(0.05)
		none("in the next frame")
		for _ = 1, 6 do w:advance(0.25) none("while it is open") end
		ok(UI.state.moving, "control: the drag still goes on")
		if o[3] then o[3](D, UI) end
		for _, s in pairs(D.ui.sheets) do if s.frame.open then s.frame:Close() end end
		D.ShowScreen("console")
		w:advance(1.5)
		ok(S.W.Drive.Button.Docked(), "it is back in its slot")
		moved(30)
		onSlot("it follows the window again")
		H.state[bar].scripts.OnDragStop(bar)
		w:advance(1.5)
		S.front("after the drop")
		S.done()
	end)
end

-- the real game locks what a secure button is anchored to: the button must hang on the screen, not on the window, before a fight locks it
for _, first in ipairs({ "nothing", "a sheet has come and gone", "a sheet is open" }) do
	test("button layers: a fight begins in a drag, " .. first .. ": the window is not locked with the big button", function()
		local S = B.setup(MAPS[1], nil, true)
		local w, d, UI, D, big = S.w, S.d, S.W.UI, S.W.Driver, S.big
		local win, bar = UI.state.win, nil
		for _, f in ipairs(d.widgets) do
			local s = H.state[f]
			if s.parent == win and s.drag and s.scripts and s.scripts.OnDragStart and H.rect(f) and H.rect(f).h > 40 then bar = f break end
		end
		H.state[bar].scripts.OnDragStart(bar, "LeftButton")
		if first ~= "nothing" then
			D.ShowScreen("sheet")
			w:advance(0.5)
			if first == "a sheet has come and gone" then
				for _, s in pairs(D.ui.sheets) do if s.frame.open then s.frame:Close() end end
				D.ShowScreen("console")
				w:advance(1.5)
			end
		end
		if first ~= "a sheet is open" then eq(select(2, big:GetPoint(1)), S.slot, "control: in the drag it hangs on its slot") end
		w:enterCombat(d)
		local function free(when) eq(select(2, big:GetPoint(1)), d.env.UIParent, when .. ": what the button hangs on") end
		free("the fight begins")
		S.W.Fire("PAGE") -- (a page that changes in the same moment)
		free("a page changed")
		w:advance(1.5)
		free("in the fight")
		H.state[bar].scripts.OnDragStop(bar)
		w:advance(0.5)
		free("after the drop")
		w:leaveCombat(d)
		w:advance(1.5)
		for _, s in pairs(D.ui.sheets) do if s.frame.open then s.frame:Close() end end
		D.ShowScreen("console")
		w:advance(1.5)
		S.front("after the fight")
		S.done()
	end)
end

-- the game itself puts a window in front when it is shown (a key opens it): no click tells the button of it
test("button layers: in a fight the window comes over the button without a click: it is under it again within a second", function()
	local S = B.setup(MAPS[1], nil, true)
	local w, d, win = S.w, S.d, S.W.UI.state.win
	w:enterCombat(d)
	w:advance(1)
	B.openMap(d, MAPS[2], true)
	w:advance(1.2)
	win:SetFrameLevel(S.big:GetFrameLevel() + 20)
	ok(not O.above(S.big, S.slot), "control: the window is over the button")
	w:advance(1.2)
	S.front("a second later")
	w:leaveCombat(d)
	w:advance(1.5)
	S.front("after the fight")
	S.done()
end)
