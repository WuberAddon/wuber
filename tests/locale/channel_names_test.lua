local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- A player on a German, French or Spanish client: the game names its own channels in the
-- client's language ("Allgemein - Dalaran", "Handel - Stadt", "SucheNachGruppe"). The advert
-- button must find them as it finds "General" and "Trade" on an English client, or it says
-- "Join Trade or General first" while the player is in both.

local function fakeList(r, names)
	r.env.GetChannelList = function()
		local out = {}
		for i, c in ipairs(names) do
			out[#out + 1], out[#out + 2], out[#out + 3] = c[1], c[2], false
		end
		return unpack(out)
	end
end

local function client()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Ratchet" })
	T.settle(w)
	return w, r, r.W
end

local LISTS = {
	deDE = { { 1, "Allgemein - Dalaran" }, { 2, "Handel - Stadt" }, { 4, "SucheNachGruppe" } },
	frFR = { { 1, "G\195\169n\195\169ral - Dalaran" }, { 2, "Commerce - Ville" }, { 4, "RechercheDeGroupe" } },
	esES = { { 1, "General - Dalaran" }, { 2, "Comercio - Ciudad" }, { 4, "BuscarGrupo" } },
}

for _, loc in ipairs({ "deDE", "frFR", "esES" }) do
	test("channel names " .. loc .. ": the advert finds the Trade channel by its local name", function()
		local w, r, W = client()
		fakeList(r, LISTS[loc])
		local idx, name, base = W.AdvertChannel()
		eq(idx, 2, loc .. ": advert channel (got " .. tostring(name) .. ")")
		eq(base, "trade", loc .. ": base")
		T.clean(w)
	end)
	test("channel names " .. loc .. ": General alone is still an advert channel", function()
		local w, r, W = client()
		fakeList(r, { LISTS[loc][1] })
		local idx, _, base = W.AdvertChannel()
		eq(idx, 1, loc .. ": General by its local name")
		eq(base, "general", loc .. ": base")
		T.clean(w)
	end)
	test("channel names " .. loc .. ": the driver's advert targets include the local Trade and LFG", function()
		local w, r, W = client()
		fakeList(r, LISTS[loc])
		local got = {}
		for _, c in ipairs(W.Drive.AdTargets()) do got[#got + 1] = c.index end
		eq(table.concat(got, ","), "2,4", loc .. ": advert targets (services, trade, lookingforgroup)")
		T.clean(w)
	end)
end

test("channel names: every known local name maps to its English base", function()
	local w, r, W = client()
	local want = {
		["Allgemein - Dalaran"] = "general", ["2. Handel - Stadt"] = "trade", ["SucheNachGruppe"] = "lookingforgroup",
		["Handel (Dienstleistungen) - Stadt"] = "services", ["LokaleVerteidigung - Dalaran"] = "localdefense",
		["G\195\169n\195\169ral"] = "general", ["Commerce"] = "trade", ["Commerce (Services)"] = "services",
		["Recherche de groupe"] = "lookingforgroup", ["Comercio (Servicios) - Ciudad"] = "services",
		["BuscarGrupo"] = "lookingforgroup",
	}
	for name, base in pairs(want) do eq(W.ChannelBase(name), base, name) end
	T.clean(w)
end)

test("channel names enUS: English names are read as before", function()
	local w, r, W = client()
	eq(W.ChannelBase("2. Trade - City"), "trade", "trade")
	eq(W.ChannelBase("Trade (Services) - City"), "services", "services")
	eq(W.ChannelBase("General - Ratchet"), "general", "general")
	eq(W.ChannelBase("LookingForGroup"), "lookingforgroup", "lfg")
	eq(W.ChannelBase("World"), "world", "any other channel: its first word")
	eq(W.ChannelBase("wuberxyz"), "wuberxyz", "a custom channel")
	fakeList(r, { { 1, "General - Ratchet" }, { 2, "Trade - City" }, { 4, "LookingForGroup" } })
	local idx, _, base = W.AdvertChannel()
	eq(idx, 2, "English Trade")
	eq(base, "trade", "English base")
	T.clean(w)
end)
