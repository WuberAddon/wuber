-- 3.0.0: what this window tells the player's alert character is in the language of the game, as the banner around it is.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local WUB = "Wub Wub"

-- Ana drives with an alert character; heard = the lines she sent it
local function driving(locale)
	local w = T.newWorld()
	local opts = { spot = "Undercity", class = "WARLOCK" }
	if locale then opts.locale, opts.languageOn = locale, true end
	local a = T.driver(w, T.ANA, opts)
	T.rider(w, WUB, { spot = "Orgrimmar", class = "MAGE" })
	w:addBot("Eve Stone", { spot = "Orgrimmar", class = "PRIEST" })
	T.settle(w)
	T.goOnline(a)
	a.W.Drive.BellSet(WUB)
	w:advance(3)
	local heard = {}
	a.W.Drive.Whisper = function(_, kind, _, text)
		if kind == "BE" then heard[#heard + 1] = text end
		return true
	end
	return w, a, heard
end

-- each of the lines the file makes itself, in the order they are rung
local function ringAll(w, a)
	local Fire = a.W.Fire
	a:fire("CHAT_MSG_WHISPER", "summon pls", "Eve Stone", "", "", "", "", 0, 0, "", 0, 1, "Player-1-eve")
	w:advance(3)
	Fire("DRIVE_STATE", { name = "Pam Pub", key = "pam pub", state = "invited", source = "public", msg = "LF summon UC" }, "queued")
	w:advance(3)
	Fire("DRIVE_STATE", { name = "Wes App", key = "wes app", state = "queued", source = "wuber" }, nil)
	w:advance(3)
	Fire("DRIVE_PAID", "Eve Stone", 10000, 0, a.W.myKey, true, "t", 10000)
	w:advance(3)
	Fire("DRIVE_BALLER", "Eve Stone", 50000, nil, nil)
	w:advance(3)
	Fire("BLOCKED", "invite", "InviteUnit")
	w:advance(3)
end
local function has(heard, line)
	for _, t in ipairs(heard) do if t == line then return true end end
	return false
end

test("mend crew: the alert character's lines are in the driver's language", function()
	local w, a, heard = driving("deDE")
	ringAll(w, a)
	local all = table.concat(heard, " / ")
	for _, line in ipairs({
		"Ana Smith: Flüstern von Eve Stone: summon pls",
		"Ana Smith: Pam Pub eingeladen: LF summon UC",
		"Ana Smith: Wes App bat um Beschwörung",
		"Ana Smith: Eve Stone hat 1g gezahlt.",
		"Ana Smith: Eve Stone geht auf BALLER: +5g",
		"Ana Smith: das Spiel hat invite blockiert.",
	}) do ok(has(heard, line), line .. " in: " .. all) end
	T.clean(w)
end)

test("mend crew: on an English game the lines say the same as the windows of the driver", function()
	local w, a, heard = driving()
	ringAll(w, a)
	local all = table.concat(heard, " / ")
	for _, line in ipairs({
		"Ana Smith: whisper from Eve Stone: summon pls",
		"Ana Smith: Invited Pam Pub: LF summon UC",
		"Ana Smith: Wes App asked for a summon",
		"Ana Smith: Eve Stone paid 1g.",
		"Ana Smith: Eve Stone went BALLER: +5g",
		"Ana Smith: the game blocked invite.",
	}) do ok(has(heard, line), line .. " in: " .. all) end
	T.clean(w)
end)
