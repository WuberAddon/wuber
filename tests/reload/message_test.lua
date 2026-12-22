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

-- (known red, today's addon) a picture the running game does not know is not drawn after a /reload, and nobody says so: W.MissingParts
-- knows code only, and the addon cannot ask for a file. Texture:SetTexture answers whether it worked (71037,
-- SimpleTextureBaseAPIDocumentation.lua:604), so a check of one new picture per release would do.
local PICTURE = "media/ms_wuberhour_ride.tga"
Ride.red("reload message: from 2.9.0, the message comes when only pictures are new",
	{ fails = "the player was never told to restart the game (only pictures are missing)", turns = "W.MissingParts has to know new pictures too" }, function()
	told({ from = "2.9.0", extra = Old.missing("2.9.0"), what = "only pictures are missing" })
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
