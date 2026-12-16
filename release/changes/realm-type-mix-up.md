For: everyone
Changelog: With no realm name from the game, Wuber could give a character the realm type saved by another character of the same name, for example PvP on a PvE character. It now goes by the server the character is on. A driver whose own realm name shows another realm type is no longer listed. The Realm type row in Settings now offers Change whenever the game names no realm.
# Wuber/Core/Base.lua:368 (W.Ruleset: this server's choice and memory before the character's)
# Wuber/Net/Beacons.lua:126 (only a driver whose beacon names a realm of another ruleset can be told apart)
# Wuber/UI/Settings/Pages.lua:70 (Change whenever the game names no realm)
# tests/ruleset/ruleset_mixup_test.lua
Player text: Fixed a mix-up where a PvE character could be treated as PvP after you had played a PvP character with the same name. You can check or change your realm type in Settings, "Realm type".
Restart: no
