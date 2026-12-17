-- Wuber Lab (developer only, never ship): ChanGuard.lua - when the Lab and the Lab Bar may join or leave a chat channel.
-- (17 Dec 2026) The maintainer's main window lost General, Trade and Services while the test addons ran beside Wuber: the
-- Lab's probe asked the game about them by their full names (ChanProbe.lua, fixed there) and the game dropped them from the
-- character's saved channel list. From now on every channel join or leave of a test (the Lab's probes, the Lab Bar's
-- Network test, Auto check and Auto test) goes through here and runs only when:
--   * Wuber's Streaming settings (hide names, login cover marker) are both off: a streaming character is never a test bench;
--   * and, on the live game, the Lab switch is on: /lab chantests on (account-wide, WuberLabDB.chanTests; /lab chantests
--     off). A test or beta client (the portal CVar says so) needs no switch.
-- The same holds for every roster or member-count read (GetChannelRosterInfo, GetNumChannelMembers, DisplayChannelOwner,
-- ListChannelByName): they take the channel pane's row, not the chat number, and asked with a chat number they named a
-- game channel: in the Lab logs of 14 Dec 2026, 12 game channels (Trade, Services, OOC in Mulgore) were dropped 0.2-0.5 s
-- after the Lab's member count of WuberRideH (NetWatch.lua), the same way as the probe's questions of 16 Dec.
-- Only a test channel's name (G.TEST_NAMES) or one of Wuber's own (they all start with "Wuber") is ever joined or left;
-- a name of the game's or the player's (General, Trade, Services, LocalDefense, LookingForGroup, a custom one) never is.
-- Once a login (G.LEFTOVER_AT s) every test channel still in the list is left: the game rejoins a character's saved
-- channels at login, so a test that ended in a crash, a logout or a /reload leaves nothing behind (while the Lab Bar's
-- two-account run is going, its own meeting channels stay: G.busy).
local _, L = ...

local G = {}
L.ChanGuard = G
WuberLabChanGuard = G -- (the Lab Bar's NetTest, NetAuto and NetFull use it too)

-- Test channel names, as lower-case patterns: the Lab Bar's (zzSlot<n>, zzAutoTest, WuberCheckA), the Lab's (WLabF<n>,
-- WuberLabNet) and the ones joined by hand in the channel check of 13 Dec 2026 (WuberSlot<letter>[n], WuberProbe<n>).
G.TEST_NAMES = { "^zzslot%w*$", "^zzautotest$", "^wubercheck%a$", "^wlabf%d+$", "^wuberlabnet$", "^wuberslot%a%d*$",
	"^wuberprobe%d+$" }
G.LEFTOVER_AT = 6

local function gfn(n) return rawget(_G, n) end

local function bare(name)
	if type(name) ~= "string" then return nil end
	local s = name:gsub("^%d+%.%s*", ""):gsub("^%s+", ""):gsub("%s+$", "")
	return s ~= "" and s or nil
end

-- Whether name is a test channel's.
function G.isTest(name)
	local s = bare(name)
	if not s then return false end
	local low = s:lower()
	for _, p in ipairs(G.TEST_NAMES) do
		if low:find(p) then return true end
	end
	return false
end

-- Whether name may be joined or left by a test at all: a test channel's or one of Wuber's own (never the game's or the
-- player's).
function G.mayTouch(name)
	local s = bare(name)
	if not s then return false end
	return G.isTest(s) or s:lower():find("^wuber") ~= nil
end

-- Whether Wuber's Streaming settings are on for this character.
function G.streaming()
	local W = L.W and L.W()
	local db = type(W) == "table" and type(W.db) == "table" and W.db or nil
	return db ~= nil and (db.streamHide == true or db.streamMark == true)
end

-- Whether this is a test or beta client (the portal CVar), where no switch is needed.
function G.testClient()
	local get = gfn("GetCVar")
	if type(get) ~= "function" then return false end
	local ok, portal = pcall(get, "portal")
	portal = ok and type(portal) == "string" and portal:lower() or ""
	return portal:find("test") ~= nil or portal:find("beta") ~= nil
end

function G.switchOn() return type(WuberLabDB) == "table" and WuberLabDB.chanTests == true end

function G.setSwitch(on)
	WuberLabDB = type(WuberLabDB) == "table" and WuberLabDB or {}
	WuberLabDB.chanTests = on and true or nil
end

local told, quietNow = {}, false
local function refuse(what, why)
	if L.Log then L.Log("chan", "guard refused " .. tostring(what) .. ": " .. why) end
	if not told[why] and not quietNow then
		told[why] = true
		if L.Say then L.Say("channel tests are off: " .. why) else print("Wuber Lab: channel tests are off: " .. why) end
	end
	return false
end

-- Whether a test may join or leave channels, or read a roster, now (what: for the log line). False with one line in chat
-- per reason (quiet: a read nobody pressed a button for, the log line only).
function G.allowed(what, quiet)
	quietNow = quiet == true
	local ok = true
	if G.streaming() then ok = refuse(what, "Streaming is on in Wuber's settings on this character")
	elseif not G.testClient() and not G.switchOn() then
		ok = refuse(what, "this is the live game; type /lab chantests on to allow them (/lab chantests off again)")
	end
	quietNow = false
	return ok
end

-- A test's join (fn: JoinTemporaryChannel unless named, e.g. JoinChannelByName; ...: its password). Returns whether sent.
function G.join(name, fn, ...)
	if not G.mayTouch(name) then return refuse("join " .. tostring(name), "not a test channel or one of Wuber's") end
	if not G.allowed("join") then return false end
	local f = fn or gfn("JoinTemporaryChannel") or gfn("JoinChannelByName")
	if type(f) ~= "function" then return false end
	return (pcall(f, bare(name), ...))
end

-- A test's leave. A test channel is always left (that is cleaning up); one of Wuber's own only when tests may run.
function G.leave(name)
	if not G.mayTouch(name) then return refuse("leave " .. tostring(name), "not a test channel or one of Wuber's") end
	if not G.isTest(name) and not G.allowed("leave") then return false end
	local f = gfn("LeaveChannelByName")
	if type(f) ~= "function" then return false end
	return (pcall(f, bare(name)))
end

-- The Lab Bar's two-account run going on this character (its meeting channels stay in the list).
function G.busy()
	local db = rawget(_G, "WuberLabBarDB")
	local auto = type(db) == "table" and db.auto or nil
	return type(auto) == "table" and auto.done ~= true and auto.ended == nil
end

-- Every test channel still in the list is left (a test channel's name only). Returns how many.
function G.cleanup()
	local list = gfn("GetChannelList")
	if type(list) ~= "function" then return 0 end
	local res = { pcall(list) }
	if not res[1] then return 0 end
	local keep = G.busy()
	local n = 0
	for i = 2, #res, 3 do
		local name = type(res[i + 1]) == "string" and res[i + 1] or nil
		if name and G.isTest(name) and not (keep and (name:lower() == "zzautotest" or name:lower():find("^wubercheck"))) then
			if G.leave(name) then n = n + 1 end
		end
	end
	if n > 0 and L.Log then L.Log("chan", "cap leftover test channels left: " .. n) end
	return n
end

if L.OnLogin then L.OnLogin(function() if L.After then L.After(G.LEFTOVER_AT, G.cleanup) end end) end
