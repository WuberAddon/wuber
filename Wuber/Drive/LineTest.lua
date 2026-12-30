-- Module: Drive.LineTest
-- Purpose: The dry run behind "What would this line do?": what Auto mode would do with one chat line, and why.
-- API: DR.WouldDo
-- Internals: SOURCES, money, careful
-- Uses: Drive.Careful, Drive.AutoReply, Drive.Service
-- Later: UI.Settings.Rows (the Settings box calls DR.WouldDo)
-- Events: (none)
-- Standalone: no
-- Test: tests/linetester/line_tester_test.lua
-- From: (new, Wuber 2.4.7)
--
-- Drive.LineTest: one pure question, DR.WouldDo(text, source). It only reads: the pure verdict functions
-- (DR.Careful, DR.Classify, DR.OfferDeal, DR.AutoPauseReason, DR.PortalAsk) and the driver's settings. It sends
-- nothing, invites nobody, and changes no queue, lead, customer or saved value.

local _, W = ...
W.Module("Drive.LineTest", { "Drive.Careful", "Drive.AutoReply", "Drive.Service" })
local AutoReplyMod = W.Mod("Drive.AutoReply")

W.Drive = W.Drive or {}
local DR = W.Drive

-- (the pause word drawn in the reason: read in the client's language when it is shown)
local function pauseWord(p)
	if p == "away" then return W.L["you are away"] end
	if p == "instance" then return W.L["you are in an instance"] end
	if p == "flight" then return W.L["you are on a flight"] end
	if p == "dead" then return W.Str(rawget(_G, "DEAD")) or p end -- (the game's own word, in its language)
	if p == "shards" then return W.L["you don't have enough Soul Shards"] end
	if p == "crew" then return W.L["your crew is not complete"] end
	if p == "dead" then return W.L["you are dead"] end
	return p
end

local function money(copper)
	return W.Money and W.Money(copper) or tostring(copper)
end

local function result(action, reason, note)
	return { action = action, reason = reason, note = note }
end

-- The Careful gate's own reason, as one short plain phrase.
local function why(reason)
	if type(reason) ~= "string" or reason == "" then return W.L["not clear enough"] end
	-- (Drive.Careful's reasons are English ids, matched in Drive.Queue: translated only here, where the tester
	-- shows them; the keys are Careful's own literals)
	local word = reason:match("^seller word: (.*)$")
	if word then return W.Lf("seller word: %s", word) end
	word = reason:match("^advert phrase: (.*)$")
	if word then return W.Lf("advert phrase: %s", word) end
	word = reason:match("^word not understood: (.*)$")
	if word then return W.Lf("word not understood: %s", word) end
	return W.L[reason]
end

-- What Auto mode would do with this chat line.
-- text: the line. source: "public" (public chat) or "whisper". Returns a table:
--   action: "invite", "lead" (held for your click), "skip" (a price below yours) or "ignore"
--   reason: one short plain reason; note: an extra short line or nil (the price taken, a switch that is off)
-- Nothing is sent or saved.
function DR.WouldDo(text, source)
	local isPublic = source ~= "whisper"
	if type(text) ~= "string" or text:match("^%s*$") then return result("ignore", W.L["nothing typed"]) end
	if not (DR.on and DR.Role and DR.Role() == "driver" and DR.IsOpen and DR.IsOpen()) then
		return result("ignore", W.L["you are not online as a driver"])
	end
	local opts = DR.opts and DR.opts() or {}
	local pause = DR.AutoPauseReason and DR.AutoPauseReason() or nil
	if isPublic then
		if opts.watchPublic == false then return result("ignore", W.L["you do not read public chat"]) end
		if pause then return result("ignore", W.Lf("paused: %s", pauseWord(pause))) end
		if DR.HasGameLink and DR.HasGameLink(text) then return result("ignore", W.L["a game link, not a request"]) end
	end
	local verdict, reason
	local priceRules, line = isPublic, nil -- a whisper follows the price rules too, unless it is a Wuber rider's own request line
	if isPublic then
		verdict, reason = DR.Careful(text, "public")
	else
		local kind = DR.Classify(text)
		if kind == "other" and DR.BareAsk(text) then kind = "request" end -- (as in Drive.Queue: "uc" alone)
		if kind == "cancel" then return result("ignore", W.L["a cancel; nothing is done by itself"]) end
		if kind == "price" then return result("lead", W.L["asks your price; waits for your click"]) end
		if kind == "other" then return result("lead", W.L["not a clear request; waits for your click"]) end
		if DR.WuberLine(text) then
			verdict, reason = "invite", W.L["a Wuber rider's request"]
			priceRules, line = true, true
		else
			verdict, reason = DR.Careful(text, "whisper")
			priceRules = not tostring(reason):find("^seller")
		end
	end
	local portal = nil
	-- (the public reader treats a portal request for one place we serve like a request)
	if isPublic and verdict ~= "invite" and opts.answerPortals ~= false and DR.PortalAsk then
		portal = DR.PortalAsk(text)
		if portal then
			local needsSupplies = AutoReplyMod and AutoReplyMod.NeedsMageSupplies and AutoReplyMod.NeedsMageSupplies(text)
			verdict = needsSupplies and "lead" or "invite"
			reason = W.Lf("a portal request for %s", tostring(portal))
		end
	end
	if verdict == "ignore" then return result("ignore", why(reason)) end
	-- the price rules (public chat, and whispers that clearly ask)
	local note
	if priceRules and DR.OfferDeal then
		local what, offered, mine
		if line then -- (as in Drive.Queue: the fare in Wuber's own line, and one that riders were shown a moment ago holds)
			what, offered, mine = DR.OfferVerdict(W.ParseMoney(text:lower():match("%s+for%s+(%d.*)$")) or DR.OfferedPrice(text))
			if what and DR.PriceShown and DR.PriceShown(offered) then what = nil end
		else
			what, offered, mine = DR.OfferDeal(text, portal)
		end
		if what == "skip" then
			return result("skip", W.Lf("offers %s, below %s", money(offered), money(mine)))
		elseif what == "deal" then
			note = W.Lf("at their price, %s", money(offered))
		elseif what == "tell" then -- (3.0.0) no invite before they heard the price
			return result("lead", W.Lf("offers %s, below %s", money(offered), money(mine)))
		end
	end
	if verdict == "invite" and not isPublic and DR.AskedFor and not (DR.MultiStation and DR.MultiStation()) then
		-- (the real whisper reader: DR.Request holds a whisper naming only a place we don't serve as a lead)
		local want = DR.AskedFor(text)
		if want == "elsewhere" or want == "unclear" then
			return result("lead", W.L["asks for another place; waits for your click"], note)
		end
	end
	if verdict == "invite" then
		if isPublic and not opts.autoPublic then
			return result("lead", W.L["clear request; Invite public chat riders is off"], note)
		end
		if pause then return result("lead", W.Lf("clear request; waits while %s", pauseWord(pause)), note) end
		if not isPublic and not opts.autoInvite then
			return result("lead", W.L["clear request; you invite riders yourself"], note)
		end
		return result("invite", why(reason), note)
	end
	return result("lead", why(reason), note)
end
