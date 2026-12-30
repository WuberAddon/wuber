-- The /reload proof: "Restart the game to finish updating Wuber." comes whenever the game did not load a part of the update, and only
-- then (UI/Commands.lua W.MissingParts; docs/RELOAD-PROOF.md).
local T = ...
local test, ok, eq = T.test, T.ok, T.eq
local H = T.H
local Ride = dofile(T.dir .. "/lib/reload_ride.lua")(T)
local Old = Ride.Old

-- the player must be told: raises when the message never came
local function told(o)
	local at, n = Ride.restartMessage(o)
	if not at then error("the player was never told to restart the game (" .. tostring(o.what) .. ")", 0) end
	return n
end

for _, from in ipairs(Old.versions) do
	local new = Old.missing(from)
	if #new == 0 then
		test("reload message: nothing is new since " .. from .. ", so nothing is said", function()
			local at, n = Ride.restartMessage({ from = from })
			eq(at, nil, "the message came")
			eq(#n.notLoaded, 0, "every file was loaded")
		end)
	else
		test("reload message: from " .. from .. ", the message comes when any one of the new code files is missing", function()
			for i, file in ipairs(new) do
				local extra = {}
				for j, other in ipairs(new) do if j ~= i then extra[#extra + 1] = other end end
				local n = told({ from = from, extra = extra, what = file .. " was not loaded" })
				eq(table.concat(n.notLoaded, ","), file, "control: that one file was not loaded")
			end
		end)
	end
end

-- W.MissingParts is a list kept by hand: a new file nobody adds to it is what the test above has to catch
test("reload message: a new code file that nobody added to the list of parts would be caught", function()
	local dir = Old.copy({ ["Core/ReloadNew.lua"] = "local _, W = ...\nW.Module(\"Core.ReloadNew\", {})\n" }, { ["Core/ReloadNew.lua"] = "Core/Base.lua" })
	local good, err = pcall(told, { from = "2.9.5", dir = dir, extra = Old.missing("2.9.5"), what = "Core/ReloadNew.lua was not loaded" })
	ok(not good and tostring(err):find("Core/ReloadNew.lua was not loaded", 1, true), "caught: " .. tostring(err))
end)

-- a picture the running game does not know is not drawn after a /reload: W.MissingParts asks the game for the newest one's file number
local PICTURE = "media/ms_wuberhour_ride.tga"
test("reload message: from 2.9.0, the message comes when only pictures are new", function()
	told({ from = "2.9.0", extra = Old.missing("2.9.0"), what = "only pictures are missing" })
end)
-- The one name in UI/Commands.lua (NEWEST_PICTURE) has to be newer than every release that lacks a picture of this tree
test("reload message: every release that lacks a picture of this tree is told, also when it has all the code", function()
	for _, from in ipairs(Old.versions) do
		local known, new = Old.get(from).known, nil
		for _, name in ipairs(Ride.pictures()) do if not known[name:lower()] then new = name break end end
		local at, n = Ride.restartMessage({ from = from, extra = Old.missing(from) })
		eq(#n.notLoaded, 0, "control: every code file was loaded")
		eq(at ~= nil, new ~= nil, "from " .. from .. ", new picture " .. tostring(new) .. ": name the newest one in NEWEST_PICTURE; told")
	end
end)
-- the other way round: who has every file is never asked to restart, and where the game gives no clear answer nothing is said
test("reload message: with every picture there, or a game that cannot tell, nothing is said", function()
	local all = Old.missing("2.9.0")
	for _, name in ipairs(Ride.pictures()) do all[#all + 1] = name end
	local at, n = Ride.restartMessage({ from = "2.9.0", extra = all })
	eq(at, nil, "every file is there: the message came")
	eq(#n.W.MissingParts(), 0, "every file is there: " .. table.concat(n.W.MissingParts(), ","))
	at, n = Ride.restartMessage({ from = "2.9.0", extra = Old.missing("2.9.0") })
	local function said() return table.concat(n.W.MissingParts(), ",") end
	eq(said(), "Media_eats_sign", "control: the picture is missing")
	local Texture = H.classes.Texture
	local real = Texture.GetTextureFileID
	local function answers(what, f)
		Texture.GetTextureFileID = f
		local good, got = pcall(said)
		Texture.GetTextureFileID = real
		ok(good, what .. ": " .. tostring(got))
		eq(got, "", what)
	end
	answers("no such function", nil)
	answers("an error", function() error("no") end)
	answers("nil for every file", function() end)
	answers("0 for every file", function() return 0 end)
	answers("text", function() return "x" end)
	eq(said(), "Media_eats_sign", "control: the game answers again")
end)
test("reload message: control, the game of 2.9.0 has all code and lacks a picture that this tree draws", function()
	local _, n = Ride.restartMessage({ from = "2.9.0", extra = Old.missing("2.9.0") })
	eq(#n.notLoaded, 0, "every code file was loaded")
	ok(not n.knownFiles.Wuber[PICTURE], "the picture is new since 2.9.0")
	local tex = n.env.UIParent:CreateTexture()
	eq(tex:SetTexture("Interface\\AddOns\\Wuber\\Media\\ms_wuberhour_ride"), false, "the game says it could not draw it")
	ok(n.unseen and n.unseen["media/ms_wuberhour_ride"], "and the fake game wrote it down")
	ok(tex:SetTexture("Interface\\AddOns\\Wuber\\Media\\icon") ~= false, "an old picture is drawn")
end)
