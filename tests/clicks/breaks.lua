-- The proof that the click tests can go red: each entry breaks a copy of the addon's source in memory (A.with, tests/lib/attacks.lua; nothing on disk changes) and names
-- the tests that must notice, with the words they say. Run by tests/clicks/proof_test.lua:
--   WUBER_PROVE=1 lua5.1 tests/run.lua --files=clicks/proof_test
-- { name, file = the test file, tests = { the start of a test's name after "clicks ", ... }, says = plain text of the failure, edits = { { file, find, put, times } } }
local SECURE, BUTTON, HEARD, BUG = "UI/Secure.lua", "Drive/Button.lua", "UI/Rider/HeardRows.lua", "UI/Bug.lua"
local function swap(file, find, put, times) return { file = file, find = find, put = put, times = times } end
-- (3.0.0) an open sheet keeps the buttons away twice: by its name (modalSheetUp) and by what it lies over (UI.Cover). A break of the first takes the second away too.
local CONSOLE = "UI/Driver/Console.lua"
local NO_COVER = swap(SECURE, "	if target and coverOver(target, nil, nil, said) then return nil end\n", "")
-- a list that scrolls keeps its invisible buttons away, a click looks whether its button is still there, and one that is cut off is laid on what can be seen
local NO_LIST = swap(SECURE, "local function listMoves(list)\n	if inCombat() then return end", "local function listMoves(list)\n	if true then return end")
local NO_LOOK = swap(SECURE, "	if leftBehind(b, pill) then", "	if false then")
local NOT_CUT = swap(SECURE, '	if b.slot ~= "request" and b.slot ~= "cancel" then sl, sb, sr, st = seenEdges(pill) end\n', "")
local NO_COVER_SHARE = swap("UI/Share.lua", "if p:IsVisible() and fits(e) and not UI.Covered(p) then", "if p:IsVisible() and fits(e) then")
local NO_COVER_BIG = swap(CONSOLE, '	if type(U.Covered) == "function" and U.Covered(ui.console.slot) then return nil end', "")

local out = {
	{ name = "the network report is no sheet to the invisible buttons", file = "sheets_every_button", tests = { "sheets: every sheet over Request" }, says = "Network report open",
		edits = { swap(SECURE, '		or (type(B.NetReportShown) == "function" and call(B.NetReportShown) == true)\n', ""), NO_COVER } },
	{ name = "Improve Wuber is no sheet to the invisible buttons", file = "sheets_every_button", tests = { "sheets: every sheet over Request" }, says = "Improve Wuber open",
		edits = { swap(SECURE, '		or (type(B.ImproveShown) == "function" and call(B.ImproveShown) == true)\n', ""), NO_COVER } },
	{ name = "the Raincheck offer is no sheet to the invisible buttons", file = "sheets_every_button", tests = { "sheets: every sheet over Open", "sheets: every sheet over Cancel" },
		says = "Raincheck open", edits = { swap(SECURE, "	if ui.rcOffer ~= nil and", "	if false and"), NO_COVER } },
	{ name = "in German a heard seller's button is laid outside the list too", file = "scroll_strands", tests = { "scroll: German: every notch" }, says = "a click goes to the wrong thing",
		edits = { swap(HEARD, "	local clip = s.clip\n	if clip then", '	local clip = s.clip\n	if clip and GetLocale() ~= "deDE" then'), NOT_CUT } },
	{ name = "the Whisper button waits 1.3 s at the old place after a notch", file = "scroll_strands", tests = { "scroll: 0.6 s after one notch" }, says = "WuberHeardButton takes the click on",
		edits = { swap(HEARD, "	W.After(0.4, function()", "	W.After(1.3, function()"), NO_LIST } },
	{ name = "the big button always goes to the top strata", file = "sheets_over", tests = { "sheets: every sheet and page of the Drive tab" }, says = "the big button lies over the window",
		edits = { swap(BUTTON, "	local sx, sy = 0, 0\n", '	strata, level = "TOOLTIP", 1\n	local sx, sy = 0, 0\n'), NO_COVER_BIG } },
	{ name = "what lies over the Drive page does not send the big button away", file = "big_button_sheets",
		tests = { "big button: the map at FULLSCREEN_DIALOG 9950: a sheet over", "big button: the map at FULLSCREEN_DIALOG 10000: a sheet over" }, says = "the big button lies over the window",
		edits = { NO_COVER_BIG, swap(BUTTON, "local TOP_LEVEL = 0 ", "local TOP_LEVEL = 10000 ") } }, -- (at level 0 it lies under the sheets there anyway: both guards)
	{ name = "a card over a button does not put the invisible one away", file = "sheets_over", tests = { "sheets: a login tip over" }, says = "WuberHeardButton takes the click on",
		edits = { NO_COVER } },
	{ name = "the first-open guide does not count as a cover", file = "sheets_over", tests = { "sheets: the first-open guide" }, says = "WuberHeardButton takes the click on",
		edits = { swap(SECURE, "	if ui.coach and not Slots.covers[ui.coach] then UI.Cover(ui.coach, true) end\n", "") } },
	{ name = "the invisible button waits where it is while its list moves", file = "scroll_strands", tests = { "scroll: while the sellers' list moves" },
		says = "WuberHeardButton takes the click on", edits = { swap(SECURE, "		if Slots.lists[list] then return nil end\n", "") } },
	{ name = "nothing is done when a list moves, and the click does not look whether its button is still there", file = "scroll_strands", tests = { "scroll: a notch of the wheel over a Whisper pill" },
		says = "the whisper went to", edits = { NO_LIST, NO_LOOK } },
	{ name = "an invisible button is as big as its drawn one, also where a list cuts that off", file = "scroll_strands", tests = { "scroll: the Mage's advert pill half outside" },
		says = "posted an advert in a public channel", edits = { NOT_CUT, NO_LOOK } },
	{ name = "a card over the Mage's advert button does not put the invisible one away", file = "sheets_over", tests = { 'sheets: the one-time "Have a Warlock friend?" card' },
		says = "a click on the card posted an advert", edits = { NO_COVER } },
	{ name = "a button left up in a fight does not ask what lies over the one under the mouse", file = "sheets_fight",
		tests = { "sheets: the lock of a fight came first: a click on a sheet over Request", "sheets: the lock of a fight came first: a click on a sheet over Cancel" },
		says = "a click on it did something", edits = { swap(SECURE, "	local over = coverOver(button, x, y)\n", "	local over = nil\n") } },
	{ name = "the big button stays docked when its slot goes away", file = "big_button", tests = { "big button: out of a fight, no map: in front" }, says = "the big button lies over the window",
		edits = { swap(BUTTON, "	if not slot then placeFloating(b) end", "	if not slot and not was then placeFloating(b) end") } },
	{ name = "in a fight the big button keeps its look and the window stays under it", file = "big_button_fight",
		tests = { "big button: in a fight, no map: on another tab", "big button: in a fight, the map at HIGH 3: on another tab", "big button: in a fight, the map at FULLSCREEN_DIALOG 500: on another tab",
			"big button: in a fight, the map at FULLSCREEN_DIALOG 10000: on another tab" }, says = "the big button lies over the window",
		edits = { swap(BUTTON, "function B.CombatView(on, away)\n", "function B.CombatView(on, away)\n	if true then return end\n") } },
	{ name = "with the map open the big button stays in the window's own layer", file = "big_button",
		tests = { "big button: out of a fight, the map at HIGH 3: right after", "big button: out of a fight, the map at FULLSCREEN_DIALOG 500: right after",
			"big button: out of a fight, the map at FULLSCREEN_DIALOG 9950: right after" }, says = "right after a click in the window: the big button",
		edits = { swap(BUTTON, "	if wr < usual and (mapKey or \"\") == \"\" then return strata, level end\n", "	if kit.StrataRank(strata) <= usual then return strata, level end\n") } },
	{ name = "on the top layer the big button is at the last level", file = "big_button_fight", tests = { "big button: in a fight, the map at FULLSCREEN_DIALOG 10000: on another tab" },
		says = "left behind and clear, takes the click on", edits = { swap(BUTTON, "local TOP_LEVEL = 0 ", "local TOP_LEVEL = 10000 ") } },
	{ name = "the big button lies 20 units to the right of its slot", file = "big_button", tests = { "big button: out of a fight, no map: in front" }, says = "points of its slot",
		edits = { swap(BUTTON, 'UIParent, "BOTTOMLEFT", l - ox / se, bt - oy / se)', 'UIParent, "BOTTOMLEFT", l + 20 - ox / se, bt - oy / se)') } },
	{ name = "the invisible buttons lie 10 units to the right of their drawn ones", file = "drag_and_decor", tests = { "decor: in every theme each point of Request" }, says = "Request takes the click at",
		edits = { swap(SECURE, 'UIParent, "BOTTOMLEFT", l - ox / pe, bt - oy / pe)', 'UIParent, "BOTTOMLEFT", l + 10 - ox / pe, bt - oy / pe)') } },
}

-- a sheet that does not put one of the invisible buttons away
for which, over in pairs({ request = "Request", cancel = "Cancel", go = "Open", advert = "Advertise on", heard = "Whisper", share = "Tell a Warlock", eats = "Advertise deliveries",
	eatsTarget = "Target <buyer>", scrollKick = "Kick & Block", scrollHop = "Hop with Scroll" }) do
	out[#out + 1] = { name = "an open sheet leaves the invisible button \"" .. which .. "\" where it is", file = "sheets_every_button", tests = { "sheets: every sheet over " .. over },
		says = "Report a bug open", edits = { swap(SECURE, 'not sheetUp and overlayTarget("' .. which .. '", false) or nil', 'overlayTarget("' .. which .. '", false)'), NO_COVER, NO_COVER_SHARE } }
end
table.sort(out, function(a, b) return a.name < b.name end)
return out
