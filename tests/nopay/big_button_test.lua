-- (3.0.0) For somebody who reads nothing and clicks the biggest button: while a driver is asked nothing big cancels, in a group the big button
-- leaves it, the summoner in the wrong place is not accepted by the gold one, and after a no the gold button is the one that helps.
-- Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local S = dofile(T.dir .. "/v3_slots_riding/setup.lua")(T)
local P, H = S.P, T.H

local function screen(c, name) return c.W.UI.state.screens[name or "found"] end

test("big button: while a driver is asked the page says so in the big place, and Cancel request is small and quiet", function()
	local w, c = S.scene("asked")
	local s = screen(c, "finding")
	ok(P.sees(c, "Asking Mia..."), "it says so: " .. T.list(c:visibleTexts()))
	eq(s.cancel.style, "ghost")
	ok(H.rect(s.cancel).h < H.rect(s.action).h, "smaller than the big place")
	eq(s.action:IsMouseEnabled(), false, "which is a sentence")
	local did = S.watch(c)
	c:clickAt(S.spot(c, "Asking %s..."))
	w:advance(0.5)
	eq(table.concat(did, ", "), "", "a click there does nothing")
	P.clickWords(c, "Cancel request", "WuberCancelButton")
	w:advance(0.5)
	eq(table.concat(did, ", "), "cancel", "and Cancel still cancels")
	T.clean(w)
end)

test("big button: asked while in another group: the gold button leaves the group", function()
	local w, c = S.scene("finding_grouped")
	local s = screen(c, "finding")
	eq(s.action.label:GetText(), "Leave group") eq(s.action.style, "primary")
	c:clickOn(s.action)
	w:advance(1)
	eq(c.player.group, nil, "out of it")
	ok(P.sees(c, "Asking Mia..."), "and the asking goes on")
	T.clean(w)
end)

test("big button: accepted, and still in a group of their own: the same", function()
	local w, c = S.scene("own_group")
	local s = screen(c)
	eq(s.action.label:GetText(), "Leave group") eq(s.action.style, "primary")
	c:clickOn(s.action)
	w:advance(1)
	eq(c.player.group, nil)
	T.clean(w)
end)

for page, name in pairs({ confirm = "the driver's page", place = "a place's page" }) do
	test("big button: " .. name .. " in a group: one gold Leave group that says one thing, and a double-click asks nobody", function()
		local w = T.newWorld()
		local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
		local r = T.rider(w, "Dana Miller", { spot = "Orgrimmar" })
		w:addBot("Sly Fox", { spot = "Orgrimmar" })
		T.settle(w)
		T.goOnline(d)
		w:advance(5)
		w:group({ "Dana Miller", "Sly Fox" })
		w:advance(1)
		local UI = r.W.UI
		UI.Toggle(true)
		w:advance(2)
		UI.Show(page, page == "place" and "Ratchet" or "anita lift")
		w:advance(2)
		local at = r:findText("^Leave group$")
		eq(#at, 1, page .. ": one button: " .. T.list(r:visibleTexts()):sub(1, 400))
		local b = at[1]:GetParent()
		ok(H.rect(b).h >= 44, page .. ": and a big one: " .. H.rect(b).h)
		local x, y = H.rect(b).l + H.rect(b).w / 2, H.rect(b).b + H.rect(b).h / 2
		local said, toast = {}, UI.Toast
		UI.Toast = function(words, ...) said[#said + 1] = words return toast(words, ...) end
		r:clickAt(x, y)
		w:advance(0.15)
		eq(table.concat(said, " | "), "You left your group", page .. ": one thing is said, and it is true")
		eq(r.player.group, nil, page .. ": one click leaves")
		r:clickAt(x, y)
		w:advance(1)
		eq(r.W.ride, nil, page .. ": the second click of a double-click asks nobody")
		T.clean(w)
	end)
end

test("big button: the summoner is in the wrong place: Accept is not gold and still accepts, Cancel ride is a button", function()
	local w, c = S.scene("portal")
	eq(screen(c).action.style, "primary", "control: in the right place")
	c.W.SummonerMapOK = function() return false, "Durotar" end
	c.W.Fire("RIDE")
	w:advance(1)
	local s = screen(c)
	ok(P.sees(c, "Summoner is in Durotar"), "control: the red card")
	ok(s.action.style ~= "primary", "no gold") eq(s.cancel.style, "dark", "a real button")
	local did = S.watch(c)
	P.clickWords(c, "Accept summon")
	w:advance(0.3)
	eq(table.concat(did, ", "), "summon")
	T.clean(w)
end)

test("big button: refused because of a group, or the invite was lost: gold helps, another driver is the quiet one", function()
	local decl = dofile(T.dir .. "/gallery/screens/done_sorry.lua")
	for id, want in pairs({ group = "Leave group", helper = "Leave group", left = "Ask again", invite = "Ask again", busy = "Try another driver", refused = "Ask again" }) do
		local w = T.newWorld()
		local c = T.rider(w, "Pat Rider")
		w:advance(12)
		c.W.UI.Toggle(true)
		w:advance(1)
		local st
		for _, x in ipairs(decl.states) do if x.id == id then st = x end end
		decl.data({ W = c.W, UI = c.W.UI, env = c.env, data = st.data, w = w, c = c })
		c.W.UI.Show("sorry")
		w:advance(2)
		local s = screen(c, "sorry")
		eq(s.again.label:GetText(), want, id .. ": the gold one") eq(s.again.style, "primary", id)
		if want ~= "Try another driver" then
			eq(s.help.label:GetText(), "Try another driver", id .. ": the quiet one") ok(s.help.style ~= "primary", id)
		end
		T.clean(w)
		H.release()
	end
end)
