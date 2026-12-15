For: everyone
Changelog: Wuber now notes each character's side (Horde or Alliance), realm type and server number in its own saved settings on your PC, so the Wuber Helper can fill them in for you instead of asking. Nothing changes on screen and nothing more is sent to other players.
# Wuber/Core/Base.lua:441-470 (W.SaveCharFacts: chars[me].faction "H" or "A" from UnitFactionGroup, none for a Neutral character; chars[me].server from the player GUID; W.Ruleset is asked so chars[me].ruleset is written once the name is known) and Wuber/Core/Runtime.lua:704-705 (called at login and after every loading screen). No message carries them: the function only writes W.db (tests/charfacts/char_facts_test.lua, "sends nothing, prints nothing").
Player text: Wuber now remembers each character's side and realm type in its saved settings, ready for the Wuber Helper to fill them in for you.
# Wuber/Core/Base.lua:441-470
Restart: no
