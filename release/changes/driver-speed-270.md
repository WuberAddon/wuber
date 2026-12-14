For: drivers
Changelog: The Drive tab, the driver console and the queue do less work on busy evenings.
# Wuber/UI/Driver/Console.lua:243 (D.Slot reads its own state before asking the game)
# Wuber/UI/Driver/Build.lua:1442 (first-shift list written only where it changed); Wuber/UI/Driver/Draw.lua:243 (card and controls likewise)
# Wuber/UI/Driver/Rows.lua:603 (queue rows re-anchored only when moved); Wuber/UI/Driver/State.lua:715 (fewer clock and combat questions)
# Wuber/Drive/Core.lua:471 (class asked once); Wuber/Theme/Forms.lua:395 (scroll fades idle when nothing moves)
# Wuber/FX/Effects.lua:668, Wuber/UI/Minimap.lua:57 and Wuber/UI/Map/Map.lua:287 (map hover): same picture, fewer game calls
Player text: none
Restart: no
