-- The /reload proof: the player types /reload in a fight. No secure button can be made there, so Wuber has to make the big button and
-- the invisible Request and Cancel buttons when the fight ends; a player who clicks while it goes on still asks or cancels, only
-- without the whisper (tests/lib/reload_ride.lua, docs/RELOAD-PROOF.md).
local T = ...
local Ride = dofile(T.dir .. "/lib/reload_ride.lua")(T)
local function play(o, more) T.test(Ride.name(o) .. "; the /reload comes in a fight" .. (more or ""), function() Ride.play(o) end) end
play({ from = "2.9.5", who = "rider", at = "looking", fight = true })
play({ from = "2.9.0", who = "rider", at = "looking", fight = "ask" }, ", and he clicks Request while it goes on")
T.test(Ride.name({ from = "2.9.0", who = "rider", at = "looking" }) .. "; a fight starts later, and he clicks Request in it", function()
	Ride.play({ from = "2.9.0", who = "rider", at = "looking", fight = "later" })
end)
T.test(Ride.name({ from = "2.9.0", who = "rider", at = "looking" }) .. "; a card leaves as a fight starts, the invisible Request button is laid in it, and he clicks", function()
	Ride.play({ from = "2.9.0", who = "rider", at = "looking", fight = "later", leaves = true })
end)
play({ from = "2.9.0", who = "rider", at = "group", fight = true })
play({ from = "2.9.0", who = "driver", at = "group", fight = true })
play({ from = "2.9.5", who = "driver", at = "landed", fight = true })
play({ from = "2.9.0", who = "rider", at = "group", fight = true, cancel = true }, "; then the rider cancels")
play({ from = "2.9.5", who = "rider", at = "queued", fight = "cancel", cancel = true }, ", and he clicks Cancel while it goes on")
