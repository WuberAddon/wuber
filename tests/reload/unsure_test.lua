-- The /reload proof, where nobody knows what the real game does (docs/RELOAD-PROOF.md): the ride has to survive either way.
-- The usual tests take one answer (the trade closes, the driver's channel goes on, the new .toc's file order); here is the other.
local T = ...
local Ride = dofile(T.dir .. "/lib/reload_ride.lua")(T)
local Old = Ride.Old

for _, o in ipairs({ { who = "rider", at = "trade" }, { who = "driver", at = "trade" }, { who = "rider", at = "accepted" }, { who = "driver", at = "accepted" } }) do
	o.from, o.trade = "2.9.0", "stays"
	-- (no event tells the driver's new window that the rider accepted: Drive.Trade looks at the trade by itself, 2 s after the /reload. The hand
	-- comes later than that: a click counts once the button's words have stood 0.45 s, Drive.Button READ)
	if o.who == "driver" and o.at == "accepted" then o.after = function(_, s) s:wait(3) end end
	T.test(Ride.name(o) .. "; the server keeps the trade open", function() Ride.play(o) end)
end

T.test("reload 2.9.0, the driver updates while the portal is up; the /reload ends the channel: the driver summons again", function()
	Ride.play({ from = "2.9.0", who = "driver", at = "portal", channel = "gone" })
end)

-- (the invite box: the usual tests take it that it does not come back)
T.test("reload 2.9.0, the rider updates while the driver's invite box is open; the server sends the invite again", function()
	Ride.play({ from = "2.9.0", who = "rider", at = "invited", inviteAgain = true })
end)

-- the old file list also has an order: does this tree still load and ride when the game keeps it?
for _, from in ipairs(Old.versions) do
	T.test("reload " .. from .. ": the ride survives when the game keeps the old order of the files", function()
		Ride.play({ from = from, who = "rider", at = "group", order = "old" })
		Ride.play({ from = from, who = "driver", at = "box", order = "old" })
	end)
end
