-- Version 3: a whisper that is only the place served is a request (DR.BareAsk) by every name the driver's own client and Wuber
-- know, in every language of the game; with a please too. A friend's is not, in any of them.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local LANG = { "enUS", "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }
local PLEASE = { enUS = "%s pls", deDE = "%s bitte", frFR = "%s svp", esES = "%s por favor", esMX = "%s porfa", ptBR = "%s pfv",
	ruRU = "%s \208\191\208\182", koKR = "%s \235\182\128\237\131\129\237\149\180\236\154\148", zhCN = "\232\175\183\229\136\176%s", zhTW = "\232\171\139\229\136\176%s" }

test("localisation: the place served, alone in a whisper, by every name in every language", function()
	local G = dofile(T.dir .. "/lib/place_grid.lua")(T)
	G.with(function()
		local g = G.world(LANG, { side = "H" })
		for _, l in ipairs(LANG) do
			local W, env = g.H[l].W, g.H[l].env
			local DR, seen, bad = W.Drive, 0, {}
			local served
			DR.ServedPlaces = function() return { served } end
			DR.KnownFriend = function(name) return name == "Fay Friend" end
			local function check(p, name)
				if type(name) ~= "string" or W.ExactPlace(name) ~= p then return end
				seen, served = seen + 1, p.name
				local said, place = DR.BareAsk(name)
				local polite, place2, nice = DR.BareAsk(PLEASE[l]:format(name))
				if not (said and place and polite and place2 and nice) then bad[#bad + 1] = name end
				if DR.Careful(name, "whisper", "Fay Friend") ~= "lead" or DR.Careful(name, "whisper", "Dan Miller") ~= "invite" then bad[#bad + 1] = "friend: " .. name end
			end
			for _, p in ipairs(W.PLACES) do
				check(p, p.name)
				check(p, W.PlaceLabel(p))
				local info = p.map and env.C_Map and env.C_Map.GetMapInfo and env.C_Map.GetMapInfo(p.map)
				check(p, info and info.name)
			end
			ok(seen >= 100, l .. ": names looked at: " .. seen)
			eq(table.concat(bad, ", "), "", l .. ": names that are not taken")
		end
		T.clean(g.w)
	end)
end)

test("localisation: a Russian, a Korean and a Chinese driver: the reader invites for the place alone, and holds it once marked wrong", function()
	local G = dofile(T.dir .. "/lib/place_grid.lua")(T)
	G.with(function()
		for _, l in ipairs({ "ruRU", "koKR", "zhCN" }) do
			local w = T.newWorld()
			w:setLocale(l)
			local a = T.driver(w, T.ANITA, { spot = "Undercity" })
			T.settle(w)
			w.localeLayer = true -- (the game's own names, in this language)
			local W, DR = a.W, a.W.Drive
			ok(DR.SetOpen(true), "open")
			w:advance(3)
			local name = W.PlaceLabel("Undercity")
			ok(name:find("[\128-\255]") and W.ExactPlace(name).name == "Undercity", l .. ": the client's own name: " .. name)
			a:fire("CHAT_MSG_WHISPER", name, "Dan Miller")
			local c = DR.Find("Dan Miller")
			ok(c and c.state ~= "lead", l .. ": a request")
			eq(DR.WouldDo(name, "whisper").action, "invite", l .. ": the line tester")
			ok(DR.Oops(c), "marked as wrong")
			a:fire("CHAT_MSG_WHISPER", name, "Eve Stone")
			eq(DR.Find("Eve Stone").state, "lead", l .. ": held for these words")
			eq(DR.WouldDo(W.PlaceLabel("Orgrimmar"), "whisper").action, "lead", l .. ": another place")
			T.clean(w)
		end
	end)
end)
