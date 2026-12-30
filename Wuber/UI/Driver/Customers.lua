-- Module: UI.Driver.Customers
-- Purpose: the customer book on the driver's console (round 9, Y1 and Y3): the row menu's "Get Wuber",
--   "Note..." and "Gift ride" items, the note and gift marks on queue rows and their tooltip lines, the
--   Note sheet (the note, "Gift ride" while they have a ride to give away, the facts from the log) and the Customers screen (search,
--   newest ride first; the footer's Customers link). Where "Get Wuber" isn't offered, the
--   menu, the Note sheet and the Customers pane say why; the list says it scrolls; Save says only
--   what it did, and an empty Save over a note asks once before it removes it.
-- API: D.CustomerTip, D.PaintMarks, D.CustomerFacts, D.screens.note, D.screens.customers, D.FOLD.customers; Mod.WhyInvite (/wuber why: why "Invite to Wuber" is not on the card
--   beside the list), Mod.Data, Mod.Kept, Mod.Acts (the screens as plain data and named actions), Mod.side (the card beside the list)
--   (design 4, H) a rider who left owing gets one more button on the Note sheet and the card beside the list (Advanced only):
--   "Don't serve again until <date>" (Drive.Book's DR.ServeHold: the driver's own, never sent), a click sets or lifts it
-- Internals: guarded / unread / tooSoon (a click waits until what is under the mouse can have been read; a row's click is for the
--   customer it showed as the button went down); on the page: buildRow / rowFit / paintRow, setRows + grow (the rows of one screen
--   first, the others some a frame), buildSearch, buildNone (the empty page); buildRecord / paintRecord (one customer's record: the
--   same parts on the Note sheet and in the card beside the list), typed (what is in the note box goes to Mod.Kept);
--   liveCustomer (the queue's own customer), appWhy / APP_WHY (why no "Get Wuber"), saveNote (one Save's outcome)
-- Uses: UI.Driver.Screens
-- Later: UI.Driver.Draw (D.SidePane, D.WideLayout's D.wide, run time); the "Mail seen" line on a row's
--   tooltip and under a customer's name is Drive.Mail's (DR.MailNote, through the customer book)
-- Events: none; UI.Driver.Sheets' row menu
--   and UI.Driver.Crew's member cards read Mod.Data and Mod.Acts, UI.Driver.Rows calls D.CustomerTip / D.PaintMarks;
--   the data is Drive.Book's; the menu's "Get Wuber" pick is UI.Driver.Rows' D.ToggleGetApp, as the row's pill
-- Standalone: no
-- Test: tests/ui/driver/customers_test.lua
--   tests/v3_customers: data_test.lua, acts_test.lua, screen_test.lua (clicks, double clicks, long lists)
-- From: new in Wuber 2.3.0 round 9 (FIXROUND-2.3.0 items 1 and 3)
--
-- Nothing here is made until it is first used (a row with a note, the menu opened, the screen shown),
-- so a driver without notes has the same frames as before. The note is the driver's alone: only this
-- driver and the crew windows it marked "My own account" (on their Crew cards) ever see it
-- (Drive.Book), never the rider.

local _, W = ...
local Mod = W.Module("UI.Driver.Customers", { "UI.Driver.Screens" })
local ScreensMod = W.Mod("UI.Driver.Screens")
local dr, nameOf, safeScript = ScreensMod.dr, ScreensMod.nameOf, ScreensMod.safeScript
local setShown, short, st, toast = ScreensMod.setShown, ScreensMod.short, ScreensMod.st, ScreensMod.toast
local T = W.Theme
-- (2.7.1) a customer's name as drawn (W.ShowName: "Streaming: hide names")
local function shown(n) return W.ShowName(W.Str(n) or "?", "rider", "as") end

local DR = W.Drive
local D = W.Driver

local S, N = W.Str, W.Num

local function adv() return type(W.Advanced) ~= "function" or W.Advanced() == true end

local LIST_MAX = 100 -- rows drawn on the Customers screen (search for the rest)
local REMOVE_SECS = 5 -- an empty Save over a note asks this long ("Remove note?")
local SAVED_SECS = 2 -- a Save says "Saved" with a tick this long (round 12)
local SAVED_CLOSE = 1.2 -- the folded Note sheet closes this long after its Save

-- "19 Nov" (an epoch), or nil
local function dayText(t)
	t = N(t)
	if not t or type(date) ~= "function" then return nil end
	local shownDate = W.Locale and W.Locale.ShortDate and W.Locale.ShortDate(t)
	if shownDate then return shownDate end
	local ok, s = pcall(date, "%d %b", t)
	if not ok or type(s) ~= "string" then return nil end
	return (s:gsub("^0", ""))
end

local function giftedLine(at) return W.Lf("Gifted on %s: you gave them a ride as a gift.", dayText(at) or "?") end

local function entry(name)
	local rec = dr("BookEntry", name)
	return type(rec) == "table" and rec or nil
end

local function giftOf(name)
	local rec = entry(name)
	return rec and N(rec.gift) or nil
end

local liveCustomer

-- "3 rides with you · last 12 Nov · Orgrimmar" (from the earnings log), or "No rides with you yet"
local function factsText(name)
	local f = dr("CustomerFacts", name)
	if type(f) ~= "table" or (N(f.rides) or 0) < 1 then return W.L["No rides with you yet"] end
	local parts = { W.Plural(N(f.rides) or 0, "%d ride with you", "%d rides with you") }
	local day = dayText(f.last)
	if day then parts[#parts + 1] = W.Lf("last %s", day) end
	if S(f.place) then parts[#parts + 1] = W.Clean(W.PlaceLabel(S(f.place)), 24) end
	-- (playtest) the tip of the last ride and the total, worked out from the logged payments
	local lastTip, lastPrice, total = N(f.lastTip), N(f.lastPrice), N(f.tipTotal)
	if lastTip and lastPrice and lastPrice > 0 then
		if lastTip > 0 then
			parts[#parts + 1] = W.Lf("tipped %s (%d%%)", W.Money(lastTip), math.floor(lastTip * 100 / lastPrice + 0.5))
		else
			parts[#parts + 1] = W.L["no tip"]
		end
	end
	if total and total > 0 and (total ~= lastTip or (N(f.rides) or 0) > 1) then parts[#parts + 1] = W.Lf("%s tipped in all", W.Money(total)) end
	return table.concat(parts, " · ")
end
D.CustomerFacts = factsText

---------------------------------------------------------------------------
-- The row menu (UI.Driver.Sheets): "Get Wuber", and Note... | Gift ride on one row
---------------------------------------------------------------------------

local function getappWords(state)
	if state == "queued" then
		return W.L["Cancel \"Get Wuber\""], W.L["Not sent yet: your next big-button click would send it"]
	end
	return W.L["Send \"Get Wuber\""], W.L["Your next big-button click whispers how to get Wuber"]
end

-- why "Get Wuber" isn't offered (DR.GetAppState), as the menu line and its sub
local APP_WHY = W.LWords(function() return {
	app = { W.L["Already uses Wuber"], W.L["No need to tell them about it"] },
	crew = { W.L["Already uses Wuber"], W.L["One of your crew"] },
	sent = { W.L["Sent \"Get Wuber\" today"], W.L["Once a day per rider: again tomorrow"] },
	off = { W.L["\"Get Wuber\" is off"], W.L["Whispers are off, or its message is empty (Messages)"] },
} end)

-- the live queue customer of this name (its "Get Wuber" may be queued), else a plain one
local function customerOf(name)
	local k = W.Key(S(name) or "")
	local cs = DR.customers
	local c = k and type(cs) == "table" and cs[k] or nil
	if type(c) ~= "table" and type(cs) == "table" then
		for _, x in pairs(cs) do
			if type(x) == "table" and S(x.name) and (x.name == name or W.Key(x.name) == k) then c = x end
		end
	end
	return type(c) == "table" and c or { name = name, key = k }
end

-- the queue's own customer of this name (what a queue row acts on), or nil
function liveCustomer(name)
	local c = customerOf(name)
	local cs = DR.customers
	if type(cs) == "table" and c.key and cs[c.key] == c then return c end
	return nil
end

-- one short line on this customer's Wuber: why "Get Wuber" isn't offered, or that it waits (nil: say
-- nothing). brief: the short form for a header; c: their queue row's customer, when the caller has it.
local function appWhy(name, brief, c)
	if not S(name) then return nil end
	local state = dr("GetAppState", type(c) == "table" and c or customerOf(name), true) -- read only (painting)
	if APP_WHY[state] then return APP_WHY[state][1] end
	if state == "queued" then return brief and W.L["\"Get Wuber\" queued"] or W.L["\"Get Wuber\" goes with your next big-button click"] end
	return nil
end

---------------------------------------------------------------------------
-- Queue rows (UI.Driver.Rows): the marks and the tooltip lines
---------------------------------------------------------------------------

-- (D.RowTip) the note and the stamp, only when there are some
function D.CustomerTip(c, lines)
	if type(c) ~= "table" or not S(c.name) then return end
	local rec = entry(c.name)
	if rec and S(rec.note) then lines[#lines + 1] = W.Lf("Note: %s", W.Clean(rec.note, 200)) end
	if rec and N(rec.gift) then lines[#lines + 1] = giftedLine(rec.gift) end
	if dr("GetAppState", c) == "queued" then lines[#lines + 1] = W.L["\"Get Wuber\" goes with your next big-button click."] end
	-- (payment by mail, Drive.Mail) "Mail seen: 5g from Dan, 21 Nov.": what lay in the mailbox, never "paid"
	local mail = S(dr("MailNote", c.name))
	if mail then lines[#lines + 1] = mail end
end

-- (D.PaintRow; c = nil for a raid row) a small note mark (top-right) and gift mark (bottom-left) on the ring, made on first use
function D.PaintMarks(r, c)
	local rec = type(c) == "table" and S(c.name) and entry(c.name) or nil
	local hasNote, hasGift = rec ~= nil and S(rec.note) ~= nil, rec ~= nil and N(rec.gift) ~= nil
	if hasNote and not r.noteMark then
		r.noteMark = T.Icon(r, "note", 13, "glow", "OVERLAY")
		r.noteMark:SetPoint("CENTER", r.disc, "TOPRIGHT", -2, -3)
	end
	if hasGift and not r.giftMark then
		r.giftMark = T.Icon(r, "gift", 13, "glow", "OVERLAY")
		r.giftMark:SetPoint("CENTER", r.disc, "BOTTOMLEFT", 2, 3) -- bottom-left: the Pioneer badge has the top-left
	end
	if r.noteMark then setShown(r.noteMark, hasNote) end
	if r.giftMark then setShown(r.giftMark, hasGift) end
	-- round 12 (the author's marks test): a tooltip showing on this row follows a note or stamp saved (or synced)
	-- under it; redrawn only when its words changed
	if r.wuberTipShown and type(c) == "table" and type(D.RowTip) == "function" then
		local okT, tip = pcall(D.RowTip, c)
		if okT and tip ~= r.shownTip then
			r.shownTip = tip
			T.RefreshTip(r)
		end
	elseif not r.wuberTipShown then
		r.shownTip = nil
	end
end

---------------------------------------------------------------------------
-- What the record's buttons say about themselves
---------------------------------------------------------------------------

-- (design 4, H) "Don't serve again until <date>": the driver's own hold on a rider who left owing (Drive.Book).
-- The words, in one table so the author can swap them. The label shows the date it ends (when set) or would end.
local SERVE = W.LWords(function() return {
	LABEL = W.L["Don't serve again until "],
	TIP = W.L["Don't serve again"],
	TIP_OFF = W.L["For %d days Wuber will not invite this rider by itself or whisper them back; their request stays on your list for you to decide. Only you see this: they are never told and it is never sent to anyone."],
	TIP_ON = W.L["Wuber is not inviting or answering this rider by itself until then. Their request still shows on your list. Click to take it off."],
} end)

local function serveTip(name)
	if N(dr("ServeHold", name)) then return SERVE.TIP_ON end
	return SERVE.TIP_OFF:format(DR.BOOK.HOLD_DAYS)
end

local function giftTip(name) return W.Lf("Gift %s's ride: no fare, no reminder, nobody is blocked.", short(name)) end

---------------------------------------------------------------------------
-- (#757) Block / Unblock from a customer's record, reusing the queue's block dialog and blocklist
---------------------------------------------------------------------------

local function blockOf(name)
	local k = W.Key(S(name) or "")
	if not k then return nil end
	local e = dr("BlockEntry", k)
	if type(e) == "table" then return e end
	return nil
end

local function canBlock(name)
	local k = W.Key(S(name) or "")
	if not k then return false end
	if dr("IsCrewKey", k) == true then return false end
	return true
end

local function openBlockDialog(name)
	name = S(name)
	if not name or not canBlock(name) then return false end
	local lc = liveCustomer(name)
	-- No .key field on target so UI.Driver.Rows' live(c) accepts past customers who are no longer in DR.customers
	-- while DR.Blacklist still keys by W.Key(name) and removes any matching live queue entry.
	local target = { name = (lc and S(lc.name)) or name, raid = false }
	if lc then
		target.paid = lc.paid
		target.state = lc.state
	end
	if type(D.ShowSheet) ~= "function" or D.ShowSheet("menu", target) ~= true then return false end
	local menu = st.menu
	if type(menu) ~= "table" or type(menu.pick) ~= "function" then return false end
	local reason = "blocked by hand"
	if lc and (N(lc.paid) or 0) == 0 and (lc.state == "arrived" or lc.state == "waiting") then
		reason = "didn't pay"
	end
	if menu.reason and type(menu.reason.SetText) == "function" then menu.reason:SetText(reason) end
	menu.pick("block")
	return true
end

local function blockClick(name)
	name = S(name)
	if not name then return nil end
	if blockOf(name) then
		dr("Unblock", name)
		local who = shown(name:find("%u") and name or nameOf(name))
		toast(W.Lf("%s can ride with you again", who), "info")
		D.Refresh(true)
		return "unblocked"
	end
	if openBlockDialog(name) then return "dialog" end
	return nil
end

-- the card beside the list, once the window has opened wide on the Customers page
local side
local function isWide() return side ~= nil and D.Wide("customers") end

-- for other modules (REFACTOR-MAP section 2)
Mod.dayText = dayText
Mod.factsText = factsText

-- (REC-01) /wuber why: why "Invite to Wuber" is not on the card beside the list, read only.
-- nil when it shows, or when nobody is picked there.
local INVITE_WHY = W.LWords(function() return {
	live = W.L["Invite to Wuber: only for a rider in your queue now."],
	app = W.L["Invite to Wuber: this rider already has Wuber."],
	crew = W.L["Invite to Wuber: this rider is one of your crew."],
	sent = W.L["Invite to Wuber: already sent today."],
	raid = W.L["Invite to Wuber: not in raid mode."],
	off = W.L["Invite to Wuber: whispers to customers are off."],
	empty = W.L["Invite to Wuber: your whisper text is empty."],
} end)
function Mod.WhyInvite()
	local s = st.screens.customers
	local name = s and isWide() and S(s.picked)
	if not name then return nil end
	local f = s.frame
	if not (f and f.IsVisible and f:IsVisible()) then return nil end
	local lc = liveCustomer(name)
	if not lc then return INVITE_WHY.live end
	local state = dr("GetAppState", lc, true)
	-- (DR.GetAppState says "off" for both: whispers off, or the Get Wuber text cleans to nothing)
	if state == "off" and dr("ChatMode") ~= "off" then state = "empty" end
	return INVITE_WHY[state]
end

---------------------------------------------------------------------------
-- A click on something nobody can have read yet does nothing: for half a second after other words stand under a mouse that lies
-- still ("Block" becomes "Unblock", another customer comes to the top, the sheet opens where the row was) the
-- second click of a double click would do the new thing. A mouse that moved to a button has seen it.
---------------------------------------------------------------------------
local UNREAD, STILL = 0.5, 8 -- seconds; pixels of the screen
local function unread(v)
	v.unreadAt = GetTime()
	v.unreadX, v.unreadY = GetCursorPosition()
end
local function tooSoon(v)
	if not v.unreadAt or GetTime() - v.unreadAt >= UNREAD or not v.frame:IsMouseOver() then return false end
	local x, y = GetCursorPosition()
	return math.abs(x - v.unreadX) <= STILL and math.abs(y - v.unreadY) <= STILL
end
-- this file's acts for a part of the screen (v.Flush: what is in its note box goes to the page's memory before anything else is done)
local function guarded(v)
	return { Acts = setmetatable({}, { __index = function(_, name)
		return function(arg)
			if tooSoon(v) then return false, "unread" end
			if v.Flush then v:Flush() end
			return W.UI.Act(Mod, name, arg)
		end
	end }) }
end

---------------------------------------------------------------------------
-- Version 3: what the screens show, as plain data, and what a click does, as named actions. The drawing asks nobody else.
-- One Data for every view of this file, picked by arg.view:
--   "customers"  the page, and in the wide window the picked customer beside it (out.side)
--   "note"       the Note sheet
--   "menu"       this file's items on a rider's row menu       { key or name, raid }
--   "row"        the marks and tooltip lines of a queue row    { key or name }
--   "own"        "This is my own character" on a crew card     { key, name, me, app }
-- The first two are given what the page remembers: Mod.Kept.customers / Mod.Kept.note, made by the act "enter" and
-- changed only by acts: query, picked (a name), wide, name; the note box: textFor (whose), text, was (the note the typing
-- began on); askFor / savedFor (whose "Remove note?" / "Saved" is up); over (the sheet has done its job: close it).
-- Whoever draws the page runs the act "keep" with out.keep when there is one: the customer shown by default is then the
-- pick, and the pane stays on them when another rider pays.
---------------------------------------------------------------------------

-- [data]
local function keyFor(name)
	name = S(name)
	return name and name ~= "?" and W.Key(name) or nil
end

local function setOffer(o, label, act, arg, tip, tipTitle, foot)
	o = o or {}
	o.label, o.act, o.arg, o.tip, o.tipTitle, o.foot, o.style, o.icon = label, act, arg, tip, tipTitle, foot, nil, nil
	return o
end

-- the arg of an offer when one word is not enough: one flat table, used again
local function argOf(o, name)
	local a = o and type(o.arg) == "table" and o.arg or {}
	a.name = name
	return a
end

-- the block list's reason ("" when none was given), or nil: not blocked. (DR.BlockEntry rewrites an entry of an old
-- version when it is read; a data function writes nothing.)
local function blockWhy(k)
	local list = DR.db and DR.db.blocklist
	local v = k and type(list) == "table" and list[k] or nil
	if not v then return nil end
	if type(v) == "table" then v = v.reason end
	return S(v) or ""
end

local function blockWords(why) return W.Lf("Blocked: %s", why ~= "" and W.L[why] or W.L["no reason given"]) end

-- the queue's own customer, by the row's key first, then by name
local function queued(arg)
	local cs = DR.customers
	local c = type(cs) == "table" and S(arg.key) and cs[arg.key] or nil
	return type(c) == "table" and c or liveCustomer(S(arg.name) or S(arg.key))
end

-- whether "Gift ride" can take this fare off now (never a lead: DR.CanGift)
local function canGiftRide(name)
	local c = liveCustomer(name)
	return c ~= nil and dr("CanGift", c) == true
end

-- what is in the note box: the typing while it differs from what it began on, else the book's note
local function boxText(m, k, kept)
	if m.textFor == k and type(m.text) == "string" and m.text ~= m.was then return m.text end
	return kept
end

local function boxData(out, name, k, m)
	local rec = entry(name)
	local kept = rec and S(rec.note) or ""
	local text = boxText(m, k, kept)
	local box = out.box or {}
	out.box = box
	box.id = k -- whose words these are: a field that is typed in may keep its own words only while this stays the same
	box.text, box.max, box.maxBytes = text, 200, DR.BOOK.NOTE_MAX
	box.typed = text ~= kept -- there is something to save
	box.hint = W.L["Anything you want to remember (200 letters)"]
	box.tipTitle = W.L["Note"]
	local noteTip = W.L["One note per rider, 200 letters at most (accented letters count double). Only you and your own windows see it; the rider never does."]
	box.tip = noteTip
	out.privacy = W.L["Only you and your own windows see notes. Never the rider."]
	-- the button says what the next click does: "Remove note?" only while the box is still empty over a kept note
	local asks = m.askFor == k and kept ~= "" and W.Clean(text, DR.BOOK.NOTE_MAX) == ""
	local saved = not asks and k ~= nil and m.savedFor == k
	local arg = argOf(out.save, name)
	arg.view, arg.remove = m.view, asks or nil
	local saveTip = W.L["Keeps the note. To remove one, empty the box and click Save twice. Your own accounts get it too, once each has marked the other on the Crew page."]
	out.save = setOffer(out.save, asks and W.L["Remove note?"] or saved and W.L["Saved"] or W.L["Save"], "save", arg, saveTip, W.L["Save"])
	-- beside the list Save waits quietly until there is something to save; on the sheet it is the main button
	out.save.style = asks and "danger" or m.view == "customers" and not box.typed and "dark" or nil
	out.save.icon = saved and "check" or nil
	out.saveAsks, out.saveDone = asks, saved
end

local function serveData(out, name, k)
	local held = k and N(dr("ServeHold", name)) or nil
	out.serveHeld = held ~= nil
	if not (k and adv() and (held or dr("OwesFare", name) == true and not dr("BlockEntry", k))) then -- (who is blocked for good needs no pause of some days)
		out.serve = nil
		return
	end
	local till = held or ((type(time) == "function" and time() or 0) + DR.BOOK.HOLD_DAYS * 86400)
	local arg = argOf(out.serve, name)
	arg.on = held == nil
	out.serve = setOffer(out.serve, W.Lf("Don't serve again until %s", dayText(till) or ""), "serve", arg, serveTip(name), SERVE.TIP)
	out.serve.style, out.serve.icon = held and "violet" or nil, held and "check" or nil
end

-- the pane's "Get Wuber": the pill for a rider in the queue, else one line saying why not
local function inviteData(out, name)
	local lc = liveCustomer(name)
	local state = lc and dr("GetAppState", lc, true) or nil
	if state == "ok" or state == "queued" then
		local waits = state == "queued"
		local arg = argOf(out.invite, name)
		arg.queued = waits
		out.invite = setOffer(out.invite, waits and W.L["Next click sends"] or W.L["Invite to Wuber"], "invite", arg,
			waits and W.Lf("Queued: your next big-button click whispers %s how to get Wuber. Click again to cancel.", short(name))
			or W.Lf("Your next big-button click whispers %s how to get Wuber (edit it in Messages). At most once a day per rider.", short(name)))
		out.invite.style = waits and "violet" or nil
		out.inviteQueued, out.app, out.inviteWhy = waits, nil, nil
		return
	end
	-- (as Mod.WhyInvite: "off" is both whispers off and an empty text)
	if state == "off" and dr("ChatMode") ~= "off" then state = "empty" end
	out.invite, out.inviteQueued = nil, false
	out.app = appWhy(name)
	out.inviteWhy = INVITE_WHY[lc and state or "live"]
end

-- one customer's record: the Note sheet, or the pane beside the list (pane = true)
local function recordData(out, name, m, pane)
	local k = keyFor(name)
	out.name, out.title = name, shown(name)
	local brief = not pane and appWhy(name, true, liveCustomer(name) or m.who) or nil
	out.sub = not pane and (brief and W.Lf("Your note · %s", brief) or W.L["Your note"]) or nil
	local at = giftOf(name)
	out.facts = factsText(name) .. (at and " · " .. W.Lf("Gifted %s", dayText(at) or "") or "")
	boxData(out, name, k, m)
	-- (3.0.0) only while they have a ride to give away: without one the click wrote a date and nothing else, which read as broken
	-- (and never for a blocked player: "Unblock" stands alone then, and does not move when the ride goes)
	local why = blockWhy(k)
	out.gift = not why and canGiftRide(name) and setOffer(out.gift, W.L["Gift ride"], "giftRide", name, giftTip(name)) or nil
	if out.gift then out.gift.icon = "gift" end
	serveData(out, name, k)
	out.blocked = why and W.L["Blocked"] or nil
	out.blockedTip = why and blockWords(why) or nil
	if why then
		local unblockTip = W.L["They can ask you for summons again. Your crew is told too."]
		out.block = setOffer(out.block, W.L["Unblock"], "unblock", name, unblockTip)
		out.block.style = "dark"
	elseif k and canBlock(name) then
		local blockTip = W.L["They won't be invited or summoned again by your crew. Undo it in Blocked."]
		out.block = setOffer(out.block, W.L["Block"], "block", name, blockTip)
		out.block.style = "danger"
	else
		out.block = nil
	end
	if pane then inviteData(out, name) end
	out.over = m.over == true
	return out
end

-- a list row's tooltip, asked under the mouse
local function rowTip(it)
	local name = it.name
	local rec = entry(name)
	local lines = { factsText(name) }
	local why = blockWhy(keyFor(name))
	if why then lines[#lines + 1] = blockWords(why) end
	if rec and S(rec.note) then lines[#lines + 1] = W.Lf("Note: %s", rec.note) end
	if rec and N(rec.gift) then lines[#lines + 1] = giftedLine(rec.gift) end
	local app = appWhy(name)
	if app then lines[#lines + 1] = app .. "." end
	lines[#lines + 1] = " "
	lines[#lines + 1] = it.act == "pick" and W.L["Click: their note on the right."] or W.L["Click: their note."]
	return table.concat(lines, "\n")
end

-- "last 12 Nov · Orgrimmar · Mail seen: ...", or "no rides yet"
local function rowSub(e)
	local text = ""
	local function add(words)
		if words and words ~= "" then text = text == "" and words or (text .. " · " .. words) end
	end
	local day = dayText(e.last)
	add(day and W.Lf("last %s", day))
	add(S(e.place) and W.Clean(W.PlaceLabel(e.place), 20))
	if text == "" then text = W.L["no rides yet"] end
	add(S(e.mail))
	return text
end

-- the whole note in quotes, or nil
local function rowNote(e)
	local note = S(e.note) and W.Clean(e.note, DR.BOOK.NOTE_MAX) or ""
	return note ~= "" and ("\"" .. note .. "\"") or nil
end

-- "Blocked" in words, the note and gift marks as icons
local function rowChips(it, blocked, note, gift)
	local chips = it.chips or {}
	it.chips = chips
	local n = 0
	local function add(on, id, text, icon, tone)
		if not on then return end
		n = n + 1
		local c = chips[n] or {}
		chips[n] = c
		c.id, c.text, c.icon, c.tone = id, text, icon, tone
	end
	add(blocked, "blocked", W.L["Blocked"], nil, "bad")
	add(note, "note", nil, "note", nil)
	add(gift, "gift", nil, "gift", nil)
	for i = n + 1, #chips do chips[i] = nil end
end

local itemById = {} -- (scratch) last time's rows by id, so a row's table stays with its customer

local function rowsData(out, list, n, wide, pickedKey)
	local rows = out.rows or {}
	out.rows = rows
	for i = 1, #rows do itemById[rows[i].id], rows[i] = rows[i], nil end
	for i = 1, n do
		local e = list[i]
		local it = itemById[e.key]
		if not it then
			it = { id = e.key }
			it.tip = function() return rowTip(it) end
		end
		rows[i] = it
		local rides = N(e.rides) or 0
		it.name, it.title = e.name, shown(e.name)
		it.rides = rides > 0 and W.Plural(rides, "%d ride", "%d rides") or nil
		it.sub, it.note = rowSub(e), rowNote(e)
		rowChips(it, blockWhy(keyFor(e.name)) ~= nil, S(e.note) ~= nil, N(e.gift) ~= nil)
		it.act = wide and "pick" or "openNote" -- the row's click: UI.Act(Mod, it.act, it.name)
		it.picked = wide and e.key == pickedKey or false
	end
	for id in pairs(itemById) do itemById[id] = nil end
end

local function pageData(m, out)
	local query = S(m.query)
	local list = dr("Customers", query) or {}
	local n = math.min(#list, LIST_MAX)
	out.title = W.L["Customers"]
	out.count = #list > 0 and W.Plural(#list, "%d customer", "%d customers") or nil
	local search = out.search or {}
	out.search = search
	search.text, search.max, search.hint = query or "", 40, W.L["Search by name"]
	local searchTip, nameTip = W.L["Search"], W.L["Type part of a name."]
	search.tipTitle, search.tip = searchTip, nameTip
	-- wide: the pick while it is in the list, else the first
	local wide, at = m.wide == true, nil
	out.keep = nil
	if wide then
		local want = keyFor(m.picked)
		for i = 1, n do
			if list[i].key == want then at = i break end
		end
		if not at and n > 0 then
			at = 1
			out.keep = list[1].name
		end
	end
	rowsData(out, list, n, wide, at and list[at].key)
	out.empty = #list == 0 and (query and W.L["Nobody by that name."]
		or W.L["Nobody yet. Riders who pay you show here, the latest first, with your notes and gifts."]) or nil
	out.over = #list - n -- (how many the list does not show)
	out.more = out.over > 0 and W.Lf("%d more: search by name", out.over) or nil
	if not wide then
		out.side = nil
	elseif at then
		out.side = recordData(out.side or {}, list[at].name, m, true)
		out.side.none = nil
	else
		out.side = { none = W.L["A customer's note, rides and last gift show here."] } -- (nobody is listed: with a list the first is picked)
	end
	return out
end

-- the row menu's items, in this order: getapp or whynot, note | gift on one line. None of them: all nil.
local function menuData(arg, out)
	out.getapp, out.whynot, out.note, out.gift = nil, nil, nil, nil
	local c = queued(arg)
	if not c or not adv() or arg.raid or S(c.helperOf) then return out end
	local name = c.name
	local state = dr("GetAppState", c, true)
	if state == "ok" or state == "queued" then
		local text, sub = getappWords(state)
		local getTip = W.L["Get Wuber"]
		out.getapp = setOffer(nil, text, "invite", { name = name, queued = state == "queued" },
			W.L["For a rider who asked in chat, not through the app: whispers them how to get Wuber (edit it in Messages). Only when you click the big button, at most once a day per rider."],
			getTip, sub)
	elseif APP_WHY[state] then
		local headTip = W.L["Get Wuber"]
		local whyTip = W.L["\"Get Wuber\" whispers a rider who asked in chat how to get Wuber. It isn't offered to riders Wuber knows run it, more than once a day, or while whispers are off."]
		out.whynot = { label = APP_WHY[state][1], foot = APP_WHY[state][2], tipTitle = headTip, tip = whyTip }
	end
	local rec = entry(name)
	local note = rec and S(rec.note)
	out.note = setOffer(nil, note and W.L["Edit note"] or W.L["Note..."], "openNote", name,
		(note and ("\"" .. note .. "\"\n\n") or "") .. W.L["Your own note about this rider. Only you and your own windows see it; the rider never does."], W.L["Note"])
	if dr("CanGift", c) == true then out.gift = setOffer(nil, W.L["Gift ride"], "giftRide", name, giftTip(name)) end
	return out
end

-- a queue row: its two marks, and the lines this file adds to its tooltip
local function queueRowData(arg, out)
	local lines = out.lines or {}
	out.lines = lines
	for i = #lines, 1, -1 do lines[i] = nil end
	out.note, out.gift = false, false
	local c = queued(arg)
	if not c or not S(c.name) then return out end
	local rec = entry(c.name)
	if rec and S(rec.note) then
		out.note = true
		lines[#lines + 1] = W.Lf("Note: %s", W.Clean(rec.note, DR.BOOK.NOTE_MAX))
	end
	if rec and N(rec.gift) then
		out.gift = true
		lines[#lines + 1] = giftedLine(rec.gift)
	end
	if dr("GetAppState", c, true) == "queued" then lines[#lines + 1] = W.L["\"Get Wuber\" goes with your next big-button click."] end
	lines[#lines + 1] = S(dr("MailNote", c.name))
	return out
end

local function ownData(arg, out)
	-- (2.9.6) for every crew member who runs Wuber, also while Settings "Share notes with my own accounts" is off: the mark says
	-- whose settings and block list this window follows too (DR.SteerKey)
	out.shown = not arg.me and arg.app ~= false and S(arg.key) ~= nil
	out.on = out.shown and dr("BookOwn", arg.key) == true
	local ownTip = W.L["My own window"]
	out.label, out.tipTitle = W.L["This is my own character"], ownTip
	out.tip = W.L["Share customer notes with this window and see the chat requests it hears. Only mark your own characters."]
	return out
end

function Mod.Data(arg, out)
	arg, out = arg or {}, out or {}
	local view = arg.view or "customers"
	out.view = view
	if view == "customers" then return pageData(arg, out) end
	if view == "note" then return recordData(out, S(arg.name) or "?", arg, false) end
	if view == "menu" then return menuData(arg, out) end
	if view == "row" then return queueRowData(arg, out) end
	if view == "own" then return ownData(arg, out) end
	error("UI.Driver.Customers: no view " .. tostring(view))
end

-- [acts]
Mod.Kept = {} -- [view] = what the page remembers (the act "enter" makes it)
Mod.Acts = {}
local Acts = Mod.Acts

local function again() D.Refresh(true) end

-- the drawn button no longer says what the click would do: nothing is done, the page draws the new one
local function changed()
	again()
	return false, "changed"
end

-- in secs, unless the box was typed in, saved again or opened for someone else before that
local function later(m, secs, fn)
	local turn = m.turn
	W.After(secs, function()
		if m.turn ~= turn then return end
		fn()
		again()
	end)
end

-- (the box's timers, "Remove note?" and "Saved" end here)
local function calm(m)
	m.turn = (m.turn or 0) + 1
	m.askFor, m.savedFor, m.over = nil, nil, nil
end

-- at most max bytes, cut at a whole letter
local function cutBytes(text, max)
	if #text <= max then return text end
	while max > 0 do
		local b = text:byte(max + 1)
		if b < 128 or b >= 192 then break end
		max = max - 1
	end
	return text:sub(1, max)
end

-- the pane is on this customer from now on
local function pin(m, name)
	if keyFor(m.picked) ~= keyFor(name) then calm(m) end
	m.picked = name
end

-- the page's enter: { view, name }. The Note sheet starts fresh each time; the page keeps its search, pick and typing.
-- { view = "menu" or "row", key or name }: the row menu opens, or a row's tooltip comes up. A rider who has Wuber now is
-- marked so in the book (DR.GetAppState without its "peek"), so that Wuber still knows after a /reload.
function Acts.enter(arg)
	local view = arg.view
	if view == "menu" or view == "row" then
		local c = queued(arg)
		if c then dr("GetAppState", c) end
		return true
	end
	if view == "note" then
		-- (who: the queue's own rider the sheet was opened for; what is known of them stays so when they leave the queue meanwhile)
		Mod.Kept.note = { view = "note", name = S(arg.name) or "?", who = type(arg.who) == "table" and arg.who or nil }
	elseif not Mod.Kept[view] then
		Mod.Kept[view] = { view = view }
	end
	return true
end

function Acts.back() return D.ShowScreen("console") end

function Acts.search(text)
	Mod.Kept.customers.query = S(text)
	again()
	return true
end

-- the window became wide or narrow
function Acts.wide(on)
	Mod.Kept.customers.wide = on == true
	again()
	return true
end

function Acts.pick(name)
	pin(Mod.Kept.customers, name)
	again()
	return true
end

-- the drawing shows this customer by default (out.keep): remembered, and nothing is drawn again for it
function Acts.keep(name)
	pin(Mod.Kept.customers, name)
	return true
end

function Acts.openNote(name)
	if D.ShowSheet("note", { name = name }) ~= true then return false, "closed" end
	return true
end

-- the player typed in the note box: { view, name, text }
function Acts.type(arg)
	local m, k = Mod.Kept[arg.view], keyFor(arg.name)
	if not m or not k then return false, "gone" end
	if m.view == "customers" then pin(m, arg.name) end -- the pane never leaves a rider who is being written about
	local rec = entry(arg.name)
	local kept = rec and S(rec.note) or ""
	local text = cutBytes(arg.text or "", DR.BOOK.NOTE_MAX)
	local before = boxText(m, k, kept)
	if text == before then return true end
	if before == kept then m.was = kept end -- the typing starts here
	m.textFor, m.text = k, text
	calm(m)
	again()
	return true
end

-- One Save. It says only what it did: "saved", "removed", "same", "empty", or "ask" (an empty box over a kept note
-- removes it only on a click on "Remove note?").
function Acts.save(arg)
	local name = arg.name
	local m, k = Mod.Kept[arg.view], keyFor(name)
	if not m or not k then return false, "gone" end
	local rec = entry(name)
	local old = rec and S(rec.note) or ""
	local clean = W.Clean(boxText(m, k, old), DR.BOOK.NOTE_MAX)
	local asked = arg.remove == true and m.askFor == k
	calm(m)
	if clean == old then
		m.textFor, m.text, m.was = nil, nil, nil
		m.over = clean ~= "" and m.view == "note" or nil
		toast(clean == "" and W.L["Nothing to save: the note is empty"] or W.L["No changes to save"], "info")
		again()
		return false, clean == "" and "empty" or "same"
	end
	if clean == "" and not asked then
		m.askFor = k
		later(m, REMOVE_SECS, function() m.askFor = nil end)
		toast(W.Lf("The box is empty: click again to remove the note for %s", short(name)), "warn")
		again()
		return false, "ask"
	end
	if dr("SetNote", name, clean) ~= true then return false, "refused" end
	m.textFor, m.text, m.was = nil, nil, nil
	toast((clean == "" and W.L["Note removed for "] or W.L["Note saved for "]) .. short(name), "info")
	if clean == "" then
		m.over = m.view == "note" or nil
	else
		m.savedFor = k
		later(m, SAVED_SECS, function() m.savedFor = nil end)
		if m.view == "note" then later(m, SAVED_CLOSE, function() m.over = true end) end
	end
	again()
	return true, clean == "" and "removed" or "saved"
end

-- "Gift ride", on the row menu and beside the note: this ride's fare goes, and the book keeps the date
function Acts.giftRide(name)
	if not canGiftRide(name) or not D.GiveRide(liveCustomer(name)) then return changed() end
	again()
	return true
end

-- "Get Wuber" goes with the next big-button click, or not any more: { name, queued = as drawn }
function Acts.invite(arg)
	local c = liveCustomer(arg.name)
	if not c or (dr("GetAppState", c, true) == "queued") ~= (arg.queued == true) then return changed() end
	if D.ToggleGetApp(c) ~= true then return changed() end
	return true
end

-- "Don't serve again": { name, on }
function Acts.serve(arg)
	local name, on = arg.name, arg.on == true
	if (N(dr("ServeHold", name)) ~= nil) == on or (on and dr("OwesFare", name) ~= true) then return changed() end
	dr("SetServeHold", name, on)
	again()
	return true
end

-- the row menu's own block step, with the reason filled in: nothing is blocked before its Block is clicked
function Acts.block(name)
	if blockWhy(keyFor(name)) then return changed() end
	if not openBlockDialog(name) then return false, "refused" end
	return true
end

function Acts.unblock(name)
	if not blockWhy(keyFor(name)) then return changed() end
	blockClick(name)
	return true
end

-- "This is my own character" on a crew card: { key, name, on }. false: the switch goes back
function Acts.own(arg)
	if dr("SetBookOwn", arg.key, arg.on == true) ~= true then return false, "refused" end
	if dr("BookShareOn") == false then return true end -- (no notes go anywhere then: nothing to say about them)
	toast(arg.on and W.Lf("Notes go to %s once it marks this window too", ScreensMod.crewName(arg.name))
		or W.Lf("Notes no longer go to %s", ScreensMod.crewName(arg.name)), "info")
	return true
end

-- [draw]
-- a row: the room beside it (what lights under the mouse reaches out so far), the letter's disc, over and under the words, between
-- two lines, and the small pictures. The portal of a record, and the disc in it
local ROW = { side = 8, disc = 32, gap = 10, air = 8, under = 2, line = 4, icon = 12, chip = 6 }
local HERO = { ring = 72, none = 132 }
local ROOM = { part = 16, section = 24, round = 4, foot = 8 }
local FIND = { h = 40, icon = 34, cross = 24 }

local UI, FX = W.UI, W.FX
local FlowMod = W.Mod("Theme.Flow")
local function words(c, size, tone, justify, weight) return T.Text(c.body, size, tone, justify or "LEFT", weight or "regular") end
local function say(fs, text)
	fs:SetText(text or "")
	fs:SetShown(text ~= nil)
end
local function letter(name)
	local one = name:match("^[%z\1-\127\194-\244][\128-\191]*") or ""
	return #one == 1 and one:upper() or one
end

-- a word that is wider than the room is broken: a note may have no space in it
local function breakWords(text, size, weight, room)
	local function fits(part) return T.MeasureText(part, size, weight) * 1.08 <= room end
	if room <= 0 or fits(text) then return text end
	return (text:gsub("%S+", function(word)
		if fits(word) then return nil end
		local out, line = {}, ""
		for ch in word:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
			if line ~= "" and not fits(line .. ch) then
				out[#out + 1], line = line, ""
			end
			line = line .. ch
		end
		out[#out + 1] = line
		return table.concat(out, "\n")
	end))
end

-- A customer of the list: a line on the glass, no card. The letter, the name and the last ride, how many rides at the right; the
-- driver's note on lines of its own, whole.
local ROW_FIELDS = { "name", "title", "rides", "sub", "note", "chips", "act", "picked", "tip", "first" }
local function rowLook(row)
	local how = row.wuberPressed and "ghost.press" or row.over and "ghost.hover" or nil
	if how and not row.lit then row.lit = T.Wash(row, "white", "plain.radius", "BACKGROUND", 1) end
	if row.lit then
		row.lit:SetShown(how ~= nil)
		if how then row.lit:SetColor(T.Look(how)) end
	end
	local picked = row.wuberShown and row.wuberShown.picked or false
	if picked and not row.card then row.card = T.Surface(row, "picked", "BACKGROUND", 0) end
	if row.card then row.card:SetShown(picked) end
end
local function rowClean(row)
	row.turn = (row.turn or 0) + 1 -- (a click that began on the customer before does nothing)
	row.over, row.wuberPressed = nil, nil
	if row.wuberTipShown then T.TipHide(row) end
end
local function rowFit(row, width)
	if row.high and math.abs(row.wideAt - width) < 0.01 and row.markAt == FlowMod.mark then return row.high end
	local it = row.wuberShown
	row.wideAt, row.markAt = width, FlowMod.mark
	local x, right = ROW.side + ROW.disc + ROW.gap, width - ROW.side
	local all = right - x
	local rides = it.rides and math.ceil(T.FitWidth(row.rides, it.rides)) or 0
	local room = all - (rides > 0 and rides + ROW.gap or 0)
	-- "Blocked" stands beside the name where both fit, else under it
	local badge = row.blocked and row.blocked:IsShown() and row.blocked or nil
	local need = badge and T.FlowNeed(badge) or 0
	local name = math.ceil(T.FitWidth(row.name, it.title))
	local beside = badge and name + ROW.side + need <= room
	local titleH = T.FitPart(row.name, beside and name + 1 or room)
	local y = titleH + ROW.under
	local gift = row.gift:IsShown() and ROW.icon + ROW.gap or 0
	local subY = y
	local said = W.Mod("UI.Driver.Earnings").AtDots(row.sub, it.sub or "", all - gift)
	if said ~= row.sub.wuberText then row.sub:SetText(said) end
	y = y + T.FitPart(row.sub, all - gift)
	if badge and not beside then -- (it belongs to the name: the note stands under it)
		y = y + ROW.chip
		badge.atY = y
		y = y + math.max(20, T.FitPart(badge, math.min(need, all)))
	end
	local noteY = y + ROW.line
	if it.note then
		local wide = all - ROW.icon - 6
		if row.brokenAt ~= wide or row.broken ~= it.note then
			row.brokenAt, row.broken = wide, it.note
			row.words:SetText(breakWords(it.note, "sub", "regular", wide))
		end
		y = noteY + T.FitPart(row.words, wide)
	end
	local top = ROW.air + math.max(0, math.floor((ROW.disc - y) / 2))
	T.PlaceOnce(row.name, "TOPLEFT", row, "TOPLEFT", x, -top)
	T.PlaceOnce(row.rides, "TOPRIGHT", row, "TOPRIGHT", -ROW.side, -top - math.max(0, math.floor((T.TextHeight(row.name, 1) - T.TextHeight(row.rides, 1)) / 2)))
	T.PlaceOnce(row.sub, "TOPLEFT", row, "TOPLEFT", x, -(top + subY))
	T.PlaceOnce(row.gift, "TOPRIGHT", row, "TOPRIGHT", -ROW.side, -(top + subY + 1))
	T.PlaceOnce(row.note, "TOPLEFT", row, "TOPLEFT", x, -(top + noteY + 1))
	T.PlaceOnce(row.words, "TOPLEFT", row, "TOPLEFT", x + ROW.icon + 6, -(top + noteY))
	if badge and beside then
		T.FitPart(badge, need)
		T.PlaceOnce(badge, "LEFT", row, "TOPLEFT", x + name + ROW.side, -(top + T.TextHeight(row.name, 1) / 2))
	elseif badge then
		T.PlaceOnce(badge, "TOPLEFT", row, "TOPLEFT", x, -(top + badge.atY))
	end
	row.high = math.ceil(math.max(ROW.disc, y) + 2 * ROW.air)
	row:SetSize(width, row.high)
	return row.high
end
local function buildRow(parent, page)
	local row = CreateFrame("Button", nil, parent)
	row.Fit, row.Clean = rowFit, rowClean
	row.line = T.Hairline(T.Line(row, "white", 0.1), row)
	row.line:SetPoint("BOTTOMLEFT", row, "TOPLEFT", ROW.side + ROW.disc + ROW.gap, 2) -- (in the middle of the list's gap)
	row.line:SetPoint("BOTTOMRIGHT", row, "TOPRIGHT", -ROW.side, 2)
	row.disc = T.Circle(row, ROW.disc, "accent", "ARTWORK")
	row.disc:SetPoint("TOPLEFT", row, "TOPLEFT", ROW.side, -ROW.air)
	row.letter = T.Text(row, "body", "white", "CENTER", "bold")
	row.letter:SetPoint("CENTER", row.disc, "CENTER")
	row.name, row.rides = T.Text(row, "body", "white", "LEFT", "bold"), T.Text(row, "sub", "white", "RIGHT", "medium")
	row.sub, row.words = T.Text(row, "sub", "quiet", "LEFT", "regular"), T.Text(row, "sub", "white", "LEFT", "regular")
	row.note, row.gift = T.Icon(row, "note", ROW.icon, "glow", "ARTWORK"), T.Icon(row, "gift", ROW.icon + 2, "glow", "ARTWORK")
	row:RegisterForClicks("LeftButtonUp")
	row:SetScript("OnEnter", function(self) self.over = true rowLook(self) end)
	row:SetScript("OnLeave", function(self) self.over = nil rowLook(self) end)
	row:SetScript("OnHide", function(self) self.over = nil end)
	row:SetScript("OnMouseDown", function(self) self.downOn = self.turn or 0 end)
	row:SetScript("OnClick", function(self)
		local from, it = self.downOn, self.wuberShown
		self.downOn = nil
		if from and from ~= (self.turn or 0) then return end
		UI.Act(page.mod, it.act, it.name)
	end)
	T.Press(row, { paint = rowLook })
	T.Tip(row, function(self) return self.wuberShown.title end, function(self) return self.wuberShown.tip and self.wuberShown.tip() end)
	return row
end
local function paintRow(row, it)
	row.high, row.e = nil, it -- (row.e: whose row it is, for who reads the page: tests)
	local on = {}
	for _, chip in ipairs(it.chips or {}) do on[chip.id] = chip.text or true end
	if on.blocked and not row.blocked then row.blocked = T.Badge(row, on.blocked, "red") end
	if row.blocked then row.blocked:SetShown(on.blocked ~= nil) end
	if on.blocked then row.blocked:SetBadge(on.blocked, "red") end
	row.line:SetShown(not it.first)
	row.note:SetShown(it.note ~= nil)
	row.words:SetShown(it.note ~= nil)
	row.gift:SetShown(on.gift ~= nil)
	say(row.rides, it.rides)
	rowLook(row)
	row.disc:SetVertexColor(T.RGB("accent", 0.18))
	row.letter:SetText(letter(it.title))
	row.name:SetText(it.title)
	row.sub:SetText(it.sub)
	row.broken = nil
	T.RefreshTip(row)
end

-- (speed) A row is a dozen parts and its words are measured, and up to 100 customers stand here: the first look makes the rows of one
-- screen, the next frames the others, some at a time.
local FIRST, MORE = 12, 12
local grow
-- The rows that stand as they stood are only asked whether their customer changed: a refresh that brings nothing new costs nothing.
local function setRows(v, d)
	local l, rows, list = v.list, d.rows, v.pool.list
	local same = v.mark == FlowMod.mark and #v.order == #rows and v.drawn == l.max and v.over == d.over
	local grows = #rows > l.max
	for i, it in ipairs(rows) do
		it.first = i == 1 or it.picked or rows[i - 1].picked or false -- (no line at the picked one's edge)
		if v.order[i] ~= it.id then v.order[i], same = it.id, false end
	end
	for i = #v.order, #rows + 1, -1 do v.order[i] = nil end
	local high = false
	if same then
		for i, row in ipairs(list) do
			if T.Changed(row, rows[i], ROW_FIELDS) then
				local was = row.high
				paintRow(row, rows[i])
				high = not row.wideAt or row:Fit(row.wideAt) ~= was or high -- (no width yet: drawn before the page had one)
			end
		end
		if high then l:Again() end
	else
		v.mark, v.drawn, v.over = FlowMod.mark, l.max, d.over
		v.growing = v.growing or grows and "soon" or nil
		l:Set(rows)
		if d.over > 0 then -- (its line counts those it was never given too)
			l.left = l.left + d.over
			l:Again()
		end
		for i = 1, math.max(#list, #rows) do list[i] = rows[i] and l:Row(rows[i].id) or nil end
		v:Moved()
	end
	if grows and v.growing ~= true then
		v.growing = true
		W.After(0, function() grow(v) end)
	end
	return not same or high
end
function grow(v)
	v.growing = nil
	if not v.frame:IsVisible() then return end -- (the next opening goes on)
	v.list.max = v.list.max + MORE
	setRows(v, v.data)
end

-- The words that stand where the list would: nobody yet, under a portal that waits for the first rider, or nobody by that name
local function buildNone(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetAllPoints(parent)
	local c = T.Column(f, { pad = "pad.card" })
	f.spot = c:Add(CreateFrame("Frame", nil, c.body))
	f.spot:SetHeight(HERO.none + 2 * ROOM.section)
	f.portal = FX.Portal(f.spot, HERO.none, { ring = true })
	if f.portal then f.portal:SetPoint("CENTER", f.spot, "CENTER") end
	f.words = c:Add(words(c, "sub", "quiet", "CENTER"))
	f.column = c
	return f
end
local function paintNone(f, d)
	f:SetShown(d.empty ~= nil)
	if not d.empty then return end
	f.words:SetText(d.empty)
	f.spot:SetShown(d.search.text == "")
	if f.portal then f.portal:Set({ open = 0.6 }) end
	f.column:Layout()
end

-- the search: a box with its sign, and a cross while there is something in it
local function buildSearch(v, c, d)
	local box
	box = T.Field(c.body, 320, FIND.h, { max = d.max, placeholder = d.hint, onChange = function(text)
		box.Lay()
		UI.Act(Mod, "search", text)
	end })
	box.icon = T.Icon(box.inner, "search", 16, "quiet", "ARTWORK")
	box.icon:SetPoint("LEFT", box, "LEFT", 12, 0)
	box.clear = T.RoundButton(box, "close", FIND.cross, "card")
	box.clear:SetFrameLevel(box.edit:GetFrameLevel() + 3)
	box.clear:SetPoint("RIGHT", box, "RIGHT", -8, 0)
	function box.Lay() -- (the box lays its words anew for each look)
		box.edit:SetPoint("TOPLEFT", box, "TOPLEFT", FIND.icon, 0)
		box.edit:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -FIND.icon, 0)
		box:Sync()
		box.clear:SetShown(box:Text() ~= "")
	end
	box.Lay()
	box.clear:SetScript("OnClick", function()
		box:SetText("")
		box.edit:ClearFocus()
		box.Lay()
		UI.Act(Mod, "search", "")
	end)
	T.Tip(box.edit, d.tipTitle, d.tip)
	T.Tip(box.clear, W.L["Clear"])
	return box
end

---------------------------------------------------------------------------
-- One customer's record: on the Note sheet, and in the card beside the list. The same parts, the same buttons.
---------------------------------------------------------------------------

local RECORD_FIELDS = { "name", "title", "sub", "facts", "privacy", "save", "gift", "serve", "blocked",
	"blockedTip", "block", "invite", "app", "none" }
local OFFERS = { "save", "gift", "serve", "block", "invite" }

-- what is in the box goes to the page's memory, however it came there
local function typed(v)
	local text = v.field and v.boxFor and v.field:Text()
	if not text or text == v.boxText then return end
	v.boxText = text
	UI.Act(Mod, "type", { view = v.view, name = v.boxName, text = text })
end
local function buildRecord(v, c, d)
	local function pill(name, style)
		v[name] = T.Pill(c.body, "", style or "dark")
		return v[name]
	end
	if v.beside then
		v.spot = c:Add(CreateFrame("Frame", nil, c.body))
		v.spot:SetHeight(HERO.ring)
		v.portal = FX.Portal(v.spot, HERO.ring, { ring = true })
		if v.portal then v.portal:SetPoint("CENTER", v.spot, "CENTER") end
		v.title = c:Add(words(c, "title", "white", "CENTER", "bold"), { gap = "gap.usual" })
		v.badge = T.Badge(c.body, d.blocked or "", "red")
		v.badge:EnableMouse(true)
		T.Tip(v.badge, function() return v.wuberShown.blocked end, function() return v.wuberShown.blockedTip end)
		c:Add(c:Row({ v.badge }, { align = "CENTER" }), { gap = "gap.small" })
	end
	v.factsLine = c:Add(W.Mod("UI.Driver.Earnings").DotWords(c.body, "sub", "quiet", v.beside and "CENTER" or "LEFT", "regular"), { gap = v.beside and "gap.small" or nil })
	v.facts = v.factsLine.text
	local box = d.box
	v.field = T.Field(c.body, 320, v.beside and 62 or 84, { multi = true, grows = 9, max = box.max, maxBytes = box.maxBytes, size = "sub", placeholder = box.hint,
		onChange = function() typed(v) end })
	T.Try(v.field.edit, "SetMaxBytes", box.maxBytes + 1) -- (the game counts an end byte)
	T.Tip(v.field.edit, box.tipTitle, box.tip)
	c:Add(v.field, { gap = v.beside and "gap.big" or ROOM.part })
	v.privacyLine = c:Add(W.Mod("UI.Driver.Earnings").DotWords(c.body, "caption", "quiet", "LEFT", "regular"))
	v.privacyLine.cut, v.privacy = ". ", v.privacyLine.text
	if v.beside then
		pill("save", "primary")
		c:Add(c:Row({ v.save, pill("gift") }, { fill = v.save }), { gap = "gap.big" })
	end
	if v.beside then
		c:Add(pill("serve"))
		c:Add(c:Grid({ pill("invite"), pill("block", "danger") }))
		v.app = c:Add(words(c, "caption", "quiet", "CENTER"))
	else
		-- the buttons under the words in a part of their own: the first that is there has the room above it
		local part = CreateFrame("Frame", nil, c.body)
		local low = T.Column(part, { pad = 0 })
		c:Add(part, { gap = ROOM.part })
		v.serve, v.block, v.gift = T.Pill(low.body, "", "dark"), T.Pill(low.body, "", "danger"), T.Pill(low.body, "", "dark")
		low:Add(v.serve)
		low:Add(low:Grid({ v.block, v.gift })) -- (one alone is as wide as the button above it)
		v.save = v.frame:MainButton("")
	end
end
local function paintBox(v, box)
	if v.boxFor ~= box.id then
		if v.field.focused then v.field.edit:ClearFocus() end
		v.boxFor, v.boxText = box.id, nil
	end
	if v.boxText ~= box.text then
		v.boxText = box.text
		v.field:SetText(box.text)
	end
end
local function paintRecord(v, d)
	if not v.field and not d.none then buildRecord(v, v.column, d) end
	if d.box then
		v.boxName = d.name
		paintBox(v, d.box)
	end
	if not T.Changed(v, d, RECORD_FIELDS) then return end
	if v.beside then
		if not v.none and d.none then -- (in the middle of the card)
			v.none = words(v, "sub", "quiet", "CENTER")
			v.none:SetPoint("CENTER", v.body, "CENTER", 0, 0)
		end
		if v.none then
			say(v.none, d.none)
			T.FitPart(v.none, side.holder:GetWidth() - ROOM.round * 3 - T.Look("pad.page") - 2 * T.Look("pad.card"))
		end
	else
		v.frame:SetTitle(d.title, d.sub)
		v.frame:SetBadge(d.blocked, "red", d.blocked, d.blockedTip)
		v.blocked = v.frame.card.badge
	end
	if v.field then
		if v.beside then
			v.spot:SetShown(not d.none)
			say(v.title, d.title)
			v.badge:SetShown(d.blocked ~= nil)
			if d.blocked then v.badge:SetBadge(d.blocked, "red") end
			say(v.app, d.app)
			if v.portal then v.portal:Set({ open = d.blocked and 0.15 or 1 }) end
		end
		v.field:SetShown(not d.none)
		v.factsLine:Say(d.facts)
		v.privacyLine:Say(d.privacy)
		for _, name in ipairs(OFFERS) do
			if v[name] then v[name]:Offer(d[name], v.mod) end
		end
	end
	v.column:Layout()
	v:Moved()
end

---------------------------------------------------------------------------
-- The page, the card beside it and the sheet
---------------------------------------------------------------------------

local HEAD_FIELDS, NONE_FIELDS = { "title", "count" }, { "empty", "bare" }

local function buildPage(v, d)
	local c = v.column
	v.search = c:Add(buildSearch(v, c, d.search))
	local hold = CreateFrame("Frame", nil, c.body)
	function hold.Fit(self, width) -- (the search leaves it the rest of the page)
		self:SetWidth(width)
		return 1
	end
	c:Add(hold, { fill = true, gap = "gap.usual" })
	v.list = T.List(hold, { build = function(parent) return buildRow(parent, v) end, paint = paintRow, fields = ROW_FIELDS, gap = "gap.small", max = FIRST,
		-- (cut: he is at its end, and there are more than it shows: "20 more: search by name")
		more = function(n, cut) return cut and not v.growing and v.data.more or W.Lf("Scroll for %d more", n) end })
	v.list:SetPoint("TOPLEFT", hold, "TOPLEFT", -ROW.side, 0)
	v.list:SetPoint("BOTTOMRIGHT", hold, "BOTTOMRIGHT", ROW.side, 0)
	v.none = buildNone(hold)
	v.cue, v.scroll = v.list.line, v.list.scroll -- ("Scroll for 7 more"; what the wheel moves)
	v.empty, v.pool, v.order, v.bare = v.none.words, { list = {} }, {}, {} -- (pool.list: the rows in their order)
end
local function paintPage(v, d)
	v.data = d
	if not v.search then buildPage(v, d) end
	if T.Changed(v, d, HEAD_FIELDS) then -- (after another look too)
		v:SetTitle(d.title, d.count)
		v.search.Lay()
	end
	v.bare.empty, v.bare.bare = d.empty, d.search.text == ""
	if T.Changed(v.none, v.bare, NONE_FIELDS) then
		v.list:SetShown(d.empty == nil)
		v.column:Layout()
		paintNone(v.none, d)
		v:Moved()
	end
	setRows(v, d)
end

local function newPage(parent)
	return UI.Page(parent, { title = W.L["Customers"], tip = { W.L["Back"], W.L["Back to your driver console."] },
		onBack = function()
			UI.Act(Mod, "back")
			return true -- (D.ShowScreen puts the page away)
		end })
end
-- the card in the side pane: it scrolls by itself when a record is longer than the window
local function newSide(holder)
	local card = CreateFrame("Frame", nil, holder)
	card:SetPoint("TOPLEFT", holder, "TOPLEFT", ROOM.round, -T.Look("pad.page"))
	card:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", -T.Look("pad.page"), ROOM.foot)
	T.Surface(card, "plain")
	local under = CreateFrame("Frame", nil, card) -- (inside its round corners)
	under:SetPoint("TOPLEFT", card, "TOPLEFT", ROOM.round, -ROOM.round)
	under:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -ROOM.round, ROOM.round)
	return { view = "customers", beside = true, frame = card, holder = holder, body = under, column = T.Column(under, { scroll = true, cue = true, pad = "pad.card" }) }
end
-- it begins where the search box does, and that stands lower under a heading of two lines
local function level(v)
	local top, from = N(v.search:GetTop()), N(side.holder:GetTop())
	local y = top and from and math.floor(top - from + 0.5)
	if not y or side.at == y then return end
	side.at = y
	side.frame:SetPoint("TOPLEFT", side.holder, "TOPLEFT", ROOM.round, y)
end
local function newSheet(parent)
	local sheet = T.Sheet(parent, nil, W.L["Note"])
	return { view = "note", frame = sheet, column = sheet.column }
end

-- [end]

local function kept(view)
	if not Mod.Kept[view] then Mod.Acts.enter({ view = view }) end
	return Mod.Kept[view]
end
-- a part of the screen that clicks: its acts wait until it can have been read
local function alive(v)
	v.mod, v.Moved = guarded(v), unread
	return v
end

D.screens.customers = function(parent)
	local v = alive(newPage(parent))
	st.screens.customers = v
	v.Flush = function() if side then side:Flush() end end
	v.enter = function()
		UI.Act(Mod, "enter", { view = "customers" })
		unread(v)
	end
	v.update = function()
		local m = kept("customers")
		-- what others set: /wuber and the tests write in the search box and pick a customer without a click
		if v.search and S(v.search:Text()) ~= m.query then m.query = S(v.search:Text()) end
		if v.picked ~= v.wasPicked and S(v.picked) then Mod.Acts.keep(v.picked) end
		m.wide = isWide()
		if m.wide then side:Flush() end
		local d = Mod.Data(m, v.data)
		if d.keep then Mod.Acts.keep(d.keep) end
		v.picked = m.picked
		v.wasPicked = v.picked
		paintPage(v, d)
		if d.side then
			level(v)
			paintRecord(side, d.side)
		end
	end
	return v
end
D.FOLD.customers = {
	build = function(holder)
		if side then return end
		side = alive(newSide(holder))
		side.Flush = typed
		Mod.side = side
	end,
	layout = function(unfolded)
		D.wide.customers = unfolded == true
		local v = st.screens.customers
		if v and v.update then W.Safe("drive customers", v.update) end
	end,
}

D.screens.note = function(parent)
	local v = alive(newSheet(parent))
	local sheet = v.frame
	v.Flush = typed
	v.enter = function(arg)
		UI.Act(Mod, "enter", { view = "note", name = arg and arg.name, who = arg })
		v.name = kept("note").name
		v.boxFor = nil
		if v.column.scroll then v.column.scroll:ScrollTo(0, true) end
		unread(v)
	end
	v.update = function()
		local m = kept("note")
		typed(v)
		v.data = Mod.Data(m, v.data)
		paintRecord(v, v.data)
		if v.data.over then sheet:Close() end
	end
	local close = sheet.Close
	function sheet.Close(self, instant, byPlayer)
		if byPlayer and tooSoon(v) then return end -- (the second click of a double click on a row falls beside the card)
		return close(self, instant, byPlayer)
	end
	function sheet.onClose()
		if v.field then v.field.edit:ClearFocus() end
		local page = st.screens.customers
		if page then unread(page) end
	end
	return v
end
