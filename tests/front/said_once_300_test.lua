-- (3.0.0, last polish) the console says one thing once: never a green "YOU ARE OPEN" under a card that says riders can't see the driver, and
-- never the state on the strip when the big button's title is that same state.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local ANA, BEA, CAL, DAN, EVE = "Ana Smith", "Bea Jones", "Cal Brown", "Dan Rider", "Eve Rider"
local SPOT = "Undercity"

local function plain(t) return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function count(a, text)
	local n = 0
	for _, t in ipairs(a:visibleTexts()) do if plain(t):find(text, 1, true) then n = n + 1 end end
	return n
end

local function setup(group, open)
	local w = T.newWorld()
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", crewRule = true, saved = { Wuber = { coach = true, chars = { ["ana smith"] = {
		captain = "", wizard = true, price = 10000, dest = SPOT,
		crew = { { name = BEA, role = "helper", app = false }, { name = CAL, role = "helper", app = false } },
	} } } } })
	for _, n in ipairs({ BEA, CAL, DAN, EVE }) do w:addBot(n, { spot = SPOT, class = "MAGE" }) end
	T.settle(w)
	w:group(group)
	w:advance(2)
	local W, DR, D = a.W, a.W.Drive, a.W.Driver
	if open then DR.SetOpen(true) end
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(3)
	D.RefreshNow()
	w:advance(1)
	return w, a, W, DR, D
end

test("said once: under a card that says riders can't see the driver no green line stands, and it is back the moment the card goes", function()
	local w, a, W, DR, D = setup({ BEA, ANA, CAL }, true) -- Bea leads: Ana can't invite, so the red card is up
	local v = D.ui.console
	ok(v.reach and v.reach:IsShown(), "control: the card is up")
	ok(DR.IsOpen(), "control: she is open")
	eq(count(a, "YOU ARE OPEN"), 0, "no green line under it")
	w:group({ ANA, BEA, CAL })
	w:advance(4)
	D.RefreshNow()
	ok(not (v.reach:IsShown() and (v.reach.level == "bad" or v.reach.level == "warn")), "she leads: the red card is gone")
	eq(count(a, "YOU ARE OPEN"), 1, "and the green line is back")
	T.clean(w)
end)

test("said once: the strip leaves its word out while the big button's title is that state, and has it for anything else", function()
	local w, a, W, DR, D = setup({ ANA, BEA, CAL })
	local v = D.ui.console
	eq(plain(v.slot.title:GetText()), "Closed")
	ok(not v.status.word:IsVisible(), "closed: not on the strip as well")
	eq(count(a, "Closed"), 1)
	DR.SetOpen(true)
	DR.SetPaused(true)
	D.RefreshNow()
	eq(plain(v.slot.title:GetText()), "Paused")
	ok(not v.status.word:IsVisible(), "paused: the same")
	DR.SetPaused(false)
	local S = W.Mod("UI.Driver.State")
	local function strip(title) return S.Data({ view = "state", button = title }).twice == true end
	eq(strip("Open · waiting for riders"), true, "open and nobody there")
	eq(strip("Waiting for Dan's 1g"), false, "the button talks of a rider: the strip says Open")
	eq(strip(nil), false, "no big button here")
	DR.SetPaused(true)
	eq(strip("Paused · 2 waiting"), true)
	eq(strip("Waiting for Dan's 1g"), false, "paused with a rider still here: only the strip says Paused")
	T.clean(w)
end)
