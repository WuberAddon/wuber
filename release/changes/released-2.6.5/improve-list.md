For: drivers
Changelog: While your shift is open and watching public chat, Wuber quietly keeps up to 200 public-chat lines it read as a possible summon request without inviting automatically, with player and character names replaced by <name> and nothing ever sent. Typing /wuber improve opens a copy window so you can share examples if you wish, and /wuber improve clear empties the list.
# Wuber/Drive/Queue.lua:684,690,697 (publicLine while open and watchPublic on records verdict == "lead" public lines only, never whispers)
# Wuber/Drive/Careful.lua:318,346,442-523 (OOPS_MAX = 200, putCapped on o.unsure, DR.RecordUnsure, DR.UnsureLog, DR.ClearUnsure)
# Wuber/UI/Bug.lua:228-270,290-307,851-888 (UI.Bug.MakeNameScrubber and UI.Bug.ScrubNames replace known players, character names, and Name-Realm tokens with "<name>"; UI.Bug.ImproveReport and UI.Bug.OpenImprove open the copy box without sending anything)
# Wuber/UI/Commands.lua:72-97,638 (/wuber improve opens UI.Bug.OpenImprove; /wuber improve clear calls DR.ClearUnsure)
Player text: Typing `/wuber improve` opens a copyable list of up to 200 public-chat summon requests Wuber was unsure about, with player names replaced by `<name>` and nothing sent by Wuber; `/wuber improve clear` empties it.
# Wuber/Drive/Careful.lua:318,474-523 and Wuber/UI/Commands.lua:72-97
Restart: no
