-- 20261220-064854-H-Wuber-Net-Community-lua
local T = ...
local test, eq = T.test, T.eq

test("pitrickle Net.Community: IsCommunityChannel tracks moved channel numbers instead of stale comm.index", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })

	c.env.C_Club = {
		GetSubscribedClubs = function()
			return { { clubId = 100, name = "Wuber", clubType = 1 } }
		end,
		GetStreams = function()
			return { { streamId = 1, name = "General", streamType = 0 } }
		end,
		GetMemberInfoForSelf = function()
			return { role = 4 }
		end,
	}

	local chanByName = { ["Community:100:1"] = 4, ["WuberNet"] = 5 }
	c.env.GetChannelName = function(name)
		return chanByName[name] or 0
	end

	c.W.CommunityCheck()
	eq(c.W.IsCommunityChannel(4, "Community:100:1"), true, "matches community channel on its initial number")

	-- Player leaves the community channel and WuberNet moves onto channel 4.
	chanByName["Community:100:1"] = 0
	chanByName["WuberNet"] = 4
	eq(c.W.IsCommunityChannel(4, "WuberNet"), false, "WuberNet on the stale number must not match as community")

	-- Community channel later rejoins on channel 6.
	chanByName["Community:100:1"] = 6
	eq(c.W.IsCommunityChannel(6, nil), true, "community channel on its new number must match")

	T.clean(w)
end)
