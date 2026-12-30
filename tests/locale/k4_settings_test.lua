-- Wave 4 tests of the Settings screen (Wuber/UI/Settings/Rows, Pages, Find, Panel): a longer language no longer cuts or
-- overlaps its words: pills are as wide as their words need (the old width is the least), the words beside them keep to
-- the room they leave, a row whose words need more lines beside a pill wraps and grows, segments ease their padding,
-- the nav link and the search hint take a second line, a spaceless run (Chinese) counts its lines. An English client
-- keeps every size and position it had. A made-up German pack marks each key with "[de] ".
-- (Settings shows no place names, so the place-name step has nothing to draw here.)
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ROOT = T.dir .. "/.."
local MARK = "[de] "
local packText
local function packSource()
	if packText then return packText end
	local lib = assert(loadfile(ROOT .. "/tools/i18n/i18n.lua"))("--lib")
	local lines, seen = { "", "W.LocalePacks.deDE = function(L)" }, {}
	for _, k in ipairs(lib.codeKeys(ROOT)) do
		if not seen[k.key] then
			seen[k.key] = true
			lines[#lines + 1] = "\tL[" .. lib.quote(k.key) .. "] = " .. lib.quote(MARK .. k.key)
		end
	end
	lines[#lines + 1] = "end"
	lines[#lines + 1] = ""
	packText = table.concat(lines, "\n")
	return packText
end
local function germanClient(w)
	local c = w:addClient(T.TESTCHAR, { spot = "Orgrimmar", class = "MAGE", money = 100000, locale = "deDE", languageOn = true,
		allowMissing = not T.HAVE_UI,
		rewrite = function(addon, file, text)
			if addon == "Wuber" and file:gsub("\\", "/") == "Locales/deDE.lua" then return text .. packSource() end
			return nil
		end })
	T.settle(w)
	return c
end
local function open(r, w)
	r.W.UI.Toggle(true)
	w:advance(3)
	r.W.IsWarlock = function() return true end
	r.W.UI.OpenSettings("driving") -- (3.0.0: its rows are made the first time a driver asks for them)
	w:advance(1)
	r.W.UI.OpenSettings()
	w:advance(1)
	return r.W.Mod("UI.Settings.Rows")
end

local function wd(x) return x and x.GetWidth and x:GetWidth() or nil end

-- one client's measured Settings: the pills, the slider, the lock row, the nav link, the help buttons
local function snap(r, w)
	local R = open(r, w)
	local st = R.st
	local o = { R = R, st = st }
	o.key, o.bellTest, o.forget, o.resetPos = wd(st.controls["drive.key"]), wd(st.controls["drive.bellTest"]), wd(st.controls["drive.bellForget"]), wd(st.controls["drive.resetPos"])
	o.scale, o.foldWide = wd(st.controls.sizeChoice), wd(st.controls.foldWide)
	local function under(top, low) return T.H.rect(low).b + T.H.rect(low).h <= T.H.rect(top).b end
	o.scaleAir, o.foldAir = under(st.controls.sizeChoice, st.controls.resetPos), under(st.controls.foldWide, st.controls.foldReset)
	local row = st.controls["drive.locked"].row
	o.lockH, o.lockTitleW, o.lockLines = row:GetHeight(), row.title:GetWidth(), row.title.paraLines
	o.lockCut = row.title:IsTruncated() or row.sub:IsTruncated()
	r.env.WuberHelperData = {} -- (the Wuber Helper runs: Help has its row "Got an idea?")
	r.W.UI.OpenHelp("settings")
	w:advance(1)
	local P = r.W.Mod("UI.Settings.Panel")
	if not st.nav then P.foldBuild(st.holder or st.panel) end
	local nl = st.nav.help.label
	o.navW, o.navH, o.navLines, o.navText = nl:GetWidth(), nl:GetHeight(), nl.paraLines, nl:GetText()
	o.navRowH = st.nav.help:GetHeight()
	local h = st.help
	-- (3.0.0) Help's ends are rows of one card: how wide each pill is, and how much air is left between the row's words and it
	o.tipW, o.ideaW = h.coach:GetWidth(), h.feedback:GetWidth()
	local function air(pill, words) return T.H.rect(pill).l - T.H.rect(words).l - T.H.rect(words).w end
	o.tipAir, o.ideaAir = air(h.coach, h.coachRow.title), air(h.feedback, h.feedbackRow.sub)
	o.noneClear = wd(st.find.none.clear)
	return o
end

test("locale k4 settings: an English client keeps every width and position it had", function()
	local w = T.newWorld()
	local e = T.rider(w)
	T.settle(w)
	local o = snap(e, w)
	eq(o.key, 84, "Set pill")
	eq(o.bellTest, 72, "Test pill (3.0.0: 64 before, now as wide as the other small buttons at least)")
	eq(o.forget, 72, "Forget pill (3.0.0: 74 before)")
	eq(o.resetPos, 104, "Reset place pill (3.0.0: 92 before)")
	-- (3.0.0) Look and size is made of the page's rows: the sizes have the row's whole width, and Reset stands in the line under them
	eq(o.scale, 300, "the sizes (over Reset)")
	eq(o.scaleAir, true, "Reset lies under it, not over it")
	eq(o.foldWide, 300, "the wide pages segments (over Reset)")
	eq(o.foldAir, true, "Reset lies under them, not over them")
	-- (3.0.0) Reset place stands under the lock row's words, so they have the whole width beside the switch
	eq(o.lockH, 98, "the lock row: its name and line, no higher than they are (118 with an empty line), and the pill under them")
	eq(o.lockTitleW, 244, "its words keep the room beside the switch")
	eq(o.lockLines, 1, "one line")
	-- (3.0.0) the list's rows have an icon before their words, no mark behind them
	eq(o.navW, 162, "the nav link to Help keeps its width")
	eq(o.navLines, 1, "and stays one line")
	eq(o.navRowH, 44, "in a row as high as the others")
	eq(o.navText, "Help: finding drivers", "and its words")
	eq(o.ideaW, 134, "Send feedback pill")
	ok(o.tipW >= 56 and math.abs(o.tipAir - 12) < 0.01, "the words beside Replay end before it")
	ok(math.abs(o.ideaAir - 12) < 0.01, "the words beside Send feedback end before it")
	eq(o.noneClear, 96, "the search's Clear pill")
	local R = o.R
	eq(R.pillW("Set", 84, 28), 84, "pillW: a short word keeps the old width")
	eq(R.pillW("Open Wuber settings", 180, 32), 180, "pillW: the longest English word keeps the old width")
	local ch = { { label = "Always" }, { label = "When riders wait" }, { label = "Only in Wuber" } }
	local opts, opts6 = { byLabel = true }, { byLabel = true, pad = 6 }
	ok(R.segOpts(ch, 312, 30, opts) == opts, "segOpts: English segments keep their options")
	ok(R.segOpts({ { label = "Button" }, { label = "Chat box" }, { label = "Off" } }, 300, 30, nil) == nil, "segOpts: equal segments keep theirs")
	ok(R.segOpts({ { label = "Block and tell them" }, { label = "Block quietly" }, { label = "Do nothing" } }, 316, 30, opts6) == opts6, "segOpts: the other English segments keep theirs")
	T.clean(w)
end)

test("locale k4 settings: German pills and rows take the room their words need", function()
	local w = T.newWorld()
	local g = germanClient(w)
	local o = snap(g, w)
	ok(o.bellTest > 64, "Test pill is wider than its old 64 (" .. tostring(o.bellTest) .. ")")
	ok(o.forget > 74, "Forget pill is wider than its old 74 (" .. tostring(o.forget) .. ")")
	ok(o.resetPos > 92, "Reset place pill is wider (" .. tostring(o.resetPos) .. ")")
	eq(o.scale, 300, "the sizes keep their width")
	eq(o.scaleAir, true, "for the wider Reset pill lies under it")
	eq(o.foldWide, 300, "so do the wide pages segments")
	eq(o.foldAir, true, "with their Reset under them")
	eq(o.lockLines, 1, "(3.0.0) the lock row's name stands on one line: the wider pill is under it")
	eq(o.lockTitleW, 244, "its words keep the room beside the switch")
	ok(not o.lockCut, "and are whole")
	eq(o.navText, MARK .. "Help: finding drivers", "the nav link is German")
	eq(o.navLines, 2, "the long nav link takes a second line")
	eq(o.navW, 162, "and keeps to its room")
	ok(o.navRowH >= o.navH + 16, "in a row with room for both lines (" .. o.navRowH .. ")")
	ok(o.tipW > 56 and o.ideaW > 134, "the help buttons are wider (" .. tostring(o.tipW) .. ", " .. tostring(o.ideaW) .. ")")
	ok(math.abs(o.tipAir - 12) < 0.01, "the words beside Replay give up exactly that width")
	ok(math.abs(o.ideaAir - 12) < 0.01, "the words beside Send feedback give up exactly that width")
	local R = o.R
	local ch = { { label = "Quand des passagers attendent" }, { label = "Toujours" }, { label = "Seulement dans Wuber" } }
	local eased = R.segOpts(ch, 312, 30, { byLabel = true })
	ok(eased and eased.byLabel and eased.pad < 12, "long segments ease their padding")
	local equal = R.segOpts(ch, 296, 30, nil)
	ok(equal and equal.byLabel, "equal segments that do not fit are sized by their words")
	T.clean(w)
end)

test("locale k4 settings: a run of words with no spaces counts its lines", function()
	local w = T.newWorld()
	local e = T.rider(w)
	T.settle(w)
	local Pages = e.W.Mod("UI.Settings.Pages")
	eq(Pages.linesFor(nil, "a few short words here", "caption", 300), 1, "English: one line")
	ok(Pages.linesFor(nil, string.rep("MMMMMMMMMM", 12), "caption", 100) >= 3, "one long unbroken run takes several lines")
	T.clean(w)
end)
