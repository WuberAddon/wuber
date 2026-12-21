local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- 20261218-211328-H-Wuber-Drive-Team-lua.lua
test("v292 pi Drive.Team: offer batch still settles and reports if DR.Lock becomes rr mid-batch", function()
	local w = T.newWorld()
	local ana = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local DR = ana.W.Drive

	-- Make "Fay Green" appear offline on the friends list so report(b) has something to print.
	local oldFriends = ana.env.C_FriendList
	ana.env.C_FriendList = {
		GetNumFriends = function() return 1 end,
		GetFriendInfoByIndex = function(i)
			if i == 1 then return { name = "Fay Green", connected = false } end
		end,
	}

	local printed = {}
	local oldPrint = ana.W.Print
	ana.W.Print = function(msg)
		printed[#printed + 1] = tostring(msg)
		if oldPrint then oldPrint(msg) end
	end

	local locked = false
	local oldLock = DR.Lock
	DR.Lock = function()
		if locked then return "rr" end
		return oldLock and oldLock() or nil
	end

	-- 1 offline offer + 5 online offers in the same frame: burst is 4, so the 5th waits in offerWait.
	DR.OfferCrew("Fay Green")
	DR.OfferCrew("Ben Jones")
	DR.OfferCrew("Cal Brown")
	DR.OfferCrew("Dan Smith")
	DR.OfferCrew("Eve White")
	DR.OfferCrew("Gus Black")

	-- Lock turns "rr" before the 1s pump timer sends the 5th offer.
	locked = true
	w:advance(10)

	local reported = false
	for _, line in ipairs(printed) do
		if line:find("not online", 1, true) or line:find("Fay Green", 1, true) then
			reported = true
		end
	end

	ana.env.C_FriendList = oldFriends
	ana.W.Print = oldPrint
	DR.Lock = oldLock
	ok(reported, "expected watch(b) to settle and report offline offer even after DR.Lock() became 'rr'")
	T.clean(w)
end)
