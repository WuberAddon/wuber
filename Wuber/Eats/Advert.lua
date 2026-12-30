-- Module: Eats.Advert
-- Purpose: Wuber Eats (2.6.0): the Mage's chat advert (Q9 B), only on the Mage's own click on the secure overlay
--   WuberEatsAdvertButton (UI.Secure's advertButton path, which = "eats"). Eats.AdvertPlan builds the macro the way
--   W.AdvertPlan does (the channel order of W.AdvertChannel, never in combat, never in the test addon's test mode, the
--   one 15-minute wait W.AdvertWait shared with the driver advert) but with the Eats line and NOT through W.AdvertPlan's
--   own-text path (W.AdvertOwnText adds the "[Wuber]" tag, which would make a Mage count as a driver). The line is sent
--   in English (never through W.L): "[Wuber Eats] Conjured food & water, up to 6 stacks for {fee}. I come to you. Whisper me." Nothing is
--   ever posted on Delivering: on, on a timer or on an event; no Eats Lua calls SendChatMessage.
-- API: Eats.ADVERT_LINE, Eats.AdvertText, Eats.AdvertPlan, Eats.AdvertClicked
-- Internals: MAX, channelLabel
-- Uses: Eats.Core, Eats.Switch, Eats.Mage
-- Later: UI.Secure (WuberEatsAdvertButton), UI.Eats.Console (console.advert: the pill and Eats.AdvertTarget)
-- Events: listens (none); fires EATS ("advert": the Mage clicked Advertise)
-- Standalone: no
-- Test: tests/eats/advert_test.lua
-- From: new in Wuber 2.6.0
--
local _, W = ...
local Eats = W.Mod("Eats.Core")
local Mod = W.Module("Eats.Advert", { "Eats.Core", "Eats.Switch", "Eats.Mage" })
if not Eats.ENABLED then return end

-- the maintainer's line (4 Dec, E5 B), sent in English: never through W.L (it goes to other players' chat)
Eats.ADVERT_LINE = "[Wuber Eats] Conjured food & water, up to 6 stacks for %s. I come to you. Whisper me."
local MAX = 200 -- bytes at most (as NETK.ADVERT_MAX)

-- Eats.AdvertText() -> the line with this Mage's fee in Wuber's price format ("50s", "2g 50s")
function Eats.AdvertText()
	return (Eats.ADVERT_LINE:format(W.Money(Eats.Fee())))
end

-- Eats.AdvertPlan() -> what a click would post now: { macro = "/2 [Wuber Eats] ...", text, channel, index, base }, or
-- nil and why: "off" (Eats is not on), "signup", "resting" (not delivering), "paused" (delivering, but away or in an instance), "spell"
-- (neither a conjure spell nor conjured goods: nobody can be served), "combat", "test" (the test addon's test mode), "wait" (and the
-- seconds left: one wait for the driver and the Eats advert), "channel" (none joined), "text"
function Eats.AdvertPlan()
	if not Eats.IsOn() then return nil, "off" end
	if not Eats.SignedUp() then return nil, "signup" end
	-- ("I come to you" is posted only by a Mage who does)
	if not Eats.Delivering() then return nil, "resting" end
	if Eats.PauseReason() then return nil, "paused" end
	if not Eats.CanDeliver() then return nil, "spell" end
	if W.InCombat() then return nil, "combat" end
	if type(W.DriverBeacon) == "function" then
		local ok, own = pcall(W.DriverBeacon)
		if ok and type(own) == "table" and own.only then return nil, "test" end -- never in public in test mode
	end
	local wait = type(W.AdvertWait) == "function" and W.AdvertWait() or 0
	if wait > 0 then return nil, "wait", wait end
	if type(W.AdvertChannel) ~= "function" then return nil, "channel" end
	local idx, cname, base = W.AdvertChannel()
	if not idx then return nil, "channel" end
	local text = Eats.AdvertText()
	if text == "" or #text > MAX or text:find("[|\r\n]") then return nil, "text" end
	return { macro = "/" .. idx .. " " .. text, text = text, channel = cname, index = idx, base = base, eats = true }
end

local function channelLabel(plan)
	local c = W.Str(plan and plan.channel) or "chat"
	return ((c:gsub("^%d+%.%s*", ""):match("^([^%-]+)") or c):gsub("%s+$", ""))
end

-- Eats.AdvertClicked([which,] plan): after a click on the overlay (plan: the line it posted, or nil when none went).
-- A line that went out starts the shared 15-minute wait (W.AdvertPosted) and says where.
function Eats.AdvertClicked(a, b)
	local plan = type(a) == "table" and a or b
	if type(plan) == "table" and type(W.AdvertPosted) == "function" then
		W.AdvertPosted(plan)
		local UI = W.UI
		if type(UI) == "table" and type(UI.Toast) == "function" then
			pcall(UI.Toast, W.Lf("Advert posted in %s", channelLabel(plan)), "info")
		end
	end
	W.Fire("EATS", "advert")
end
