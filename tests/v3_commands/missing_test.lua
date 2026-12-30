-- Version 3, UI.Commands: W.MissingParts knows the new pictures. After an update and a /reload the game has the older file list: the
-- pictures and Theme/Pictures.lua are not there, everything is drawn with the older ones, and the player is asked to restart.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function list(W) return "," .. table.concat(W.MissingParts(), ",") .. "," end

-- a login with a file list without the mark of the new pictures
local function without(make)
	local real, left = H.tocFiles, 0
	H.tocFiles = function(addon, ...)
		local files, dir = real(addon, ...)
		if addon ~= "Wuber" then return files, dir end
		local out = {}
		for _, f in ipairs(files) do if f == "Theme/Pictures.lua" then left = left + 1 else out[#out + 1] = f end end
		return out, dir
	end
	local good, c = pcall(make)
	H.tocFiles = real
	if not good then error(c, 0) end
	ok(left > 0, "control: the file was left out")
	return c
end

local function restartSaid(c, w)
	local n = 0
	local real = c.W.UI.Toast
	c.W.UI.Toast = function(text, ...)
		if text == "Restart the game to finish updating Wuber." then n = n + 1 end
		return real(text, ...)
	end
	w:advance(15)
	c.W.UI.Toast = real
	return n
end

test("v3 missing parts: a whole Wuber misses nothing and asks for no restart", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR)
	eq(restartSaid(c, w), 0)
	eq(list(c.W), ",,")
	T.clean(w)
end)

test("v3 missing parts: a /reload after the update misses the pictures alone, asks for the restart once, and the restart settles it", function()
	local w = T.newWorld()
	local c = without(function() return T.rider(w, T.TESTCHAR) end)
	eq(list(c.W), ",Theme_Pictures,")
	eq(restartSaid(c, w), 1, "said once")
	eq(c.W.lastError, nil)
	c = w:reload(c)
	eq(restartSaid(c, w), 0, "after the restart")
	eq(list(c.W), ",,")
	T.clean(w)
end)
