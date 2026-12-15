For: everyone
Changelog: Streaming? Turn on "Streaming: hide names" in Settings, This window. Wuber's own windows then show other players as Rider 1, Driver 2 and so on instead of their names, the same number for the same player all session. It is off until you turn it on. Whispers, invites and trades still use real names.
# Wuber/UI/Settings/Rows.lua:1727 (the one checkbox, off by default: Wuber/Core/Base.lua W.DEFAULTS streamHide)
# Wuber/Core/Runtime.lua:299 (W.ShowName: the one function every drawer calls; display only, nothing sent, saved or matched goes through it)
# tests/hidenames/bypass_test.lua (a drawer that skips it fails the gate)
Player text: Streaming? Turn on "Streaming: hide names" in Settings, This window. Wuber's own windows then show other players as Rider 1, Driver 2 and so on instead of their names. Whispers, invites and trades still use their real names.
Restart: no
