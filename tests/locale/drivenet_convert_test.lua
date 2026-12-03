-- Localisation of the driver's and the network's words (Wuber/Drive/*.lua, Wuber/Net/*.lua): with a German
-- language pack the driving commands, the big button's plan, the pay answers and the network status read the
-- German, and switching back to English gives the English byte for byte. Loaded by tests/run.lua (tests/locale
-- is found by folder) with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- a pack that marks every given English key: "DE:" .. English (a real pack's words are not needed to prove the code
-- asks the pack)
local function pack(keys)
	return function(L) for _, k in ipairs(keys) do L[k] = "DE:" .. k end end
end

local function printed(W) local out = {} W.Print = function(t) out[#out + 1] = tostring(t) end return out end

local DRIVE_KEYS = {
	"Driving commands (everything is also in the Drive tab and Settings):", "The big button is shown.",
	"Closed", "Raid summons stopped", "tap Open in Wuber's Drive tab", "tap Start in Wuber's Drive tab",
	"Tap Open below to start taking riders", "Tap Start below to begin raid summons", "tap Open below", "tap Start below",
	"Open - waiting for riders", "Paused", "nobody new is invited: tap Resume", "the group leader invites",
	"the invite goes out as soon as there is room", "click a name in the list to invite", "nobody new is invited until you are back",
}

test("locale drive: the driving commands and the big button's plan read the language pack, English unchanged", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W = a.W
	local DR = W.Drive
	local out = printed(W)
	DR.Command("help")
	DR.Command("show")
	eq(out[1], "Driving commands (everything is also in the Drive tab and Settings):", "English help line")
	ok(table.concat(out, "|"):find("The big button is shown.", 1, true), "English show line: " .. table.concat(out, "|"))
	local en = DR.Plan()
	local enTitle, enSub = en.title, en.sub
	W.Locale.Use("deDE", pack(DRIVE_KEYS))
	out = printed(W)
	DR.Command("help")
	DR.Command("show")
	eq(out[1], "DE:Driving commands (everything is also in the Drive tab and Settings):", "German help line")
	ok(table.concat(out, "|"):find("DE:The big button is shown.", 1, true), "German show line: " .. table.concat(out, "|"))
	local de = DR.Plan()
	eq(de.title, "DE:" .. tostring(enTitle), "the big button's title in the pack's words")
	if enSub and enSub ~= "" then eq(de.sub, "DE:" .. enSub, "the big button's line in the pack's words") end
	W.Locale.Use("enUS")
	out = printed(W)
	DR.Command("help")
	eq(out[1], "Driving commands (everything is also in the Drive tab and Settings):", "back to English")
	eq(DR.Plan().title, enTitle, "the English title again")
	T.clean(w)
end)

local NET_KEYS = {
	"There's no ride to pay for.", "Community: not available in this game.", "Community: not joined.", "Community: joined.",
	"Network: not joined. Requests still work by whisper.",
}

test("locale net: the pay answers and the network status read the language pack, English unchanged", function()
	local w = T.newWorld()
	local c = w:addClient("Lockale", { spot = "Orgrimmar", class = "MAGE" })
	w:advance(5)
	local W = c.W
	local okP, whyEn = W.PayFare()
	eq(okP, false, "no ride: nothing to pay")
	eq(whyEn, "There's no ride to pay for.", "English answer")
	local commEn = W.CommunityStatus()
	W.Locale.Use("deDE", pack(NET_KEYS))
	local _, whyDe = W.PayFare()
	eq(whyDe, "DE:There's no ride to pay for.", "German answer")
	eq(W.CommunityStatus(), "DE:" .. commEn, "the community status in the pack's words")
	W.Locale.Use("enUS")
	local _, whyBack = W.PayFare()
	eq(whyBack, "There's no ride to pay for.", "back to English")
	T.clean(w)
end)
