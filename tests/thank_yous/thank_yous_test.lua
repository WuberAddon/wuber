-- Tests for 2.6.4 step 06c: The thank-yous kept: the last five on Earnings.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function mkDriver()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	w:advance(15)
	return w, d, d.W, d.W.Drive
end

test("06c: thank-yous kept: whisper after paid ride kept, request rejected, colour/links stripped, nothing sent", function()
	local w, d, W, DR = mkDriver()
	ok(type(DR.RecentThanks) == "function", "DR.RecentThanks exists")
	ok(type(DR.HearThank) == "function", "DR.HearThank exists")

	local sentBefore = #T.msgs(w)
	-- Rider Dan pays
	W.Fire("DRIVE_PAID", "Dan", 5000, 0, W.myKey, true, "t", 5000)
	-- 2.6.2 thank-you whisper
	d:chatEvent("CHAT_MSG_WHISPER", "Thank you, Anita! o/", "Dan")
	-- Whisper with colour and link codes
	d:chatEvent("CHAT_MSG_WHISPER", "|cffffffffthanks, |Hitem:1234|h[Sword]|h saved my raid|r", "Dan")
	-- Long whisper capped before saving
	d:chatEvent("CHAT_MSG_WHISPER", string.rep("a", 120), "Dan")
	-- Whisper read as a request must NOT be kept
	d:chatEvent("CHAT_MSG_WHISPER", "summon to Orgrimmar please", "Dan")
	-- Whisper from someone who did not pay must NOT be kept
	d:chatEvent("CHAT_MSG_WHISPER", "thanks!", "Stranger")

	eq(#T.msgs(w), sentBefore, "nothing sent when keeping thank-yous")
	local list = DR.RecentThanks(5)
	eq(#list, 3, "three qualifying whispers kept")
	eq(list[1].name, "Dan", "newest entry has short name")
	eq(#list[1].text <= 80, true, "long whisper capped before saving")
	eq(list[2].text, "thanks, [Sword] saved my raid", "colour and link codes stripped")
	eq(list[3].text, "Thank you, Anita! o/", "2.6.2 whisper kept")

	-- Whisper after 2 minutes (121s) must NOT be kept
	w:advance(121)
	d:chatEvent("CHAT_MSG_WHISPER", "thanks again!", "Dan")
	eq(#DR.RecentThanks(5), 3, "whisper after 2 min not kept")

	-- Non-mine crew payment on DRIVE_PAID must NOT keep thank-you
	W.Fire("DRIVE_PAID", "CrewRider", 5000, 0, "crewmate", false, "t", 5000)
	d:chatEvent("CHAT_MSG_WHISPER", "thanks crew!", "CrewRider")
	eq(#DR.RecentThanks(5), 3, "non-mine DRIVE_PAID not kept")

	T.clean(w)
end)

test("06c: thank-yous kept: HearThank after reload (GetTime paidAt), crew cashier rejected, locked rejected", function()
	local w, d, W, DR = mkDriver()
	-- Simulate /reload: recentPaid is empty; c.paidAt is GetTime() (W.Now())
	local reloadPaidAt = W.Now()
	local origFind = DR.Find
	DR.Find = function(who)
		if who == "ReloadDan" then return { name = "ReloadDan", paidAt = reloadPaidAt, cashier = W.myKey } end
		if who == "CrewDan" then return { name = "CrewDan", paidAt = reloadPaidAt, cashier = "otherdriver" } end
		return origFind and origFind(who) or nil
	end
	eq(DR.HearThank("thanks after reload!", "ReloadDan"), true, "c.paidAt using GetTime() kept after reload")
	eq(DR.HearThank("thanks to crew!", "CrewDan"), false, "non-mine cashier on c rejected")

	-- After 121s, c.paidAt is expired
	w:advance(121)
	eq(DR.HearThank("late reload thanks", "ReloadDan"), false, "expired c.paidAt rejected")

	-- locked() == true rejects HearThank
	w:advance(1)
	local origLock = DR.Lock
	DR.Lock = function() return "old addon" end
	W.Fire("DRIVE_PAID", "LockedDan", 5000, 0, W.myKey, true, "t", 5000)
	eq(DR.HearThank("thanks while locked", "LockedDan"), false, "locked() == true rejects HearThank")
	DR.Lock = origLock
	DR.Find = origFind

	eq(#DR.RecentThanks(5), 1, "only ReloadDan thank-you kept")
	T.clean(w)
end)

test("06c: thank-yous kept: only last 5 shown, >30 days dropped, realm-type filtered", function()
	local w, d, W, DR = mkDriver()
	ok(type(DR.LogThankYou) == "function", "DR.LogThankYou exists")

	for i = 1, 7 do
		DR.LogThankYou("Rider" .. i, "thanks " .. i)
	end
	local list = DR.RecentThanks(5)
	eq(#list, 5, "only last 5 returned")
	eq(list[1].name, "Rider7", "newest first")
	eq(list[5].name, "Rider3", "5th is Rider3")

	-- Entry older than 30 days is dropped
	local log = DR.Log()
	local oldAt = (type(time) == "function" and time() or math.floor(W.Now())) - 31 * 86400
	table.insert(log.thanks, 1, { at = oldAt, name = "OldRider", text = "old thanks", ruleset = W.Ruleset() })
	DR.LogPrune()
	for _, e in ipairs(log.thanks) do
		ok(e.name ~= "OldRider", "entry older than 30 days pruned")
	end

	-- Realm-type filter: entry from another ruleset is not returned
	local other = W.Ruleset() == "pvp" and "pve" or "pvp"
	log.thanks[#log.thanks + 1] = { at = (type(time) == "function" and time() or math.floor(W.Now())), name = "OtherRealm", text = "cross-realm?", ruleset = other }
	local filtered = DR.RecentThanks(5)
	for _, e in ipairs(filtered) do
		ok(e.name ~= "OtherRealm", "other ruleset entry filtered out")
	end
	eq(filtered[1].name, "Rider7", "same ruleset entry still shown")

	T.clean(w)
end)

test("06c: thank-yous kept: Earnings shows Thank-yous card in Simple and Advanced mode, hides when empty", function()
	local w, d, W, DR = mkDriver()
	T.openDrive(d)
	W.UI.ShowDrive("earnings")
	local e = W.UI.drive.screens.earnings
	eq(e.thanks and e.thanks:IsShown() or false, false, "hidden when empty")

	DR.LogThankYou("Dan", "thanks, you saved my raid.")
	DR.LogThankYou("Bea", "fast summon!")
	e.update()
	ok(e.thanks and e.thanks:IsShown(), "shown in Simple mode when thank-yous exist")
	eq(e.thanks.title:GetText(), "Thank-yous", "card title")
	local rows = e.data.thanks.rows
	local function row(i) return e.thanks.list:Row(rows[i].id) end
	eq(row(1):GetText(), "Bea: fast summon!", "newest thank-you first")
	eq(row(2):GetText(), "Dan: thanks, you saved my raid.", "second thank-you")
	eq(#rows, 2, "and no third row")
	ok(row(1):GetTop() > row(2):GetTop(), "the newest stands over the other")

	-- Advanced mode (narrow and wide)
	W.db.advanced = true
	e.update()
	ok(e.thanks:IsShown(), "shown in Advanced narrow mode")
	W.UI.WindowWide(true)
	e.update()
	ok(e.thanks:IsShown(), "shown in Advanced wide mode")

	T.clean(w)
end)

test("06c: thank-yous kept: HearThank keeps thank-yous naming summon/ride while rejecting requests", function()
	local w, d, W, DR = mkDriver()
	W.Fire("DRIVE_PAID", "Dan", 5000, 0, W.myKey, true, "t", 5000)

	eq(DR.HearThank("thanks for the summon!", "Dan"), true, "thanks for the summon! kept")
	eq(DR.HearThank("fast summon!", "Dan"), true, "fast summon! kept")
	eq(DR.HearThank("ty for the ride!", "Dan"), true, "ty for the ride! kept")

	eq(DR.HearThank("can I get a summon?", "Dan"), false, "question request rejected")
	eq(DR.HearThank("summon to Org please, thanks", "Dan"), false, "request with trailing thanks rejected")
	eq(DR.HearThank("wtb summon", "Dan"), false, "wtb request rejected")

	eq(#DR.RecentThanks(5), 3, "only the three thank-yous were saved")
	T.clean(w)
end)

test("06c: thank-yous kept: Simple mode applies More-below strip when 5 wrapped thank-yous overflow", function()
	local w, d, W, DR = mkDriver()
	W.SetAdvanced(false)
	T.openDrive(d)
	W.UI.ShowDrive("earnings")
	local e = W.UI.drive.screens.earnings
	local D = W.Driver
	local origOwnCut = D.OwnCutRows
	D.OwnCutRows = function()
		return {
			{ key = W.myKey, name = "Anita", casts = 0, clicks = 5, owes = 0, gets = 5000 },
			{ key = "clicker2", name = "Bob", casts = 0, clicks = 3, owes = 0, gets = 3000 },
			{ key = "clicker3", name = "Carl", casts = 2, clicks = 0, owes = 2000, gets = 0 },
			{ key = "clicker4", name = "Dana", casts = 1, clicks = 2, owes = 0, gets = 2000 },
			{ key = "clicker5", name = "Eli", casts = 0, clicks = 1, owes = 0, gets = 1000 },
			{ key = "clicker6", name = "Fay", casts = 1, clicks = 0, owes = 1000, gets = 0 },
		}
	end

	for i = 1, 5 do
		DR.LogThankYou("Rider" .. i, "Thank you so much for the super fast summon to Orgrimmar today, appreciate it!")
	end
	e.update()
	eq(W.Advanced(), false, "in Simple mode")
	w:advance(1)
	ok((e.scroll.max or 0) > 0, "Simple mode scrolls when 5 wrapped thank-yous overflow")
	ok(e.column.cueLabel and e.column.cueLabel:IsVisible(), "Simple mode shows More below cue when overflowing")

	-- Clearing thank-yous resets strip back to 0
	DR.Log().thanks = {}
	D.OwnCutRows = origOwnCut
	e.update()
	w:advance(1)
	eq(e.scroll.max or 0, 0, "nothing to scroll when thank-yous are cleared")
	eq(e.column.cueLabel:IsVisible(), false, "More below cue hides when content fits")

	T.clean(w)
end)
