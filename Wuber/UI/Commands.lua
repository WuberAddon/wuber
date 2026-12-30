-- Module: UI.Commands
-- Purpose: /wuber and /ride (was Commands.lua): open or close the app; older words still work; W.SelfTest
--   for Settings' "Check my game".
-- API: W.SelfTest, W.SlashCommand, W.MissingParts, W.RestartWords, SLASH_WUBER1, SLASH_WUBER2, BINDING_HEADER_WUBER, BINDING_NAME_WUBER_TOGGLE
-- Internals: (none)
-- Uses: (none: Core via W)
-- Later: Core.Perf (W.Perf.Command: /wuber perf), FX.Emblem (W.Emblem.Command: /wuber emblem), UI.Bug (UI.Bug.Open: /wuber bug, improve, netreport), Drive.Careful (DR.ClearUnsure: /wuber improve clear), UI.Tips (ShowAgain: /wuber tips),
--   /wuber why: UI.Bird (Why), UI.FlightPins (Why), UI.Driver.Customers (WhyInvite), UI.Rider.Home (WhyUsual, WhyBounty), Net.Update (Why)
-- Events: listens login; fires SETTINGS
-- Standalone: no
-- Test: tests/ui/commands_test.lua
-- From: Commands.lua 1-481 (Wuber 2.2.1)
--
-- Commands: /wuber (and /ride) open or close the app; everything else lives in the app's
-- Settings screen. "/wuber help" opens Settings. Any other words are read as a place ("/wuber tanaris",
-- "/ride take me to booty bay": W.PlaceFromWords), and open its page, or "Where to?" with the words in it.
-- "/wuber bug" opens the bug report to copy (UI.Bug; also "Bug report", the first row of Settings). So do the commands that made a report of
-- their own before 3.0.0: "/wuber netreport", "/wuber improve", "/wuber drive log".
--
-- "/wuber tips" shows a short tip: none comes by itself.
-- "/wuber advanced" switches Advanced mode on or off (W.SetAdvanced; also the switch at the top of Settings).
-- "/wuber updates [on|off]" turns the newer-version note on or off (WuberDB.updateNotes); alone, says which it is.
-- "/wuber fx [off|light|on]" sets the effects level (WuberDB.fx: "off", "light", or "full"); alone, says which it is.
-- "/wuber theme [id|list|test|setup|cb on|off|particles off|low|medium|high]" switches Living Themes and effects.
-- "/wuber eats off" / "/wuber eats on" switches Wuber Eats off or on at once (WuberDB.eatsOff; also Settings > Riding).
-- "/wuber why" lists what is hidden right now (Skip the bird, an invite, ...) and the first rule that hides each, one line each.
--
-- Older words still work, quietly, and are not advertised anywhere:
--   drive [on|off], price 1g, ping, map, minimap, status, mem, test (the self-test's summary), findlog [clear], improve [clear]
--   emblem [1|2|3|preview|stop|on|off|mine on|off] (the Pioneers' emblem: FX.Emblem)
--
-- W.SelfTest() -> { { name, ok, detail }, ... }: what this game client supports, for
-- Settings' "Check my game" panel (and /wuber test).

local _, W = ...
local Mod = W.Module("UI.Commands", {})

local str, num = W.Str, W.Num

local Y = "|cffffd200" -- command colour
local R = "|r"

local function say(text) W.Print(text) end

-- The game's own words for the last channel notice, without the channel's name in brackets; the notice's name where
-- the game has no sentence for it, or one that needs a player's name. nil: no notice this session.
local function channelReason()
	local notice = type(W.net) == "table" and W.net.chanNotice or nil
	local name = type(notice) == "table" and str(notice.name) or nil
	if not name then return nil end
	local text = str(_G["CHAT_" .. name .. "_NOTICE"])
	if text then
		text = text:gsub("|Hchannel:[^|]*|h%[[^%]]*%]|h", ""):gsub("%[%%s%]", ""):match("^%s*(.-)%s*$")
		if text ~= "" and not text:find("%", 1, true) then return text end
	end
	return name
end

local function toggleWindow()
	local ui = W.UI
	if type(ui) == "table" and type(ui.Toggle) == "function" then
		W.Safe("window", ui.Toggle)
	else
		say(W.L["The Wuber window isn't loaded."])
	end
end

-- Opens the app on its Settings screen (no list of commands any more).
local function help()
	local ui = W.UI
	if type(ui) == "table" and type(ui.Show) == "function" then
		W.Safe("settings", ui.Show, "settings")
	else
		toggleWindow()
	end
end

-- /wuber bug, and the commands that made a report of their own before 3.0.0 (improve, netreport, drive log): the one bug
-- report (UI.Bug), the first row of Settings; nothing is sent.
local function bug()
	local ui = W.UI
	local b = type(ui) == "table" and ui.Bug or nil
	if type(b) == "table" and type(b.Open) == "function" then
		W.Safe("bug", b.Open)
	else
		say(W.L["The bug report isn't loaded. Restart the game to finish updating Wuber."])
	end
end

-- /wuber improve clear: the public requests Wuber was unsure about are forgotten
local function clearUnsure()
	local DR = W.Drive
	if type(DR) == "table" and type(DR.ClearUnsure) == "function" then
		W.Safe("improve clear", DR.ClearUnsure)
	elseif type(W.db) == "table" and type(W.db.drive) == "table" and type(W.db.drive.oops) == "table" then
		W.db.drive.oops.unsure = nil
	end
	W.Print(W.L["Cleared the unsure-requests list."])
end

local function drive(arg)
	local provider = W.Provider()
	if provider then
		say(W.Lf("You drive with %s. Use its own window.", provider))
		return
	end
	local c = W.Char()
	local on
	if arg == "on" then on = true elseif arg == "off" then on = false else on = not c.drive end
	local ok, why = W.SetDriving(on)
	if not ok then
		if why == "class" then
			-- 2.1: any class runs a service, with a Warlock who summons
			say(W.Lf("Set up driving in the Drive tab first (%s): pick the Warlock who summons for you.", Y .. "/wuber drive" .. R))
		else
			say(W.L["You can't drive right now."])
		end
		return
	end
	if on and not W.DriverBeacon() then
		say(W.L["Driver mode isn't loaded, so riders can't see you yet."])
	elseif on then
		say(W.Lf("You're online as a driver at %s.", W.Money(c.price)))
		if not W.Mod("UI.Kit").onNetwork() then say(W.L["Wuber can't send messages right now, so riders may not see you. Your adverts in chat still work."]) end
	else
		say(W.L["You're offline."])
	end
end

-- The built-in engine (W.Drive) runs here: "/wuber drive <command>" goes to it.
local function engineOn()
	local DR = W.Drive
	if type(DR) ~= "table" or type(DR.Command) ~= "function" or type(DR.Active) ~= "function" then return false end
	local ok, on = pcall(DR.Active)
	return ok and on == true
end

-- "/wuber drive" alone opens the Drive tab; "/wuber drive <command>" runs Ritual Rides'
-- old commands under their names (Drive_Commands.lua). Without the engine (another addon
-- drives, or a character that never set up driving) the 1.x words still work: drive [on|off].
local function driveCommand(rest)
	rest = rest or ""
	local DR = W.Drive
	if rest == "" then
		local ui = W.UI
		if type(DR) == "table" and type(DR.Command) == "function" and type(ui) == "table" and type(ui.ShowDrive) == "function" then
			DR.Command("")
		elseif type(W.Driver) == "table" and type(W.Driver.Toggle) == "function" then
			W.Safe("drive", W.Driver.Toggle)
		end
		return
	end
	if engineOn() then
		DR.Command(rest)
		return
	end
	local low = rest:lower()
	if low == "on" or low == "off" then
		drive(low)
	elseif type(DR) == "table" and type(DR.Command) == "function" and W.Provider() == nil then
		DR.Command(rest)
	else
		drive(low)
	end
end

local function price(arg)
	local provider = W.Provider()
	if provider then
		say(W.Lf("%s sets your price.", provider))
		return
	end
	local c = W.Char()
	if not arg or arg == "" then
		say(W.Lf("Your price is %s. Change it with %s.", W.Money(c.price), Y .. "/wuber price 2g" .. R))
		return
	end
	local copper = W.ParseMoney(arg)
	if not copper then
		say(W.Lf("That isn't a price. Try %s or %s.", Y .. "/wuber price 1g" .. R, Y .. "/wuber price 1g 50s" .. R))
		return
	end
	if copper < W.MIN_PRICE then
		say(W.Lf("The lowest fare on Wuber is %s. A driver's time is worth it.", W.Money(W.MIN_PRICE)))
		return
	end
	if copper > 99999999 then -- the most the driver engine and the network carry
		say(W.Lf("The highest fare on Wuber is %s.", W.Money(99999999)))
		return
	end
	local DR = W.Drive
	if engineOn() and type(DR.SetPrice) == "function" then
		if DR.PriceFrom() then say(DR.PriceFromLine()) return end -- (3.0.0) a crew member's: the captain's counts
		W.Safe("price", DR.SetPrice, copper)
	end
	c.price = copper
	W.Fire("SETTINGS", "price")
	W.SendBeacon()
	say(W.Lf("Your price is now %s.", W.Money(copper)))
end

local function ping()
	local sent, why = W.Ping()
	if sent then
		say(W.L["Drivers have been asked to check in."])
	elseif why == "offline" then
		-- (a channel given up still reaches drivers by whisper: nobody known to ask is not "off the network")
		W.Print(W.Mod("UI.Kit").onNetwork() and W.L["Can't ping right now"] or W.L["Wuber can't send messages right now."])
	else
		say(W.Lf("Wait %s s before asking again.", tostring(why)))
	end
end

-- /wuber tips: this session's last tip again, or the next one. (Tips come only when asked for, so there is nothing to turn off.)
local function tips()
	local m = W.Mod("UI.Tips")
	if type(m) ~= "table" or type(m.ShowAgain) ~= "function" then return end
	local ok, shown, why = pcall(m.ShowAgain)
	if ok and shown == false then say(m.NoTip(why)) end
end

-- /wuber updates [on|off]: WuberDB.updateNotes (false = off; anything else = on).
local function updates(rest)
	local db = W.db or W.InitDB()
	local v = (rest or ""):lower()
	if v == "on" or v == "off" then
		db.updateNotes = v == "on"
		W.Fire("SETTINGS", "updateNotes")
	end
	say(db.updateNotes ~= false and W.L["Update notes: on."] or W.L["Update notes: off."])
end

-- /wuber fx [off|light|on|full]: WuberDB.fx ("full" | "light" | "off"). Alone, says which it is.
local function fxCommand(rest)
	local db = W.db or W.InitDB()
	local v = (str(rest) or ""):gsub("^%s+", ""):gsub("%s+$", ""):lower()
	if v == "off" or v == "light" or v == "on" or v == "full" then
		db.fx = (v == "on" or v == "full") and "full" or v
		W.Fire("SETTINGS", "fx")
		if type(W.FX) == "table" and type(W.FX.Refresh) == "function" then W.Safe("fx", W.FX.Refresh) end
	elseif v ~= "" then
		W.Print(W.L["Use /wuber fx off, light or on."])
		return
	end
	local cur = (db.fx == "off" or db.fx == "light") and db.fx or "full"
	if cur == "off" then
		W.Print(W.L["Effects: off."])
	elseif cur == "light" then
		W.Print(W.L["Effects: light."])
	else
		W.Print(W.L["Effects: full."])
	end
end

-- /wuber theme [id|list|test|setup|cb on|off|particles off|low|medium|high]
local function themeCommand(rest)
	local raw = (str(rest) or ""):gsub("^%s+", ""):gsub("%s+$", "")
	local sub, arg = raw:match("^(%S*)%s*(.-)$")
	sub = (sub or ""):lower()
	arg = (arg or ""):gsub("^%s+", ""):gsub("%s+$", ""):lower()
	local Th = W.Theme
	local S = type(Th) == "table" and Th.Skins or nil
	local ui = W.UI
	local db = W.db or W.InitDB()

	if sub == "" or sub == "list" then
		local active = type(Th) == "table" and type(Th.ThemeId) == "function" and Th.ThemeId() or "classic"
		local names = {}
		if type(S) == "table" then
			if type(S.Flush) == "function" then S.Flush() end
			if type(S.ORDER) == "table" then
				for _, id in ipairs(S.ORDER) do names[#names + 1] = id end
			end
		end
		if #names > 0 then
			say(W.Lf("Theme: %s | Skins: %s", tostring(active), table.concat(names, ", ")))
		else
			say(W.Lf("Theme: %s", tostring(active)))
		end
		return
	elseif sub == "test" then
		local tp = type(ui) == "table" and ui.ThemePicker or nil
		if type(tp) == "table" and type(tp.RunTest) == "function" then
			W.Safe("theme test", tp.RunTest)
		else
			say(W.L["Theme preview isn't loaded. Restart the game to finish updating Wuber."])
		end
		return
	elseif sub == "setup" then
		local qs = type(ui) == "table" and ui.QuickSetup or nil
		if type(qs) == "table" and type(qs.Open) == "function" then
			W.Safe("theme setup", qs.Open)
		else
			say(W.L["Quick setup isn't loaded. Restart the game to finish updating Wuber."])
		end
		return
	elseif sub == "cb" or sub == "colorblind" or sub == "colourblind" then
		local nextOn
		if arg == "on" then nextOn = true
		elseif arg == "off" then nextOn = false
		else nextOn = not (db.colorblind == true) end
		if type(S) == "table" and type(S.SetColorblind) == "function" then
			W.Safe("theme cb", S.SetColorblind, nextOn)
		else
			db.colorblind = nextOn
			if type(Th) == "table" and type(Th.ApplyTheme) == "function" then
				Th.ApplyTheme(Th.activeTheme or Th.DEFAULT_THEME, true)
			end
			W.Fire("SETTINGS", "colorblind")
		end
		say(nextOn and W.L["Colourblind colours: on."] or W.L["Colourblind colours: off."])
		return
	elseif sub == "particles" then
		local P = type(W.FX) == "table" and W.FX.Particles or nil
		if arg == "off" or arg == "low" or arg == "medium" or arg == "high" then
			if type(P) == "table" and type(P.SetIntensity) == "function" then
				W.Safe("theme particles", P.SetIntensity, arg)
			else
				db.particleIntensity = arg
				W.Fire("SETTINGS", "particleIntensity")
			end
			say(W.Lf("Particles: %s.", arg))
		else
			local cur = (type(P) == "table" and type(P.GetIntensity) == "function") and P.GetIntensity() or (db.particleIntensity or "medium")
			say(W.Lf("Particles: %s (use off, low, medium, or high).", tostring(cur)))
		end
		return
	elseif type(Th) == "table" and type(Th.THEMES) == "table" then
		if type(S) == "table" and type(S.Flush) == "function" then S.Flush() end
		if Th.THEMES[sub] then
			if type(Th.SetTheme) == "function" then
				W.Safe("theme", Th.SetTheme, sub)
			else
				db.theme = sub
			end
			local info = Th.THEMES[sub]
			say(W.Lf("Theme: %s.", W.L[tostring(info and info.name or sub)]))
			return
		end
	end
	say(W.L["Use /wuber theme <id|list|test|setup|cb on|off|particles off|low|medium|high>."])
end

-- /wuber why: each surface a rule can hide says (Mod.Why-style, no arguments) nil or one line naming
-- the first rule that hides it; looked up at run time, a missing module or function is skipped, one
-- that throws is skipped and the rest still print.
local WHY = {
	{ "UI.Bird", "Why" }, { "UI.FlightPins", "Why" },
	{ "UI.Driver.Customers", "WhyInvite" }, { "UI.Rider.Home", "WhyUsual" },
	{ "UI.Rider.Home", "WhyBounty" }, { "Net.Update", "Why" },
}
local function why()
	local lines = {}
	for _, e in ipairs(WHY) do
		local m = W.Mod(e[1])
		local fn = type(m) == "table" and m[e[2]] or nil
		if type(fn) == "function" then
			local okWhy, line = pcall(fn)
			line = okWhy and str(line) or nil
			if line and line ~= "" then lines[#lines + 1] = line end
		end
	end
	if #lines == 0 then
		say(W.L["Nothing is hidden right now."])
		return
	end
	say(W.L["Hidden right now, and why:"])
	for _, line in ipairs(lines) do say(line) end
end

local function toggleSetting(key, label, invert)
	local db = W.db or W.InitDB()
	db[key] = not db[key]
	W.Fire("SETTINGS", key)
	local on = db[key]
	if invert then on = not on end
	say(on and W.Lf("%s: on.", label) or W.Lf("%s: off.", label))
end

local function status()
	local count = 0
	for _ in pairs(W.drivers) do count = count + 1 end
	local idx = W.ChannelIndex()
	say(W.Lf("version %s.", tostring(W.VERSION)))
	if type(W.NetStatusLines) == "function" then
		for _, line in ipairs(W.NetStatusLines()) do say(line) end -- network; drivers with their realms
	else
		if idx then
			say(W.Lf("Network: joined (channel %s).", idx))
		else
			say(W.L["Network: not joined. Requests still work by whisper."])
		end
		say(W.Lf("Drivers online: %s.", count))
	end
	local provider = W.Provider()
	if provider then
		say(W.Lf("Driving: with %s.", provider))
	elseif W.DriverBeacon() then
		say(W.Lf("Driving: online at %s. Requests waiting: %s.", W.Money(W.Char().price), #W.incoming))
	else
		say(W.L["Driving: offline."])
	end
	local r = W.ride
	if r then
		say(W.Lf("Your ride: %s, %s with %s.", tostring(r.state), W.PlaceLabel(tostring(r.dest)), W.ShowName(r.driver, "driver")))
	end
	local n = W.net
	local msgs = W.Lf("Messages: %s sent, %s heard, %s failed, %s waiting.", n.sent, n.heard, n.failed, W.QueueLength())
	-- (2.9.0) the Request button's secure overlay: ready, or what keeps it off the button (UI.Secure). On the Messages line, so
	-- /wuber status prints no more lines than 1.0 did (tests/round2.lua)
	local U = W.UI
	if type(U) == "table" and type(U.RequestButtonLine) == "function" then
		local ok, line = pcall(U.RequestButtonLine)
		if ok and type(line) == "string" and line ~= "" then msgs = msgs .. " " .. line end
	end
	say(msgs)
end

-- /wuber mem: Wuber's own memory usage from the game client.
local function mem()
	local update = _G["UpdateAddOnMemoryUsage"]
	local get = _G["GetAddOnMemoryUsage"]
	if type(update) ~= "function" or type(get) ~= "function" then
		say(W.L["Memory usage isn't available right now."])
		return
	end
	pcall(update)
	local ok, kb = pcall(get, "Wuber")
	kb = ok and num(kb) or nil
	if not kb or kb < 0 then
		say(W.L["Memory usage isn't available right now."])
		return
	end
	if kb >= 1024 then
		say(W.Lf("Wuber memory: %.2f MB (%d KB).", kb / 1024, math.floor(kb + 0.5)))
	else
		say(W.Lf("Wuber memory: %.0f KB.", kb))
	end
end

---------------------------------------------------------------------------
-- /wuber test: what this client supports, each call under pcall
---------------------------------------------------------------------------

local MEDIA = { "icon", "arc", "back", "badge", "check", "circle", "close", "crest", "fade", "glow", "gradient",
	"header", "minimap", "pill", "pin", "portal", "portal_gold", "pulse", "radar", "ride", "ring", "rounded",
	"search", "shadow", "star", "star_outline", "summon", "wordmark" }

-- The fonts to try: the game's two, and the ones W.Theme uses (if it is loaded).
local function fontList()
	local list, seen = {}, {}
	local function add(path)
		if type(path) == "string" and path ~= "" and not seen[path] then
			seen[path] = true
			list[#list + 1] = path
		end
	end
	add("Fonts\\ARIALN.TTF")
	add("Fonts\\FRIZQT__.TTF")
	local T = W.Theme
	if type(T) == "table" then
		add(T.FONT)
		if type(T.FONTS) == "table" then
			for _, k in ipairs({ "regular", "medium", "bold" }) do add(T.FONTS[k]) end
			for _, v in pairs(T.FONTS) do add(v) end
		end
	end
	return list
end

local testFrame, testTexture, testFont -- made once (by the first self-test), reused
local testGroup, testSecure -- likewise: the animation group and the hidden request button

-- The hidden frame, picture and text the self-test tries things on. ok, or false and the error.
local function makeTest()
	if testFrame then return true end
	local ok, f = pcall(CreateFrame, "Frame", nil, UIParent)
	if not ok or not f then return false, f end
	testFrame = f
	testFrame:Hide()
	local okT, t = pcall(testFrame.CreateTexture, testFrame, nil, "ARTWORK")
	testTexture = okT and t or nil
	local okF, fs = pcall(testFrame.CreateFontString, testFrame, nil, "OVERLAY")
	testFont = okF and fs or nil
	return true
end

-- Fonts. The game loads a font file a moment after it is first asked for, and this client's
-- SetFont says false (and GetFont nil) until then (the author's test of 2.2.3: the addon's regular font file, which
-- nothing had drawn yet, read "not working" in the self-test 8 s after login). So the self-test
-- believes any one sign that a font works, and gives a font it asks for the first time a few
-- seconds to load (fontWorks); FONT.asked: when each file was first asked for (GetTime).
local FONT = { arialn = "Fonts\\ARIALN.TTF", frizqt = "Fonts\\FRIZQT__.TTF", grace = 5, asked = {} }
local ARIALN, FRIZQT = FONT.arialn, FONT.frizqt

local function samePath(a, b)
	if type(a) ~= "string" or type(b) ~= "string" then return false end
	return (a:gsub("/", "\\"):lower()) == (b:gsub("/", "\\"):lower())
end

-- One of Wuber's own texts drawn in that file now (W.Theme keeps them all in T.allText).
local function drawnIn(path)
	local T = W.Theme
	local all = type(T) == "table" and type(T.allText) == "table" and T.allText or {}
	local n = 0
	for fs in pairs(all) do
		n = n + 1
		if n > 500 then break end
		if type(fs) == "table" and type(fs.GetFont) == "function" then
			local ok, got = pcall(fs.GetFont, fs)
			if ok and samePath(W.Plain(got), path) then return true end
		end
	end
	return false
end

-- Whether a font file works here. Any one sign is enough: SetFont didn't say no, GetFont gives
-- the file back, one of Wuber's texts is drawn in it, or the sample's width moved away from BOTH
-- game fonts' (one alone can't tell a font that failed and fell back to another). With no sign,
-- a font first asked for under FONT.grace seconds ago is still loading: not called broken yet.
-- widths: the sample's width in Arial Narrow and in Friz Quadrata; fs holds the sample.
local function fontWorks(fs, path, widths)
	local now = num(GetTime()) or 0
	local first = FONT.asked[path]
	if not first then FONT.asked[path] = now end
	local ok, res = pcall(fs.SetFont, fs, path, 14, "")
	if ok and W.Plain(res) ~= false then return true end
	local okG, got = pcall(fs.GetFont, fs)
	if okG and samePath(W.Plain(got), path) then return true end
	local okW, wd = pcall(fs.GetStringWidth, fs)
	wd = okW and num(wd) or nil
	if wd and widths[1] and widths[2] and math.abs(wd - widths[1]) > 0.5 and math.abs(wd - widths[2]) > 0.5 then return true end
	if drawnIn(path) then return true end
	return first == nil or now - first < FONT.grace
end

-- Checks what this game client supports, each call under pcall. Returns a list of
-- { name, ok, detail }: a short plain name for the Settings panel, whether it works, and
-- (when it doesn't) what is missing. Nothing is printed.
function W.SelfTest()
	local out = {}
	local function add(name, okAll, missing)
		out[#out + 1] = { name = name, ok = okAll and true or false,
			detail = (not okAll and missing and #missing > 0) and table.concat(missing, ", ") or nil }
	end
	local function has(fn) return type(fn) == "function" end
	local function try(fn, ...)
		if type(fn) ~= "function" then return false end
		local ok, res = pcall(fn, ...)
		return ok, res
	end
	-- a group of checks: name, then pairs of label/ok
	local function group(name, checks)
		local missing = {}
		for _, c in ipairs(checks) do
			if not c[2] then missing[#missing + 1] = c[1] end
		end
		add(name, #missing == 0, missing)
	end

	if not has(CreateFrame) then
		add(W.L["Drawing windows"], false, { "CreateFrame" })
		return out
	end
	local made, why = makeTest()
	if not made then
		add(W.L["Drawing windows"], false, { "CreateFrame: " .. tostring(why) })
		return out
	end

	-- pictures
	local pics = { { "CreateTexture", testTexture ~= nil } }
	if testTexture then
		local t = testTexture
		for _, name in ipairs(MEDIA) do
			local ok, res = try(W.Theme.SetIcon, t, name)
			pics[#pics + 1] = { name, ok and W.Plain(res) ~= false }
		end
		pics[#pics + 1] = { "SetColorTexture", (try(t.SetColorTexture, t, 0, 0, 0, 1)) }
		pics[#pics + 1] = { "SetVertexColor", (try(t.SetVertexColor, t, 1, 1, 1, 1)) }
		pics[#pics + 1] = { "SetTexCoord", (try(t.SetTexCoord, t, 0, 1, 0, 1)) }
		local grad = false
		if has(CreateColor) then
			grad = (try(t.SetGradient, t, "VERTICAL", CreateColor(0, 0, 0, 1), CreateColor(1, 1, 1, 1)))
		end
		if not grad then grad = (try(t.SetGradientAlpha, t, "VERTICAL", 0, 0, 0, 1, 1, 1, 1, 1)) end
		pics[#pics + 1] = { "SetGradient", grad }
	end
	group(W.L["Pictures"], pics)

	-- fonts
	local fonts = { { "CreateFontString", testFont ~= nil } }
	if testFont then
		local fs = testFont
		try(fs.SetText, fs, "Wuber summons Ratchet 50s")
		-- the sample's width in two very different game fonts (see fontWorks)
		local widths = {}
		for i, base in ipairs({ ARIALN, FRIZQT }) do
			try(fs.SetFont, fs, base, 14, "")
			local okW, wd = try(fs.GetStringWidth, fs)
			widths[i] = okW and num(wd) or nil
		end
		for _, path in ipairs(fontList()) do
			try(fs.SetFont, fs, ARIALN, 14, "") -- (a font that fails leaves Arial Narrow)
			fonts[#fonts + 1] = { path:match("[^\\\\]+$") or path, fontWorks(fs, path, widths) }
		end
		try(fs.SetFont, fs, ARIALN, 14, "")
		fonts[#fonts + 1] = { "SetText", (try(fs.SetText, fs, "Wuber")) }
	end
	group(W.L["Fonts"], fonts)

	-- animations
	local anims = {}
	local okAG, ag = true, testGroup
	if not ag then okAG, ag = try(testFrame.CreateAnimationGroup, testFrame) end
	if okAG and ag then testGroup = ag end
	anims[#anims + 1] = { "CreateAnimationGroup", okAG and ag ~= nil }
	if okAG and ag then
		anims[#anims + 1] = { "SetLooping", (try(ag.SetLooping, ag, "REPEAT")) }
		local kinds = {
			Alpha = { { "SetFromAlpha", 0 }, { "SetToAlpha", 1 } },
			Translation = { { "SetOffset", 0, 10 } },
			Scale = { { "SetScaleFrom", "SetFromScale", 1, 1 }, { "SetScaleTo", "SetToScale", 1.1, 1.1 } },
			Rotation = { { "SetDegrees", 90 } },
		}
		for _, kind in ipairs({ "Alpha", "Translation", "Scale", "Rotation" }) do
			local ok, a = try(ag.CreateAnimation, ag, kind)
			anims[#anims + 1] = { kind, ok and a ~= nil }
			if ok and a then
				for _, m in ipairs(kinds[kind]) do
					if kind == "Scale" then
						local fn = a[m[1]] or a[m[2]]
						anims[#anims + 1] = { kind .. ":" .. m[1], (try(fn, a, m[3], m[4])) }
					else
						anims[#anims + 1] = { kind .. ":" .. m[1], (try(a[m[1]], a, m[2], m[3])) }
					end
				end
				anims[#anims + 1] = { kind .. ":SetDuration", (try(a.SetDuration, a, 0.2)) }
				anims[#anims + 1] = { kind .. ":SetStartDelay", (try(a.SetStartDelay, a, 0)) }
				anims[#anims + 1] = { kind .. ":SetSmoothing", (try(a.SetSmoothing, a, "OUT")) }
				anims[#anims + 1] = { kind .. ":SetOrder", (try(a.SetOrder, a, 1)) }
			end
		end
	end
	group(W.L["Animations"], anims)

	-- the map
	local CM = type(C_Map) == "table" and C_Map or {}
	local okM, mapID = try(CM.GetBestMapForUnit, "player")
	mapID = okM and num(mapID) or nil
	local maps = { { "C_Map.GetBestMapForUnit", mapID ~= nil } }
	local world = false
	-- inside an instance the game answers nil for the map calls: that is not a fault
	local mapSkipped = W.InInstance() and mapID == nil
	if mapID then
		local okP, pos = try(CM.GetPlayerMapPosition, mapID, "player")
		maps[#maps + 1] = { "C_Map.GetPlayerMapPosition", okP and W.Plain(pos) ~= nil }
		local okI, info = try(CM.GetMapInfo, mapID)
		maps[#maps + 1] = { "C_Map.GetMapInfo", okI and type(W.Plain(info)) == "table" }
		local okA, art = try(CM.GetMapArtLayerTextures, mapID, 1)
		maps[#maps + 1] = { "C_Map.GetMapArtLayerTextures", okA and type(W.Plain(art)) == "table" }
		if has(CreateVector2D) and has(CM.GetWorldPosFromMapPos) and has(CM.GetMapPosFromWorldPos) then
			local okW, cont, wpos = pcall(CM.GetWorldPosFromMapPos, mapID, CreateVector2D(0.5, 0.5))
			if okW and num(cont) and W.Plain(wpos) ~= nil then
				world = (pcall(CM.GetMapPosFromWorldPos, cont, wpos, mapID))
			end
		end
	end
	-- (the two map rows are left out there: nothing was checked, and no row claims otherwise)
	if not mapSkipped then
		group(W.L["Your position on the map"], maps)
		add(W.L["Distances (time saved, map pins)"], world, { "C_Map world positions" })
	end

	-- the network
	local CI = type(C_ChatInfo) == "table" and C_ChatInfo or {}
	group(W.L["Wuber network"], {
		{ "C_ChatInfo.SendAddonMessage", has(CI.SendAddonMessage) },
		{ "C_ChatInfo.RegisterAddonMessagePrefix", has(CI.RegisterAddonMessagePrefix) },
		{ "JoinTemporaryChannel", has(JoinTemporaryChannel) or has(JoinChannelByName) },
		{ "GetChannelName", has(GetChannelName) },
		{ "ChatFrame_RemoveChannel", has(ChatFrame_RemoveChannel)
			or (type(ChatFrameUtil) == "table" and has(ChatFrameUtil.RemoveChannel)) },
		{ "ChatFrame_AddMessageEventFilter", has(ChatFrame_AddMessageEventFilter)
			or (type(ChatFrameUtil) == "table" and has(ChatFrameUtil.AddMessageEventFilter)) },
	})
	-- the reason is the game's own last notice about our channel (Net.Inbox keeps it for this session)
	local reason = channelReason()
	add(W.L["Wuber channel (optional)"], W.OnNetwork(), { reason and W.Lf("not joined: %s", reason) or nil })
	-- (2.6.5) free chat channel slots, counted up to the 3 wanted; information, never a failed check
	local free = W.FreeChannelSlots and W.FreeChannelSlots()
	if free then add(W.Lf("Chat channel slots free: %d of 3 wanted", math.min(free, 3)), true) end
	group(W.L["Invites and groups"], {
		{ "InviteUnit", (type(C_PartyInfo) == "table" and has(C_PartyInfo.InviteUnit)) or has(InviteUnit) },
		{ "AcceptGroup", has(AcceptGroup) },
		{ "StaticPopup_FindVisible", has(StaticPopup_FindVisible) },
	})
	group(W.LC("test heading", "Summons"), {
		{ "ConfirmSummon", (type(C_SummonInfo) == "table" and has(C_SummonInfo.ConfirmSummon)) or has(ConfirmSummon) },
	})
	group(W.L["Money and where you are"], {
		{ "GetMoney", has(GetMoney) },
		{ "UnitFactionGroup", W.Faction() ~= "" },
		{ "GetSubZoneText", has(GetSubZoneText) },
	})
	local secure = { { "InCombatLockdown", has(InCombatLockdown) } }
	-- the hidden request button was made once at PLAYER_LOGIN, or right after the fight the login was in; never touched here
	secure[#secure + 1] = { "SecureActionButtonTemplate", testSecure ~= nil }
	group(W.L["Request buttons"], secure)
	-- the automatic help (only whether the calls exist: none is made here)
	add(W.L["Accept the driver's invite for you"], has(AcceptGroup) and not W.IsBlocked("accept"),
		{ has(AcceptGroup) and W.L["the game refused it on this version (you click Accept invite instead)"] or "AcceptGroup" })
	add(W.L["Leave the driver's group after I pay"], ((type(C_PartyInfo) == "table" and has(C_PartyInfo.LeaveParty)) or has(LeaveParty))
		and not W.IsBlocked("leave"),
		{ ((type(C_PartyInfo) == "table" and has(C_PartyInfo.LeaveParty)) or has(LeaveParty))
			and W.L["the game refused it on this version"] or "LeaveParty" })
	add(W.L["Crowns over heads (nameplates)"], type(C_NamePlate) == "table" and has(C_NamePlate.GetNamePlateForUnit),
		{ "C_NamePlate.GetNamePlateForUnit" })
	return out
end

-- /wuber test: one line, or the names of what failed.
local function selfTest()
	local list = W.SelfTest()
	local failed = {}
	for _, c in ipairs(list) do
		if not c.ok then failed[#failed + 1] = c.name .. (c.detail and (" (" .. c.detail .. ")") or "") end
	end
	if #failed == 0 then
		say(W.Lf("All %s checks passed.", #list))
	else
		say(W.Lf("%s of %s checks failed: %s", #failed, #list, table.concat(failed, "; ")))
	end
end

---------------------------------------------------------------------------

-- "/wuber <place>" (and "/ride <place>"): the place's page, for this character's side. A zone opens the "Where to?"
-- list of the drivers going anywhere in it. A line that names no place, or two equally, opens "Where to?" with the
-- words in the box. It only opens pages: a request always needs the player's own click.
local function goTo(line)
	local ui = W.UI
	if type(ui) ~= "table" or type(ui.Show) ~= "function" or type(ui.SetSearch) ~= "function"
		or type(W.PlaceFromWords) ~= "function" then
		help()
		return
	end
	local place, choices, words = W.PlaceFromWords(line)
	if words == "settings" or words == "options" or words == "help" then
		help()
	elseif place and place.kind ~= "zone" then
		W.Safe("place", W.Mod("UI.Rider.Confirm").Typed, place.name) -- (3.0.0: Back from its page keeps the place)
		W.Safe("place", ui.Show, "place", place.name)
	else
		W.Safe("where to", ui.Show, "book")
		W.Safe("where to", ui.SetSearch, place and place.name or words, not place and not choices.whole) -- (3.0.0: "dm" lists both)
	end
end

local function xmasCommand(rest)
	local arg = (str(rest) or ""):lower():match("^(%S*)")
	local on
	if arg == "on" then on = true
	elseif arg == "off" then on = false
	else on = not (type(W.XmasPreview) == "function" and W.XmasPreview() == true) end
	if type(W.SetXmasPreview) == "function" then W.SetXmasPreview(on) end
	local ui = W.UI
	if type(ui) == "table" and type(ui.UpdateSettings) == "function" then W.Safe("xmas settings", ui.UpdateSettings) end
	say(on and "Christmas hat preview: on." or "Christmas hat preview: off.")
end

local function run(msg)
	msg = (str(msg) or ""):gsub("^%s+", ""):gsub("%s+$", "")
	local cmd, rest = msg:match("^(%S*)%s*(.-)$")
	cmd = (cmd or ""):lower()
	rest = rest or ""
	if cmd == "" then
		toggleWindow()
	elseif cmd == "drive" then
		driveCommand(rest)
	elseif cmd == "price" then
		price(rest)
	elseif cmd == "ping" then
		ping()
	elseif cmd == "map" then
		toggleSetting("mapPins", W.L["Drivers on the world map"])
	elseif cmd == "minimap" then
		toggleSetting("minimapHidden", W.L["Minimap button"], true)
	elseif cmd == "status" then
		status()
	elseif cmd == "mem" then
		mem()
	elseif cmd == "test" then
		selfTest()
	elseif cmd == "tips" then
		tips(rest)
	elseif cmd == "why" then
		why()
	elseif cmd == "advanced" then
		W.SetAdvanced(not W.Advanced())
		say(W.Advanced() and W.L["Advanced mode: on."] or W.L["Advanced mode: off."])
	elseif cmd == "updates" then
		updates(rest)
	elseif cmd == "fx" then
		fxCommand(rest)
	elseif cmd == "theme" then
		themeCommand(rest)
	elseif cmd == "improve" and rest:lower() == "clear" then
		clearUnsure()
	elseif cmd == "bug" or cmd == "improve" or cmd == "netreport" then
		bug()
	elseif cmd == "findlog" then
		if type(W.FindLog) == "table" then
			if rest:lower() == "clear" and type(W.FindLog.Clear) == "function" then
				W.FindLog.Clear()
			elseif type(W.FindLog.Print) == "function" then
				W.FindLog.Print()
			end
		end
	elseif cmd == "debug" and type(W.Drive) == "table" and type(W.Drive.PortalFactLines) == "function" then
		for _, l in ipairs(W.Drive.PortalFactLines()) do W.Print(l) end
	elseif cmd == "perf" and type(W.Perf) == "table" and type(W.Perf.Command) == "function" then
		return select(2, W.Safe("perf", W.Perf.Command, rest))
	elseif cmd == "emblem" and type(W.Emblem) == "table" then
		W.Safe("emblem", W.Emblem.Command, rest)
	elseif cmd == "language" and type(W.Locale) == "table" and type(W.Locale.Command) == "function" then
		W.Safe("language", W.Locale.Command, rest)
	elseif cmd == "eats" and type(W.Eats) == "table" and type(W.Eats.Command) == "function" then
		W.Safe("eats", W.Eats.Command, rest) -- (2.6.0) /wuber eats on | off: Wuber Eats' saved switch (Eats/Switch.lua)
	elseif cmd == "feature" and type(W.FeatureCommand) == "function" and W.FeatureCommand(rest) then
		return -- (a word that names no feature goes on as a place, below)
	elseif cmd == "vig" then
		local _, taken = W.Safe("vig", W.UnlockVig, rest)
		-- (3.0.0) while the game and the player have not said what kind of server this is, no code can be checked
		if not taken and (rest or ""):find("%S") and W.RulesetKnown() == nil then
			local function open() return W.UI.OpenSettings("realm") end
			W.UI.Toast(W.L["Pick your server type first"], "info", open, true, { label = W.L["Settings"], tip = W.L["Server type"], fn = open })
		end
	elseif cmd == "xmas" then
		xmasCommand(rest)
	elseif cmd == "help" or cmd == "settings" or cmd == "options" or cmd == "perf" or cmd == "emblem"
		or cmd == "language" or cmd == "eats" then
		help() -- the Settings screen (also a command word whose part isn't loaded)
	else
		goTo(msg)
	end
end
W.SlashCommand = run

-- A /reload after an update that added files half-loads Wuber (new files need a game
-- restart): one toast says so.
local DRIVE_PARTS = {
	{ "Drive_Core", "InitDB" }, { "Drive_Places", "PublicWant" }, { "Drive_Team", "Send" }, { "Drive_Queue", "Request" },
	{ "Drive_Chat", "Text" }, { "Drive_Trade", "PumpTrade" }, { "Drive_Service", "IsOpen" }, { "Drive_Log", "LogTick" },
	{ "Drive_Button", "BuildButton" }, { "Drive_Net", "NetBeacon" }, { "Drive_Bell", "Ring" }, { "Drive_Commands", "Command" },
	{ "Drive_Ready", "Readiness" }, { "Drive_Raid", "RaidTick" }, { "Drive_Cast", "CastWatch" }, { "Drive_Danger", "DangerTick" },
	{ "Drive_Kitchen", "KitchenSend" }, { "Drive_Cut", "CutTick" }, { "Drive_Book", "BookTick" },
	{ "Drive_ScrollHop", "ScrollHopTick" }, { "Drive_Leads", "ReplyStatus" }, { "Drive_Glow", "GlowWire" },
}
-- Rider-side parts that load late: a table of that name under W.UI (UI.Bug, UI.Fold, UI.Share, UI.Bird, UI.Tips).
local UI_PARTS = { "Bug", "Fold", "Share" }
local MOD_PARTS = { { "UI.Bird", "Show" }, { "UI.Tips", "ShowNow" }, { "UI.Rider.ScrollHop", "HomeSlot" }, { "Net.ChannelSlots", "tick" }, { "Net.ChannelScale", "hold" }, { "UI.StreamMark", "Show" }, { "UI.Driver.Reach", "DrawReach" }, { "Net.Vig", "tick" }, { "Net.ChannelSpread", "tick" }, { "UI.Driver.FindClickers", "Offer" }, { "UI.Driver.ICanClick", "Offer" } } -- modules without a UI.* table: a function on the module
-- (3.0.0) An update that brings only new pictures: after a /reload the game does not know them, and says so: a texture that was given
-- such a file has no file number, one with a file the game knows has (seen in game 27 Dec 2026, docs/RELOAD-PROOF.md; SetTexture answers
-- true for both). NEWEST_PICTURE: the picture that came last, one name is enough. A release with a new picture names it here. Only a clear
-- nil counts, and only from a game that has a number for a picture every Wuber brings: a player with all files is never asked to restart.
local NEWEST_PICTURE, OLD_PICTURE = "eats_sign", "icon"
local function fileNumber(name)
	testTexture:SetTexture("Interface\\AddOns\\Wuber\\Media\\" .. name)
	local id = testTexture:GetTextureFileID()
	testTexture:SetTexture(nil)
	return id
end
local function pictureMissing()
	if not makeTest() or not testTexture then return false end
	local good, id = pcall(fileNumber, OLD_PICTURE)
	if not good or type(id) ~= "number" or id == 0 then return false end
	good, id = pcall(fileNumber, NEWEST_PICTURE)
	return good and id == nil
end
function W.MissingParts()
	local DR = W.Drive
	local out = {}
	for _, p in ipairs(DRIVE_PARTS) do
		if type(DR) ~= "table" or type(DR[p[2]]) ~= "function" then out[#out + 1] = p[1] end
	end
	if type(W.UI) ~= "table" or type(W.UI.ShowDrive) ~= "function" then out[#out + 1] = "UI_Drive" end
	for _, name in ipairs(UI_PARTS) do
		if type(W.UI) ~= "table" or type(W.UI[name]) ~= "table" then out[#out + 1] = "UI_" .. name end
	end
	if type(W.Words) ~= "table" then out[#out + 1] = "Core_Words" end -- Core/Words.lua (2.4.2): the spam check reads it
	if type(W.CountBelieved) ~= "function" then out[#out + 1] = "Net_Counts" end
	if type(W.ProofCheck) ~= "function" then out[#out + 1] = "Core_Proof" end -- (2.9.6: without it nobody has a mark and nobody is left out)
	if type(W.FindLog) ~= "table" then out[#out + 1] = "Net_FindLog" end
	if not W.modules["Core.Log"] then out[#out + 1] = "Core_Log" end
	if not W.modules["UI.BugText"] then out[#out + 1] = "UI_BugText" end
	if type(W.ForYou) ~= "function" then out[#out + 1] = "Net_ForYou" end
	if type(W.HelperChannelHint) ~= "function" then out[#out + 1] = "Net_HelperChannels" end
	if type(W.Heading) ~= "table" then out[#out + 1] = "Net_Heading" end
	if type(W.FreeChannelSlots) ~= "function" then out[#out + 1] = "Net_Slots" end
	if not W.modules["Net.Channels"] then out[#out + 1] = "Net_Channels" end -- (2.6.5: the name walk; without it W.CHANNEL_CYCLE_ON stays nil, the one name as before)
	-- (2.7.0: the flight map's files; without the first the flight paths are not remembered)
	if type(W.FlightKnown) ~= "table" then out[#out + 1] = "Core_FlightKnown" end
	if not W.modules["Net.Explore"] then out[#out + 1] = "Net_Explore" end
	if not W.modules["Net.Call"] then out[#out + 1] = "Net_Call" end
	if not W.modules["UI.Rider.FlightMap"] then out[#out + 1] = "UI_Rider_FlightMap" end
	if type(W.PIONEER_LIST) ~= "table" then out[#out + 1] = "Core_PioneerList" end -- (3.0.0: without it nobody has a Pioneer Driver's badge)
	if not W.modules["UI.Overpay"] then out[#out + 1] = "UI_Overpay" end
	if not W.modules["UI.Gift"] then out[#out + 1] = "UI_Gift" end -- (3.0.0: without it a gift is told in a toast, as before)
	-- Theme/Flow.lua (2.6.0): rows that flow; the screens fall back to their old widths without it
	if type(W.Theme) ~= "table" or type(W.Theme.FlowPlan) ~= "function" then out[#out + 1] = "Theme_Flow" end
	-- Theme/Stack.lua (2.6.0): titles by their real heights; the screens fall back to their old offsets without it
	if type(W.Theme) ~= "table" or type(W.Theme.Stack) ~= "function" then out[#out + 1] = "Theme_Stack" end
	-- (3.0.0) the new pictures (Media/v3): the game finds them only when it starts, and Theme/Pictures.lua with them. Until then
	-- T.HasArt() says no and everything is drawn with the older ones
	if type(W.Theme) ~= "table" or type(W.Theme.HasArt) ~= "function" or not W.Theme.HasArt() then out[#out + 1] = "Theme_Pictures" end
	if pictureMissing() then out[#out + 1] = "Media_" .. NEWEST_PICTURE end
	-- Living Themes (skins, motion, particles, picker, quick setup): nil-safe on /reload with old file list
	if type(W.Theme) ~= "table" or type(W.Theme.Skins) ~= "table" then out[#out + 1] = "Theme_Skins_Registry" end
	for _, n in ipairs({ "ArcanePlasma", "FelFire", "LiquidGold", "Molten", "Frost", "Shadow", "DaylightDeluxe", "MidnightNeon", "ColorblindSafe" }) do
		if not W.modules["Theme.Skins." .. n] then out[#out + 1] = "Theme_Skins_" .. n end
	end
	if not (W.modules["FX.Living.Motion"] and type(W.FX) == "table" and type(W.FX.Motion) == "table") then out[#out + 1] = "FX_Living_Motion" end
	if not (W.modules["FX.Living.Particles"] and type(W.FX) == "table" and type(W.FX.Particles) == "table") then out[#out + 1] = "FX_Living_Particles" end
	if not (W.modules["UI.QuickSetup"] and type(W.UI) == "table" and type(W.UI.QuickSetup) == "table") then out[#out + 1] = "UI_QuickSetup" end
	if not (W.modules["UI.Settings.ThemePicker"] and type(W.UI) == "table" and type(W.UI.ThemePicker) == "table") then out[#out + 1] = "UI_Settings_ThemePicker" end
	-- Stowaways (2.7.0): a /reload after the update keeps the old file list, so the new files are not there yet
	-- (2.7.7) the Wuber Eats offer cards and minimap mark: nothing calls into it; without it there are no offers
	if type(W.Eats) == "table" and not W.modules["UI.Eats.Offer"] then out[#out + 1] = "UI_Eats_Offer" end
	-- (2.8.0) "You Drive, You Decide": without it the first Open opens at once, as before
	if not W.modules["UI.Driver.Decide"] then out[#out + 1] = "UI_Driver_Decide" end
	for _, n in ipairs({ "Stow.Core", "Stow.Data", "Stow.Timetable", "Stow.Here", "Stow.List", "Stow.Games", "UI.Stow.Card", "UI.Stow.Stage", "UI.Stow.List" }) do
		if not W.modules[n] then out[#out + 1] = (n:gsub("%.", "_")) end
	end
	for _, p in ipairs(MOD_PARTS) do
		local ok, mod = false, nil
		if W.modules[p[1]] then ok, mod = pcall(W.Mod, p[1]) end -- (asking the registry for a module not loaded is a login error)
		if not ok or type(mod) ~= "table" or type(mod[p[2]]) ~= "function" then out[#out + 1] = p[1]:gsub("%.", "_") end
	end
	-- features (docs/FEATURES.md): the list is written by tools/features.lua
	for _, n in ipairs(W.FEATURE_PARTS or {}) do
		if not W.modules[n] then out[#out + 1] = (n:gsub("%.", "_")) end
	end
	if W.RINGS_WAS_ON then for _, p in ipairs({ { "Rings", "tick" }, { "RingBudget", "arrange" }, { "RingGuard", "drop" }, { "RingRider", "tick" }, { "RingTurn", "step" }, { "RingList", "tick" }, { "RingTrust", "tick" } }) do if not (W.modules["Net." .. p[1]] and type(W.Mod("Net." .. p[1])[p[2]]) == "function") then out[#out + 1] = "Net_" .. p[1] end end end -- rings
	return out
end
if W.RINGS_ON then W.RINGS_WAS_ON = true; for _, n in ipairs(W.MissingParts()) do if n:find("^Net_Ring") then W.RINGS_ON, W.RINGS_LISTS_ON = false, false end end end -- rings

-- W.RestartWords() -> what a quiet row on Ride home and in Settings says for as long as parts of an update wait for the next start of
-- the game (the note at login is easily missed), or nil. Looked at once, at login: only a new start brings the files.
local restartDue = false
function W.RestartWords() return restartDue and W.L["Restart the game to finish updating Wuber."] or nil end

-- (a secure button is never made in a fight: after a /reload in one it comes when the fight is over)
local function makeTestSecure()
	if testSecure then return end
	local ok, b = pcall(CreateFrame, "Button", nil, UIParent, "SecureActionButtonTemplate")
	if ok and b then
		testSecure = b
		-- same click rule as every secure button: fires on the way up, once
		pcall(b.RegisterForClicks, b, "LeftButtonUp")
		pcall(b.SetAttribute, b, "useOnKeyDown", false)
		pcall(b.Hide, b)
	end
end

W.OnLogin(function()
	if W.RINGS_ON then W.RINGS_WAS_ON = true; for _, n in ipairs(W.MissingParts()) do if n:find("^Net_Ring") then W.RINGS_ON, W.RINGS_LISTS_ON = false, false end end end -- rings
	W.AfterCombat(makeTestSecure)
	local missing = W.MissingParts()
	restartDue = #missing > 0
	if not restartDue then return end
	W.Debug("update", "not loaded: " .. table.concat(missing, ", "))
	local text = W.RestartWords()
	local ui = W.UI
	-- (it does not wait for its first time: the ride's toasts can follow each other for long. But in a ride another toast can take its
	-- place at once, "Trade Anita 1g": then it comes again when that one has gone, until it has been up long enough to read, or the
	-- player has clicked it)
	local again = 0
	local function tell()
		if again == 0 and #W.MissingParts() == 0 then restartDue = false return end -- (asked once more: nobody is told for a slow start)
		if not (type(ui) == "table" and type(ui.Toast) == "function") then return say(text) end
		again = again + 1
		if again > 1 and again < 60 and type(ui.ToastMatters) == "function" and ui.ToastMatters() then return W.After(1, tell) end
		local clicked
		local t = ui.Toast(text, "info", function()
			clicked = true
			if type(ui.Toggle) == "function" then ui.Toggle(true) end
		end)
		if t then t.tip = W.L["Click to open Wuber."] end
		if again >= 60 or type(ui.ToastFrames) ~= "function" then return end
		W.After(3, function()
			for _, up in ipairs(ui.ToastFrames()) do
				if up == t and up.message == text then return end
			end
			if not clicked then tell() end
		end)
	end
	W.After(3, tell)
end)

-- (PST-01 B) with the game's Gamepad UI on no slash command is registered (the chat box closes itself inside the addon's code)
local noSlash = W.GamepadUI()
if not noSlash then
	SLASH_WUBER1 = "/wuber"
	SLASH_WUBER2 = "/ride"
end

-- The game's Key Bindings list (Wuber/Bindings.xml, which the game loads by itself): the heading and the two names.
-- Short names (the list shows about 22 letters). The big button's key there is a CLICK binding on the secure
-- WuberDriveButton, a real key press; the Set row in Settings (Drive/Button.lua, an override binding) is a second way
-- to the same button: the override wins when both use one key, so one press is one click, and neither clears the other.
BINDING_HEADER_WUBER = "Wuber"
W.LWords(function() -- (the game reads these two globals: set again when the language changes)
	BINDING_NAME_WUBER_TOGGLE = W.L["Open or close Wuber"]
	if type(_G) == "table" then
		_G["BINDING_NAME_CLICK WuberDriveButton:LeftButton"] = W.L["Key for the big button"]
	end
end)
-- the handler stays with the Gamepad UI too: Bindings.xml's "Open or close Wuber" key calls it (no SLASH_ name: no chat command)
if type(SlashCmdList) == "table" then
	SlashCmdList["WUBER"] = function(msg) W.Safe("/wuber", run, msg) end
end