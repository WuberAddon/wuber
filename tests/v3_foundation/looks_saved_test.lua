-- tests/v3_foundation/looks_saved_test.lua: the player's own looks (Theme/Tokens.lua): SetLook, SetLookValue, SaveLook, DropLook.
-- A look that is lost at a login, or one character's pick on another's, is what a player would notice first.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function world(saved, name)
	local w = T.newWorld()
	local c = T.rider(w, name or T.TESTCHAR, { saved = saved and { Wuber = saved } or nil })
	T.settle(w)
	return w, c, c.W, c.W.Theme
end
local function order(Th) return table.concat(Th.LOOK_ORDER, " ") end

test("v3 looks: changing a built-in look makes the player's own copy; the built-in one stays as it was", function()
	local w, _, W, Th = world()
	eq(rawget(W.db, "looks"), nil, "nothing is saved while nobody chose")
	eq(Th.SetLookValue("frame", 9), 9, "the frame now")
	local id = Th.LookId()
	ok(id ~= "mix", "a look of its own is on: " .. id)
	eq(Th.LookInfo().own, true, "the player's") eq(Th.LookInfo().title, nil, "not named yet") eq(Th.LookInfo().of, "mix", "it came from The Mix")
	eq(Th.Look("corner"), 34, "the rest is The Mix's") eq(Th.LOOKS.mix.frame, 5, "which is not changed")
	eq(Th.SetLookValue("corner", 26), 26, "one more change") eq(Th.LookId(), id, "goes into the same copy")
	eq(Th.SetLookValue("frame", nil), 5, "one value back to the built-in one") eq(Th.Look("corner"), 26, "the other stays")
	eq(Th.SetLook(Th.LookInfo().of), "mix", "back to normal") eq(Th.Look("corner"), 34, "all of it")
	eq(order(Th), "mix phone glass slab " .. id, "the copy is still there to go back to")
	Th.SetLookValue("portal", 0)
	eq(#Th.LOOK_ORDER, 5, "an unnamed copy nobody wears is not kept when the next is made")
	eq(Th.DropLook("mix"), false, "a built-in look can't be deleted") ok(Th.LOOKS.mix ~= nil, "it is there")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("v3 looks: only a few steps, never past the end, and nothing that is not the player's", function()
	local w, _, W, Th = world()
	eq(Th.SetLookValue("frame", 6), 5, "the nearest stop") eq(Th.LookId(), "mix", "which is what was on: no copy")
	eq(Th.SetLookValue("corner", 1000), 44, "the largest corner") eq(Th.SetLookValue("corner", -3), 6, "the smallest")
	eq(Th.SetLookValue("portal", 33), 35, "steps of five") eq(Th.SetLookValue("glass", 7.4), 7, "whole numbers")
	eq(Th.SetLookValue("island", "ride"), "ride", "a word") eq(Th.SetLookValue("clock", false), false, "a switch")
	eq(Th.SetLookValue("places", "cards"), "cards", "the places")
	eq(W.lastError, nil, "control: no error so far")
	for _, bad in ipairs({ { "island", "sometimes" }, { "clock", "no" }, { "glass", "much" }, { "glass", 0 / 0 }, { "main.h", 90 }, { "primary.fill", "red" }, { "nothing", 1 } }) do
		local was = Th.LookRange(bad[1]) and Th.Look(bad[1])
		eq(Th.SetLookValue(bad[1], bad[2]), nil, bad[1] .. " cannot be " .. tostring(bad[2]))
		ok(W.lastError ~= nil, "and it says so") W.lastError = nil
		if was ~= nil then eq(Th.Look(bad[1]), was, bad[1] .. " is as it was") end
	end
	eq(Th.Look("main.h"), 46, "a button's size is not the player's to change")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("v3 looks: a named look is there after a reload, and each character remembers its own pick", function()
	local w, c, W, Th = world()
	Th.SetLookValue("frame", 9)
	local id = Th.SaveLook("  Night |cffff0000shift ")
	eq(id, Th.LookId(), "the copy got the name") eq(Th.LookInfo(id).title, "Night cffff0000shift", "without what the game would read as a colour")
	Th.SetLookValue("glass", 12)
	c = w:reload(c)
	T.settle(w)
	W, Th = c.W, c.W.Theme
	eq(Th.LookId(), id, "it is on after a reload") eq(Th.Look("frame"), 9, "with its frame") eq(Th.Look("glass"), 12, "and what was changed later")
	eq(Th.Look("win.radius"), 34 + 9, "and the window is drawn with it")
	-- another character on the same account
	local saved = W.db
	T.clean(w)
	local w2, _, W2, Th2 = world(saved, "Mia Runner")
	eq(Th2.LookId(), "mix", "she has picked nothing: The Mix") eq(Th2.LookInfo(id).title, "Night cffff0000shift", "but she can pick the saved look")
	Th2.SetLook("phone")
	saved = W2.db
	T.clean(w2)
	local w3, _, _, Th3 = world(saved)
	eq(Th3.LookId(), id, "and the first one still wears his own")
	Th3.SetLook("mix")
	eq(saved.looks.pick["Mia Runner"] or saved.looks.pick[next(saved.looks.pick)], "phone", "her pick is not touched")
	T.clean(w3)
end)

test("v3 looks: save, save again under the same name, delete", function()
	local w, _, W, Th = world()
	Th.SetLook("slab")
	local a = Th.SaveLook("Mine")
	eq(Th.LookInfo(a).of, "slab", "saved from a built-in look") eq(Th.Look("corner"), 18, "the same to look at") eq(Th.LookId(), a, "and on")
	eq(Th.SaveLook("Mine"), a, "the same name: the same look")
	Th.SetLook("phone")
	Th.SetLookValue("frame", 3)
	eq(Th.SaveLook("Mine"), a, "the name again from another look writes over it") eq(Th.Look("frame"), 3, "with what was on") eq(Th.LookInfo(a).of, "phone", "and where it came from")
	local id, why = Th.SaveLook("  ")
	eq(id, nil, "no name, no look") eq(why, "title", "and why")
	eq(Th.DropLook(a), true, "deleted") eq(Th.LookId(), "phone", "what it came from is on") eq(Th.LOOKS[a], nil, "it is gone")
	eq(Th.DropLook(a), false, "once") eq(Th.DropLook(nil), false, "nothing to delete")
	for i = 1, 20 do ok(Th.SaveLook("Look " .. i), "look " .. i) end
	id, why = Th.SaveLook("One more")
	eq(id, nil, "twenty names are enough") eq(why, "full", "and why") ok(Th.SaveLook("Look 7"), "a name that is there still works")
	eq(#w.errors, 0, "no Lua errors") eq(W.lastError, nil, "and none of Wuber's")
	T.clean(w)
end)

test("v3 looks: broken saved data is put right, never an error; the rest of the saved settings is untouched", function()
	for name, looks in pairs({
		word = "yes",
		empty = {},
		odd = { own = "no", pick = 7, last = "x" },
		wild = { own = { own1 = { of = "nobody", title = 5, set = { glass = "lots", frame = 1000, ["main.h"] = 5, island = {} } }, own2 = 3, mix = { of = "slab", set = { glass = 1 } }, [4] = {} }, pick = { a = "gone" }, last = -1 },
	}) do
		local w, _, W, Th = world({ looks = looks, theme = "fel", glass = 15, sound = false })
		eq(#w.errors, 0, name .. ": no Lua errors") eq(W.lastError, nil, name .. ": none of Wuber's")
		eq(Th.LookId(), "mix", name .. ": The Mix") eq(Th.Look("glass"), 22, name .. ": as it was built")
		eq(W.db.theme, "fel", name .. ": the theme") eq(W.db.glass, 15, name .. ": the older Glass") eq(W.db.sound, false, name .. ": the sound")
		if name == "wild" then
			eq(Th.LookInfo("own1").of, "mix", "a look without a base takes The Mix") eq(Th.LOOKS.own1.frame, 9, "a number out of range the nearest")
			eq(Th.LOOKS.own1.glass, 22, "a word where a number goes is left out") eq(Th.LOOKS.own1["main.h"], 46, "and so is what is not the player's")
			eq(#Th.LOOK_ORDER, 5, "only the one that can be mended is listed")
		end
		ok(Th.SetLookValue("frame", 0) == 0 and Th.SaveLook("Good"), name .. ": and saving works")
		T.clean(w)
	end
end)

test("v3 looks: what is drawn from the look is told when it changes, once for each change", function()
	local w, _, W, Th = world()
	local painted, told = 0, 0
	Th.OnTheme({}, function() painted = painted + 1 end)
	W.Listen("SETTINGS", function(what) if what == "look" then told = told + 1 end end)
	Th.SetLook("glass")
	eq(painted, 1, "T.OnTheme") eq(told, 1, "SETTINGS look")
	Th.SetLook("glass") Th.SetLookValue("frame", 0)
	eq(painted, 1, "the same again is no change") eq(told, 1, "for either")
	Th.SetLookValue("frame", 5)
	eq(painted, 2, "a value") eq(told, 2, "too")
	T.clean(w)
end)
