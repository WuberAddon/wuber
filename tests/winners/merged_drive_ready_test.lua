-- Merged table-driven tests (test audit): each group below was several near-identical tests of tests/winners/drive_ready_test.lua, the same body with different
-- literals. One body, one table of cases; every case keeps its own assertions and a failing case is named in the message.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- from tests/winners/drive_ready_test.lua: line 425; line 800
-- (3.0.0) Two clickers beside the Warlock are enough (tests/v3_mend_queue/two_are_enough_test.lua): with all three here the card "Ready to
-- drive?" has nothing to put right, and who is not heard is told by "/wuber drive status" and on that player's own row of the Crew page,
-- with the button for it. While somebody is missing the card says it as before.
test("breakit Drive.Ready: a partially heard crew is reported as partially heard (2 cases)", function()
	local failed = {}
	local cases = {
		{ "breakit Drive.Ready: a partially heard crew is reported as partially heard", all = true, says = "1 of 2 have Wuber on" },
		{ "breakit Drive.Ready: the crew hearing line appears when someone is not heard", all = false, says = "0 of 1 have Wuber on" },
	}
	for _, case in ipairs(cases) do
		local good, err = pcall(function()
			local w = T.newWorld()
			local saved = { Wuber = { chars = { [T.ANA:lower()] = { crew = { { name = T.BEA, role = 'lock', app = true }, { name = T.CAL, role = 'helper', app = true } }, captain = '', wizard = true } } } }
			local ana = T.rider(w, T.ANA, { spot = 'Undercity', class = 'WARLOCK', saved = saved })
			if case.all then T.rider(w, T.BEA, { spot = 'Undercity', class = 'WARLOCK' }) end
			w:addBot(T.CAL, { spot = 'Undercity' })
			w:group(case.all and { T.ANA, T.BEA, T.CAL } or { T.ANA, T.CAL })
			T.settle(w)
			ana.W.UI.ShowDrive('settings')
			w:advance(0.2)
			eq(#ana:findText(case.says, false, true) > 0, not case.all, "the card says who is not heard only while the crew is short")
			eq(#ana:findText("Ready to drive?", false, true) > 0, not case.all, "and is there only then")
			ana:slash("/wuber drive status")
			w:advance(0.2)
			ok(ana:said(case.says), "the status says it either way")
			ana.W.UI.ShowDrive('crew')
			w:advance(0.5)
			local row
			for _, it in ipairs(ana.W.Mod("UI.Driver.Crew").Data().members or {}) do if it.title == T.CAL then row = it end end
			ok(row, "the Crew page has the row of the player who is not heard")
			eq(row.sub, "not linked yet", "which says so")
			ok(#ana:findText("not linked yet", false, true) > 0 and #ana:findText("Ask again", false, true) > 0, "on the screen, with the button that asks them again")
			T.clean(w)
		end)
		if not good then failed[#failed + 1] = case[1] .. ": " .. tostring(err) end
	end
	if #failed > 0 then error(#failed .. " of " .. #cases .. " cases failed:\n" .. table.concat(failed, "\n"), 0) end
end)

-- from tests/winners/drive_ready_test.lua: line 528; line 545
test("breakit Drive.Ready: a lone Warlock is not told about a main caster (2 cases)", function()
	local failed = {}
	local cases = {
		{ "breakit Drive.Ready: a lone Warlock is not told about a main caster", "no caster hand-off line for a solitary Warlock" },
		{ "breakit Drive.Ready: a Warlock driving alone is not given a caster hand-off instruction", "a solitary Warlock gets no caster hand-off row" },
	}
	for _, case in ipairs(cases) do
		local C = { select(2, unpack(case)) }
		local good, err = pcall(function()
	  local w = T.newWorld()
	  local d = T.driver(w, T.TESTCHAR)
	  T.settle(w)
	  d:slash("/wuber drive status")
	  local n = 0
	  for _, line in ipairs(d.chatLines or {}) do
	    if line:find("summons first.", 1, true) or line:find("summons instead.", 1, true)
	      or line:find("Nobody can summon now", 1, true) or line:find("Whoever clicks first summons.", 1, true) then
	      n = n + 1
	    end
	  end
	  eq(n, 0, C[1])
	  T.clean(w)
		end)
		if not good then failed[#failed + 1] = case[1] .. ": " .. tostring(err) end
	end
	if #failed > 0 then error(#failed .. " of " .. #cases .. " cases failed:\n" .. table.concat(failed, "\n"), 0) end
end)
