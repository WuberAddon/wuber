-- Module: Drive.Commands
-- Purpose: /wuber drive commands (was Drive_Commands.lua).
-- API: W.Drive, DR.COMMAND_TOGGLES, DR.COMMANDS, DR.Command
-- Internals: (none)
-- Uses: (none)
-- Later: UI.Driver.State (D.OPEN_WHY, D.AdvertPlan, D.AdvertWhy, read at run time)
-- Events: listens -; fires SETTINGS
-- Standalone: no
-- Test: tests/drive/commands_test.lua
-- From: Drive_Commands.lua 1-638 (Wuber 2.2.1)
--
-- Wuber Drive: typed commands (agent B). Ritual Rides' /rr commands, as
-- "/wuber drive <command>". Not advertised anywhere except one line at the bottom of
-- Settings > Driving: everything here is also a tap in the app. "/wuber drive" alone opens
-- the Drive tab.

local ADDON, W = ...
local Mod = W.Module("Drive.Commands", {})
W.Drive = W.Drive or {}
local DR = W.Drive

local Y, R = "|cffffd200", "|r"

local function say(text) W.Print(text) end

-- a typed command word, in the help colour (the words a player types stay English, passed into the line as %s)
local function K(s) return Y .. s .. R end
local function kl(words)
	local out = {}
	for i = 1, #words do out[i] = K(words[i]) end
	return table.concat(out, ", ")
end

local function trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end

local function call(name, ...)
	local fn = DR[name]
	if type(fn) ~= "function" then return nil end
	local ok, a, b = pcall(fn, ...)
	if not ok then
		W.Error("drive " .. name, a)
		return nil
	end
	return a, b
end

local function opts()
	local o = call("opts")
	return type(o) == "table" and o or {}
end

local function setOpt(key, value)
	if type(DR.SetOpt) ~= "function" or call("SetOpt", key, value) == nil then
		-- a habit the engine does not clean (yet): kept as given
		opts()[key] = value
	end
end

local function show(screen)
	local ui = W.UI
	if type(ui) == "table" and type(ui.ShowDrive) == "function" then
		W.Safe("drive screen", ui.ShowDrive, screen)
		return true
	end
	if W.Driver and W.Driver.Toggle then W.Safe("drive", W.Driver.Toggle) end
	return false
end

local function findName(arg)
	local c = call("Find", arg)
	if type(c) == "table" then return c end
	-- by first name, when only one matches
	local key, found = W.Key(arg), nil
	for _, other in pairs(DR.customers or {}) do
		if type(other) == "table" and other.key and other.key:match("^(%S+)") == key then
			if found then return nil end
			found = other
		end
	end
	return found
end

local function dest() return tostring(call("Dest") or "") end
local function destShown() return W.PlaceLabel(dest()) end -- (for what the driver reads; what is sent keeps dest())
local function price() return tonumber(W.Char().price) or W.MIN_PRICE end

local TOGGLES = W.LWords(function() return {
	kick = { key = "kickAfter", text = W.L["Removing riders after their ride"], shared = true },
	autotrade = { key = "autoTrade", text = W.L["Opening the trade for a rider who landed"] },
	public = { key = "watchPublic", text = W.L["Listing people who ask for a summon in public chat"] },
	market = { key = "autoPublic", text = W.L["Inviting riders in the public chat channels you read who name your place"] },
	autoblock = { key = "autoBlock", text = W.L["Blocking riders who leave without paying"] },
	tellblocked = { key = "tellBlocked", text = W.L["Telling blocked players why"] },
	remind = { key = "remindPay", text = W.L["Reminding riders who haven't paid"] },
	shards = { key = "needShards", text = W.L["Only casting with a Soul Shard"] },
	sound = { key = "sound", text = W.L["Sounds"], db = true },
	invite = { key = "autoInvite", text = W.L["Inviting riders who whisper you or ask in the app"] },
	under = { key = "acceptUnder", text = W.L["Counting a smaller payment as paid"] },
	accept = { key = "autoAccept", text = W.L["Accepting your crew's invites"] },
	raidsum = { key = "raidsum", text = W.L["Whispering raiders when their summon starts"], shared = true },
	raidclick = { key = "raidclick", text = W.L["Asking the raid to click the portal"], shared = true },
	away = { key = "awayGuard", text = W.L["Pausing you when you are away"] },
	wants = { key = "watchBounty", text = W.L["Showing what riders want"] },
	sharenotes = { key = "shareNotes", text = W.L["Sharing notes with your own accounts"] },
} end)
DR.COMMAND_TOGGLES = TOGGLES

local C = {}
DR.COMMANDS = C

function C.help()
	say(W.L["Driving commands (everything is also in the Drive tab and Settings):"])
	say(W.Lf("%s / %s, %s, %s, %s, %s (or %s), %s, %s", K("on"), K("off"), K("pause"), K("resume"), K("price 1g"), K("dest <place>"), "auto", K("service <name>"), K("team")))
	-- (the next line is command words only: nothing in it to translate)
	say(kl({ "add", "drop", "paid", "block", "unblock" }) .. string.format(" <name>; %s", kl({ "blocked", "msgs", "msg <kind> <text>", "keywords" })))
	say(W.Lf("%s, %s, %s, %s, %s, %s (%s, %s or %s), %s, %s", K("ad"), K("adevery 15"), K("caster"), K("lowshards 3"), K("max 10"), K("mode auto"), "macro", "box", "off", K("spell"), K("bell <name>")))
	-- (command words only again)
	say(kl({ "bind F5", "show", "hide", "lock", "unlock", "resetpos", "scale 1.5", "status", "stats", "log", "retry" }))
	say(W.Lf("%s / %s (raid summons or selling), %s (who casts, in order; %s), %s (%s)", K("raid"), K("sell"), K("summoners Bea Jones, Cal Brown"), K("summoners clear"), K("stations"), K("stations Orgrimmar off")))
	say(W.Lf("Someone who joins your group while you are open and leading becomes a rider (joined). %s invites a player yourself.", K("add <name>")))
	local names = {}
	for k in pairs(TOGGLES) do names[#names + 1] = k end
	table.sort(names)
	say(W.Lf("Switches, each with %s or %s: %s.", "on", "off", table.concat(names, ", ")))
	-- (command words only; 2.8.2)
	say(kl({ "busywhisper everyone/wuber/nobody", "mailwhisper everyone/wuber/nobody" }))
end

local function open(on)
	if not on and W.Driver and type(W.Driver.SetOnline) == "function" then
		local ok, closed = pcall(W.Driver.SetOnline, false, nil, true)
		if not ok then
			W.Error("drive SetOnline", closed)
			return
		end
		if closed then say(W.L["Closed. Nobody is invited or asked to pay."]) end
		return
	end
	local ok, why = call("SetOpen", on)
	if ok == false then
		-- the Start button's sentence for the code (D.OPEN_WHY lives in UI, which loads later)
		local table_ = W.Driver and W.Driver.OPEN_WHY
		local line = why == "crew" and call("CrewLine") or why and why ~= "" and ((type(table_) == "table" and table_[why]) or tostring(why)) or nil
		if line then say(line .. (line:find("[%.!?]$") and "" or "."))
		elseif on then say(W.L["Can't open right now."])
		else say(W.L["Can't close right now."]) end
		return
	end
	if on and call("Mode") == "raid" then
		say(W.L["Open: raid summons. Raiders who say 123 in raid chat are summoned at no charge."])
	elseif on then
		say(W.Lf("Open: %s to %s. Riders whisper \"%s\".", W.Money(price()), destShown(), DR.Keyword and DR.Keyword() or "summon"))
	else
		say(W.L["Closed. Nobody is invited or asked to pay."])
	end
end

function C.on() open(true) end
function C.off() open(false) end
C.open, C.close = C.on, C.off

-- Only a Warlock of the crew (or the runner) pauses: a helper's pause would show "Paused" on
-- its own screen while the Warlocks stay open (2.2, review #17).
local function mayPause()
	local role = call("Role")
	if role == nil or role == "driver" then return true end
	say(W.Lf("Only %s can pause or resume: you click the portal.", (DR.ShortShown and DR.ShortShown(W.Char().captain)) or W.L["your crew's Warlock"]))
	return false
end

function C.pause()
	if not mayPause() then return end
	local on = not call("IsPaused")
	call("SetPaused", on)
	local paused = call("Mode") == "raid" and W.L["Paused: nobody is summoned until you resume."] or W.L["Paused: nobody new is invited. Riders already with you carry on."]
	say(on and paused or W.L["Resumed."])
end
function C.resume()
	if not mayPause() then return end
	call("SetPaused", false)
	say(W.L["Resumed."])
end

function C.price(arg)
	local copper = W.ParseMoney(arg)
	if not copper then
		say(W.Lf("Your price is %s. Change it like this: %s", W.Money(price()), Y .. "/wuber drive price 1g" .. R))
		return
	end
	if copper < W.MIN_PRICE then
		say(W.Lf("Wuber's lowest fare is %s, so that's your price.", W.Money(W.MIN_PRICE)))
		copper = W.MIN_PRICE
	end
	if type(DR.SetPrice) == "function" then
		if call("PriceFrom") then say(DR.PriceFromLine()) return end -- (3.0.0) a crew member's: the captain's counts
		call("SetPrice", copper)
	else W.Char().price = copper end
	say(W.Lf("Price: %s (riders already in the group keep the price they were told).", W.Money(price())))
end

function C.dest(arg)
	if arg == "" then
		local d = W.Char().dest
		if (d == nil or d == "") and dest() == W.DestHere() then say(W.Lf("You summon to %s (where you stand).", destShown())) else say(W.Lf("You summon to %s.", destShown())) end
		return
	end
	local place = arg:lower() == "auto" and "" or arg
	call("SetDest", place, call("NamesFor", place))
	say(W.Lf("You summon to %s.", destShown()))
end

function C.team(arg)
	if arg:lower() == "clear" or arg:lower() == "leave" then
		if call("IsCaptain") then
			local names = {} -- (first the names: each removal rewrites the list that DR.Crew hands out)
			for _, m in ipairs(call("Crew") or {}) do
				if type(m) == "table" and m.key ~= W.myKey then names[#names + 1] = m.name end
			end
			for _, name in ipairs(names) do call("RemoveCrew", name) end
			say(W.L["Your crew is cleared."])
		else
			call("LeaveCrew")
			say(W.L["You left the crew."])
		end
		return
	end
	if not show("wizard") then say(W.L["The crew wizard isn't loaded."]) end
end

function C.ad(arg)
	if arg ~= "" then
		setOpt("adChannels", arg:lower() == "none" and "" or arg)
		if opts().adChannels == "" then
			say(W.L["Timed adverts are off. Advertise still posts to the first channel joined."])
		else
			say(W.Lf("Adverts go to: %s, in turn.", tostring(opts().adChannels)))
		end
		return -- a setting only: no advert goes into the chat box (least of all after "ad none")
	end
	-- a typed command can't post: the line goes into the chat box for your Enter
	-- open but paused because the crew is not complete: no advert, as the greyed Advertise pill (UI.Driver.State)
	local Dv = W.Driver
	if type(Dv) == "table" and type(Dv.AdvertPlan) == "function" and type(Dv.AdvertWhy) == "function" then
		local _, dwhy = Dv.AdvertPlan()
		if dwhy == "crew" then
			say(Dv.AdvertWhy(dwhy))
			return
		end
	end
	local own = call("AdvertText")
	local nextAd = call("NextAd")
	local plan, why, wait = W.AdvertPlan(dest(), price(), { text = own, channel = type(nextAd) == "table" and nextAd.index or nil })
	if not plan then
		if why == "wait" then
			say(W.Lf("Your next advert can go in %s min.", math.ceil((tonumber(wait) or 0) / 60)))
		elseif why == "combat" then
			say(W.L["Not in combat."])
		elseif why == "channel" then
			say(W.L["Join Trade or LookingForGroup first."])
		elseif why == "spam" then
			say(W.L["Your advert line was refused by the spam filter: change it in Messages."])
		else
			say(W.L["There's no advert to post."])
		end
		return
	end
	if DR.ChatBox and DR.ChatBox(plan.macro) then
		W.AdvertPosted(plan)
		say(W.L["Your advert is in the chat box: press Enter to post it."])
	end
end

function C.adevery(arg)
	local n = tonumber(arg)
	if n then setOpt("adEvery", math.max(0, math.floor(n))) end
	local every = tonumber(opts().adEvery) or 0
	say(every > 0 and W.Lf("Advert reminder every %s minutes while open.", every) or W.L["No advert reminder."])
end

function C.caster(arg)
	if not DR.ChoosesCaster() then say(W.L["Whoever clicks first summons."]) return end -- (3.0.0: "Choose who summons" is off)
	if arg ~= "" then
		local low = arg:lower()
		if low == "any" or low == "anyone" then
			call("SetCaster", "-")
		elseif low == "me" then
			call("SetCaster", "")
		else
			call("SetCaster", W.Clean(arg, 48))
		end
	end
	local c = W.Char().caster
	if c == "-" then
		say(W.L["Whoever clicks first summons."])
	elseif c == nil or c == "" then
		say(W.L["You summon first. The next Warlock takes over when you can't."])
	else
		say(W.Lf("%s summons first. The next Warlock takes over when they can't.", tostring(c)))
	end
end

function C.lowshards(arg)
	local n = tonumber(arg)
	if n then setOpt("lowShards", math.max(0, math.min(10, math.floor(n)))) end
	local v = tonumber(opts().lowShards) or 0
	say(v > 0 and W.Lf("Warning at %s Soul Shards.", v) or W.L["No Soul Shard warning."])
end

function C.bind(arg)
	if arg == "" then
		local key = W.db and W.db.drive and W.db.drive.button and W.db.drive.button.key
		say(key and W.Lf("The big button is on %s. %s removes it.", key, Y .. "/wuber drive bind none" .. R)
			or W.Lf("No key is set. Example: %s", Y .. "/wuber drive bind F5" .. R))
		return
	end
	if arg:lower() == "none" then
		if DR.SetKey then DR.SetKey(nil) end
		say(W.L["Key removed."])
	else
		local key = DR.SetKey and DR.SetKey(arg)
		if DR.SetKey and not key then
			say(W.L["Escape can't be the big button's key. The key was removed."])
			return
		end
		if W.InCombat() then say(W.Lf("The big button is on %s after this fight.", tostring(key or arg:upper()))) else say(W.Lf("The big button is on %s.", tostring(key or arg:upper()))) end
	end
end

function C.add(arg)
	if arg == "" then
		say(W.Lf("%s puts a player on the list and invites them.", Y .. "/wuber drive add <name>" .. R))
		return
	end
	if not call("IsOpen") then
		say(W.L["Open first."])
		return
	end
	local c
	if call("Mode") == "raid" then c = call("RaidAdd", arg) else c = call("Request", arg, "manual") end
	if type(c) == "table" then say(W.Lf("%s is on the list.", c.name)) else say(W.Lf("%s can't be added to the list right now.", arg)) end
end

function C.drop(arg)
	local c = findName(arg)
	if not c then
		say(W.Lf("Nobody called \"%s\" is on the list.", arg))
		return
	end
	call("Do", "DROP", c.name)
	say(W.Lf("%s is off the list.", c.name))
end

function C.paid(arg)
	local c = findName(arg)
	if not c then
		say(W.Lf("Nobody called \"%s\" is on the list.", arg))
		return
	end
	if c.crewRide then say(c.name .. ": " .. W.L["Crew ride"]) return end -- (nothing to pay, so nothing is marked)
	if type(DR.MarkPaid) == "function" then
		call("MarkPaid", c)
	else
		local owed = tonumber(call("Due", c)) or 0
		call("Do", "PAID", c.name, owed > 0 and owed or (tonumber(c.price) or price()), "m")
	end
	say(W.Lf("%s is marked as paid.", c.name))
end

function C.block(arg)
	if arg == "" then
		say(Y .. "/wuber drive block <name> - <reason>" .. R)
		return
	end
	-- "Dan Miller - never paid": the reason after a dash
	local who, reason = arg:match("^(.-)%s+%-%s+(.+)$")
	who = who or arg
	local c = findName(who)
	local key = call("Blacklist", c and c.name or who, reason or "blocked by hand")
	say(key and W.Lf("%s won't be served again, in every crew window.", c and c.name or who) or W.Lf("%s can't be blocked (in your crew?).", arg))
end

function C.unblock(arg)
	if arg == "" then
		say(Y .. "/wuber drive unblock <name>" .. R)
		return
	end
	if W.Key(arg) == nil then return end
	local n = tonumber(call("Unblacklist", arg)) or 0
	say(n > 0 and W.Lf("%s is served again.", arg) or W.Lf("%s wasn't blocked.", arg))
end

function C.blocked()
	if not show("blocked") then
		local list = call("BlockedList") or {}
		say(W.Lf("%s blocked.", #list))
	end
end
C.blacklist = C.blocked

function C.mode(arg)
	arg = arg:lower()
	if arg == "direct" then
		say(W.L["Wuber can't whisper by itself on this game: whispers go by the button (macro) or the chat box."])
		return
	end
	if arg ~= "auto" and arg ~= "macro" and arg ~= "box" and arg ~= "off" then
		say(W.Lf("Whispers go by %s (setting: %s). Choose %s, %s, %s or %s.", DR.ChatMode and DR.ChatMode() or "macro", tostring(opts().whisperMode or "auto"), "auto", "macro", "box", "off"))
		return
	end
	setOpt("whisperMode", arg)
	if DR.ResetChat then DR.ResetChat() end
	if DR.SendConfig then call("SendConfig") end
	say(W.Lf("Whispers: %s.", arg))
end

-- (2.8.2) who gets the "already in a group" whisper / the "you can still pay by mail" whisper: everyone, wuber, nobody
local WHISPER_WORDS = { everyone = "all", all = "all", wuber = "wuber", nobody = "none", none = "none" }
local function whisperWho(key, text, arg)
	local v = WHISPER_WORDS[arg:lower()]
	if v then
		setOpt(key, v)
	elseif arg ~= "" then
		say(W.Lf("Choose %s, %s or %s.", K("everyone"), K("wuber"), K("nobody")))
		return
	end
	local cur = call("WhisperChoice", key) or "all"
	say(W.Lf("%s: %s.", text, cur == "wuber" and W.L["Wuber users only"] or cur == "none" and W.L["Nobody"] or W.L["Everyone"]))
end
function C.busywhisper(arg) whisperWho("busyWhisper", W.L["Whisper to riders already in a group"], arg) end
function C.mailwhisper(arg) whisperWho("mailWhisper", W.L["Whisper about paying by mail"], arg) end

function C.max(arg)
	local n = tonumber(arg)
	if not n then
		say(W.Lf("The group grows to %s at most (your crew included).", tostring(call("MaxGroup") or opts().maxGroup)))
		return
	end
	setOpt("maxGroup", math.max(3, math.min(40, math.floor(n))))
	if DR.SendConfig then call("SendConfig") end
	say(W.Lf("Largest group: %s.", tostring(call("MaxGroup") or opts().maxGroup)))
end

function C.msgs()
	local own = (W.db and W.db.drive and W.db.drive.templates) or {}
	for _, kind in ipairs(DR.TEMPLATE_ORDER or {}) do
		local text = tostring(DR.Template and DR.Template(kind) or "")
		if own[kind] then say(W.Lf("%s (yours): %s", Y .. kind .. R, text)) else say(Y .. kind .. R .. ": " .. text) end
	end
	say(W.Lf("Placeholders: %s", "{" .. table.concat(DR.PLACEHOLDERS or {}, "} {") .. "}"))
end

function C.msg(arg)
	local kind, text = arg:match("^(%S+)%s*(.*)$")
	kind = kind and kind:lower()
	if not kind or not (DR.TEMPLATES and DR.TEMPLATES[kind]) then
		say(W.Lf("%s - the kinds: %s", Y .. "/wuber drive msg <kind> <text>" .. R, table.concat(DR.TEMPLATE_ORDER or {}, ", ")))
		return
	end
	text = trim(text)
	if text == "" then
		say(kind .. ": " .. tostring(DR.Template and DR.Template(kind) or ""))
		say(W.Lf("Now reads: %s", DR.Text and DR.Text(kind) or ""))
		return
	end
	local newText = text
	if text:lower() == "reset" then newText = nil end
	local ok, why = DR.SetTemplate(kind, newText)
	if not ok then
		say(W.Lf("Not saved: %s.", tostring(why)))
		return
	end
	local sample = DR.Text and DR.Text(kind) or ""
	say(W.Lf("%s now reads: %s", kind, sample))
	if #sample >= (DR.TEXT_MAX or 190) and kind ~= "advert" then say(W.Lf("That is cut off at %s characters: make it shorter.", DR.TEXT_MAX or 190)) end
end

function C.keywords(arg)
	if arg == "" then
		local k = opts().keywords
		say(W.Lf("A whisper with one of these words is a request: %s", type(k) == "table" and table.concat(k, ", ") or tostring(k or "")))
		return
	end
	local words = {}
	for w in arg:lower():gmatch("[%a%d]+") do words[#words + 1] = w end
	if #words == 0 then return end
	setOpt("keywords", table.concat(words, " "))
	if DR.SendService then call("SendService") end
	say(W.Lf("Request words: %s (the first one is named in your messages).", table.concat(words, ", ")))
end

function C.service(arg)
	if arg ~= "" then
		local ok, why = call("SetService", arg)
		if ok == false then
			if why then say(W.Lf("That name isn't allowed (%s).", tostring(why))) else say(W.L["That name isn't allowed."]) end
			return
		end
	end
	say(W.Lf("Your service is called %s.", DR.ServiceName and DR.ServiceName() or W.Me()))
end

function C.ritual(arg)
	if arg ~= "" then
		setOpt("ritual", arg:lower() == "reset" and "" or arg)
	end
	local spell, known = call("Ritual")
	-- (round 13, I8) the game's name only when the player set one of their own
	local own = opts().ritual
	own = type(own) == "string" and own ~= "" and own or nil
	if own and own ~= spell then say(W.Lf("\"%s\" isn't in this spellbook.", own)) end
	if own and own == spell then
		if known then say(W.Lf("The button casts \"%s\".", tostring(spell))) else say(W.Lf("The button casts \"%s\", which isn't in this spellbook.", tostring(spell))) end
	elseif known then say(W.L["The button casts the summoning spell."])
	else say(W.L["The button casts the summoning spell, which isn't in this spellbook."]) end
end

C.spell = C.ritual -- (round 13, I8: the help says "spell"; the old word still works)

-- the earnings in a few lines, and the bug report (/wuber bug): whoever types "log" is asked for that one
function C.log()
	call("LogReport")
	if type(W.SlashCommand) == "function" then W.SlashCommand("bug") end
end

function C.bell(arg)
	local low = arg:lower()
	if low == "" then
		local b = W.db and W.db.drive and W.db.drive.bell
		if b and b.name ~= "" then say(W.Lf("Your alert character is %s.", b.name)) else say(W.Lf("No alert character. %s", Y .. "/wuber drive bell <name>" .. R)) end
	elseif low == "off" or low == "none" then
		call("BellSet", "")
		say(W.L["No alert character."])
	elseif low == "test" then
		local ok, why = call("BellTest")
		say(ok and W.L["Test sent"] or (tostring(why or "") ~= "" and tostring(why) or W.L["No alert character set"]))
	elseif low == "forget" then
		call("BellForget")
		say(W.L["This window forgot the crews it alerted for."])
	else
		local set, why = call("BellSet", arg)
		if set == false and why then say(tostring(why)) else say(W.Lf("Your alert character is %s.", arg)) end
	end
end

function C.stats(arg)
	if arg:lower() == "reset" then
		call("ResetStats")
		say(W.L["Counts reset."])
		return
	end
	local life, session = call("Stats")
	if type(session) == "table" then
		say(W.Lf("This session: %s rides, %s.", session.rides or 0, W.Money(session.copper or 0)))
	end
	if type(life) == "table" then
		say(W.Lf("Ever, on this account: %s rides, %s.", life.rides or 0, W.Money(life.copper or 0)))
	end
	local raid = tonumber(call("RaidCount")) or 0
	if raid > 0 then say(W.Lf("Raiders summoned tonight: %s.", raid)) end
end

-- 2.1: raid summons (free, for your own raid) or selling
local function setMode(m)
	if type(DR.SetMode) ~= "function" then
		say(W.L["This version can't switch modes."])
		return
	end
	local okM, why = call("SetMode", m)
	if okM == false then
		say(W.Lf("Can't switch: %s.", tostring(why or W.L["not now"])))
		return
	end
	if m == "raid" then
		local can, reason = call("CanRunRaid")
		if can == false then say(W.Lf("Raid summons: raiders who say 123 in raid chat are summoned at no charge. Not yet: %s.", (tostring(reason or ""):gsub("[%.!?]+$", ""))))
			else say(W.L["Raid summons: raiders who say 123 in raid chat are summoned at no charge."]) end
	else
		say(W.L["Selling summons."])
	end
end
function C.raid(arg)
	if arg:lower() == "off" then setMode("sell") else setMode("raid") end
end
function C.sell() setMode("sell") end

-- A name in my group or crew -> its key.
local function keyOf(name)
	local k = W.Key(name)
	if not k then return nil end
	for _, m in ipairs(call("Crew") or {}) do
		if type(m) == "table" and m.key and (m.key == k or m.key:match("^(%S+)") == k) then return m.key end
	end
	for _, r in ipairs(call("RaidWarlocks") or {}) do
		if type(r) == "table" and r.key and (r.key == k or r.key:match("^(%S+)") == k) then return r.key end
	end
	for key in pairs(DR.units or {}) do
		if key == k or key:match("^(%S+)") == k then return key end
	end
	return k
end

function C.summoners(arg)
	if DR.Mode() ~= "raid" and not DR.ChoosesCaster() then say(W.L["Whoever clicks first summons."]) return end
	if arg ~= "" then
		local list = {}
		if arg:lower() ~= "clear" and arg:lower() ~= "none" then
			for part in (arg .. ","):gmatch("([^,]*),") do
				local k = keyOf(trim(part))
				if k then list[#list + 1] = k end
			end
		end
		call("SetSummoners", list)
	end
	local now = call("Summoners") or {}
	local names = {}
	for _, k in ipairs(now) do
		names[#names + 1] = (DR.ShortShown and DR.ShortShown(k)) or k
		if DR.KeyHasApp and not DR.KeyHasApp(k) then names[#names] = W.Lf("%s (no Wuber: your button asks them in chat)", names[#names]) end
	end
	say(#names > 0 and W.Lf("Summoners, in order: %s.", table.concat(names, ", "))
		or (W.IsWarlock() and W.L["You summon (no summoners chosen)."] or W.L["No summoner chosen: pick a Warlock friend in the crew wizard."]))
end

function C.stations(arg)
	local place, onoff = arg:match("^(.-)%s+(%a+)$")
	if place and (onoff:lower() == "on" or onoff:lower() == "off") then call("SetStation", place, onoff:lower() == "on") end
	local list = call("Stations") or {}
	if #list == 0 then
		say(W.Lf("You summon to %s.", destShown()))
		return
	end
	for _, st in ipairs(list) do
		if type(st) == "table" then
			if st.open == false then
				say(W.Lf("%s: %d summoner(s), %d clicker(s) - switched off", W.PlaceLabel(tostring(st.place)), #(st.summoners or {}), #(st.helpers or {})))
			else
				say(W.Lf("%s: %d summoner(s), %d clicker(s)", W.PlaceLabel(tostring(st.place)), #(st.summoners or {}), #(st.helpers or {})))
			end
		end
	end
end

function C.retry()
	if W.RetryBlocked then W.RetryBlocked() end
	if DR.ResetChat then DR.ResetChat() end
	say(W.L["Everything the game refused before is tried again."])
end

function C.status()
	local lines = call("Readiness") or {}
	-- the automatic pause (crew not complete, away, in an instance, on a flight) is a pause too
	local paused = call("IsPaused") or call("AutoPauseReason") ~= nil
	if call("Mode") == "raid" then
		if call("IsOpen") then say(paused and W.L["Raid summons running, paused."] or W.L["Raid summons running."])
		else say(paused and W.L["Raid summons stopped, paused."] or W.L["Raid summons stopped."]) end
	end
	if call("Mode") ~= "raid" then
		if call("IsOpen") then
			if paused then say(W.Lf("Driving open: %s to %s, paused.", W.Money(price()), destShown())) else say(W.Lf("Driving open: %s to %s.", W.Money(price()), destShown())) end
		else say(paused and W.L["Driving closed, paused."] or W.L["Driving closed."]) end
	end
	for _, l in ipairs(lines) do
		if type(l) == "table" then say((l.ok and "|cff60ff60 ok |r " or (l.ok == nil and "|cffa0a0a0 -- |r " or "|cffff5050 !! |r ")) .. tostring(l.text or "")) end
	end
	local comm = DR.comm or {}
	say(W.Lf("Crew messages: %s sent, %s refused, %s heard.", comm.sent or 0, comm.failed or 0, comm.heard or 0))
	local chat = DR.chat or {}
	say(W.Lf("Whispers go by %s; seen leaving %s, not seen %s.", DR.ChatMode and DR.ChatMode() or "macro", chat.confirms or 0, chat.misses or 0))
end
C.check = C.status

function C.show()
	if DR.Button and DR.Button.SetShown then DR.Button.SetShown(true) end
	say(W.L["The big button is shown."])
end
function C.hide()
	if DR.Button and DR.Button.SetShown then DR.Button.SetShown(false) end
	say(W.Lf("The big button is hidden. %s brings it back.", Y .. "/wuber drive show" .. R))
end
function C.lock()
	if DR.Button and DR.Button.SetLocked then DR.Button.SetLocked(true) end
	say(W.L["The big button stays where it is."])
end
function C.unlock()
	if DR.Button and DR.Button.SetLocked then DR.Button.SetLocked(false) end
	say(W.L["Shift-drag the big button to move it."])
end
function C.resetpos()
	if DR.ResetPosition then DR.ResetPosition() end
	say(W.L["The big button is back in the middle."])
end

function C.scale(arg)
	local low = arg:lower()
	if low == "auto" or low == "fit" then
		DR.SetScale(nil)
		say(W.Lf("The big button fits the window: %s%% here.", math.floor(DR.Scale() * 100 + 0.5)))
		return
	end
	local n = tonumber(arg)
	if not n then
		say(W.Lf("The big button is at %s%%. Try %s (0.5 to 3) or %s.", math.floor(DR.Scale() * 100 + 0.5), "1.5", "auto"))
		return
	end
	if n >= 10 then n = n / 100 end -- "150" means 150%
	if n < 0.5 or n > 3 then
		say(W.Lf("The big button can be 0.5 to 3 (or 50 to 300 percent), or %s. It stays at %s%%.", "auto", math.floor(DR.Scale() * 100 + 0.5)))
		return
	end
	DR.SetScale(n)
	say(W.Lf("Big button size: %s%%.", math.floor(DR.Scale() * 100 + 0.5)))
end

local function run(line)
	local cmd, arg = trim(line):match("^(%S*)%s*(.-)$")
	cmd = (cmd or ""):lower()
	arg = trim(arg)
	if cmd == "" then
		show("console")
		return
	end
	local toggle = TOGGLES[cmd]
	if toggle then
		local v = arg:lower()
		local db = toggle.db and (W.db or {}) or opts()
		if v == "on" or v == "off" then
			local on = v == "on"
			-- (2.3.2) inviting public chat buyers is turned on only after its warning
			-- (Yes / Cancel on screen); the answer is said when it comes
			if toggle.key == "autoPublic" and type(DR.SetAutoPublic) == "function" then
				local res = DR.SetAutoPublic(on, function(yes)
					say(yes and W.Lf("%s: on.", toggle.text) or W.Lf("%s: off.", toggle.text))
					call("Changed")
				end)
				if res == nil then say(W.Lf("%s: off (the warning can't be shown right now).", toggle.text)) end
				return
			end
			if toggle.db then
				db[toggle.key] = on
				W.Fire("SETTINGS", toggle.key)
			else
				setOpt(toggle.key, on)
				db = opts()
			end
			if toggle.shared and DR.SendConfig then call("SendConfig") end
		elseif v ~= "" then
			say(W.Lf("%s, or %s", Y .. "/wuber drive " .. cmd .. " on" .. R, Y .. "off" .. R))
			return
		end
		local cur
		if toggle.db then
			cur = db[toggle.key]
		else
			cur = type(DR.Opt) == "function" and call("Opt", toggle.key)
			if cur == nil then cur = db[toggle.key] end
		end
		say(cur ~= false and W.Lf("%s: on.", toggle.text) or W.Lf("%s: off.", toggle.text))
		call("Changed")
		return
	end
	local fn = C[cmd]
	if fn then
		fn(arg)
		call("Changed")
		return
	end
	say(W.Lf("Unknown: %s. %s lists the commands.", cmd, Y .. "/wuber drive help" .. R))
end

-- Runs one typed driving command ("price 1g", "pause"...), as after "/wuber drive".
function DR.Command(line)
	W.Safe("/wuber drive", run, line)
end
