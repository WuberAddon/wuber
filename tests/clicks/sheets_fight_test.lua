-- A fight and a sheet over a button. Wuber puts its invisible buttons away at PLAYER_REGEN_DISABLED. When the lock came first (the code's own note in UI/Secure.lua)
-- they stay up, can no longer be hidden, and their click still runs Wuber's own code: Request's still books, whatever lies over the card.
local T = ...
local H, eq, ok, test = T.H, T.eq, T.ok, T.test
local O = dofile(T.dir .. "/lib/overlays.lua")
local C = assert(loadfile(T.dir .. "/lib/click_scenes.lua"))(T)
local red = dofile(T.dir .. "/lib/known_red.lua")(T)

for _, name in ipairs(O.NAMES) do
	for _, scene in ipairs(C.BUTTONS[name] or {}) do
		-- The lock of a fight comes before Wuber can put its buttons away: the invisible button stays up, with no line in it, and sheets can still open over it.
		local stuck = "clicks sheets: the lock of a fight came first: a click on a sheet over " .. scene[1] .. " does nothing"
		local function body()
			local S = scene[2]({})
			local w, c = S.w, S.c
			c.player.combat = true
			c:fire("PLAYER_REGEN_DISABLED")
			w:advance(0.5)
			ok(S.b:IsShown(), "the invisible button is still up")
			for _, s in ipairs(C.anywhere(c)) do
				if s.anytime then
					s[2]()
					w:advance(1)
					C.clickSheet(S, s[1] .. " open")
					s[3]()
					w:advance(0.5)
				end
			end
			T.clean(w)
		end
		if name == "WuberRequestButton" or name == "WuberCancelButton" then
			-- (the same two faults, on more pages: "sheet-..." in tests/attacks/fight_pages_test.lua)
			red(stuck, { fails = "Report a bug open, a click on it did something. Before: ride", turns = "when the click of a button left up asks modalSheetUp() too: "
				.. "combatRequest and Cancel's PostClick in UI/Secure.lua, each for itself" }, body)
		else
			test(stuck, body)
		end
	end
end

local function card() return C.BUTTONS.WuberRequestButton[1][2]({}) end
local function lockedFirst()
	local S = card()
	local w, c, b, pill = S.w, S.c, S.b, S.pill
	c.player.combat = true
	c:fire("PLAYER_REGEN_DISABLED")
	w:advance(0.5)
	ok(b:IsShown(), "the lock came first: the invisible button is still up")
	return w, c, b, pill
end

test("clicks sheets: in a fight the invisible Request button is away, and the drawn one asks once", function()
	local S = card()
	local w, c, b, pill = S.w, S.c, S.b, S.pill
	w:enterCombat(c)
	w:advance(0.5)
	eq(b:IsShown(), false, "put away in time")
	c.W.UI.Bug.Open()
	C.looks(w, c, "Report a bug open in a fight")
	c.W.UI.Bug.Close()
	w:advance(0.5)
	eq(c:clickOn(pill), pill, "the drawn button takes the click")
	w:advance(1)
	eq(#T.msgs(w, "R", T.TESTCHAR), 1, "one request")
	eq(#w.violations, 0, "nothing blocked")
	T.clean(w)
end)

test("clicks sheets: the lock came first: with Settings, another tab or no window over the place, the invisible button asks nobody", function()
	for _, over in ipairs({
		{ "Settings", function(UI) UI.OpenSettings() end },
		{ "Trips", function(UI) UI.SelectTab("Trips") end },
		{ "the window shut", function(UI) UI.Toggle(false) end },
	}) do
		local w, c, b = lockedFirst()
		over[2](c.W.UI)
		w:advance(1)
		local r = H.rect(b)
		eq(c:clickAt(r.l + r.w / 2, r.b + r.h / 2), b, over[1] .. ": the click still falls on the invisible button")
		w:advance(1)
		eq(#T.msgs(w, "R", T.TESTCHAR), 0, over[1] .. ": it asks nobody")
		eq(#w.whispers, 0, over[1] .. ": no whisper")
		eq(#w.violations, 0, over[1] .. ": nothing blocked")
		T.clean(w)
	end
end)
