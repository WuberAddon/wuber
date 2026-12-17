-- Wuber Lab Bar (developer only, never ship): ChanCheck.lua - the "Channels check" button.
-- One read-only look at the chat channels this client has joined, for the in-game test of the channel rules: the game's own
-- channels (General, Trade, Services or Local Defense) hold the lowest numbers; Wuber's own channel is joined and comes after
-- them; Wuber is not on WuberNet; no test channel (WuberSlot*, WuberProbe*, wuberlab*, ...) is left joined.
-- It asks the game one question only: GetChannelList (the numbers and names it already holds). It never joins, leaves, swaps,
-- probes or sends, and never asks about a channel by name (GetChannelName, roster and member counts name a game channel to the
-- game and have dropped real ones: see ChanGuard.lua). Nothing goes to chat: the answer shows in a small Lab box above the bar
-- and in the Lab log, so it is safe with Wuber's Streaming settings on.
-- WuberLabChanCheck.analyse(list, helpers) is the pure part (tests/lab/lab_channels_check_test.lua).
local _, _ = ...

local C = {}
WuberLabChanCheck = C

local GAME_NAMES = { general = "General", trade = "Trade", services = "Services", localdefense = "Local Defense",
	worlddefense = "World Defense", lookingforgroup = "Looking For Group" }
-- test channels, lower-case patterns: the Lab Bar's (zzSlot<n>, zzAutoTest, WuberCheckA), the Lab's (WLabF<n>, WuberLabNet,
-- wuberlab*) and the ones joined by hand in the channel check of 13 Dec 2026 (WuberSlot<letter>[n], WuberProbe<n>)
local TEST_PATTERNS = { "^zzslot", "^zzautotest", "^wubercheck", "^wlabf%d+$", "^wuberlab", "^wuberslot", "^wuberprobe" }

local function bare(name)
	if type(name) ~= "string" then return nil end
	local s = name:gsub("^%d+%.%s*", ""):gsub("^%s+", ""):gsub("%s+$", "")
	return s ~= "" and s or nil
end

local function isTest(name)
	local s = bare(name)
	if not s then return false end
	s = s:lower()
	for _, p in ipairs(TEST_PATTERNS) do
		if s:find(p) then return true end
	end
	return false
end
C.isTest = isTest

local function plainBase(name)
	local s = bare(name)
	return s and s:lower():gsub("%s+%-%s+.*$", ""):gsub("%s+", "") or nil
end

-- list: { { n = number, name = string }, ... } as the game holds it. helpers.base(name): the game channel's English base
-- (Wuber's W.ChannelBase, which also knows every language); helpers.isWuber(name): one of Wuber's own channel names.
-- Returns { lines = { { ok = true|false, text = "..." }, ... }, ok = every line ok }.
function C.analyse(list, helpers)
	helpers = helpers or {}
	local baseOf = helpers.base or plainBase
	local isWuber = helpers.isWuber or function(name) local s = bare(name); return s ~= nil and s:lower():find("^wuber") ~= nil end
	local game, wuber, tests, others, wubernet = {}, {}, {}, {}, nil
	for _, e in ipairs(list) do
		local b = baseOf(e.name)
		if isTest(e.name) then tests[#tests + 1] = e
		elseif b and GAME_NAMES[b] then game[b] = game[b] or e
		elseif bare(e.name) and bare(e.name):lower() == "wubernet" then wubernet = wubernet or e; wuber[#wuber + 1] = e
		elseif isWuber(e.name) then wuber[#wuber + 1] = e
		else others[#others + 1] = e end
	end
	local out = { lines = {}, ok = true }
	local function add(ok, text)
		out.lines[#out.lines + 1] = { ok = ok, text = text }
		if not ok then out.ok = false end
	end

	-- 1. the game's own channels hold the lowest numbers
	local needed, missing, top = { "general", "trade" }, {}, 0
	for _, b in ipairs(needed) do
		if not game[b] then missing[#missing + 1] = GAME_NAMES[b] end
	end
	local city = game.services or game.localdefense
	for _, b in ipairs({ "general", "trade", "services", "localdefense" }) do
		if game[b] and game[b].n > top then top = game[b].n end
	end
	if #missing > 0 then
		add(false, table.concat(missing, " and ") .. " " .. (#missing > 1 and "are" or "is") ..
			" not in your channel list. Type /join " .. missing[1] .. " in chat, then press this again.")
	else
		local first
		for _, o in ipairs(others) do
			if o.n < top and (not first or o.n < first.n) then first = o end
		end
		if first then
			add(false, "Your channel " .. (bare(first.name) or "?") .. " is number " .. first.n .. ", before General and Trade (up to " ..
				top .. "). Log out fully and in again; if it stays first, tell Claude.")
		else
			local parts = {}
			for _, b in ipairs({ "general", "trade", "services", "localdefense" }) do
				if game[b] then parts[#parts + 1] = GAME_NAMES[b] .. " " .. game[b].n end
			end
			add(true, table.concat(parts, ", ") .. " hold the lowest numbers." ..
				(city and "" or " (Services and Local Defense are not joined here: normal outside a city or a zone that has one.)"))
		end
	end

	-- 2. Wuber's own channel is joined, and after them
	local own, early = {}, nil
	for _, e in ipairs(wuber) do
		if e ~= wubernet then
			own[#own + 1] = e
			if e.n < top and (not early or e.n < early.n) then early = e end
		end
	end
	if #own == 0 then
		add(false, "Wuber has no channel of its own joined. Open Wuber's Ride or Drive screen, wait a minute and press this again.")
	elseif early then
		add(false, "Wuber's channel " .. (bare(early.name) or "?") .. " is number " .. early.n .. ", before the game's own (up to " .. top ..
			"). Log out fully and in again; if it stays first, tell Claude.")
	else
		local names = {}
		for _, e in ipairs(own) do names[#names + 1] = (bare(e.name) or "?") .. " " .. e.n end
		add(true, "Wuber's own channel is joined, after them: " .. table.concat(names, ", ") .. ".")
	end

	-- 3. not on WuberNet
	if wubernet then
		add(false, "Wuber is on WuberNet (number " .. wubernet.n .. "), the old channel. This version should be off it. Tell Claude.")
	else
		add(true, "Wuber is not on WuberNet.")
	end

	-- 4. no test channel left joined
	if #tests > 0 then
		local names = {}
		for _, e in ipairs(tests) do names[#names + 1] = (bare(e.name) or "?") .. " (" .. e.n .. ")" end
		add(false, "A test channel is still joined: " .. table.concat(names, ", ") .. ". Type /leave and its name in chat once yourself.")
	else
		add(true, "No test channel is joined.")
	end
	return out
end

-- the channels the game holds now: its own list only (GetChannelList), as numbers and names
function C.read()
	local list = {}
	local get = rawget(_G, "GetChannelList")
	if type(get) ~= "function" then return list, "this game has no channel list" end
	local res = { pcall(get) }
	if not res[1] then return list, "the game would not give its channel list" end
	for i = 2, table.maxn(res), 3 do
		local n, name = res[i], res[i + 1]
		if type(n) == "number" and type(name) == "string" then list[#list + 1] = { n = n, name = name } end
	end
	table.sort(list, function(a, b) return a.n < b.n end)
	return list
end

local function wuberHelpers()
	local lab = rawget(_G, "WuberLab")
	local W
	if type(lab) == "table" and type(lab.W) == "function" then
		local ok, w = pcall(lab.W)
		if ok and type(w) == "table" then W = w end
	end
	local h = {}
	if W and type(W.ChannelBase) == "function" then
		h.base = function(name) local ok, b = pcall(W.ChannelBase, name); return ok and type(b) == "string" and b or nil end
	end
	local mod = W and type(W.Mod) == "function" and select(2, pcall(W.Mod, "Net.Channels")) or nil
	if type(mod) == "table" and type(mod.isName) == "function" then
		h.isWuber = function(name)
			local s = bare(name)
			if not s then return false end
			local ok, yes = pcall(mod.isName, s)
			return ok and yes == true
		end
	end
	return h
end

-- the result box: a child of the bar (hides with it and out of every screenshot), above it; a click closes it
local box
local function show(res)
	local parent = rawget(_G, "WuberLabBarFrame") or UIParent
	if not box then
		box = CreateFrame("Frame", "WuberLabChanCheckBox", parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
		box:SetFrameStrata("HIGH")
		box:SetSize(560, 120)
		box:SetPoint("TOPLEFT", parent, "BOTTOMLEFT", 0, -4)
		if box.SetBackdrop then
			box:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
			box:SetBackdropColor(0.043, 0.043, 0.086, 0.95)
			box:SetBackdropBorderColor(0.533, 0.247, 0.855, 0.9)
		end
		box:EnableMouse(true)
		box:SetScript("OnMouseDown", function(self) self:Hide() end)
		box.title = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		box.title:SetPoint("TOPLEFT", 12, -10)
		box.text = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		box.text:SetPoint("TOPLEFT", 12, -32); box.text:SetWidth(536)
		box.text:SetJustifyH("LEFT"); box.text:SetJustifyV("TOP")
	end
	local rows = {}
	for _, l in ipairs(res.lines) do
		rows[#rows + 1] = l.ok and ("|cff66ff66OK|r  " .. l.text) or ("|cffff6666CHECK|r  " .. l.text)
	end
	box.title:SetText(res.ok and "Channels check: all good (click to close)" or "Channels check: something to look at (click to close)")
	box.text:SetText(table.concat(rows, "\n"))
	local h = box.text.GetStringHeight and box.text:GetStringHeight() or 80
	box:SetHeight(math.max(60, (h or 80) + 46))
	box:Show()
end

-- the button: one read, one answer in the Lab box and the Lab log, nothing to chat
function C.run()
	if box and box:IsShown() then box:Hide() return end
	local list, why = C.read()
	local res
	if why then res = { ok = false, lines = { { ok = false, text = "Could not read the channels: " .. why .. "." } } }
	else res = C.analyse(list, wuberHelpers()) end
	local lab = rawget(_G, "WuberLab")
	if type(lab) == "table" and type(lab.Log) == "function" then
		for _, l in ipairs(res.lines) do pcall(lab.Log, "tool", "channels check " .. (l.ok and "OK: " or "CHECK: ") .. l.text) end
	end
	show(res)
	return res
end
