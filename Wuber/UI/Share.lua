-- Module: UI.Share
-- Purpose: the share pills (flex, wrapped, cut): a page registers its pill and the line it shares;
--   the secure WuberShareButton (UI.Secure) docks over the visible one and posts it to party/raid
--   on the player's click.
-- API: UI.Share, UI.Share.InGuild, UI.Share.Register, UI.Share.Target, UI.Share.Sync, UI.Share.State, UI.Share.Macro,
--   UI.Share.Shared, UI.Share.Hears
-- Internals: Mod.pills, Mod.Drawn, Mod.Line (UI.Secure: a click on a stuck invisible button, UI.SlotButtons), Mod.wanted (the pill clicked last)
-- Uses: UI.Kit, UI.Secure
-- Later: (none)
-- Events: listens (none); fires (none)
-- Standalone: no
-- Test: tests/ui/share_test.lua
-- From: new in Wuber 2.3.0
--
-- How a page uses it:
--   UI.Share.Register(pill, textFn, opts)
--     pill: a T.Pill in the page's primary pane (never the side pane); textFn() -> the line to
--     share now, or nil when there is nothing to share (not arrived yet, already shared: the
--     page keeps its own limits - flex once per ride, wrapped once per 60 s, cut once per card);
--     opts.label: the pill's words (default "Share"); opts.guild: true to prefer guild chat ("/g ")
--     when in a guild; opts.onShared(line): after a post (opts may also be just that function).
--   UI.Share owns the pill's visibility and words from then on (UI.Share.Sync, run by the
--   window's refresh): hidden when not in a group (nor guild when opts.guild) or textFn() gives nil;
--   "Share after combat" (dimmed, no overlay) in combat; else opts.label. The page only places the pill.
--   UI.Share.Target() -> the visible pill the overlay docks on now (UI.Secure), else nil: with two, the one under the mouse.
--   UI.Share.State(pill) -> "ok" | "combat" | "solo" | "none" | nil (not registered).
--   UI.Share.Macro(pill) -> "/p <line>" ("/ra <line>" in a raid), line; nil when the line fails
--     the checks (one line, at most 240 characters, W.SentenceSpam, no links, never the word
--     "gold": "Goldshire" and "Marigold" are fine).
--   UI.Share.Shared(pill, line): the overlay's PostClick (calls opts.onShared, a toast).
--   (3.0.0) The line posted is the one drawn: what textFn() gave when the pill was last synced. When it gives another one in the
--   click, nothing is posted, the player is told and the page draws again. A pill under a sheet or a card (UI.Cover) is no target.
--   A click that reaches the pill itself says why nothing went, unless the page gave the pill a click of its own.
-- Hard rules: the macro text is set only in the secure button's PreClick and emptied in its
-- PostClick (UI.Secure); nothing is posted from code; out of combat only (H1, H6).

local _, W = ...
local Mod = W.Module("UI.Share", { "UI.Kit", "UI.Secure" })
local KitMod = W.Mod("UI.Kit")
local S = KitMod.S
local call = KitMod.call
local inCombat = KitMod.inCombat
local inGroup = KitMod.inGroup
local inRaid = KitMod.inRaid
local macroSafe = KitMod.macroSafe
local setShown = KitMod.setShown
local UI = W.UI

local Share = {}
UI.Share = Share

local MAX_LINE = 240 -- "/ra " + 240 stays well under the macro's 255

-- (text fit, 2.6.0) a share pill is sized where it is built, for its label and "Share after combat" (T.Reserve, in
-- every language), and locked there: Sync below only changes its words, never its size, in a fight or out of one
-- (the secure share overlay lies on it). The old widen for "Share after combat" (HUNT-97, HUNT-129) is gone with it; a
-- pill built in a fight is sized at the fight's end instead (T.ReservePending).

local pills = {} -- in the order they were registered: { pill, textFn, label, onShared, line = the one drawn }
local byPill = {}

local function inGuild()
	local v = type(IsInGuild) == "function" and W.Plain(call(IsInGuild))
	return v == true or v == 1
end

Share.InGuild = inGuild

-- a page's share pill and the function giving its line
function Share.Register(pill, textFn, opts)
	if type(pill) ~= "table" or type(pill.IsVisible) ~= "function" or type(textFn) ~= "function" then return false end
	if type(opts) == "function" then opts = { onShared = opts } end -- (the short form: onShared)
	opts = type(opts) == "table" and opts or {}
	local e = byPill[pill]
	if not e then
		e = { pill = pill }
		pills[#pills + 1] = e
		byPill[pill] = e
		if type(pill.HookScript) == "function" and not W.Mod("UI.Secure").ownScript(pill, "OnClick") then
			pill:HookScript("OnClick", function()
				if inCombat() then return UI.Toast(W.L["Share after combat"], "warn") end
				Mod.wanted = pill
				if UI.SyncSecure then UI.SyncSecure() end
				UI.Toast(W.L["One moment - click again"], "info")
			end)
		end
		W.Mod("UI.Secure").hookPillEnter(pill) -- (3.0.0) of two pills on the screen the one under the mouse gets the overlay
	end
	e.textFn = textFn
	e.label = S(opts.label) or W.L["Share"]
	e.onShared = type(opts.onShared) == "function" and opts.onShared or nil
	e.guild = opts.guild == true
	W.Safe("share", Share.Sync)
	return true
end

-- the line to share, cleaned (nil: nothing to share, or it fails a check)
local function lineOf(e)
	local line = macroSafe(call(e.textFn), MAX_LINE)
	if not line then return nil end
	local low = line:lower()
	if low:find("%f[%a]gold%f[%A]") or low:find("http", 1, true) or low:find("www.", 1, true) or low:find("://", 1, true) then
		return nil
	end
	if type(W.SentenceSpam) == "function" and call(W.SentenceSpam, line) then return nil end
	return line
end

local function state(e)
	if not (inGroup() or (e.guild and inGuild())) then return "solo" end
	if not lineOf(e) then return "none" end
	if inCombat() then return "combat" end
	return "ok"
end

-- Is there anybody to post a line to: a group, or a guild (for a pill registered with guild).
function Share.Hears() return inGroup() or inGuild() end

function Share.State(pill)
	local e = pill and byPill[pill]
	if not e then return nil end
	return state(e)
end

-- Shows, hides and words every registered pill (the window's refresh runs it).
function Share.Sync()
	-- a pill built in a fight is sized at the first sync out of it (T.Reserve keeps it till then)
	if not inCombat() and W.Theme and type(W.Theme.ReservePending) == "function" then W.Theme.ReservePending() end
	for _, e in ipairs(pills) do
		local p = e.pill
		local st = state(e)
		local show = st == "ok" or st == "combat"
		setShown(p, show)
		e.line = show and lineOf(e) or nil
		local words = st == "combat" and W.L["Share after combat"] or e.label
		if show and e.words ~= words then
			e.words = words
			-- only the words change: the pill was sized for both where it was built (T.Reserve)
			if type(p.SetLabel) == "function" then
				p:SetLabel(words)
			elseif p.label and type(p.label.SetText) == "function" then
				p.label:SetText(words)
			end
			if type(p.SetActive) == "function" then p:SetActive(st ~= "combat") else p:SetAlpha(st == "combat" and 0.5 or 1) end
		end
	end
end

-- Of the pills that may post now the one a click is for: the one under the mouse (the upper one where two lie there), else the one
-- clicked last, else the first. Nothing lies over it (a sheet has its own on top of the page's).
local function onePill(fits)
	local first, wanted, under
	local Sec = W.Mod("UI.Secure")
	for _, e in ipairs(pills) do
		local p = e.pill
		if p:IsVisible() and fits(e) and not UI.Covered(p) then
			first = first or p
			if p == Mod.wanted then wanted = p end
			if Sec.mouseOn(p) and (not under or Sec.standsOver(p, under)) then under = p end
		end
	end
	return under or wanted or first
end
local function mayPost(e) return not e.pill.dockHold and state(e) == "ok" end
local function hasLine(e) return e.line ~= nil end
-- the pill the share overlay should sit on now
function Share.Target()
	if inCombat() then return nil end
	return onePill(mayPost)
end
-- the same button in a fight too, when no overlay may be laid
local function drawnPill() return onePill(hasLine) end
Mod.pills, Mod.Drawn = pills, drawnPill
-- the line a pill was drawn with (its last sync): the only one a click posts
function Mod.Line(pill) return byPill[pill] and byPill[pill].line end

-- "/g <line>" (guild when opts.guild), "/p <line>" (party) or "/ra <line>" (raid) for the pill's line now, and the line
function Share.Macro(pill)
	local e = pill and byPill[pill]
	if not e or inCombat() then return nil end
	local prefix
	if e.guild and inGuild() then
		prefix = "/g "
	elseif inGroup() then
		prefix = inRaid() and "/ra " or "/p "
	else
		return nil
	end
	local line = lineOf(e)
	if not line then return nil end
	return prefix .. line, line
end

-- the overlay was clicked and the line went out
function Share.Shared(pill, line)
	local e = pill and byPill[pill]
	if not e then return end
	local toGuild = e.guild and inGuild()
	if e.onShared then W.Safe("share", e.onShared, line) end
	if UI.Toast then
		local msg = toGuild and W.L["Shared with your guild"] or (inRaid() and W.L["Shared with your raid"] or W.L["Shared with your party"])
		UI.Toast(msg, "info")
	end
	Share.Sync()
end
