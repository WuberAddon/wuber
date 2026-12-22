-- A sheet with the world map open beside the window. The big button goes above the map, whatever the map's layer; the map lifts the window too, and every click in the window
-- raises it. A sheet has a layer of its own (sheetLayer in UI/Bug.lua, at most 640). So the button can end above a sheet that lies over its slot, in full sight, and the
-- window above a sheet that was opened from it: the player sees no sheet, and every invisible button is away because one is open.
local T = ...
local H, test = T.H, T.test
local B = assert(loadfile(T.dir .. "/lib/big_button.lua"))(T)
local C = assert(loadfile(T.dir .. "/lib/click_scenes.lua"))(T)
local red = dofile(T.dir .. "/lib/known_red.lua")(T)

for _, m in ipairs(B.MAPS) do
	local function body()
		local S = B.setup(m, nil, true)
		for _, s in ipairs(C.anywhere(S.d)) do
			if s.anytime or not m[2] then -- (the others wait until the map is shut)
				s[2]()
				C.looks(S.w, S.d, m[1] .. ", " .. s[1] .. " open")
				if s[1] ~= "Settings" then C.sheetSeen(S.d, S.slot, s[1] .. " open", S.big) end
				s[3]()
				S.w:advance(1.5)
				S.front(s[1] .. " shut again")
			end
		end
		S.done()
	end
	local name = "clicks big button: " .. m[1] .. ": a sheet over the button's slot takes its own clicks"
	if m[3] and m[3] >= 9950 then
		red(name, { fails = m[1] .. ", Report a bug open (at once), a click goes to the wrong thing: the big button lies over the window and takes the click on",
			turns = "when an open sheet sends the big button away as it does the other secure buttons, or the sheets go above it" }, body)
	else
		test(name, body)
	end
end

for _, m in ipairs(B.MAPS) do
	local function body()
		local S = C.BUTTONS.WuberRequestButton[1][2]({})
		local w, c = S.w, S.c
		if m[2] then B.openMap(c, m, true) w:advance(1.2) end
		local r = H.rect(c.W.UI.state.win)
		c:clickAt(r.l + r.w / 2 + 40, r.b + r.h - 30) -- (the window's top bar: the game raises the window)
		w:advance(1)
		for _, s in ipairs(C.anywhere(c)) do
			if s.anytime and s[1] ~= "Settings" then
				s[2]()
				w:advance(1.2)
				C.sheetSeen(c, S.pill, s[1] .. " open", S.b)
				C.clean(c, s[1] .. " open")
				s[3]()
				w:advance(1)
			end
		end
		T.clean(w)
	end
	local name = "clicks sheets: " .. m[1] .. ", then a click in the window: a sheet opens in front of the rider's card"
	if m[2] == "FULLSCREEN_DIALOG" then
		red(name, { fails = "Report a bug open, the sheet is not what the player sees",
			turns = "when the sheets take their level from the window's live one (sheetLayer in UI/Bug.lua)" }, body)
	else
		test(name, body)
	end
end
