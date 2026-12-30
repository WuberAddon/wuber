-- The proof that the tests of this folder can go red: each entry breaks a copy of the addon's source in memory (A.with, tests/lib/attacks.lua;
-- nothing on disk changes) and names the tests that must notice it, with words of the failure. Run by tests/v3_slots_console/proof_test.lua:
--   WUBER_PROVE=1 lua5.1 tests/run.lua --files=v3_slots_console/proof_test
-- { name, file = the test file, tests = { the start of a test's name, ... }, says = plain text of the failure, edits = { { file, find, put, times } } }
local STATE, CONSOLE, RAID, SECURE = "UI/Driver/State.lua", "UI/Driver/Console.lua", "UI/Driver/Raid.lua", "UI/Secure.lua"
local function swap(file, find, put, times) return { file = file, find = find, put = put, times = times } end

return {
	-- open_close_test
	{ name = "Open posts although the advert is switched off", file = "open_close", tests = { "slots-console: with \"post an advert" }, says = "no public line",
		edits = { swap(STATE, "	if not advertOn() or openOff(false) or D.Role()", "	if openOff(false) or D.Role()") } },
	{ name = "Open posts although the crew is not here", file = "open_close", tests = { "slots-console: Open that would be refused" }, says = "no invisible button",
		edits = { swap(STATE, "	if crewMissing() then return dr(\"CrewLine\") or D.OPEN_WHY.crew end\n", "") } },
	{ name = "the first Open brings the questions of the setup again", file = "open_close", tests = { "slots-console: the very first Open" }, says = "did not come up",
		edits = { swap(STATE, '	if on and (Provider() or dr("Lock")) then return false end\n',
			'	if on and (Provider() or dr("Lock") or D.SetupDue() and D.ShowSetup("open")) then return false end\n') } },
	{ name = "a posted advert is not written down", file = "open_close", tests = { "slots-console: Advertise posts one line" }, says = "one line",
		edits = { swap(STATE, "		call(W.AdvertPosted, plan)\n		toast(W.Lf(\"Advert posted in %s\"", "		toast(W.Lf(\"Advert posted in %s\"") } },
	{ name = "Close stands where Open was at once", file = "open_close", tests = { "slots-console: a double click on Open" }, says = "open after a double click on Open",
		edits = { swap(CONSOLE, 'resting(v, "go", v.open, first and first.act)', "false") } },

	-- scroll_test
	{ name = "a kicked Mage is not blocked", file = "scroll", tests = { "slots-console: Kick & Block takes the Mage" }, says = "and blocked",
		edits = { swap(CONSOLE, '			if dr("ScrollKicked", name) then D.Refresh(true) end', "			D.Refresh(true)") } },
	{ name = "a kick is written down without a look at the group", file = "scroll", tests = { "slots-console: a kick that the game did not carry out" }, says = "",
		edits = { swap(CONSOLE, "		if call(W.InGroupWith, name) ~= true then\n			if dr", "		if true then\n			if dr") } },
	{ name = "the surname is left out of the kick", file = "scroll", tests = { "slots-console: Kick & Block on Cora Frost" }, says = "",
		edits = { swap(SECURE, 'checkKickMacro("/uninvite " .. name)', 'checkKickMacro("/uninvite " .. name:match("^%S+"))') } },
	{ name = "Kick & Block takes a click the moment it comes or changes", file = "scroll",
		tests = { "slots-console: a click already on its way kicks nobody" }, says = "a tenth of a second after it came",
		edits = { swap(CONSOLE, 'local waits = resting(v, "kick", v.kickPlace, k and k.key or "nobody")', "local waits = false") } },
	{ name = "somebody who does not lead is offered the kick", file = "scroll", tests = { "slots-console: a driver who does not lead" }, says = "no invisible button",
		edits = { swap(CONSOLE, "k.may = mayKick(k.name) and true or false", "k.may = true") } },
	{ name = "Unblock does nothing", file = "scroll", tests = { "slots-console: Block, Unblock and Dismiss" }, says = "Dora is off the list",
		edits = { swap(CONSOLE, '		if type(DR.Unblock) == "function" then return dr("Unblock", who.name) end\n		return dr("Unblacklist", who.name)\n', "		return who ~= nil\n") } },
	{ name = "Dismiss only hides the warning", file = "scroll", tests = { "slots-console: Dismiss puts the warning away" }, says = "gone",
		edits = { swap(CONSOLE, 'return dr("ScrollDismiss", who.key) end', "return who ~= nil end") } },
	{ name = "a warning that moves up takes the second half of a double click", file = "scroll", tests = { "slots-console: a double click on Dismiss (early)" },
		says = "Dora's warning is still there", edits = { swap(CONSOLE, 'scrollDismiss = DrawMod.settled(function(who) return dr("ScrollDismiss", who.key) end)',
			'scrollDismiss = function(who) dr("ScrollDismiss", who.key) D.RefreshNow() return true end'),
			swap("UI/Driver/Draw.lua", "	elseif moved then\n", "	elseif false then\n") } }, -- (and the pause for what moves by itself)
	-- (three guards hold this one: the slots' look for a sheet, once for the page and once for this button, and their look for anything that lies over it)
	{ name = "the kick stays up under a sheet", file = "scroll", tests = { "slots-console: with a page, a sheet" }, says = "the price sheet: ",
		edits = { swap(SECURE, "	if target and coverOver(target, nil, nil, said) then return nil end\n", ""),
			swap(SECURE, 'placeOverlay(secure.scrollKick, not sheetUp and overlayTarget("scrollKick", false) or nil)', 'placeOverlay(secure.scrollKick, overlayTarget("scrollKick", false))') } },

	-- skip_test
	{ name = "Skip blocks without Shift", file = "skip", tests = { "slots-console: Skip takes the rider" }, says = "nobody is blocked by a plain click",
		edits = { swap(CONSOLE, "	local c = call(DR.Skip, block, named and target or nil)\n", "	local c = call(DR.Skip, true, named and target or nil)\n") } },
	{ name = "Shift is forgotten", file = "skip", tests = { "slots-console: Shift-click on Skip" }, says = "blocked",
		edits = { swap(CONSOLE, "	local block = call(IsShiftKeyDown) == true\n", "	local block = false\n") } },
	{ name = "a gift is offered twice", file = "skip", tests = { "slots-console: a rider who has been summoned once" }, says = "not offered twice",
		edits = { swap(CONSOLE, "	if c.gifted then return D.Whom(\"gift\")[1] and \"gift\" or nil end -- (another ride can still be one)\n	return \"gift\"", "	return \"gift\"") } },
	{ name = "Skip skips whoever is next, not the one it was drawn for", file = "skip", tests = { "slots-console: the rider Skip was drawn for" }, says = "still on the list",
		-- (two guards: the rider's key in the click, and half a second without a click after the button came to mean another one)
		edits = { swap(CONSOLE, "	elseif #all == 1 and (key == nil or all[1].key == key) then\n", "	elseif all[1] then\n"),
			swap(STATE, '	W.Mod("UI.Driver.Draw").Shows("skip", v.skip, other and other.act .. " " .. tostring(other.arg.key or other.arg.kind) or nil)\n', "") } },

	-- button_test
	{ name = "the place moves in a fight", file = "button", tests = { "slots-console: in a fight the page says other words" }, says = "its place",
		edits = { swap(CONSOLE, "	if v.hdr ~= hdr then\n", "	if inCombat() then hdr = hdr + 3 end\n	if v.hdr ~= hdr then\n") } },
	{ name = "a window dragged away in a fight shows an empty place", file = "button", tests = { "slots-console: the window dragged in a fight" }, says = "the place says why",
		edits = { swap(CONSOLE, "	return not slot or slotStayed(slot)\n", "	return true\n") } },

	-- line_test, contrast_test
	{ name = "the line keeps the room of the words before", file = "line", tests = { "slots-console line: every part on it stands whole, in its order, and nothing under it ever moves, English" }, says = "",
		edits = { swap(STATE, "		v.fare:SetWidth(m.fare[r[1]] and m.fare[r[1]][r[2]] or 60)", "		if not v.fare.sizedOnce then v.fare.sizedOnce = true v.fare:SetWidth(120) end") } },
	{ name = "the violet does not heed the words on it", file = "contrast", tests = { "slots-console: the big button alone in the world" }, says = "weak words",
		edits = { swap("UI/Driver/Build.lua", ">= 4.6 then break end", ">= 0 then break end") } },

	-- raid_test
	{ name = "+ queues somebody although the summons are stopped", file = "raid", tests = { "slots-raid: + queues the raider" }, says = "",
		edits = { swap(RAID, 'not on and W.L["Raid summons are stopped"] or nil', "nil"), swap(RAID, "		if not call(DR.RaidOn) then\n", "		if false then\n") } },
	{ name = "the raider who moves up under + is queued by the same double click", file = "raid", tests = { "slots-raid: more raiders wait than the page shows" }, says = "one is queued by a double click",
		edits = { swap(RAID, '	W.Mod("UI.Driver.Draw").Shows(place, r.add, it and it.key .. " " .. math.floor(y + 0.5) or nil)\n', "") } },
	{ name = "a tall row lies on the next one, narrow", file = "raid", tests = { "slots-raid: a raider's row that needs a second line never lies on the next one, narrow" }, says = "begins at",
		edits = { swap(RAID, "			y = y + rowTall(r) + QROW_GAP\n		else\n			r:Hide()\n			r.c = nil", "			y = y + QROW_H + QROW_GAP\n		else\n			r:Hide()\n			r.c = nil") } },
	{ name = "a tall row lies on the next one, wide", file = "raid", tests = { "slots-raid: a raider's row that needs a second line never lies on the next one, wide" }, says = "begins at",
		edits = { swap(RAID, '			r:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)\n			y = y + rowTall(r) + QROW_GAP', '			r:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)\n			y = y + QROW_H + QROW_GAP') } },

	-- moved_test, raid_plus_test: what comes by itself moves the page under the mouse
	{ name = "a warning that comes by itself holds nothing up", file = "moved", tests = { "v3 console moved: Block (hopped) on Dora" }, says = "whom nobody has read about, is blocked",
		edits = { swap("UI/Driver/Draw.lua", "	elseif moved then\n", "	elseif false then\n") } },
	{ name = "the list of who is not here moves and the + counts at once", file = "raid_plus", tests = { "v3 console raid plus: somebody asks" }, says = "queued without having asked",
		edits = { swap(RAID, 'it and it.key .. " " .. math.floor(y + 0.5) or nil', "it and it.key or nil") } },
}
