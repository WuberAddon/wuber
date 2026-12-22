-- The proof that the click tests can go red: each entry breaks a copy of the addon's source in memory (A.with, tests/lib/attacks.lua; nothing on disk changes) and names
-- the tests that must notice, with the words they say. Run by tests/clicks/proof_test.lua:
--   WUBER_PROVE=1 lua5.1 tests/run.lua --files=clicks/proof_test
-- { name, file = the test file, tests = { the start of a test's name after "clicks ", ... }, says = plain text of the failure, edits = { { file, find, put, times } } }
local SECURE, BUTTON, HEARD, BUG = "UI/Secure.lua", "Drive/Button.lua", "UI/Rider/HeardRows.lua", "UI/Bug.lua"
local function swap(file, find, put, times) return { file = file, find = find, put = put, times = times } end

local out = {
	{ name = "the network report is no sheet to the invisible buttons", file = "sheets_every_button", tests = { "sheets: every sheet over Request" }, says = "Network report open",
		edits = { swap(SECURE, '		or (type(B.NetReportShown) == "function" and call(B.NetReportShown) == true)\n', "") } },
	{ name = "Improve Wuber is no sheet to the invisible buttons", file = "sheets_every_button", tests = { "sheets: every sheet over Request" }, says = "Improve Wuber open",
		edits = { swap(SECURE, '		or (type(B.ImproveShown) == "function" and call(B.ImproveShown) == true)\n', "") } },
	{ name = "the Raincheck offer is no sheet to the invisible buttons", file = "sheets_every_button", tests = { "sheets: every sheet over Open", "sheets: every sheet over Cancel" },
		says = "Raincheck open", edits = { swap(SECURE, "	if ui.rcOffer ~= nil and", "	if false and") } },
	{ name = "in German a heard seller's button is laid outside the list too", file = "scroll_strands", tests = { "scroll: German: every notch" }, says = "a click goes to the wrong thing",
		edits = { swap(HEARD, "	local clip = s.clip\n	if clip then", '	local clip = s.clip\n	if clip and GetLocale() ~= "deDE" then') } },
	{ name = "the Whisper button waits 1.3 s at the old place after a notch", file = "scroll_strands", tests = { "scroll: 0.6 s after one notch" }, says = "WuberHeardButton takes the click on",
		edits = { swap(HEARD, "	W.After(0.4, function()", "	W.After(1.3, function()") } },
	{ name = "the big button always goes to the top strata", file = "sheets_over", tests = { "sheets: every sheet and page of the Drive tab" }, says = "the big button lies over the window",
		edits = { swap(BUTTON, "	local sx, sy = 0, 0\n", '	strata, level = "TOOLTIP", 1\n	local sx, sy = 0, 0\n') } },
	{ name = "the big button stays docked when its slot goes away", file = "big_button", tests = { "big button: out of a fight, no map: in front" }, says = "the big button lies over the window",
		edits = { swap(BUTTON, "	if not slot then placeFloating(b) end", "	if not slot and not was then placeFloating(b) end") } },
	{ name = "in a fight the big button keeps its look and the window stays under it", file = "big_button_fight",
		tests = { "big button: in a fight, no map: on another tab", "big button: in a fight, the map at HIGH 3: on another tab", "big button: in a fight, the map at FULLSCREEN_DIALOG 500: on another tab",
			"big button: in a fight, the map at FULLSCREEN_DIALOG 10000: on another tab" }, says = "the big button lies over the window",
		edits = { swap(BUTTON, "function B.CombatView(on)\n", "function B.CombatView(on)\n	if true then return end\n") } },
	{ name = "the big button lies 20 units to the right of its slot", file = "big_button", tests = { "big button: out of a fight, no map: in front" }, says = "points of its slot",
		edits = { swap(BUTTON, 'UIParent, "BOTTOMLEFT", l - ox / se, bt - oy / se)', 'UIParent, "BOTTOMLEFT", l + 20 - ox / se, bt - oy / se)') } },
	{ name = "the invisible buttons lie 10 units to the right of their drawn ones", file = "drag_and_decor", tests = { "decor: in every theme each point of Request" }, says = "Request takes the click at",
		edits = { swap(SECURE, 'UIParent, "BOTTOMLEFT", l - ox / pe, bt - oy / pe)', 'UIParent, "BOTTOMLEFT", l + 10 - ox / pe, bt - oy / pe)') } },
}

-- a sheet that does not put one of the invisible buttons away
for which, over in pairs({ request = "Request", cancel = "Cancel", go = "Open", advert = "Advertise on", heard = "Whisper", share = "Tell a Warlock", eats = "Advertise deliveries",
	eatsTarget = "Target <buyer>", scrollKick = "Kick & Block", scrollHop = "Hop with Scroll" }) do
	out[#out + 1] = { name = "an open sheet leaves the invisible button \"" .. which .. "\" where it is", file = "sheets_every_button", tests = { "sheets: every sheet over " .. over },
		says = "Report a bug open", edits = { swap(SECURE, 'not sheetUp and overlayTarget("' .. which .. '", false) or nil', 'overlayTarget("' .. which .. '", false)') } }
end
table.sort(out, function(a, b) return a.name < b.name end)
return out
