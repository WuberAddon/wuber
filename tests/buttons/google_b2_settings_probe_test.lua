-- Tests: every setting control in Settings (Rows.lua / Panel.lua) is probed:
-- saved in saved variables, shown on screen, kept over a /reload, and restored.
-- The single Settings control/row registry lives in tests/buttons/effects.lua (E.settings)
-- and the merged Settings coverage gate lives in tests/probes2/b20_probe_gate_test.lua.
local T = ...

-- Probe bodies keyed by setting key (coverage list is in tests/buttons/effects.lua E.settings).
local PROBES = {
	-- Riding (Simple)
	{ key = "tips", sec = "riding", adv = false, kind = "toggle",
		get = function(W) return W.db.tipsOn ~= false end },
	{ key = "showDriverNotes", sec = "riding", adv = false, kind = "toggle",
		get = function(W) return W.db.showDriverNotes ~= false end },
	{ key = "heardSellers", sec = "riding", adv = false, kind = "toggle",
		get = function(W) return W.db.heardSellers == true end },
	{ key = "thankSellers", sec = "riding", adv = false, kind = "toggle", -- on by default
		get = function(W) return W.db.thankSellers ~= false end },
	{ key = "acceptSeller", sec = "riding", adv = false, kind = "toggle", -- OFF by default
		get = function(W) return W.db.acceptSeller == true end },
	{ key = "eatsOff", sec = "riding", adv = false, kind = "toggle", -- (2.6.0) Wuber Eats: on/off, on by default
		get = function(W) return W.db.eatsOff ~= true end },
	{ key = "eatsOffers", sec = "riding", adv = false, kind = "toggle", -- (2.7.7) Food and water offers, on by default (not for Mages)
		get = function(W) return W.db.eatsOffers ~= false end },
	{ key = "eatsMark", sec = "riding", adv = false, kind = "toggle", -- (2.7.7) Show when Mages are delivering, on by default (not for Mages)
		get = function(W) return W.db.eatsMark ~= false end },
	-- (2.7.0) Stowaways (on by default), its Open button, and Easy pickups
	{ key = "stowOff", sec = "riding", adv = false, kind = "toggle",
		get = function(W) return W.db.stowOff ~= true end },
	{ key = "stowOpen", sec = "riding", adv = false,
		skip = "action button: opens the Stowaways shelf, no saved setting (clicked in tests/probes2/b20_settings_probes_test.lua)" },
	{ key = "stowEasy", sec = "riding", adv = false, kind = "toggle",
		get = function(W) return W.db.stowEasy == true end },
	{ key = "flightOffers", sec = "riding", adv = false, kind = "toggle",
		get = function(W) return W.db.birdTip ~= false and W.db.flightOffers ~= false end },
	-- (2.6.0) the favourite driver online toast
	{ key = "flightMapCard", sec = "riding", adv = false, kind = "toggle",
		get = function(W) return W.db.flightMapCard ~= false end },
	{ key = "favOnline", sec = "riding", adv = false, kind = "toggle",
		get = function(W) return W.db.favOnline ~= false end },
	-- (2.6.0) the weekly recap pop-up (tests/look260/weekly_recap_test.lua clicks it too)
	{ key = "weeklyRecap", sec = "riding", adv = false, kind = "toggle",
		get = function(W) return W.db.weeklyRecap ~= false end },
	-- (2.8.0) the small update card after an update (tests/v24/f3_j_timecard_test.lua clicks it too)
	{ key = "newsCard", sec = "riding", adv = false, kind = "toggle",
		get = function(W) return W.db.newsCard == true end },
	-- (2.6.3 05a) "For you" suggestions on Ride home
	{ key = "suggestions", sec = "riding", adv = false, kind = "toggle",
		get = function(W) return W.db.suggestions ~= false end },
	-- (2.9.5) "Only when I open it" (off by default)
	{ key = "onlyWhenOpened", sec = "riding", adv = false, kind = "toggle",
		get = function(W) return W.db.onlyWhenOpened == true end },
	-- the "Next stop" card's own switch
	{ key = "nextStop", sec = "riding", adv = false, kind = "toggle",
		get = function(W) return W.db.nextStop ~= false end },
	-- (2.8.1) the Sort and Open now chips over Ride home's driver list (off by default)
	{ key = "listButtons", sec = "riding", adv = false, kind = "toggle",
		get = function(W) return W.db.listButtons == true end },
	{ key = "coach", sec = "riding", adv = false,
		skip = "action button: starts coach tip replay, no saved setting" },
	{ key = "hidden", sec = "riding", adv = false,
		skip = "action button: clears hidden drivers list; only active when drivers are hidden" },

	-- Riding (Advanced)
	{ key = "groupShare", sec = "riding", adv = true, kind = "toggle",
		get = function(W) return W.db.groupShare ~= false end },
	{ key = "clickersBoard", sec = "riding", adv = true, kind = "toggle",
		get = function(W) return W.db.clickersBoard ~= false end },
	{ key = "autoAccept", sec = "riding", adv = true, kind = "toggle",
		get = function(W) return W.db.autoAccept ~= false end },
	{ key = "autoLeave", sec = "riding", adv = true, kind = "toggle",
		get = function(W) return W.db.autoLeave ~= false end },
	{ key = "thankWhisper", sec = "riding", adv = true, kind = "toggle",
		get = function(W) return W.db.thankWhisper ~= false end },
	{ key = "thankText", sec = "riding", adv = true, kind = "field", alt = "Cheers, {driver}!",
		get = function(W) return W.db.thankText or "" end },
	{ key = "thankReset", sec = "riding", adv = true, kind = "button",
		skip = "action button: resets thank-you message to default" },
	{ key = "timeValue", sec = "riding", adv = true, kind = "slider", alt = 250000,
		get = function(W) return W.db.timeValue or 100000 end,
		shown = function(ctl) return ctl.value end,
		label = function(ctl) return ctl.label:GetText() end },
	{ key = "bookMaxGold", sec = "riding", adv = false, kind = "slider", alt = 15,
		get = function(W) return W.db.bookMaxGold or 10 end,
		shown = function(ctl) return ctl.value end,
		label = function(ctl) return ctl.label:GetText() end },

	-- Driving (Simple)
	{ key = "drive.autoInvite", sec = "driving", adv = false, kind = "toggle",
		get = function(W) return W.Drive.opts().autoInvite == true end },
	{ key = "advertOnline", sec = "driving", adv = false, kind = "toggle",
		get = function(W) return W.db.advertOnline ~= false end },
	{ key = "badges", sec = "driving", adv = false, kind = "badges",
		get = function(W) local ch = W.Char(); return ch and ch.badge or "" end },
	{ key = "drive.guildHouse", sec = "driving", adv = false, kind = "toggle", -- (2.8.2) off by default
		get = function(W) return W.Drive.opts().guildHouse == true end },
	{ key = "drive.resetEarnings", sec = "driving", adv = false, kind = "button",
		skip = "action button: opens confirm step and zeroes earnings totals on Reset (tested in tests/drive/reset_earnings_test.lua)" },
	{ key = "drive.key", sec = "driving", adv = false, kind = "key",
		get = function(W) local b = W.db.drive and W.db.drive.button; return b and b.key or nil end },
	{ key = "ridersWaiting", sec = "driving", adv = false, kind = "toggle",
		get = function(W) return W.db.ridersWaiting ~= false end },
	-- (2.8.2) Alerts in battlegrounds, off by default
	{ key = "bgAlerts", sec = "driving", adv = false, kind = "toggle",
		get = function(W) return W.db.bgAlerts == true end },

	-- Driving (Advanced)
	{ key = "drive.autoPublic", sec = "driving", adv = true, kind = "toggle", confirm = "Yes",
		get = function(W) return W.Drive.opts().autoPublic == true end },
	{ key = "starter", sec = "driving", adv = true, kind = "toggle",
		get = function(W) local ch = W.Char(); return ch and ch.starter ~= false end },
	-- (driver list C) the note box is per character; the notes switch clears W.db.showDriverNotes when on
	{ key = "driverNote", sec = "driving", adv = true, kind = "field", alt = "Back at nine",
		get = function(W) local ch = W.Char(); return ch and ch.driverNote or "" end },
	{ key = "groupFinder", sec = "driving", adv = true, kind = "toggle",
		everyLoad = function(W) dofile(T.dir .. "/lib/group_finder_on.lua")(W) end, -- (2.9.13) the released files have no such row
		get = function(W) return W.db.groupFinder == true end },
	{ key = "drive.maxGroup", sec = "driving", adv = true, kind = "slider", alt = 10,
		get = function(W)
			local o = W.Drive.opts()
			if o.oneAtATime == true then return 1 end
			local v = tonumber(o.maxGroup) or 0
			return v < 3 and 2 or math.min(40, math.floor(v))
		end,
		shown = function(ctl) return ctl.value end,
		label = function(ctl) return ctl.label:GetText() end },
	{ key = "drive.takeNextRider", sec = "driving", adv = true, kind = "toggle",
		get = function(W) return W.Drive.Opt("takeNextRider") == true end },
	{ key = "drive.takeTurns", sec = "driving", adv = true, kind = "toggle",
		get = function(W) return W.Drive.Opt("takeTurns") == true end },
	{ key = "drive.wuberHourAuto", sec = "driving", adv = true, kind = "toggle",
		get = function(W) local ch = W.Char(); return (ch and ch.wuberHourAuto == true) or W.Drive.WuberHourOptedIn() == true end },
	{ key = "drive.autoReply", sec = "driving", adv = true, kind = "toggle",
		get = function(W) return W.Drive.opts().autoReply == true end },
	{ key = "drive.answerPortals", sec = "driving", adv = true, kind = "toggle",
		get = function(W) return W.Drive.opts().answerPortals ~= false end },
	{ key = "drive.skipLowOffers", sec = "driving", adv = true, kind = "toggle",
		get = function(W) return W.Drive.opts().skipLowOffers ~= false end },
	-- (accept lower price) usable only with the skip switch off, so the probe turns it off first
	{ key = "drive.lowestPrice", sec = "driving", adv = true, kind = "field", alt = "70s",
		prep = function(W) W.Drive.SetOpt("skipLowOffers", false) end,
		get = function(W)
			local v = tonumber(W.Char().lowestPrice)
			return (v and v > 0) and W.Money(v) or ""
		end },
	{ key = "drive.regularsAfter", sec = "driving", adv = true, kind = "field", alt = "7",
		get = function(W) local r = W.Char().regulars; return r and r.after and tostring(r.after) or "" end },
	{ key = "drive.regularsOff", sec = "driving", adv = true, kind = "field", alt = "15",
		get = function(W) local r = W.Char().regulars; return r and r.off and tostring(r.off) or "" end },
	{ key = "drive.autoPause", sec = "driving", adv = true, kind = "toggle",
		get = function(W) return W.Drive.opts().autoPause ~= false end },
	{ key = "drive.clickersOffline", sec = "driving", adv = true, kind = "toggle",
		get = function(W) return W.Drive.Opt("clickersOffline") == true end },
	{ key = "drive.crewOnCall", sec = "driving", adv = true, kind = "toggle",
		prep = function(W)
			W.Drive.char().crew = { { name = "Bea", role = "lock", app = false }, { name = "Cal", role = "lock", app = false } }
			W.Fire("DRIVE_CREW")
		end,
		get = function(W) return W.Drive.Opt("crewOnCall") == true end },
	{ key = "drive.allowScrollHop", sec = "driving", adv = true, optional = true,
		skip = "hidden while W.SCROLL_HOP_ON is false" },
	{ key = "drive.scrollHopFee", sec = "driving", adv = true, optional = true,
		skip = "hidden while W.SCROLL_HOP_ON is false" },
	{ key = "drive.scrollProtection", sec = "driving", adv = true, kind = "toggle",
		get = function(W) return W.Drive.Opt("scrollProtection") ~= false end },
	{ key = "drive.lineTest", sec = "driving", adv = true,
		skip = "dry run: the typed line is kept for this window only and nothing is sent or saved" },
	{ key = "drive.lineTestSource", sec = "driving", adv = true,
		skip = "dry run: the source choice is kept for this window only and nothing is sent or saved" },
	{ key = "drive.watchChannels", sec = "driving", adv = true, kind = "field", alt = "trade world",
		get = function(W)
			local v = W.Drive.opts().watchChannels
			return type(v) == "table" and table.concat(v, " ") or tostring(v or "")
		end },
	{ key = "drive.adChannels", sec = "driving", adv = true, kind = "field", alt = "services trade",
		get = function(W)
			local v = W.Drive.opts().adChannels
			return type(v) == "table" and table.concat(v, " ") or tostring(v or "")
		end },
	{ key = "drive.keywords", sec = "driving", adv = true, kind = "field", alt = "summon taxi",
		get = function(W)
			local v = W.Drive.opts().keywords
			return type(v) == "table" and table.concat(v, " ") or tostring(v or "")
		end },
	{ key = "drive.whisperMode", sec = "driving", adv = true, kind = "segmented", alt = "box",
		get = function(W) return W.Drive.opts().whisperMode or "auto" end },
	{ key = "drive.acceptUnder", sec = "driving", adv = true, kind = "toggle",
		get = function(W) return W.Drive.opts().acceptUnder == true end },
	{ key = "drive.kickAfter", sec = "driving", adv = true, kind = "segmented", alt = "now",
		get = function(W)
			local o = W.Drive.opts()
			if o.kickAfter == false then return "off" end
			return o.kickNow == true and "now" or "full"
		end },
	{ key = "drive.leavers", sec = "driving", adv = true, kind = "segmented", alt = "off",
		get = function(W)
			local o = W.Drive.opts()
			if o.autoBlock ~= true then return "off" end
			return o.tellBlocked == true and "tell" or "quiet"
		end },
	{ key = "drive.busyWhisper", sec = "driving", adv = true, kind = "segmented", alt = "none",
		get = function(W) return W.Drive.WhisperChoice("busyWhisper") end },
	{ key = "drive.mailWhisper", sec = "driving", adv = true, kind = "segmented", alt = "wuber",
		get = function(W) return W.Drive.WhisperChoice("mailWhisper") end },
	{ key = "drive.lowShards", sec = "driving", adv = true, kind = "slider", alt = 6,
		get = function(W) return W.Drive.opts().lowShards or 3 end,
		shown = function(ctl) return ctl.value end,
		label = function(ctl) return ctl.label:GetText() end },
	{ key = "drive.ritual", sec = "driving", adv = true, kind = "field", alt = "Ritual of Summoning",
		get = function(W) return tostring(W.Drive.opts().ritual or "") end },
	{ key = "drive.adEvery", sec = "driving", adv = true, kind = "slider", alt = 30,
		get = function(W) return W.Drive.opts().adEvery or 15 end,
		shown = function(ctl) return ctl.value end,
		label = function(ctl) return ctl.label:GetText() end },
	{ key = "drive.scale", sec = "driving", adv = true, kind = "slider", alt = 1.5, tol = 0.01,
		get = function(W) return W.Drive.Scale() end,
		shown = function(ctl) return ctl.value end,
		label = function(ctl) return ctl.label:GetText() end },
	{ key = "drive.fit", sec = "driving", adv = true,
		skip = "action button: resets Big button size to Fit" },
	-- (2.9.0) the driving window's own size, by name, and its Reset
	{ key = "drive.miniSize", sec = "driving", adv = true, kind = "segmented", alt = "large",
		get = function(W) return W.UI.DriveSizeChoice() end },
	{ key = "drive.miniSizeReset", sec = "driving", adv = true,
		skip = "action button: puts the driving window size back to Medium, with Undo (clicked in tests/size/size_card_test.lua)" },
	{ key = "drive.locked", sec = "driving", adv = true, kind = "toggle",
		get = function(W) return W.db.drive.button.locked == true end },
	{ key = "drive.resetPos", sec = "driving", adv = true,
		skip = "action button: resets Big button position" },
	{ key = "drive.youDecide", sec = "driving", adv = true,
		skip = "action button: shows the You Drive, You Decide setup again, no saved setting (clicked in tests/youdecide/you_decide_test.lua)" },
	{ key = "drive.onScreen", sec = "driving", adv = true, kind = "segmented", alt = "always",
		get = function(W)
			local b = W.db.drive.button
			if b.shown == false then return "wuber" end
			return b.keepClosed == true and "always" or "waiting"
		end },
	{ key = "drive.bell", sec = "driving", adv = true,
		skip = "needs a second account: BellSet sends hello to the alert character" },
	{ key = "drive.bellTest", sec = "driving", adv = true,
		skip = "needs a second account: BellTest sends a test alert to the alert character" },
	{ key = "drive.bellForget", sec = "driving", adv = true,
		skip = "needs a second account: clears alert character's learned drivers" },
	{ key = "drive.alertWindow", sec = "driving", adv = true, kind = "toggle",
		get = function(W) return W.Drive.AlertWindow() == true end },
	{ key = "drive.showPass", sec = "driving", adv = true, kind = "toggle",
		get = function(W) return W.Drive.opts().showPass == true end },
	{ key = "drive.watchPublic", sec = "driving", adv = true, kind = "toggle",
		get = function(W) return W.Drive.Opt("watchPublic") == true end },
	{ key = "drive.awayGuard", sec = "driving", adv = true, kind = "toggle",
		get = function(W) return W.Drive.Opt("awayGuard") == true end },
	{ key = "drive.autoAccept", sec = "driving", adv = true, kind = "toggle",
		get = function(W) return W.Drive.Opt("autoAccept") == true end },
	{ key = "drive.autoTrade", sec = "driving", adv = true, kind = "toggle",
		get = function(W) return W.Drive.Opt("autoTrade") == true end },
	{ key = "drive.remindPay", sec = "driving", adv = true, kind = "toggle",
		get = function(W) return W.Drive.Opt("remindPay") == true end },
	{ key = "drive.needShards", sec = "driving", adv = true, kind = "toggle",
		get = function(W) return W.Drive.Opt("needShards") == true end },
	{ key = "drive.raidsum", sec = "driving", adv = true, kind = "toggle",
		get = function(W) return W.Drive.Opt("raidsum") == true end },
	{ key = "drive.raidclick", sec = "driving", adv = true, kind = "toggle",
		get = function(W) return W.Drive.Opt("raidclick") == true end },
	{ key = "drive.summonCallout", sec = "driving", adv = true, kind = "toggle",
		get = function(W) return W.Drive.Opt("summonCallout") == true end },
	{ key = "drive.watchBounty", sec = "driving", adv = true, kind = "toggle",
		get = function(W) return W.Drive.Opt("watchBounty") == true end },
	{ key = "drive.shareNotes", sec = "driving", adv = true, kind = "toggle",
		get = function(W) return W.Drive.Opt("shareNotes") == true end },

	-- Map (Simple + Pioneer Advanced)
	{ key = "mapPins", sec = "map", adv = false, kind = "toggle",
		get = function(W) return W.db.mapPins ~= false end },
	{ key = "minimap", sec = "map", adv = false, kind = "toggle",
		get = function(W) return not W.db.minimapHidden end },
	{ key = "myEmblem", sec = "map", adv = true, optional = true,
		skip = "Pioneer-only: only built when W.Emblem.Mine() is true" },

	-- Sound and effects (Simple)
	{ key = "sound", sec = "sound", adv = false, kind = "toggle",
		get = function(W) return W.db.sound ~= false end },
	{ key = "soundMaster", sec = "sound", adv = false, kind = "toggle",
		get = function(W) return W.db.soundMaster == true end },
	{ key = "soundPack", sec = "sound", adv = false, kind = "segmented", alt = "calm",
		get = function(W) return W.db.soundPack or "game" end },
	{ key = "driverSounds", sec = "sound", adv = false, kind = "segmented", alt = "fares",
		get = function(W) return W.db.driverSounds or "all" end },
	{ key = "leadSound", sec = "sound", adv = false, kind = "toggle",
		get = function(W) return W.db.leadSound ~= false end },
	{ key = "fx", sec = "sound", adv = false, kind = "segmented", alt = "light",
		get = function(W) return W.db.fx or "full" end },
	{ key = "reduceMotion", sec = "sound", adv = false, kind = "toggle",
		get = function(W) return W.db.reduceMotion == true end },
	{ key = "plates", sec = "sound", adv = false, kind = "toggle",
		get = function(W) return W.db.plates ~= false and W.db.emblems ~= false end },
	{ key = "xmasHat", sec = "sound", adv = false, kind = "toggle",
		get = function(W) return W.db.xmasHat ~= false end },
	{ key = "ballerShades", sec = "riding", adv = false, kind = "toggle",
		get = function(W) return W.db.ballerShades ~= false end },
	{ key = "ballerOthers", sec = "riding", adv = false, kind = "toggle",
		get = function(W) return W.db.ballerOthers ~= false end },
	{ key = "glowMine", sec = "riding", adv = false, kind = "toggle", -- (2.9.0) GLOW UP
		get = function(W) return W.db.glowMine ~= false end },
	{ key = "glowOthers", sec = "riding", adv = false, kind = "toggle",
		get = function(W) return W.db.glowOthers ~= false end },
	{ key = "nameplates", sec = "sound", adv = false,
		skip = "game CVar button: turns on WoW friendly nameplates CVar, not a Wuber saved setting" },

	-- This window (Simple)
	{ key = "advanced", sec = "window", adv = false, kind = "toggle",
		get = function(W) return W.Advanced() == true end },
	-- (2.7.1) Streaming: hide names, off by default
	{ key = "streamHide", sec = "window", adv = false, kind = "toggle",
		get = function(W) return W.db.streamHide == true end },
	-- (2.7.2) Streaming: login cover marker, off by default
	{ key = "streamMark", sec = "window", adv = false, kind = "toggle",
		get = function(W) return W.db.streamMark == true end },
	{ key = "fxWindow", sec = "window", adv = false, kind = "segmented", alt = "light",
		get = function(W) return W.db.fx or "full" end },
	{ key = "scale", sec = "window", adv = false, kind = "slider", alt = 1.25, tol = 0.01,
		get = function(W) return W.db.scale or 1 end,
		shown = function(ctl) return ctl.value end,
		label = function(ctl) return ctl.label:GetText() end },
	-- (2.9.0) the window's size by name (Small is a size every screen has room for)
	{ key = "sizeChoice", sec = "window", adv = false, kind = "segmented", alt = "small",
		get = function(W) return W.UI.SizeChoice() end },
	{ key = "resetPos", sec = "window", adv = false,
		skip = "action button: resets window position and size" },
	{ key = "winHeight", sec = "window", adv = false, kind = "segmented", alt = "tall",
		get = function(W) return W.db.winHeight == "tall" and "tall" or "normal" end },
	{ key = "theme", sec = "window", adv = false, kind = "segmented", alt = "daylight",
		get = function(W) return W.db.theme or "classic" end },
	-- (2.9.0 Living Themes) the Living skins rows under Theme (UI/Settings/ThemePicker.lua)
	{ key = "colorblind", sec = "window", adv = false, kind = "toggle",
		get = function(W) return W.db.colorblind == true end },
	-- (made the first time its row shows, so it is there once the page has been seen)
	{ key = "particleIntensity", sec = "window", adv = false, kind = "segmented", alt = "low", optional = true,
		get = function(W) return W.db.particleIntensity or "medium" end },
	-- (2.9.1) Glass slider: shown only under a living skin, 0 to 40 percent
	{ key = "glass", sec = "window", adv = false, kind = "slider", alt = 30, tol = 0.01,
		prep = function(W) if W.Theme and W.Theme.SetTheme then W.Theme.SetTheme("arcane_plasma") end end,
		get = function(W) return W.Theme and W.Theme.GlassSetting and W.Theme.GlassSetting() or 20 end,
		shown = function(ctl) return ctl.value end,
		label = function(ctl) return ctl.label:GetText() end },
	{ key = "themeTestBtn", sec = "window", adv = false,
		skip = "action button: plays the 20 second effects showcase, no saved setting (clicked in tests/probes2/b20_settings_probes_test.lua)" },
	{ key = "realmTypeBtn", sec = "window", adv = false,
		skip = "opens realm type picker when unknown or player-chosen (probed in b20_settings_probes_test.lua)" },
	{ key = "check", sec = "window", adv = false,
		skip = "action button: runs Check my game diagnostics, no saved setting" },

	-- This window (Advanced)
	{ key = "foldWide", sec = "window", adv = true, kind = "segmented", alt = "narrow",
		get = function(W)
			return (type(W.db.fold) == "table" and W.db.fold.narrow == true) and "narrow" or "auto"
		end },
	{ key = "foldReset", sec = "window", adv = true,
		skip = "action button: resets per-page wide/narrow choices" },
}

local BODIES = {}
for _, p in ipairs(PROBES) do
	if not p.skip then BODIES[p.key] = p end
end
if not T then return BODIES end

local test, eq, ok = T.test, T.eq, T.ok
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)
local Eff = dofile(T.dir .. "/buttons/effects.lua")

local function openSection(ctx, sec, adv)
	local W = ctx.W
	if adv ~= nil then W.SetAdvanced(adv and true or false) end
	if not W.UI.state or not W.UI.state.win or not W.UI.state.win:IsShown() then
		W.UI.Toggle(true)
		ctx.w:advance(1)
	end
	W.UI.OpenSettings(sec)
	ctx.w:advance(1)
	return W.UI.settings
end

local function closeOpenPopup(c, W)
	local which = W.Drive and W.Drive.PUBLIC_POPUP
	if which and c.popups and c.popups[which] then
		local dlg = c.env.StaticPopupDialogs and c.env.StaticPopupDialogs[which]
		c.popups[which] = nil
		if dlg and dlg.OnAccept then dlg.OnAccept() end
		return true
	end
	return false
end

local function closeTo(a, b, tol)
	if tol then return math.abs((tonumber(a) or 0) - (tonumber(b) or 0)) <= tol end
	return a == b
end

local function probeOne(p)
	local ctx = Lib.newWorld()
	if p.everyLoad then p.everyLoad(ctx.W) end -- (called again after the /reload)
	if p.prep then p.prep(ctx.W) end
	local w, c, W = ctx.w, ctx.c, ctx.W
	local st = openSection(ctx, p.sec, p.adv)
	local saved0 = p.get(W)

	local function getCtl(s)
		if p.kind == "badges" then return s.badges and s.badges[1] end
		return s.controls[p.key]
	end

	local ctl = getCtl(st)
	ok(ctl ~= nil, p.key .. ": control exists on " .. p.sec .. " (adv=" .. tostring(p.adv) .. ")")

	if p.kind == "toggle" then
		c:scrollIntoView(ctl)
		local beforeOn = ctl.on
		eq(beforeOn, saved0, p.key .. ": initial shown state matches saved")
		c:clickOn(ctl)
		w:advance(0.6)
		if p.confirm then
			ok(closeOpenPopup(c, W), p.key .. ": confirmation popup appeared and Yes was clicked")
			w:advance(0.6)
		end
		local saved1 = p.get(W)
		eq(saved1, not saved0, p.key .. ": (a) saved value changed")
		eq(ctl.on, saved1, p.key .. ": (b) row on screen shows new state")

		c = w:reload(c)
		ctx.c, ctx.W = c, c.W
		W = c.W
		if p.everyLoad then p.everyLoad(W) end
		local advArg = p.adv
		if p.key == "advanced" then advArg = nil end
		st = openSection(ctx, p.sec, advArg)
		ctl = getCtl(st)
		eq(p.get(W), saved1, p.key .. ": (c) saved value kept after reload")
		eq(ctl.on, saved1, p.key .. ": (c) shown state kept after reload")

		c:scrollIntoView(ctl)
		c:clickOn(ctl)
		w:advance(0.6)
		if p.confirm and p.get(W) ~= saved0 then closeOpenPopup(c, W) w:advance(0.6) end
		eq(p.get(W), saved0, p.key .. ": (d) saved value restored")
		eq(ctl.on, saved0, p.key .. ": (d) shown state restored")

	elseif p.kind == "slider" then
		c:scrollIntoView(ctl)
		ok(closeTo(p.shown(ctl), saved0, p.tol), p.key .. ": initial shown value matches saved")
		c:clickOn(ctl)
		ctl:SetValue(p.alt)
		w:advance(0.6)
		local saved1 = p.get(W)
		ok(closeTo(saved1, p.alt, p.tol), p.key .. ": (a) saved value changed to " .. tostring(p.alt) .. " (got " .. tostring(saved1) .. ")")
		ok(closeTo(p.shown(ctl), p.alt, p.tol), p.key .. ": (b) slider shows new value")

		c = w:reload(c)
		ctx.c, ctx.W = c, c.W
		W = c.W
		st = openSection(ctx, p.sec, p.adv)
		ctl = getCtl(st)
		ok(closeTo(p.get(W), p.alt, p.tol), p.key .. ": (c) saved value kept after reload")
		ok(closeTo(p.shown(ctl), p.alt, p.tol), p.key .. ": (c) shown value kept after reload")

		c:scrollIntoView(ctl)
		c:clickOn(ctl)
		ctl:SetValue(saved0)
		w:advance(0.6)
		ok(closeTo(p.get(W), saved0, p.tol), p.key .. ": (d) saved value restored")
		ok(closeTo(p.shown(ctl), saved0, p.tol), p.key .. ": (d) shown value restored")

	elseif p.kind == "field" then
		c:scrollIntoView(ctl.edit)
		eq(ctl:Text(), saved0, p.key .. ": initial field text matches saved")
		c:clickOn(ctl.edit)
		ctl.edit:SetFocus()
		ctl.edit:SetText(p.alt)
		ctl.edit:ClearFocus()
		w:advance(0.3)
		local saved1 = p.get(W)
		eq(saved1, p.alt, p.key .. ": (a) saved value changed")
		eq(ctl:Text(), p.alt, p.key .. ": (b) field shows new text")

		c = w:reload(c)
		ctx.c, ctx.W = c, c.W
		W = c.W
		st = openSection(ctx, p.sec, p.adv)
		ctl = getCtl(st)
		eq(p.get(W), p.alt, p.key .. ": (c) saved value kept after reload")
		eq(ctl:Text(), p.alt, p.key .. ": (c) field text kept after reload")

		c:scrollIntoView(ctl.edit)
		c:clickOn(ctl.edit)
		ctl.edit:SetFocus()
		ctl.edit:SetText(saved0)
		ctl.edit:ClearFocus()
		w:advance(0.3)
		eq(p.get(W), saved0, p.key .. ": (d) saved value restored")
		eq(ctl:Text(), saved0, p.key .. ": (d) field text restored")

	elseif p.kind == "segmented" then
		local origBtn, altBtn
		for _, b in ipairs(ctl.buttons) do
			if b.value == saved0 then origBtn = b end
			if b.value == p.alt then altBtn = b end
		end
		ok(origBtn and altBtn, p.key .. ": found original and alt segment buttons")
		eq(ctl.value, saved0, p.key .. ": initial segmented value matches saved")
		c:scrollIntoView(altBtn)
		c:clickOn(altBtn)
		w:advance(0.3)
		eq(p.get(W), p.alt, p.key .. ": (a) saved value changed")
		eq(ctl.value, p.alt, p.key .. ": (b) segmented shows new value")
		ok(altBtn.chosen and altBtn.chosen.parts and altBtn.chosen.parts[1]:IsShown(), p.key .. ": (b) new segment is lit")

		c = w:reload(c)
		ctx.c, ctx.W = c, c.W
		W = c.W
		st = openSection(ctx, p.sec, p.adv)
		ctl = getCtl(st)
		eq(p.get(W), p.alt, p.key .. ": (c) saved value kept after reload")
		eq(ctl.value, p.alt, p.key .. ": (c) segmented value kept after reload")

		local restoreBtn
		for _, b in ipairs(ctl.buttons) do if b.value == saved0 then restoreBtn = b end end
		c:scrollIntoView(restoreBtn)
		c:clickOn(restoreBtn)
		w:advance(0.3)
		eq(p.get(W), saved0, p.key .. ": (d) saved value restored")
		eq(ctl.value, saved0, p.key .. ": (d) segmented value restored")

	elseif p.kind == "badges" then
		local origBtn, altBtn
		for _, b in ipairs(st.badges) do
			if b.chosen then origBtn = b end
			if not b.chosen and not b.founder and b.id ~= "" and not altBtn then altBtn = b end
		end
		ok(origBtn and altBtn, "badges: found original and alt badge buttons")
		c:scrollIntoView(altBtn)
		c:clickOn(altBtn)
		w:advance(0.4)
		eq(p.get(W), altBtn.id, "badges: (a) saved badge changed")
		ok(altBtn.ring:IsShown(), "badges: (b) picked badge ring is shown")
		eq(st.badgeName:GetText(), altBtn.badgeName, "badges: (b) badge name updated")

		c = w:reload(c)
		ctx.c, ctx.W = c, c.W
		W = c.W
		st = openSection(ctx, p.sec, p.adv)
		eq(p.get(W), altBtn.id, "badges: (c) saved badge kept after reload")
		local reloadedAlt
		for _, b in ipairs(st.badges) do if b.id == altBtn.id then reloadedAlt = b end end
		ok(reloadedAlt and reloadedAlt.ring:IsShown(), "badges: (c) badge ring kept after reload")

		local restoreBtn
		for _, b in ipairs(st.badges) do if b.id == origBtn.id then restoreBtn = b end end
		c:scrollIntoView(restoreBtn)
		c:clickOn(restoreBtn)
		w:advance(0.4)
		eq(p.get(W), origBtn.founder and "" or origBtn.id, "badges: (d) saved badge restored")

	elseif p.kind == "key" then
		c:scrollIntoView(ctl)
		eq(st.keyRow.desc:GetText(), "None set", "drive.key: initial desc is None set")
		c:clickOn(ctl)
		ok(st.capturing == true, "drive.key: Set button starts key capture")
		-- Find the capture frame (child of st.keyRow with OnKeyDown)
		local cap
		for _, ch in ipairs({ st.keyRow:GetChildren() }) do
			if ch:GetScript("OnKeyDown") then cap = ch break end
		end
		ok(cap ~= nil, "drive.key: capture frame found")
		cap:GetScript("OnKeyDown")(cap, "F9")
		w:advance(0.3)
		eq(p.get(W), "F9", "drive.key: (a) saved key changed to F9")
		eq(st.keyRow.desc:GetText(), "On F9", "drive.key: (b) row desc shows On F9")

		c = w:reload(c)
		ctx.c, ctx.W = c, c.W
		W = c.W
		st = openSection(ctx, p.sec, p.adv)
		eq(p.get(W), "F9", "drive.key: (c) saved key kept after reload")
		eq(st.keyRow.desc:GetText(), "On F9", "drive.key: (c) row desc kept after reload")

		local clearBtn
		for _, ch in ipairs({ st.keyRow:GetChildren() }) do
			if ch.label and ch.label.GetText and ch.label:GetText() == "Clear" then clearBtn = ch break end
		end
		ok(clearBtn ~= nil, "drive.key: Clear button found")
		c:scrollIntoView(clearBtn)
		c:clickOn(clearBtn)
		w:advance(0.3)
		eq(p.get(W), nil, "drive.key: (d) saved key cleared")
		eq(st.keyRow.desc:GetText(), "None set", "drive.key: (d) row desc restored to None set")
	end

	eq(#w.errors, 0, p.key .. ": no Lua errors (" .. table.concat(w.errors, "; ") .. ")")
end

for _, row in ipairs(Eff.settings) do
	if row.probe == "b2" and not row.skip and not row.infoOnly then
		local body = BODIES[row.key]
		if body then
			test("settings probe: " .. row.key .. " (saved, shown, reload, restore)", function()
				probeOne(body)
			end)
		end
	end
end
