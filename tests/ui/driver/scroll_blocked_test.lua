-- Tests for Driver Blocked screen showing Scroll abuse reason + date + one-click Unblock.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function plain(t) return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local function hasText(a, needle)
	for _, t in ipairs(a:visibleTexts()) do
		if plain(t):find(needle, 1, true) then return true end
	end
	return false
end

local function findBtn(a, label)
	for _, obj in ipairs(a.widgets or {}) do
		if obj.label and obj.label.GetText and obj:IsVisible() and plain(obj.label:GetText()) == label then
			return obj
		end
	end
	return nil
end

test("ui.driver.scroll_blocked: shows automatic block reason + date and one-click Unblock clears scrollAbuse", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)

	d.W.Drive.Blacklist("Abuser", d.W.Drive.SCROLL_ABUSE_REASON, false, nil, false)
	d.W.Drive.scrollAbuse["abuser"] = {
		key = "abuser",
		name = "Abuser",
		status = "casting scroll",
		kickPending = false,
		hopFeeDue = 5000,
		at = w.now,
	}

	T.openDrive(d)
	d.W.UI.ShowDrive("blocked")
	w:advance(1)
	d.W.Driver.RefreshNow()
	w:advance(0.2)

	ok(hasText(d, "Abuser"), "blocked player name shown")
	ok(hasText(d, "abused Scroll of Liminal Passage"), "automatic block reason shown")
	-- (3.0.0: the row puts the date on a line of its own where the two do not fit beside each other)
	local day
	for _, t in ipairs(d:visibleTexts()) do
		t = plain(t):gsub("\n", " · ")
		day = day or t:match("abused Scroll of Liminal Passage · (.*%S)")
	end
	eq(day, plain(d.W.Mod("UI.Driver.Messages").Data({ view = "blocked", query = "" }).rows[1].sub):match(" · (.*)$"), "and the date, apart from the reason")
	ok(day and day ~= "", "a date is there")

	local unblockBtn = findBtn(d, "Unblock")
	ok(unblockBtn and unblockBtn:IsShown(), "Unblock button shown")
	d:clickOn(unblockBtn)
	w:advance(0.2)

	eq(d.W.Drive.BlockEntry("abuser"), nil, "Unblock removes blacklist entry")
	eq(d.W.Drive.scrollAbuse["abuser"], nil, "Unblock clears DR.scrollAbuse entry")
end)
