-- Module: UI.Stow.List
-- Purpose: Stowaways (2.7.0): the Passenger list page. Eight creatures: a shadow and its hint line while it is missing;
--   once picked up, its bio, how often, where and when first, the best time, the clean star and its joke.
-- API: Stow.OpenList
-- Internals: WORDS, FACE, PAD, page, entry, draw, buildPage
-- Uses: Stow.Core, Stow.Data, Stow.Timetable, Stow.List, UI.Stow.Card, UI.Kit
-- Later: UI.Window (UI.AddPage, UI.Show)
-- Events: listens Listen STOW; fires (none)
-- Standalone: no
-- Test: tests/ui/stow/list_test.lua
-- From: new in Wuber 2.7.0
--
local _, W = ...
local Stow = W.Mod("Stow.Core")
W.Module("UI.Stow.List", { "Stow.Core", "Stow.Data", "Stow.Timetable", "Stow.List", "UI.Stow.Card", "UI.Kit" })
if not Stow.ENABLED then return end
local T = W.Theme
local KitMod = W.Mod("UI.Kit")

local WORDS = W.LWords(function() return {
	title = W.L["Passenger list"],
	missing = W.L["Not picked up yet"],
	clean = W.L["Clean pickup"],
	nobody = W.L["Nobody on board yet."],
} end)
local FACE, PAD = 64, 12

local page

local function entry(parent, w)
	local r = T.Card(parent, w, 100, { shadow = false })
	r.creature = Stow.Creature(r, FACE)
	r.creature:SetPoint("TOPLEFT", r, "TOPLEFT", PAD, -PAD)
	r.x = PAD + FACE + 10
	local tw = w - r.x - PAD
	r.name = T.Para(r, "body", "white", tw, "bold")
	r.bio = T.Para(r, "caption", "white", tw)
	r.count = T.Para(r, "caption", "muted", tw)
	r.first = T.Para(r, "caption", "muted", tw)
	r.best = T.Para(r, "caption", "muted", tw)
	r.star = r:CreateTexture(nil, "ARTWORK")
	r.star:SetTexture(T.MEDIA .. "badge_star")
	r.star:SetSize(18, 18)
	r.clean = T.Para(r, "caption", "gold", tw - 24, "bold")
	r.line = T.Para(r, "sub", "glow", tw)
	return r
end

local function show(r, fs, y, text, indent)
	if not text then
		fs:Hide()
		return y
	end
	fs:ClearAllPoints()
	fs:SetPoint("TOPLEFT", r, "TOPLEFT", r.x + (indent or 0), -y)
	local h = fs:SetPara(text)
	fs:Show()
	return y + h + 4
end

local function when(at)
	local short = W.Locale.ShortDate and W.Locale.ShortDate(at)
	if short then return short end
	local ok, s = pcall(date, "%d %b", at)
	return ok and s or "?"
end

local function fill(r, c, w)
	local e = Stow.Entry(c.id)
	r.creature:Set(c, e and "calm" or "shadow")
	local y = PAD
	y = show(r, r.name, y, e and c.name or WORDS.missing)
	y = show(r, r.bio, y, e and Stow.Bio(c.id) or nil)
	y = show(r, r.count, y, e and (W.Lf("x%d", tonumber(e.n) or 1)) or nil)
	y = show(r, r.first, y, e and e.first and W.Lf("First picked up: %s, %s", W.PlaceLabel(e.where), when(e.first)) or nil)
	y = show(r, r.best, y, e and e.best and W.Lf("Best time: %s", Stow.Duration(e.best)) or nil)
	local clean = e and e.clean or false
	r.star:SetShown(clean)
	if clean then
		r.star:ClearAllPoints()
		r.star:SetPoint("TOPLEFT", r, "TOPLEFT", r.x, -y)
	end
	y = show(r, r.clean, y, clean and WORDS.clean or nil, 24)
	local said
	if e then said = Stow.Joke(c.id) else said = Stow.Hint(c.id) end
	y = show(r, r.line, y, said)
	local h = math.max(y, PAD + FACE) + PAD - 4
	r:SetSize(w, h)
	return h
end

-- how many are out now and not picked up
local function outNow()
	local spots, day, now = Stow.Today()
	if not spots then return 0 end
	local n = 0
	for _, s in ipairs(Stow.Visible(spots, now)) do
		if not Stow.Got(day, s.id) then n = n + 1 end
	end
	return n
end

local function draw()
	local content, w = page.scroll.content, KitMod.INNER
	local got, of = Stow.Count()
	local y = 4
	local function head(fs, text)
		if not text then
			fs:Hide()
			return
		end
		fs:ClearAllPoints()
		fs:SetPoint("TOPLEFT", content, "TOPLEFT", KitMod.PAD, -y)
		y = y + fs:SetPara(text) + 8
		fs:Show()
	end
	head(page.count, W.Lf("%d of %d picked up", got, of))
	head(page.nobody, got == 0 and WORDS.nobody or nil)
	head(page.out, got == 0 and W.Lf("%d are out today.", outNow()) or nil)
	for i, c in ipairs(Stow.CREATURES) do
		local r = page.rows[i]
		if not r then
			r = entry(content, w)
			page.rows[i] = r
		end
		local h = fill(r, c, w)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", content, "TOPLEFT", KitMod.PAD, -y)
		r:Show()
		y = y + h + 8
	end
	page.scroll:SetContentHeight(y)
end

local function buildPage()
	if page then return page end
	local UI = W.UI
	local body = UI.GetTab and UI.GetTab("Ride")
	if not (body and UI.AddPage) then return nil end
	local f = Stow.PageFrame(body, WORDS.title, function() Stow.OpenShelf() end)
	local s = { frame = f, rows = {} }
	s.scroll = T.Scroll(f, { lift = 8 })
	s.scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -56)
	s.scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 6)
	s.count = T.Para(s.scroll.content, "heading", "white", KitMod.INNER, "bold")
	s.nobody = T.Para(s.scroll.content, "body", "white", KitMod.INNER, "medium")
	s.out = T.Para(s.scroll.content, "sub", "muted", KitMod.INNER)
	s.enter = function()
		Stow.Safe("list", draw)
		s.scroll:ScrollTo(0, true)
	end
	page = s
	UI.AddPage("stowList", s, 3)
	return page
end

-- Stow.OpenList(): the Passenger list page. False when Stowaways is off.
function Stow.OpenList()
	if not Stow.IsOn() then return false end
	local UI = W.UI
	if UI.CloseSettings and UI.state and UI.state.settingsOpen then UI.CloseSettings(true) end
	UI.Toggle(true)
	if not buildPage() then return false end
	Stow.Safe("list", draw)
	UI.Show("stowList")
	return true
end

W.Listen("STOW", function(what)
	if not (page and page.frame:IsShown()) then return end
	if what == "off" then
		W.Safe("stow off", W.UI.Show, "home", nil, true)
	else
		Stow.Safe("list", draw)
	end
end)
