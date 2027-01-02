-- tests/v3_engine/eats_engine_test.lua: Wuber Eats' engine (Wuber/Eats, Net/ChannelSlots.lua) works without its screens. Which Mage can
-- bring food or water, and whether a hungry player listens for Mages, stood in screen files (UI/Eats/Card.lua, Offer.lua): a screen
-- rebuilt without them, and players with the window shut heard no Mage and nothing said so. And the engine tells the screens by the
-- EATS event in place of calling two of them by name.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER = T.ANA, T.BEA

local GONE = { ["UI\\Eats\\Card.lua"] = "UI.Eats.Card", ["UI\\Eats\\Offer.lua"] = "UI.Eats.Offer" }

local function until_(w, limit, fn)
	local start = w.time
	while w.time - start <= limit do
		if fn() then return true end
		w:advance(0.5)
	end
	return false
end

-- on the network the game runs: a Mage delivering, her window shut, and a Warrior who never opened Wuber. bare: the Warrior's Wuber
-- has the two screen files empty
local function hungry(bare)
	local w = T.newWorld({ seed = 4 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	local m = E.mage(w, MAGE)
	m.W.db.helperNudgeOff = true
	T.settle(w, 30)
	m:setBag(5350, 60)
	m.W.UI.Show("home")
	ok(until_(w, 90, function() return m.W.OnNetwork() end), "control: the Mage holds a channel name")
	eq(m.W.Eats.SignUp(), true, "control: signed up")
	eq(m.W.Eats.SetDelivering(true), true, "control: Delivering on")
	m.W.UI.Toggle(false)
	w:advance(200)
	local emptied = 0
	local b = T.rider(w, BUYER, { class = "WARRIOR", prepare = bare and function(_, cl)
		cl.rewrite = function(addon, file, text)
			local name = addon == "Wuber" and GONE[(file:gsub("/", "\\"))]
			if not name then return text end
			emptied = emptied + 1
			return "local _, W = ...\nW.Module(\"" .. name .. "\", {})\n" -- (only its name: other files ask for it)
		end
	end or nil })
	eq(emptied, bare and 2 or 0, "control: the screen files are " .. (bare and "empty" or "there"))
	b.W.db.helperNudgeOff = true
	w:advance(20)
	return w, m, b
end

for _, bare in ipairs({ false, true }) do
	test("v3 engine: a hungry player joins no name with the window shut (3.0.4), and hears the Mages once it is open" .. (bare and ", also when the Eats screens are gone" or ""), function()
		local w, _, b = hungry(bare)
		local Eats = b.W.Eats
		eq(Eats.Listening(), false, "not low: not listening")
		b.player.health, b.player.healthMax = 30, 100
		ok(not until_(w, 60, function() return b.W.OnNetwork() end), "low: no channel name of ours")
		eq(Eats.Listening(), true, "control: low, and could use a Mage")
		eq(Eats.Low(), true, "because the player is low")
		b.W.UI.Show("home")
		ok(until_(w, 90, function() return #Eats.OpenCouriers() == 1 end), "and the Mage is heard")
		local c = Eats.OpenCouriers()[1]
		eq(tostring(Eats.CourierOffers(c, "water")) .. " " .. tostring(Eats.CourierOffers({ water = 5, food = 0 }, "water")) .. " "
			.. tostring(Eats.CourierOffers({ water = 0, food = "r" }, "food")), "true false true", "who can bring what: a full stack, or ready by hand")
		eq(#Eats.OpenCouriers(), Eats.OpenCourierCount(), "the list and the count agree")
		b.player.health = 100
		ok(until_(w, 40, function() return not Eats.Listening() end), "well again: it ends")
		T.clean(w)
	end)
end

test("v3 engine: Eats.Listening(true) is the last answer, without a new look", function()
	local w = T.newWorld()
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	T.settle(w)
	local Eats = b.W.Eats
	w:advance(2)
	eq(Eats.Listening(), false, "well")
	b.player.health, b.player.healthMax = 30, 100
	w:advance(0)
	eq(Eats.Listening(true), false, "the answer just given")
	w:advance(1.5)
	eq(Eats.Listening(), true, "looked at again: low")
	eq(Eats.Listening(true), true, "and that is the last answer now")
	b.player.health = 100
	T.clean(w)
end)

test("v3 engine: sitting down to eat counts as low from the game's own word, and standing up ends it", function()
	local w = T.newWorld()
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	T.settle(w)
	local Eats, eating = b.W.Eats, false
	b.env.C_UnitAuras = b.env.C_UnitAuras or {}
	b.env.C_UnitAuras.GetBuffDataByIndex = function(_, i) if eating and i == 1 then return { name = "Food" } end end
	eq(Eats.Sitting(), false, "standing")
	eating = true
	eq(Eats.Sitting(), false, "the game has not said it yet")
	b:fire("UNIT_AURA", "party1")
	eq(Eats.Sitting(), false, "somebody else's buffs")
	b:fire("UNIT_AURA", "player")
	eq(Eats.Sitting(), true, "eating")
	eq(Eats.Low(), true, "low")
	eating = false
	b:fire("UNIT_AURA", "player")
	eq(Eats.Sitting(), false, "stood up")
	eq(Eats.Low(), false, "not low")
	T.clean(w)
end)

test("v3 engine: the Eats engine tells the screens by the EATS event: an inn, a click on Advertise", function()
	local w = T.newWorld()
	local m = E.mage(w, MAGE)
	local W = m.W
	local Eats, said = W.Eats, {}
	W.Listen("EATS", function(what) said[what] = (said[what] or 0) + 1 end)
	local cards, consoles = 0, 0
	local card, console = Eats.RefreshCard, Eats.RefreshConsole
	Eats.RefreshCard = function(...) cards = cards + 1 return card(...) end
	Eats.RefreshConsole = function(...) consoles = consoles + 1 return console(...) end
	local function redrawn(what, fire)
		local n, c = cards, consoles
		said[what] = nil
		fire()
		eq(said[what], 1, what .. ": said once")
		ok(cards > n, what .. ": the card is drawn again")
		ok(consoles > c, what .. ": the console too")
	end
	T.settle(w)
	w:advance(8)
	ok(Eats.probe and Eats.probe.ran, "control: the login check ran")
	eq(said.off, nil, "and found nothing wrong: nothing to tell")
	redrawn("resting", function() m:fire("PLAYER_UPDATE_RESTING") end)
	redrawn("advert", function() Eats.AdvertClicked("eats", nil) end) -- (nothing was posted: the pill says why)
	Eats.RefreshCard, Eats.RefreshConsole = card, console
	T.clean(w)
end)

test("v3 engine: a login check that fails puts the Eats card away, by the event", function()
	local w = T.newWorld()
	local m = E.mage(w, MAGE, { prepare = function(_, cl) cl.env.GetItemCount = nil if cl.env.C_Item then cl.env.C_Item.GetItemCount = nil end end })
	local Eats, off = m.W.Eats, 0
	m.W.Listen("EATS", function(what) if what == "off" then off = off + 1 end end)
	eq(Eats.OpenMage(), true, "control: the Mage's page opens")
	w:advance(2)
	eq(Eats.State(), "on", "before the check: on")
	eq(Eats.HomeUp(), true, "and the card is there")
	w:advance(8)
	eq(tostring(Eats.State()) .. " " .. tostring((select(2, Eats.State()))), "unavailable item", "the check found the item count gone")
	eq(off, 1, "said once")
	eq(Eats.HomeUp(), false, "and the card is away")
	T.clean(w)
end)

test("v3 engine: no engine file calls an Eats screen by name", function()
	local files, root = T.H.tocFiles("Wuber")
	local n = 0
	for _, file in ipairs(files) do
		file = file:gsub("\\", "/")
		if not file:find("^UI/") then
			local f = assert(io.open(root .. "/" .. file, "rb"))
			local text = f:read("*a"):gsub("%-%-[^\n]*", "")
			f:close()
			n = n + 1
			for _, name in ipairs({ "RefreshCard", "RefreshConsole", "HomeCard", "HomeUp", "UI.Eats." }) do
				ok(not text:find(name, 1, true), file .. " names " .. name)
			end
		end
	end
	ok(n > 80, "control: the engine's files were read (" .. n .. ")")
end)
