-- Wuber Eats E1, the login probe (design "Answer 1" B and C, U12). At PLAYER_LOGIN + 5 s, never before, Eats checks the
-- calls it needs (type() and one pcall each of the read-only ones) and keeps the answer for the session only. A core call
-- missing, erroring, answering nothing or answering a secret (addon messages, GetItemCount, UnitClass) gives the state
-- "unavailable": the card greyed with "Wuber Eats is unavailable on this client", one plain reason and a Details line. A
-- non-core call missing gives its fallback flag (Eats.probe.itemNames, position, tradeRead, distance = false) and Eats
-- stays on. The probe saves nothing and makes no protected or forbidden call (run.lua fails a test that leaves one).
-- The fake game's switch: Client:probeFail(name, how) (tests/harness.lua). lua tests/run.lua "eats probe"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)

-- the core calls and the plain reason each gives
local CORE = {
	{ "C_ChatInfo.SendAddonMessage", { "missing" }, "The game didn't answer an addon message check." },
	{ "GetItemCount", { "missing", "nil", "error", "secret" }, "The game didn't answer an item check." },
	{ "UnitClass", { "missing", "nil", "error", "secret" }, "The game didn't answer a class check." },
}
-- the non-core calls and the flag each one sets false
local NONCORE = {
	{ "GetItemInfo", "itemNames" },
	{ "C_Map.GetBestMapForUnit", "position" },
	{ "C_Map.GetPlayerMapPosition", "position" },
	{ "GetTradePlayerItemInfo", "tradeRead" },
	{ "CheckInteractDistance", "distance" },
}

-- a Mage whose call name fails with how from the login on (put back once the probe has run, so the rest of Wuber goes on)
local function probed(name, how)
	local w = T.newWorld()
	local c = E.mage(w, T.TESTCHAR)
	if name then c:probeFail(name, how) end
	w:advance(6)
	if name then c:probeFail(name, nil) end
	return w, c
end

local function noProbeKey(c)
	for _, k in ipairs(E.keys(c.W.db)) do
		ok(not k:lower():find("probe", 1, true), "saved key " .. k)
	end
end

test("eats probe: not before PLAYER_LOGIN + 5 s; then once, with every call answering, Eats is on with every flag", function()
	local w = T.newWorld()
	local c = E.mage(w, T.TESTCHAR)
	local Eats = c.W.Eats
	ok(type(Eats) == "table", "W.Eats is there")
	if type(Eats) ~= "table" then return end
	w:advance(4.8)
	ok(not (type(Eats.probe) == "table" and Eats.probe.ran), "no probe before login + 5 s")
	w:advance(0.4)
	ok(type(Eats.probe) == "table" and Eats.probe.ran, "the probe ran at login + 5 s")
	eq(Eats.probe.state, "on", "every core call answered")
	for _, f in ipairs({ "itemNames", "position", "tradeRead", "distance" }) do eq(Eats.probe[f], true, "flag " .. f) end
	eq(Eats.State(), "on", "Eats is on")
	eq(Eats.IsOn(), true, "IsOn")
	noProbeKey(c)
	eq(#w.violations, 0, "no forbidden or protected call")
	T.clean(w)
end)

for _, core in ipairs(CORE) do
	for _, how in ipairs(core[2]) do
		test("eats probe: core " .. core[1] .. " " .. how .. ": unavailable, the greyed card with its reason and Details", function()
			local w, c = probed(core[1], how)
			local Eats = c.W.Eats
			ok(type(Eats) == "table", "W.Eats is there")
			if type(Eats) ~= "table" then return end
			eq(Eats.State(), "unavailable", "state")
			eq(Eats.IsOn(), false, "IsOn")
			local card = E.card(c)
			ok(card and H.visible(card), "the card shows")
			if not card then return end
			eq(E.text(card.title), c.W.L["Wuber Eats is unavailable on this client"], "the title")
			eq(E.text(card.reason), c.W.L[core[3]], "the reason")
			ok(card.details and H.visible(card.details), "the Details line shows")
			eq(E.text(card.detailsLabel), c.W.L["Details"], "the Details label")
			ok(E.text(card.details):find(core[1], 1, true), "Details names the call: " .. E.text(card.details))
			ok((card:GetAlpha() or 1) < 1, "greyed (alpha " .. tostring(card:GetAlpha()) .. ")")
			noProbeKey(c)
			-- the core calls failing in the fake can trouble the rest of Wuber in its first seconds: only Eats is checked here
			w.errors = {}
			c.W.lastError = nil
			T.clean(w)
		end)
	end
end

for _, nc in ipairs(NONCORE) do
	test("eats probe: non-core " .. nc[1] .. " missing: flag " .. nc[2] .. " false, Eats stays on", function()
		local w, c = probed(nc[1], "missing")
		local Eats = c.W.Eats
		ok(type(Eats) == "table", "W.Eats is there")
		if type(Eats) ~= "table" then return end
		eq(Eats.probe and Eats.probe[nc[2]], false, "the fallback flag")
		eq(Eats.State(), "on", "Eats stays on")
		eq(Eats.IsOn(), true, "IsOn")
		noProbeKey(c)
		w.errors = {}
		c.W.lastError = nil
		T.clean(w)
	end)
end

test("eats probe: a secret item count reads as missing through W.Plain, never compared (no secret-use error)", function()
	local w = T.newWorld()
	local c = E.mage(w, T.TESTCHAR)
	c:secret("GetItemCount")
	w:advance(6)
	c:unsecret()
	local Eats = c.W.Eats
	ok(type(Eats) == "table", "W.Eats is there")
	if type(Eats) ~= "table" then return end
	eq(Eats.State(), "unavailable", "state")
	T.clean(w)
end)

test("eats probe: a new login probes again (nothing kept from the last session)", function()
	local w = T.newWorld()
	local c = E.mage(w, T.TESTCHAR)
	c:probeFail("UnitClass", "missing")
	w:advance(6)
	c:probeFail("UnitClass", nil)
	ok(type(c.W.Eats) == "table" and c.W.Eats.State() == "unavailable", "setup: unavailable")
	w.errors = {}
	c.W.lastError = nil
	local w2 = T.newWorld()
	local c2 = E.mage(w2, T.TESTCHAR, { saved = { Wuber = c.W.db } })
	w2:advance(6)
	ok(type(c2.W.Eats) == "table" and c2.W.Eats.State() == "on", "the next login is on")
	T.clean(w2)
end)
