-- Module: UI.Driver.Decide
-- Purpose: (2.8.0) "You Drive, You Decide": the drivers' setup. (3.0.0) ONE page in place of ten: a title and five rows, each with
--   a small picture, one line (what happens) and two or three short answers side by side, the current one lit: who asks in public
--   chat, who whispers, offers below the driver's price, riders who leave without paying, and clickers who log off. A click sets the
--   same setting Settings does at once (DR.SetOpt plus the SETTINGS event, so there is one source of truth) and the row stays where it
--   is. The defaults are lit from the start: a new driver who only presses Done has what Wuber does anyway. Done and the x are the
--   same act. Seen once per character (W.Char().youDecide = D.SETUP_VERSION).
--   It comes only from a click (D.ShowSetup("again")), never by itself. A driver who is open drives on beside it: every answer works at
--   once, so nobody is paused for it. (Until 3.0.0 they were: a login still lets go whoever carries W.Char().youDecideHeld.)
--   An Open that waits for it (D.ShowSetup("open"); no button does now) goes ahead at its end.
--   Also whether today's WUBER HOUR is still to be answered (D.ShowWuberHourCard): the row that asks is the Drive page's (UI.Driver.Draw).
--   The setup is a card beside the window (UI.Float), drawn from plain data (Mod.Data), and every click is a named act
--   (Mod.Acts) that carries what was drawn: an answer for a row that is no longer shown does nothing.
-- API: D.SetupDue, D.ShowSetup, D.SetupShown, D.SetupDone, D.SetupPage, D.SETUP_VERSION, D.SETUP_ART, D.ShowWuberHourCard;
--   Mod.Data({ view = "setup" }, out), Mod.Kept (whether it is up), Mod.Acts
-- Internals: finish, letGo; buildRow, fillSetup; refit (its width), stand (its place: where the player dragged it, over the phone's
--   screen where there is no room beside it, else UI.Float's own); Mod.tourShow, Mod.tourHide, Mod.coveredBy (the layout
--   scenes, the in-game screen checks)
-- Uses: UI.Driver.State, UI.Driver.Screens
-- Later: UI.Driver.State (D.SetOnline, D.Role, D.Refresh at run time), Drive.Service (DR.SetOpt, DR.SetPaused),
--   UI.Settings.Panel (UI.UpdateSettings at run time), UI.Kit (UI.Float, UI.Act, rectOf, hits, strataRank, ScreenOrigin)
-- Events: listens Listen SETTINGS, Listen WINDOW_DRAG, login; fires SETTINGS (drive.<key>, as Settings does)
-- Standalone: no
-- Test: tests/youdecide/you_decide_test.lua, tests/youdecide/over_drive_tab_test.lua, tests/wuberhour/wuberhour_test.lua,
--   tests/v3_decide/data_test.lua, tests/v3_decide/acts_test.lua, tests/v3_decide/draw_test.lua
--
local _, W = ...
local Mod = W.Module("UI.Driver.Decide", { "UI.Driver.State", "UI.Driver.Screens" })
local StateMod = W.Mod("UI.Driver.State")
local ScreensMod = W.Mod("UI.Driver.Screens")
local Char, call, dr = ScreensMod.Char, ScreensMod.call, ScreensMod.dr
local safeScript = ScreensMod.safeScript
local T = W.Theme
local UI = W.UI

local DR = W.Drive
local D = W.Driver

local N = W.Num

D.SETUP_VERSION = 1
-- row id -> texture path (Wuber/Media/drive/<row id>.tga, 128 x 128, made by tools/art/make_drive_art.py). A row without one has
-- no picture and no gap.
D.SETUP_ART = D.SETUP_ART or {}
for _, id in ipairs({ "reply", "invite", "price", "leavers", "clickers-none" }) do
	D.SETUP_ART[id] = D.SETUP_ART[id] or (T.MEDIA .. "drive\\" .. id)
end

local function opts()
	local o = type(DR.opts) == "function" and DR.opts() or nil
	return type(o) == "table" and o or {}
end

local function now() return type(GetTime) == "function" and N(GetTime()) or 0 end

-- What Mod.Data is asked with. Only the acts and the code under [end] change it.
--   on, since (when it came), open (an Open waits for the end) and wait (its waitCrew, D.SetOnline)
Mod.Kept = { setup = { view = "setup", since = 0 } }

-- draws the setup again, or puts it away (set by the drawing below)
local redraw = {}
local function again(view)
	if redraw[view] then redraw[view]() end
end

-- [data]

-- "Riders who leave without paying", read as Settings' three-way choice does
local function leaversNow(o)
	return o.autoBlock ~= true and "off" or (o.tellBlocked == true and "tell" or "quiet")
end

-- The rows, in the language shown now: id, line (what happens), value (the setting as it is) and the answers { value, words, tooltip }.
-- SET, in the acts, sets them.
local function rows()
	local o = opts()
	local replyTip = W.L["Whispers once to a clear public request for your place. Once an hour per person; never in combat, an instance or a ride."]
	local inviteTip = W.L["Invites whisperers and app requests, 1.5 s apart. A place you don't summon to waits in your list. Off: click a name to invite."]
	local blockTip = W.L["A rider who was summoned, landed and left the group owing gold is blocked by themselves (Undo for 10 seconds)."]
	return {
		{ id = "reply", line = W.L["Someone in chat yells for a summon."], value = o.autoReply ~= false, answers = {
			{ true, W.L["Whisper them"], replyTip },
			{ false, W.L["Let them yell"], W.L["Wuber leaves them alone. You can still answer them yourself."] } } },
		{ id = "invite", line = W.L["Someone whispers you for a ride."], value = o.autoInvite ~= false, answers = {
			{ true, W.L["Invite them"], inviteTip },
			{ false, W.L["I'll do it"], inviteTip } } },
		-- (Drive.Careful: on, a request that names less than the driver's price is not answered or invited; off, it is answered
		-- at the driver's own price unless "Lowest price I accept" is set)
		{ id = "price", line = W.L["They offer less than your price, plus a smile."], value = o.skipLowOffers ~= false, answers = {
			{ true, W.L["Skip them"], W.L["Wuber does not invite or whisper someone in public chat or in a whisper who offers less than your price, like 70s when you ask 1g. A request with no price still counts."] },
			{ false, W.L["Tell them my price"], W.Lf("Answered riders are asked your own price. To take less, set %s.", W.L["Lowest price I accept"]) } } },
		{ id = "leavers", line = W.L["They land and run. No gold, no goodbye."], value = leaversNow(o), answers = {
			{ "quiet", W.L["Block"], blockTip },
			{ "tell", W.LC("setup", "Block and tell them"), blockTip .. " " .. W.L["A blocked player who asks again gets one whisper saying why (at most once every ten minutes)."] },
			{ "off", W.L["Let it go"], W.L["Nothing happens: the rider stays unblocked and you only get a toast."] } } },
		{ id = "clickers-none", line = W.L["Your clickers log off for dinner."], value = o.clickersOffline == true, answers = {
			{ false, W.L["Wait for them"], W.L["Riders can't see you until two clickers are back. Then it goes on by itself."] },
			{ true, W.L["Stay open"], W.L["For power users: stay open and take riders while your clickers are logged out. Log them in when a rider is waiting; nothing is summoned until enough of them can click."] } } },
	}
end

-- arg: { open }. out: intro, rows ({ id, art, line, value, act, answers = { { value, label, tip } } }: a click on an answer is
-- act({ row = id, value = value })) and done (the one gold button)
local function setupData(arg, out)
	out.intro, out.rows = W.L["Click what you want Wuber to do."], {}
	for i, r in ipairs(rows()) do
		local answers = {}
		for k, a in ipairs(r.answers) do answers[k] = { value = a[1], label = a[2], tip = a[3] } end
		out.rows[i] = { id = r.id, art = type(D.SETUP_ART) == "table" and D.SETUP_ART[r.id] or nil, line = r.line, value = r.value,
			act = "answer", answers = answers }
	end
	out.done = { label = arg.open and W.L["Start driving"] or W.L["Done"], act = "done",
		tip = W.L["Keeps every setting as it is now. Run the setup again any time from Settings, Driving."] }
	return out
end

local VIEWS = { setup = setupData }
function Mod.Data(arg, out) return VIEWS[arg.view](arg, out or {}) end

-- [acts]
-- They answer true, or false and why: "gone" (it is no longer up), "changed" (there is no such row or answer),
-- "early" (the second click of a double click on what opened it: nobody can have read it yet).

local Acts = {}
Mod.Acts = Acts
local EARLY = 0.3

-- the saved option Settings sets; DR.SetOpt sends the SETTINGS event the rows of Settings follow
local function setOpt(key, v) call(DR.SetOpt, key, v) end
local function setter(key) return function(v) setOpt(key, v and true or false) end end
local SET = { reply = setter("autoReply"), invite = setter("autoInvite"), price = function(v)
		-- (both answers are without a "Lowest price I accept": one typed before would let riders have it for less than the driver's own price)
		call(DR.SetLowestPrice, nil)
		setOpt("skipLowOffers", v and true or false)
	end, ["clickers-none"] = setter("clickersOffline"),
	leavers = function(v)
		setOpt("autoBlock", v ~= "off")
		if v ~= "off" then setOpt("tellBlocked", v == "tell") end
	end }

-- a driver whom a version before 3.0.0 left paused for the setup takes riders again
local function letGo(c)
	if not (c and c.youDecideHeld) then return end
	c.youDecideHeld = nil
	if type(DR.SetPaused) == "function" then call(DR.SetPaused, false, "the-setup-is-closed") end
	if type(D.Refresh) == "function" then call(D.Refresh) end
end

-- the setup ends (Done, the x): seen, saved; the Open that waited goes ahead
local function finish()
	local c, k = Char(), Mod.Kept.setup
	if c then c.youDecide = D.SETUP_VERSION end
	local open, wait = k.open, k.wait
	k.on, k.open, k.wait = nil, nil, nil
	again("setup")
	letGo(c)
	if type(UI.UpdateSettings) == "function" then pcall(UI.UpdateSettings) end
	if type(D.Refresh) == "function" then call(D.Refresh) end -- (the Drive page: its card with the big button becomes a row)
	if open and type(D.SetOnline) == "function" then D.SetOnline(true, wait) end
	return true
end

local function offered(id, value)
	for _, r in ipairs(rows()) do
		for _, a in ipairs(r.id == id and r.answers or {}) do
			if a[1] == value then return true end
		end
	end
	return false
end

-- an answer: the same setting Settings sets, at once. arg: { row, value }
function Acts.answer(arg)
	local k = Mod.Kept.setup
	if not k.on then return false, "gone" end
	local why = not offered(arg.row, arg.value) and "changed" or now() - k.since < EARLY and "early" or nil
	if why then
		again("setup") -- (the row lights the clicked answer by itself: back to what is set)
		return false, why
	end
	SET[arg.row](arg.value)
	return true
end

function Acts.done()
	if not Mod.Kept.setup.on then return false, "gone" end
	return finish()
end

-- [draw]

local LIFT_OVER = { "WuberFrame", "WuberDriveButton", "WuberDriveMini", "WuberGoButton" } -- the overlays the setup goes above
local SETUP_W, SMALL_W = 440, 312 -- (312: over the phone's own screen, 328 wide on the smallest display, or where only so much is left beside it)
local ART, SMALL_ART = 60, 32
local EDGE = 12 -- from the phone and the screen's edge

-- a slot button over the page is laid again when a card comes or goes (UI.Cover does it for every UI.Float, once it is there)
local function sync()
	if type(UI.Cover) ~= "function" and not W.InCombat() and type(UI.SyncSecure) == "function" then W.Safe("secure", UI.SyncSecure) end
end

-- UIParent's size and where its lower left corner is, in its units
local function ground()
	local ox, oy = W.Mod("UI.Kit").ScreenOrigin()
	local ue = N(UIParent:GetEffectiveScale()) or 1
	return N(UIParent:GetWidth()) or 0, N(UIParent:GetHeight()) or 0, ox / ue, oy / ue
end

-- the Wuber window's screen and its handset (bezel, status bar, home strip), from that corner; nil while it is shut
local function phoneBoxes()
	local win = UI and UI.state and UI.state.win or rawget(_G, "WuberFrame")
	if not (win and win:IsShown()) then return nil end
	local ue, we = N(UIParent:GetEffectiveScale()), N(win:GetEffectiveScale())
	local l, r, b, t = N(win:GetLeft()), N(win:GetRight()), N(win:GetBottom()), N(win:GetTop())
	if not (ue and we and ue > 0 and l and r and b and t) then return nil end
	local k = we / ue
	local ph = UI.PHONE or {}
	local bz, st, hm = N(ph.bezel) or 0, N(ph.status) or 0, N(ph.home) or 0
	local _, _, ox, oy = ground()
	local screen = { l = l * k - ox, r = r * k - ox, b = b * k - oy, t = t * k - oy }
	local hand = { l = (l - bz) * k - ox, r = (r + bz) * k - ox, b = (b - bz - hm) * k - oy, t = (t + bz + st) * k - oy }
	return screen, hand
end

local function besidePhone(hand, wide, sw) return not hand or hand.r + EDGE + wide <= sw or hand.l - EDGE - wide >= 0 end
-- how wide the setup is: the wide one where that has room beside the phone (or the phone is shut)
local function setupWidth()
	local _, hand = phoneBoxes()
	return besidePhone(hand, SETUP_W, (ground())) and SETUP_W or SMALL_W
end

-- does it lie over the big button, the small console or Post advert (one that came or moved after the setup did)?
local function overButton(c)
	local Kit = W.Mod("UI.Kit")
	local mine = Kit.rectOf(c)
	for i = 2, #LIFT_OVER do
		local o = rawget(_G, LIFT_OVER[i])
		if mine and type(o) == "table" and type(o.IsVisible) == "function" and o:IsVisible() and Kit.hits(mine, Kit.rectOf(o) or {}) then return true end
	end
	return false
end

local function within(v, most) return math.max(0, math.min(v, most)) end

-- where the setup stands (left, bottom). It looks again only when the window came, went or moved, or a button came
-- under it. nil: UI.Float finds the place, beside the window; where the phone leaves no room at its sides: whole over the phone's
-- screen, never across the phone's edge. Dragged: the left and top edge it was dragged to, moved only as far as the screen asks
local refit
local function stand(c)
	local sw, sh, ox, oy = ground()
	if c.dragged then return within(c.dragged[1], sw - c.wide), within(c.dragged[2] - c.tall, sh - c.tall) end
	local screen, hand = phoneBoxes()
	local mark = ("%.0f %.0f"):format(sw, sh)
	if hand then mark = ("%s %.0f %.0f %.0f %.0f"):format(mark, hand.l, hand.r, hand.b, hand.t) end
	if c.open and mark == c.mark and not overButton(c) then return c:GetLeft() - ox, c:GetTop() - oy - c.tall end
	c.mark = mark
	if c.open and setupWidth() ~= c.wide then W.After(0, function() if c.open and not c.dragged then refit(c) end end) end
	if besidePhone(hand, c.wide, sw) then return nil end
	return (screen.l + screen.r - c.wide) / 2, math.max(EDGE, (screen.b + screen.t - c.tall) / 2)
end

-- what this screen changes on a shared card: fill whole, edge as strong at the foot as at the top. Asked again with each theme
local function dress(c, paint)
	paint()
	T.OnTheme(c, paint)
end

-- One row: the picture, and beside it the line with its answers under it. On the small card the answers take the whole width.
local function buildRow(parent, d)
	local r = CreateFrame("Frame", nil, parent)
	r.art = r:CreateTexture(nil, "ARTWORK")
	r.line = T.Text(r, "body", "white", "LEFT", "medium")
	local choices = {}
	for i, a in ipairs(d.answers) do choices[i] = { value = a.value, label = a.label, tip = a.tip } end
	r.seg = T.Segmented(r, choices, d.value, function(v) UI.Act(Mod, d.act, { row = d.id, value = v }) end, 280, 30, { pad = 7 })
	function r.Fit(self, width)
		local small = width < 340
		local lead = small and 0 or 4 -- (more air between the rows where there is room)
		local px, gap = self.art:IsShown() and (small and SMALL_ART or ART) or 0, T.Look("gap.usual")
		local x = px > 0 and px + gap + 4 or 0
		local under = small and 0 or x
		local lineH, segH = T.FitPart(self.line, width - x), T.FitPart(self.seg, width - under)
		local top = small and math.max(px, lineH) or lineH
		local all = top + gap + segH
		local down = small and 0 or math.max(0, math.floor((px - all) / 2)) -- (a line and its answers stand at the middle of a taller picture)
		self.art:SetSize(math.max(1, px), math.max(1, px))
		self.art:ClearAllPoints()
		self.art:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -lead - (small and 0 or math.max(0, math.floor((all - px) / 2))))
		self.line:ClearAllPoints()
		self.line:SetPoint("TOPLEFT", self, "TOPLEFT", x, -lead - down - math.floor((top - lineH) / 2))
		self.seg:ClearAllPoints()
		self.seg:SetPoint("TOPLEFT", self, "TOPLEFT", under, -lead - down - top - gap)
		local h = lead + (small and all or math.max(px, all))
		self:SetSize(width, h)
		return h
	end
	return r
end

local setup
local function buildSetup()
	if setup then return setup end
	local c = UI.Float("WuberYouDecide", { near = "window", at = stand, width = SETUP_W, title = W.L["You Drive, You Decide"],
		closeTip = W.L["Keeps every setting as it is now. Run the setup again any time from Settings, Driving."],
		onClose = function(byPlayer)
			if byPlayer then return UI.Act(Mod, "done") end
			Mod.Kept.setup.on = nil
		end })
	-- fully opaque, also over the Drive page (UI.Float's own fill is a little see-through)
	c.bg = c.card.surface.fill
	dress(c, function() c.bg:SetColor(T.Look("float.fill"), 1) end)
	c.close = c.x
	-- over everything that is not a tooltip, also the big button docked in the Drive page: UI.Float asks for the layer
	-- above what it knows to be under it, and nothing lower is taken here
	local setStrata, Kit = c.SetFrameStrata, W.Mod("UI.Kit")
	function c.SetFrameStrata(self, strata)
		if Kit.strataRank(strata) < Kit.strataRank("FULLSCREEN_DIALOG") then strata = "FULLSCREEN_DIALOG" end
		setStrata(self, strata)
	end
	c:SetMovable(true)
	c:RegisterForDrag("LeftButton")
	safeScript(c, "OnDragStart", function(self) if not W.InCombat() then self:StartMoving() end end)
	safeScript(c, "OnDragStop", function(self)
		self:StopMovingOrSizing()
		local _, _, ox, oy = ground()
		self.dragged = { self:GetLeft() - ox, self:GetTop() - oy }
	end)
	c:HookScript("OnShow", sync)
	c:HookScript("OnHide", sync)

	local col = c.column
	c.intro = T.Text(col.body, "sub", "quiet", "LEFT")
	col:Add(c.intro)
	c.rows = {}
	c.air = CreateFrame("Frame", nil, col.body) -- (between the last row and the button)
	c.air:SetSize(1, T.Look("gap.small"))
	col:Add(c.air, { gap = 0 })
	col:Before(c.air)
	c.done = T.Pill(col.foot, W.L["Done"], "primary", SETUP_W, T.Look("main.h"))
	col:Foot(c.done)
	setup = c
	return c
end

local ROW = { "art", "line" } -- (T.Changed knows a list by the table it is)
local setupOut = {}
local function fillSetup(c, k)
	local d = Mod.Data(k, setupOut)
	c.intro:SetText(d.intro)
	for i, row in ipairs(d.rows) do
		local r = c.rows[i]
		if not r then
			r = buildRow(c.column.body, row)
			c.rows[i], r.id = r, row.id
			c.column:Add(r, { gap = "gap.usual" })
		end
		if T.Changed(r, row, ROW) then
			r.art:SetTexture(row.art)
			r.art:SetShown(row.art ~= nil)
			r.line:SetText(row.line)
		end
		if r.seg.value ~= row.value then r.seg:SetValue(row.value) end
	end
	c.done:Offer(d.done, Mod)
	c.column:Layout()
end
local function paintSetup()
	local k, c = Mod.Kept.setup, setup
	if not c then return end
	if not k.on then return c:Close() end
	fillSetup(c, k)
	return c
end
redraw.setup = paintSetup

-- as wide as there is room for
function refit(c)
	c.wide = setupWidth()
	c.title:SetWidth(c.wide - 2 * T.Look("pad.card") - 28) -- (beside the x)
	c.column:Layout(c.wide)
	paintSetup()
	if c.open then
		c.mark = nil
		c:Open(true)
	end
end

-- [end]

-- the setup card goes along while the window is dragged; then it looks for its place again
W.Listen("WINDOW_DRAG", function(on)
	local c, win = setup, UI.state and UI.state.win
	if not (on and c and c.open and not c.dragged and win and win:IsShown()) then return end
	local k = win:GetEffectiveScale() / c:GetEffectiveScale()
	local x, y = c:GetLeft() - win:GetLeft() * k, c:GetTop() - win:GetTop() * k
	c:ClearAllPoints()
	c:SetPoint("TOPLEFT", win, "TOPLEFT", x, y)
end)

---------------------------------------------------------------------------
-- When the setup comes, and when it is over
---------------------------------------------------------------------------

local function raidMode() return D.kit and type(D.kit.RaidMode) == "function" and D.kit.RaidMode() == true end

-- Whether the setup is still to be shown to this character: a driver selling summons (not raid summons, not a crew
-- helper, not while another addon drives) who has not seen it to its end.
function D.SetupDue()
	local c = Char()
	if not c or N(c.youDecide) and N(c.youDecide) >= D.SETUP_VERSION then return false end
	if dr("Lock") then return false end
	if type(D.Role) == "function" and D.Role() ~= "driver" then return false end
	if raidMode() then return false end
	return true
end

function D.SetupShown() return setup ~= nil and setup.open == true end

-- the page shown now: 0, the only one; nil while it is not up
function D.SetupPage() return D.SetupShown() and 0 or nil end

-- the end, from code (the tests; the setup's own Done and x are the same)
function D.SetupDone() return finish() end

local function openIt()
	local k = Mod.Kept.setup
	local c = buildSetup()
	k.on, k.since = true, now()
	c.dragged, c.mark = nil, nil
	if c.open and c.wide == setupWidth() then paintSetup() else refit(c) end
	local ok, why = c:Open(true) -- (the player asked for it: nothing holds it back)
	if ok == false then k.on = nil end -- (no room for it on the screen)
	return ok, why
end

-- Shows the setup. why: "again" (a click of the player's, in Settings or on the Drive page: shown even when seen), "open" (an Open
-- waits for the end; wait: its waitCrew)
function D.ShowSetup(why, wait)
	if why ~= "again" and not D.SetupDue() then return false end
	if why == "open" then Mod.Kept.setup.open, Mod.Kept.setup.wait = true, wait end
	if why ~= "again" and D.SetupShown() then -- (Open pressed again beside it: it stays where it is)
		paintSetup()
		return true
	end
	return openIt()
end

-- a setting changed elsewhere (Settings, a slash command) while the setup shows: its row follows
W.Listen("SETTINGS", function(key)
	if D.SetupShown() and type(key) == "string" and key:find("^drive%.") then paintSetup() end
end)

-- A logout with the setup up left the driver of an older version paused for it: they take riders again. Nothing comes at a login: a
-- driver who was open before stays open, with their own price and settings.
W.OnLogin(function() W.Safe("you decide", function() letGo(Char()) end) end)

---------------------------------------------------------------------------
-- Whether the Drive page still asks about today's WUBER HOUR (2.9.1)
---------------------------------------------------------------------------

-- Yes for a driver of their own service from 16:15 to the end of the hour, not in raid mode, until they answered for today or said
-- "every day". (UI.Driver.Draw's row "hour" asks this.)
function D.ShowWuberHourCard()
	if StateMod.RaidMode() or D.Role() == "helper" then return false end
	if type(DR.Lock) == "function" and call(DR.Lock) then return false end
	if type(DR.IsCaptain) == "function" and call(DR.IsCaptain) == false then return false end
	local win = type(W.WuberHourWindow) == "function" and W.WuberHourWindow() or nil
	if win ~= "pre" and win ~= "active" then return false end
	local ch = Char()
	if type(ch) ~= "table" or ch.wuberHourAuto == true then return false end
	local day = type(W.RealmDay) == "function" and W.RealmDay() or nil
	return day ~= nil and ch.wuberHourJoinDay ~= day and ch.wuberHourSkipDay ~= day
end

---------------------------------------------------------------------------
-- For the layout scenes and the in-game screen checks
---------------------------------------------------------------------------

Mod.build, Mod.layout = buildSetup, paintSetup
Mod.card = function() return setup end
-- (the layout scene console_yd_first and the in-game screen checks) the overlay drawn over the shown card, or nil: its name, strata, level
local STRATA_RANK = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
function Mod.coveredBy(f)
	if not (f and f:IsShown()) then return nil end
	local Kit = W.Mod("UI.Kit")
	local mine = Kit.rectOf(f)
	local function key(o) return (STRATA_RANK[o:GetFrameStrata()] or 0) * 100000 + (N(o:GetFrameLevel()) or 0) end
	for _, name in ipairs(LIFT_OVER) do
		local o = rawget(_G, name)
		if type(o) == "table" and o ~= f and type(o.IsVisible) == "function" and o:IsVisible() and key(o) >= key(f)
			and mine and Kit.hits(mine, Kit.rectOf(o) or mine) then
			return ("%s %s/%s"):format(name, tostring(o:GetFrameStrata()), tostring(o:GetFrameLevel()))
		end
	end
	return nil
end
-- (the layout check's scenes, tests/layout/you_decide_screens.lua, and the in-game screen checks) the page shown as it is, with
-- no setting changed and nothing saved; tourHide puts it away again. id: 0, the only page; open: as when an Open waits (the button
-- says Start driving)
function Mod.tourShow(id, open)
	Mod.Kept.setup.open, Mod.Kept.setup.wait = open and true or nil, nil
	return openIt()
end
function Mod.tourHide()
	local k = Mod.Kept.setup
	k.on, k.open, k.wait = nil, nil, nil
	if setup then setup:Hide() end
end
