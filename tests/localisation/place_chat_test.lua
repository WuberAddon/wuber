-- (3.0.0) What chat lines ask for, in 2.9.9 (its release, whole and unchanged) and today: no new places in common lines, everyday words
-- are a place only beside the word summon, and "dm" is never sure. Every name and nickname: place_words_old_test.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local G = dofile(T.dir .. "/lib/place_grid.lua")(T)
local S = dofile(T.dir .. "/lib/place_said.lua")(T, G)
local TAG, SAID, each, pair, lacks = S.TAG, S.SAID, S.each, S.pair, S.lacks

test("300 chat: 1,471 chat lines and the ones that once fooled the reader ask for the same as in " .. TAG .. ", but for a place it did not know", function()
	G.with(function()
		local W, O = pair("H")
		if not W then return lacks(O) end
		local lines = {}
		for _, l in ipairs(dofile(H.root .. "/tests/fixtures/gauntlet/chat-lines.lua").lines) do lines[#lines + 1] = l.text end
		for _, f in ipairs({ "sellers", "misread" }) do
			for row in io.lines(H.root .. "/tests/chatlines/" .. f .. ".txt") do
				local text = row:match("^[^#\t]+\t([^\t]+)")
				if text then lines[#lines + 1] = text end
			end
		end
		ok(#lines > 1500, "lines read: " .. #lines)
		local function read(D, text) return tostring(D.PublicWant(text)), tostring(D.DestIn(text)) end
		local known, dm = 0, 0
		for _, at in ipairs({ "Orgrimmar", "Undercity", "Dire Maul", "Stratholme", "Excavation Site: Wetlands", "The Deadmines" }) do
			W.Drive.SetDest(at) O.Drive.SetDest(at)
			for _, text in ipairs(lines) do
				local want, to = read(W.Drive, text)
				local was, before = read(O.Drive, text)
				if want ~= was or to ~= before then
					local low = " " .. text:lower():gsub("%W+", " ") .. " "
					if at == "The Deadmines" and low:find(" dm ", 1, true) and before == "Dire Maul" then
						-- "dm" at the Deadmines: his place to a whisper; in public it is listed, never invited by itself
						eq(to, "The Deadmines", at .. ": " .. text)
						ok(want == was or was == "elsewhere" and want == "unclear", at .. ": " .. text .. ": " .. was .. ", now " .. want)
						dm = dm + 1
					else
						eq(before, "nil", at .. ": a place that was read is read the same: " .. text)
						eq(want, was, at .. ": " .. text)
						eq(to, low:find(" dal ", 1, true) and "City of Dalaran" or low:find(" naxx ", 1, true) and "Eastern Plaguelands", at .. ": " .. text)
						known = known + 1
					end
				end
			end
		end
		ok(known > 0 and dm > 0, "the lines differ where they should")
	end)
end)

test("300 chat: an everyday word is a place only beside the word summon, and \"dm\" is never taken to be sure", function()
	G.with(function()
		local W = pair("H")
		if not W then return end
		local D = W.Drive
		D.SetDest("Orgrimmar")
		for _, s in ipairs(SAID) do
			for _, list in ipairs({ s[3] or "", s[4] or "" }) do
				each(list, function(w)
					for _, line in ipairs({ "i have to " .. w .. " soon", "wtb summon, i need to " .. w, "wtb summon to org, " .. w .. " later", "selling " .. w .. " gear",
						"lfm " .. w .. " need tank", "that was " .. w, "inv " .. w }) do
						local to = D.DestIn(line)
						ok(to == nil or to == "Orgrimmar", '"' .. line .. '" asks for ' .. tostring(to))
					end
				end)
				each(s[4], function(w) eq(D.DestIn("wtb summon " .. w), nil, "summon " .. w) end)
			end
		end
		eq(D.PublicWant("wtb summon to es"), "elsewhere", "another place") eq(D.PublicWant("wtb summon to org, hot tonight"), "match", "Orgrimmar")
		for at, want in pairs({ ["Excavation Site: Wetlands"] = "wtb summon to es", ["The Drowned City"] = "wtb dc summon", Stratholme = "wtb summ to strat ud",
			["The Barrow Deeps"] = "lf summon barrow deeps", ["Barrow Deeps: Winterspring"] = "lf summon barrow deeps", ["Hyjal Summit"] = "need summon to hyjal summit",
			["Scarlet Monastery"] = "wtb summon to smc", Durotar = "wtb summon to razor hill", ["Blasted Lands"] = "wtb summon to dark portal" }) do
			D.SetDest(at)
			eq(D.PublicWant(want), "match", at .. ": " .. want)
		end
		D.SetDest("The Deadmines")
		eq(D.PublicWant("wtb summon to dm"), "unclear", "at the Deadmines: listed") eq(D.AskedFor("summon to dm pls"), "match", "said to a driver there")
		eq(D.PublicWant("wtb summon to dm east"), "elsewhere", "Dire Maul's wing") eq(D.PublicWant("wtb summon to org, dm me"), "elsewhere", "dm me")
		D.SetDest("Dire Maul")
		eq(D.PublicWant("wtb summon to dm"), "match", "at Dire Maul as before") eq(D.PublicWant("wtb summon to dmt"), "match", "its tribute run")
	end)
end)
