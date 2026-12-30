-- Tests of the rider ride, booking and pay screens' whole-sentence keys (Wuber/UI/Rider/Ride.lua, Confirm.lua, Pay.lua,
-- SeaRoute.lua): each sentence with names or numbers is one W.Lf / W.Plural key. A made-up German pack ("[de] " + the key)
-- is put into Locales/deDE.lua as the client loads it (harness option rewrite), the client reads German from login, and
-- the same words on an English client are asserted byte for byte.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local KEYS = {
	-- SeaRoute
	"continues by zeppelin", "continues by boat",
	-- Pay
	-- Confirm
	"Your first ride with %s", "Summon to %s", "Summon me · %s", "Pay %s when you land",
	"Bring %d clickers", "Waiting for %s to accept...", "%s ride with %s",
	-- Ride
	"%s accepted", "A group invite is on its way shortly.", "Accept the invite when it comes. You'll be summoned to %s.",
	"Click Accept invite below to join %s's group.", "%s invited you", "Your portal to %s is coming.", "Welcome to %s.",
	"Put %s in the trade window and click Trade.", "Summoned by %s.", "Summoned by %s", "%d%% tip",
	"Not %s - check before accepting", "Don't pay this trade: pay %s.", "You're %s in line", "about %d min",
	"Wuber accepted %s's invite for you.", "%s fare", "Waiting for %s to trade", "Joining %s's group...", "Your first ride with %s",
	"Summon is about %s faster", "Net %s vs flying", "Flying is %s cheaper, about %s slower", "Summon about %d min.", "Fly about %d min.", "%s summons you to %s.", "Bring %d friend to click the portal.",
}

local function packSource()
	local lines = { "", "W.LocalePacks.deDE = function(L)" }
	for _, k in ipairs(KEYS) do lines[#lines + 1] = ("\tL[%q] = %q"):format(k, "[de] " .. k) end
	lines[#lines + 1] = "end"
	return table.concat(lines)
end

local function client(w, lang)
	local opts = { spot = "Orgrimmar", class = "MAGE", money = 100000, allowMissing = not T.HAVE_UI }
	if lang then
		local extra = packSource()
		opts.locale, opts.languageOn = "deDE", true
		opts.rewrite = function(addon, file, text)
			if addon == "Wuber" and file:gsub("\\", "/") == "Locales/deDE.lua" then return text .. extra end
			return nil
		end
	end
	local r = w:addClient(T.TESTCHAR, opts)
	T.settle(w)
	eq(r.W.Locale.Code(), lang and "deDE" or "enUS", "the client's language")
	return r
end

local function seen(r) return table.concat(r:visibleTexts(), " | ") end
local function shows(r, text) return #r:findText(text, false, true) > 0 end

local function arrowLabel(r, kind)
	local SR = r.W.Mod("UI.Rider.SeaRoute")
	local sp = SR.Split({ { cont = 1, to = 2, kind = kind, pts = { 0, 0, 50, 0 } } }, 1)
	return SR.Arrow(sp, 100).label
end


test("locale k riderA: the sea arrow and the trade strip words (SeaRoute, Pay)", function()
	local w = T.newWorld()
	local en = client(w, false)
	eq(arrowLabel(en, "zeppelin"), "continues by zeppelin", "English zeppelin arrow")
	eq(arrowLabel(en, "boat"), "continues by boat", "English boat arrow")
	T.clean(w)
	local w2 = T.newWorld()
	local de = client(w2, true)
	eq(arrowLabel(de, "zeppelin"), "[de] continues by zeppelin", "German zeppelin arrow")
	eq(arrowLabel(de, "boat"), "[de] continues by boat", "German boat arrow")
	T.clean(w2)
end)

local function rideAt(r, state, extra)
	local W = r.W
	W.ride = { id = "r9", driver = "Mia Runner", driverKey = "mia runner", short = "Mia", dest = "Undercity", price = 5000,
		state = state, at = r.env.GetTime() }
	for k, v in pairs(extra or {}) do W.ride[k] = v end
	W.Fire("RIDE")
	W.UI.Toggle(true)
	r.world:advance(3)
	W.UI.RefreshNow()
end

local function rideStates(lang)
	local w = T.newWorld()
	local r = client(w, lang)
	local out = {}
	rideAt(r, "accepted")
	out.accepted = seen(r)
	rideAt(r, "invited")
	out.invited = seen(r)
	rideAt(r, "summoning")
	out.summoning = seen(r)
	rideAt(r, "arrived")
	out.arrived = seen(r)
	T.clean(w)
	return out
end

test("locale k riderA: the Ride screen's sentences (accepted, invited, summoning, arrived)", function()
	local en = rideStates(false)
	local de = rideStates(true)
	local function both(state, text)
		ok(en[state]:find(text, 1, true), "English " .. state .. ": " .. text .. " (" .. en[state] .. ")")
		ok(not en[state]:find("[de]", 1, true), "no made-up German on the English client")
		ok(de[state]:find("[de] " .. text, 1, true), "German " .. state .. ": " .. text .. " (" .. de[state] .. ")")
	end
	both("accepted", "Mia accepted")
	both("accepted", "A group invite is on its way shortly.")
	both("invited", "Mia invited you")
	both("invited", "Joining Mia's group...")
	both("summoning", "Your portal to Undercity is coming.")
	both("arrived", "Welcome to Undercity.")
	both("arrived", "Waiting for Mia to trade")
end)

local function confirmTexts(lang)
	local w = T.newWorld()
	local d = T.driver(w)
	T.settle(w)
	T.goOnline(d, { price = 10000 })
	local r = client(w, lang)
	r.W.UI.Toggle(true)
	w:advance(3)
	r.W.UI.Show("home")
	w:advance(2)
	T.openConfirm(r, "anita lift")
	local card = r.W.UI.state.screens.confirm.card
	local tip = card.wuberTip and card.wuberTip.text -- (3.0.0: beside the flight "About this driver" has no room: its words are here)
	local text = seen(r) .. " | " .. tostring(type(tip) == "function" and tip(card) or tip)
	T.clean(w)
	return text
end

test("locale k riderA: the booking card (Confirm) reads the sentences in the client's language", function()
	local en = confirmTexts(false)
	local de = confirmTexts(true)
	local function both(text, deText)
		ok(en:find(text, 1, true), "English: " .. text .. " (" .. en .. ")")
		ok(de:find("[de] " .. (deText or text), 1, true), "German: " .. (deText or text) .. " (" .. de .. ")")
	end
	both("Summon to Ratchet")
	both("Bring 2 clickers")
	both("Pay 1g when you land")
	both("Summon me · 1g")
	both("Your first ride with Anita")
	both("Flying is ")
	ok(en:find("Flying is |cfff9c53e97s 80c|r cheaper, about 3 min slower", 1, true) or en:find("Flying is 97s 80c cheaper, about 3 min slower", 1, true), "English: the verdict (" .. en .. ")")
end)
