-- Fields 25 and 34 of a D, as the releases up to 2.9.31 fill them. This version sends neither, but riders of it go on hearing them.
--   local Old = dofile(T.dir .. "/lib/old_fields.lua")
--   Old.fill(W)                the released code W sends "1" in each of the two it knows (25 from 2.6.3 on, 34 from 2.9.6 on);
--                              true when it knows field 34. The code of this version knows neither: nothing happens
--   Old.clear(W)               ... and leaves them empty again
--   Old.wire(w, name, on)      every D of that client leaves with "1" in both, whatever its code (on == false: as it is again)
local Old = {}
local TEXT = "1." .. ("x"):rep(150)

function Old.fill(W)
	if W.VigFlag then W.VigFlag = function() return "1" end end
	if W.VigProof then W.VigProof = function() return TEXT end end
	return W.VigProof ~= nil
end

function Old.clear(W)
	if W.VigFlag then W.VigFlag = function() return nil end end
	if W.VigProof then W.VigProof = function() return nil end end
end

function Old.wire(w, name, on)
	if not w.oldFields then
		w.oldFields = {}
		local real = w.sendAddon
		w.sendAddon = function(self, c, prefix, text, ...)
			if w.oldFields[c.player.name] and type(text) == "string" and text:find("^D~") then
				local p = {}
				for v in (text .. "~"):gmatch("(.-)~") do p[#p + 1] = v end
				for i = #p + 1, 36 do p[i] = "" end
				p[27], p[36] = "1", "1" -- (the kind and the protocol come first)
				text = table.concat(p, "~")
				assert(#text <= 255, "a message the game would not take: " .. #text)
			end
			return real(self, c, prefix, text, ...)
		end
	end
	w.oldFields[name] = on ~= false or nil
end

return Old
