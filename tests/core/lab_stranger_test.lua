-- Tests for W.LabStranger in Wuber/Core/Base.lua.
local T = ...
local test, eq = T.test, T.eq

local function newClient()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	return w, c
end

test("LabStranger returns false for everyone when LabPrivate is off", function()
	local w, c = newClient()
	local W = c.W
	W.LabPrivate = function() return false end
	W.LabCrewPartner = "Anita Lift"
	eq(W.LabStranger("Testchar"), false, "player when off")
	eq(W.LabStranger("Anita Lift"), false, "partner when off")
	eq(W.LabStranger("Otherchar"), false, "other name when off")
	eq(W.LabStranger(nil), false, "nil when off")
	eq(W.LabStranger(""), false, "empty string when off")
	T.clean(w)
end)

test("LabStranger allows the player and crew partner when LabPrivate is on", function()
	local w, c = newClient()
	local W = c.W
	W.LabPrivate = function() return true end
	W.LabCrewPartner = "Anita Lift"
	eq(W.LabStranger("Testchar"), false, "player is allowed")
	eq(W.LabStranger("Anita Lift"), false, "crew partner is allowed")
	T.clean(w)
end)

test("LabStranger treats other names, nil, and empty input as strangers when LabPrivate is on", function()
	local w, c = newClient()
	local W = c.W
	W.LabPrivate = function() return true end
	W.LabCrewPartner = "Anita Lift"
	eq(W.LabStranger("Otherchar"), true, "other name is a stranger")
	eq(W.LabStranger(nil), true, "nil is a stranger")
	eq(W.LabStranger(""), true, "empty string is a stranger")
	T.clean(w)
end)

test("LabStranger with no crew partner still allows the player and rejects others", function()
	local w, c = newClient()
	local W = c.W
	W.LabPrivate = function() return true end
	W.LabCrewPartner = nil
	eq(W.LabStranger("Testchar"), false, "player is still allowed")
	eq(W.LabStranger("Anita Lift"), true, "former partner name is a stranger when unset")
	eq(W.LabStranger(nil), true, "nil is still a stranger when partner is unset")
	T.clean(w)
end)
