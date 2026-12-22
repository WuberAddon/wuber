-- The /reload proof on a German game: what each player reads and clicks after the update is this tree's German
-- (tests/lib/reload_ride.lua, docs/RELOAD-PROOF.md). The released packs hold no language files, so the ride starts in English.
local T = ...
local Ride = dofile(T.dir .. "/lib/reload_ride.lua")(T)
local DE = "deDE"
for _, o in ipairs({ { who = "rider", at = "asking" }, { who = "rider", at = "group" }, { who = "driver", at = "group" }, { who = "driver", at = "queued" } }) do
	o.from, o.lang = "2.9.0", DE
	T.test(Ride.name(o) .. "; the game speaks German", function() Ride.play(o) end)
end

T.test("reload message: a German player reads it in German", function()
	local at, n = Ride.restartMessage({ from = "2.9.0", lang = DE })
	T.ok(at, "the player was never told to restart the game")
	T.ok(n.W.L[Ride.RESTART] ~= Ride.RESTART, "control: the words are German: " .. tostring(n.W.L[Ride.RESTART]))
end)
