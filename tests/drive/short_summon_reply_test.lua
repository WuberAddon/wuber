-- Step 15: short place name in driver's auto-reply and deal whispers, and "I'm in %s" wording.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function openDriver(spot, extra)
	local w = T.newWorld()
	local o = { spot = spot or "Undercity", class = "WARLOCK", shards = 10 }
	if extra then
		for k, v in pairs(extra) do o[k] = v end
	end
	local a = w:addClient("Anita Lift", o)
	local DR = a.W.Drive
	DR.opts().autoReply = true
	DR.opts().autoPublic = false
	DR.SetOpen(true)
	w:advance(3)
	return w, a, DR
end

test("short summon reply: Undercity uses UC and says I'm in Undercity; place without short uses full name twice", function()
	local w, a, DR = openDriver("Undercity")
	eq(
		DR.ReplyText("Undercity"),
		'I\'m in Undercity and can summon you here. Whisper me "summon UC".',
		"Undercity reply text"
	)
	eq(
		DR.DealText("Undercity", 7000),
		'Deal: I\'m in Undercity and can summon you here for 70s. Whisper me "summon UC".',
		"Undercity deal text"
	)
	eq(
		DR.ReplyText("Ratchet"),
		'I\'m in Ratchet and can summon you here. Whisper me "summon Ratchet".',
		"Ratchet reply text uses full name twice"
	)
	eq(
		DR.DealText("Ratchet", 7000),
		'Deal: I\'m in Ratchet and can summon you here for 70s. Whisper me "summon Ratchet".',
		"Ratchet deal text uses full name twice"
	)
	T.clean(w)
end)

test("short summon reply: every short name maps to only its own place in W.FindPlace and round-trips via whisper", function()
	local w, a, DR = openDriver("Undercity")
	local W = a.W
	local shortPlaces = {}
	for _, p in ipairs(W.PLACES) do
		if p.short then
			shortPlaces[#shortPlaces + 1] = p
			local found = W.FindPlace(p.short)
			eq(found and found.name, p.name, "W.FindPlace(" .. p.short .. ") maps to " .. p.name)
			local foundLower = W.FindPlace(p.short:lower())
			eq(foundLower and foundLower.name, p.name, "W.FindPlace(" .. p.short:lower() .. ") maps to " .. p.name)
			-- Verify it's an exact alias of this place and no other place claims it first
			local exact = W.ExactPlace(p.short)
			eq(exact and exact.name, p.name, "W.ExactPlace(" .. p.short .. ") maps to " .. p.name)
		end
	end
	ok(#shortPlaces >= 8, "at least 8 places have a short name (got " .. #shortPlaces .. ")")
	T.clean(w)

	-- Whispering "summon <short>" (both exact case and lowercase) round-trips into a request for that place
	for _, p in ipairs(shortPlaces) do
		for idx, msg in ipairs({ "summon " .. p.short, "summon " .. p.short:lower() }) do
			local spot = (p.name == "Darnassus") and "Undercity" or p.name
			local w2, a2, DR2 = openDriver(spot)
			if p.name == "Darnassus" then
				DR2.Dest = function() return p.name end
				DR2.ServedPlaces = function() return { p.name } end
			end
			local bot = "Rider" .. tostring(idx)
			w2:addBot(bot, { spot = "Ratchet", acceptsInvites = true })
			local reply = DR2.ReplyText(p.name)
			ok(reply:find('"summon ' .. p.short .. '"', 1, true) ~= nil, p.name .. " reply asks for summon " .. p.short)
			local deal = DR2.DealText(p.name, 7000)
			ok(deal:find('"summon ' .. p.short .. '"', 1, true) ~= nil, p.name .. " deal asks for summon " .. p.short)
			w2:botWhisper(bot, a2, msg)
			w2:advance(3)
			local c = DR2.customers[key(bot)]
			ok(c ~= nil and c.state ~= "lead", p.name .. " (" .. msg .. "): became a rider (state=" .. tostring(c and c.state) .. ")")
			T.clean(w2)
		end
	end
end)

test("short summon reply: all languages keep summon <short>, stay under 255 bytes, and broken translation falls back to English", function()
	local locales = { "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }
	for _, code in ipairs(locales) do
		local w, a, DR = openDriver("Undercity", { locale = code, languageOn = true })
		local reply = DR.ReplyText("Undercity")
		ok(reply ~= nil and reply ~= "", code .. " reply non-empty")
		ok(reply ~= 'I\'m in Undercity and can summon you here. Whisper me "summon UC".', code .. " reply is translated")
		ok(reply:find('"summon UC"', 1, true) ~= nil, code .. " reply keeps \"summon UC\": " .. tostring(reply))
		ok(#reply < 255, code .. " reply < 255 bytes (" .. #reply .. ")")
		local deal = DR.DealText("Undercity", 999999)
		ok(deal ~= nil and deal ~= "", code .. " deal non-empty")
		ok(deal ~= 'Deal: I\'m in Undercity and can summon you here for 99g 99s 99c. Whisper me "summon UC".', code .. " deal is translated")
		ok(deal:find('"summon UC"', 1, true) ~= nil, code .. " deal keeps \"summon UC\": " .. tostring(deal))
		ok(#deal < 255, code .. " deal < 255 bytes (" .. #deal .. ")")
		-- Longest place name (Feathermoon Stronghold) and money
		local longReply = DR.ReplyText("Feathermoon Stronghold")
		ok(#longReply < 255, code .. " longest place reply < 255 bytes (" .. #longReply .. ")")
		local longDeal = DR.DealText("Feathermoon Stronghold", 9999999)
		ok(#longDeal < 255, code .. " longest place deal < 255 bytes (" .. #longDeal .. ")")
		T.clean(w)
	end

	-- Broken translation falls back to English
	local w, a, DR = openDriver("Undercity", { locale = "deDE", languageOn = true })
	local replyKey = 'I\'m in %s and can summon you here. Whisper me "summon %s".'
	local dealKey = 'Deal: I\'m in %s and can summon you here for %s. Whisper me "summon %s".'
	a.W.L[replyKey] = 'Ich bin in %s. Flüstere mir "beschwören %s".'
	eq(
		DR.ReplyText("Undercity"),
		'I\'m in Undercity and can summon you here. Whisper me "summon UC".',
		"broken reply translation falls back to English"
	)
	a.W.L[dealKey] = 'Angebot: %s für %s. Flüstere mir "beschwören %s".'
	eq(
		DR.DealText("Undercity", 7000),
		'Deal: I\'m in Undercity and can summon you here for 70s. Whisper me "summon UC".',
		"broken deal translation falls back to English"
	)
	a.W.Locale.fallbacks = {}
	T.clean(w)
end)

test("short summon reply: whisper <reqWord> if [thanks] resolves to Ironforge in Careful, DestIn, and AskedFor while public wtb summon to if is ignored", function()
	local cases = { "summon if ty", "inv if", "sumon if", "inv if thanks" }
	local wIf, _, DRIf = openDriver("Ironforge")
	for _, msg in ipairs(cases) do
		local verdict, reason = DRIf.Careful(msg, "whisper")
		eq(verdict, "invite", msg .. " Careful whisper verdict (" .. tostring(reason) .. ")")
		eq(DRIf.DestIn(msg), "Ironforge", msg .. " DestIn")
		local kind, place = DRIf.AskedFor(msg)
		eq(kind, "match", msg .. " AskedFor kind at Ironforge")
		eq(place, "Ironforge", msg .. " AskedFor place at Ironforge")
	end
	eq(DRIf.Careful("wtb summon to if", "public"), "ignore", "public wtb summon to if ignored")
	eq(DRIf.DestIn("wtb summon to if"), nil, "wtb summon to if DestIn is nil")
	local pubKind, pubPlace = DRIf.AskedFor("wtb summon to if")
	eq(pubKind, "noplace", "wtb summon to if AskedFor kind is noplace")
	eq(pubPlace, nil, "wtb summon to if AskedFor place is nil")
	T.clean(wIf)

	local wUc, _, DRUc = openDriver("Undercity")
	for _, msg in ipairs(cases) do
		local kind, place = DRUc.AskedFor(msg)
		eq(kind, "elsewhere", msg .. " AskedFor kind at Undercity")
		eq(place, "Ironforge", msg .. " AskedFor place at Undercity")
	end
	T.clean(wUc)
end)
