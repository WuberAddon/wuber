-- Random walks round the big button: tabs, sheets, the window shut, folded, resized and dragged, the world map opened and shut in every layer, fights that begin
-- and end anywhere in between. After every step, with the real hit test of the fake game (tests/lib/overlays.lua):
--   the button takes no click meant for anything but its slot; while its slot shows it is in front of it, right after a click in the window too;
--   nothing is blocked, and in a fight it holds nothing a click could do.
-- The seeds are fixed, so a red walk is red again; the message says every step. More of them: WUBER_WALKS=100 lua5.1 tests/run.lua --files=v3_slots/button_walk_test
-- Two things can't be helped, in the game either: over the bare world a button left behind in a fight still takes the mouse, and a map that opens over it in a fight
-- lies over it until the fight ends.
local T = ...
local H, test, ok = T.H, T.test, T.ok
local B = assert(loadfile(T.dir .. "/lib/big_button.lua"))(T)
local C = assert(loadfile(T.dir .. "/lib/click_scenes.lua"))(T)
local O = dofile(T.dir .. "/lib/overlays.lua")
local WALKS, STEPS = tonumber(os.getenv("WUBER_WALKS") or "") or 6, 40
local OVER_THE_WORLD = "the big button, left behind and clear, takes the click on nothing"

local function dice(seed)
	local x = seed * 7919 + 13
	return function(n)
		x = (x * 1103515245 + 12345) % 2147483648
		return math.floor(x / 65536) % n + 1
	end
end
local function lay(f) return f:GetFrameStrata() .. "/" .. f:GetFrameLevel() end

local function walk(seed)
	local roll = dice(seed)
	local S = B.setup(B.MAPS[1], nil, true)
	local w, d, W, big, slot = S.w, S.d, S.W, S.big, S.slot
	local UI, D, DR = W.UI, W.Driver, W.Drive
	local win, map, sheets = UI.state.win, d.env.WorldMapFrame, C.anywhere(d)
	local steps, over, fight, dragging = {}, nil, false, false
	local bar -- the window's top bar, that it is dragged by
	for _, f in ipairs(d.widgets) do
		local s = H.state[f]
		if s.parent == win and s.drag and s.scripts and s.scripts.OnDragStart and H.rect(f) and H.rect(f).h > 40 then bar = f break end
	end
	local function page(name) return function() if D.ui.root:IsVisible() then D.ShowScreen(name) end end end
	local function click() if H.visible(win) then S.clickWindow() end end
	local acts = {
		{ "Ride", function() UI.SelectTab("Ride") end }, { "Trips", function() UI.SelectTab("Trips") end },
		{ "Drive", function() UI.SelectTab("Drive") end, 2 }, { "a click in the window", click, 4 },
		{ "the map opens", function()
			if map:IsShown() then return end
			local m = B.MAPS[1 + roll(#B.MAPS - 1)]
			steps[#steps] = m[1]
			B.openMap(d, m, true)
		end, 2 },
		{ "the map shuts", function() map:Hide() end },
		{ "a fight", function() if not fight then fight = true w:enterCombat(d) end end },
		{ "the fight is over", function() if fight then fight = false w:leaveCombat(d) end end },
		{ "Price and place", page("sheet") }, { "Earnings", page("earnings") },
		{ "back to the button's page", function()
			for _, s in pairs(D.ui.sheets) do if s.frame.open then s.frame:Close() end end
			D.ShowScreen("console")
		end },
		{ "a sheet", function()
			if over then return end
			over = sheets[({ 1, 2, 4, 6 })[roll(4)]]
			steps[#steps] = over[1]
			if not pcall(over[2]) then over = nil end -- (it does not open just now)
		end },
		{ "the sheet shuts", function() if over then pcall(over[3]) over = nil end end },
		{ "the window opens or shuts", function() UI.Toggle() end },
		{ "folded or unfolded", function() d.wide = true UI.Fold.Toggle() end },
		{ "a drag begins", function()
			if dragging or not H.visible(bar) then return end
			dragging = true
			H.state[bar].scripts.OnDragStart(bar, "LeftButton")
		end },
		{ "the drop", function()
			if not dragging then return end
			dragging = false
			local l, b = win:GetLeft(), win:GetBottom()
			if UI.state.moving and roll(2) == 1 then
				win:ClearAllPoints()
				win:SetPoint("BOTTOMLEFT", d.env.UIParent, "BOTTOMLEFT", l + (roll(3) - 2) * 40, b)
			end
			H.state[bar].scripts.OnDragStop(bar)
		end },
		{ "another rider", function()
			local name = "Rider" .. string.char(96 + roll(20))
			w:addBot(name, { spot = "Ratchet", class = "MAGE" })
			w:botWhisper(name, d, "summon pls")
		end },
		{ "another size", function() if not dragging then UI.SetSize(({ "small", "medium", "large", "fit" })[roll(4)]) end end },
	}
	local bag = {}
	for _, a in ipairs(acts) do for _ = 1, a[3] or 1 do bag[#bag + 1] = a end end

	local function onSlot()
		if not (D.Slot() and DR.Button.Docked() and big:GetAlpha() == 1) then return false end
		local a, b = H.rect(big), H.rect(slot)
		return math.abs(a.l - b.l) < 0.5 and math.abs(a.b - b.b) < 0.5 and math.abs(a.w - b.w) < 0.5 and math.abs(a.h - b.h) < 0.5
	end
	local function underMap()
		return fight and map:IsShown() and map:GetFrameStrata() == big:GetFrameStrata() and map:GetFrameLevel() >= big:GetFrameLevel()
	end
	local function clear(when)
		for _, f in ipairs(O.faults(d)) do
			-- (on its slot and the window at the last level, where all its parts tie: the hit test may name another part of the window)
			local fine = f == OVER_THE_WORLD or f:find("lies over the window", 1, true) and onSlot()
			if f:find("the big button", 1, true) and not fine then return when .. ": " .. f end
		end
		if #w.violations > 0 then return when .. ": blocked: " .. w.violations[1] end
		-- (the real game locks what a secure button is anchored to, for the whole fight; the fake one does not)
		if fight and select(2, big:GetPoint(1)) ~= d.env.UIParent then return when .. ": in a fight the big button hangs on the window, which is locked with it" end
		local a = H.state[big].attrs or {}
		if fight and (a.type ~= nil or (a.macrotext or "") ~= "") then return when .. ": in a fight a click on the big button would do something" end
	end
	local function front(when)
		local all, got = O.reach(d, slot, big)
		if got == all and O.above(big, slot) and big:GetAlpha() == 1 then return end
		return ("%s: the big button is in front of its slot at %d of %d points, alpha %s (%s; the window %s; the map %s)"):format(when, got, all, big:GetAlpha(), lay(big), lay(win),
			map:IsShown() and lay(map) or "shut")
	end

	local waits, rested = { 0, 0, 0.05, 0.3, 1.2, 1.2 }, false
	for _ = 1, STEPS do
		local a = bag[roll(#bag)]
		steps[#steps + 1] = a[1]
		if fight then steps[#steps] = "(in a fight) " .. a[1] end
		a[2]()
		if fight then w:advance(0.05) end -- (there the window makes way, in the next frame)
		local clicked = a[2] == click and rested and not fight
		local wait = clicked and 0 or waits[roll(#waits)]
		local why = clear("at once")
		if not why and wait > 0 then
			w:advance(wait)
			why = clear(wait .. " s later")
		end
		if not why and D.Slot() and not dragging then
			if fight then
				if onSlot() and not underMap() then why = front("in the fight") end
			else
				why = clicked and front("right after the click") or nil
				if not why then
					w:advance(1.2)
					why = clear("a second later") or D.Slot() and front("a second later") or nil
				end
				rested = true
			end
		else
			rested = false
		end
		if why then return why .. "\n      the steps: " .. table.concat(steps, ", ") end
	end
	if fight then w:leaveCombat(d) end
	return nil
end

for seed = 1, WALKS do
	test("button walk " .. seed .. ": " .. STEPS .. " steps in any order", function()
		local why = walk(seed)
		ok(not why, why)
	end)
end
