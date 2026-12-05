-- Module: UI.Eats.Card
-- Purpose: The Wuber Eats card on Ride home, its three states that do not take orders (the Eats design, "Answer 1" A
--   and B): unavailable (greyed: "Wuber Eats is unavailable on this client" or "... (it hit an error)", one plain
--   reason, a Details line with the login probe's answers), off ("Wuber Eats is off (Settings)") and hidden (the card
--   setting WuberDB.eatsCard = false: no card). The working card ("on") is added later; until then "on" draws nothing.
--   Every line wraps (T.Para) and the card grows to hold it: no typed width on a translated label.
-- API: Eats.HomeCard, Eats.RefreshCard, Eats.CARD_WORDS
-- Internals: WORDS, REASON, PAD, GAP, cards, build, line, detailsText, draw, redraw
-- Uses: Eats.Core, Eats.Switch, Eats.Probe
-- Later: UI.Rider.Home (asks for the card through W.Eats, guarded)
-- Events: listens Listen EATS, Listen SETTINGS; fires (none)
-- Standalone: no
-- Test: tests/eats/card_states_test.lua
-- From: new in Wuber 2.6.0
--
local _, W = ...
local Eats = W.Mod("Eats.Core")
local Mod = W.Module("UI.Eats.Card", { "Eats.Core", "Eats.Switch", "Eats.Probe" })
if not Eats.ENABLED then return end
local T = W.Theme

local PAD, GAP = 14, 6

local WORDS = W.LWords(function() return {
	unavailable = W.L["Wuber Eats is unavailable on this client"], -- drawn by a T.Para line (wraps; the card grows)
	broken = W.L["Wuber Eats is unavailable on this client (it hit an error)"], -- drawn by a T.Para line (wraps; the card grows)
	off = W.L["Wuber Eats is off (Settings)"], -- drawn by a T.Para line (wraps; the card grows)
	details = W.L["Details"], -- drawn by a T.Para line (wraps; the card grows)
} end)
-- the plain reason for each core probe item (Eats.probe.reason)
local REASON = W.LWords(function() return {
	addon = W.L["The game didn't answer an addon message check."], -- drawn by a T.Para line (wraps; the card grows)
	item = W.L["The game didn't answer an item check."], -- drawn by a T.Para line (wraps; the card grows)
	class = W.L["The game didn't answer a class check."], -- drawn by a T.Para line (wraps; the card grows)
} end)
Eats.CARD_WORDS = WORDS

local cards = {} -- every card made (one per holder), redrawn on EATS and SETTINGS

-- the probe's answers for Details (names of game calls: never translated), or the error count after the budget
local function detailsText(why)
	if why == "error" then return "errors: " .. tostring(Eats.errors) end
	local p = Eats.probe
	if type(p) ~= "table" or type(p.results) ~= "table" then return "" end
	local parts = {}
	for _, r in ipairs(p.results) do parts[#parts + 1] = tostring(r[1]) .. " " .. tostring(r[2]) end
	return table.concat(parts, " \194\183 ")
end

local function build(holder, width)
	local card = T.Card(holder, width, 60, { colour = "card" })
	local inner = width - 2 * PAD
	card.width = width
	card.title = T.Para(card, "body", "white", inner, "medium")
	card.reason = T.Para(card, "sub", "muted", inner)
	card.detailsLabel = T.Para(card, "caption", "muted", inner, "medium")
	card.details = T.Para(card, "caption", "muted", inner)
	card:Hide()
	return card
end

-- one line under the last: shown with its text, or hidden; returns the y below it
local function line(card, fs, text, y)
	if not text or text == "" then
		fs:Hide()
		return y
	end
	fs:ClearAllPoints()
	fs:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -y)
	fs:SetPoint("TOPRIGHT", card, "TOPRIGHT", -PAD, -y) -- (both sides: the line wraps inside the card, never past it)
	local h = fs:SetPara(text)
	fs:Show()
	return y + h + GAP
end

local function draw(card)
	local state, why = Eats.CardState(), nil
	if state == "unavailable" then state, why = Eats.State() end
	if state ~= "unavailable" and state ~= "off" then
		card:Hide() -- hidden, or on (the working card comes later)
		return
	end
	local y = PAD
	if state == "off" then
		y = line(card, card.title, WORDS.off, y)
		y = line(card, card.reason, nil, y)
		y = line(card, card.detailsLabel, nil, y)
		y = line(card, card.details, nil, y)
		card:SetAlpha(1)
	else
		y = line(card, card.title, why == "error" and WORDS.broken or WORDS.unavailable, y)
		y = line(card, card.reason, why ~= "error" and REASON[why] or nil, y)
		y = line(card, card.detailsLabel, WORDS.details, y)
		y = line(card, card.details, detailsText(why), y)
		card:SetAlpha(0.6) -- greyed: nothing on it can be used
	end
	card:SetHeight(y - GAP + PAD)
	card:Show()
end

-- drawn under Eats.Safe; once Eats is off for the session (the error budget spent) Eats.Safe runs nothing, so the card
-- that says so is drawn under W.Safe
local function redraw(card)
	if Eats.broken then W.Safe("eats card", draw, card) else Eats.Safe("card", draw, card) end
end

-- Eats.HomeCard(holder, width) -> the card for that holder (made once), drawn for the state now; the caller places it
function Eats.HomeCard(holder, width)
	if type(holder) ~= "table" then return nil end
	local card = holder.wuberEatsCard
	if not card then
		card = build(holder, tonumber(width) or 320)
		holder.wuberEatsCard = card
		cards[#cards + 1] = card
	end
	redraw(card)
	return card
end

function Eats.RefreshCard()
	for _, card in ipairs(cards) do redraw(card) end
end

W.Listen("EATS", function() Eats.RefreshCard() end)
W.Listen("SETTINGS", function() Eats.RefreshCard() end)
